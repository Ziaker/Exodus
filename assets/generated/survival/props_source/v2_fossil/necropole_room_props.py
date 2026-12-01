"""Peças das salas da Necrópole (sino, sarcófago, lápides dos glifos, ferida da parede falsa).

Rodar com necropole_room_props.blend aberto (usa o bloco FalseWall/Rock que está nele). Linguagem: fóssil erodido, assimetria, figuras sem
rosto presas à pedra inacabada, pedaços que não obedecem à gravidade. A primeira versão está em
v1_comum/. Frente no Blender = -Y (no jogo, +Z).
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
BLEND = os.path.join(HERE, "necropole_room_props.blend")
OUT = os.path.normpath(os.path.join(HERE, "..", "props"))
STONE = (0.20, 0.148, 0.086)
SYMBOLS = ["circle", "triangle", "square", "cross"]


# ---------------------------------------------------------------- materiais
def material(name, color, metallic=0.0, rough=0.9, emit=0.0, vertex=False):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Emission Strength"].default_value = emit
    if emit:
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    if vertex:
        for link in list(bsdf.inputs["Base Color"].links):
            tree.links.remove(link)
        node = next((n for n in tree.nodes if n.type == "VERTEX_COLOR"), None) or tree.nodes.new("ShaderNodeVertexColor")
        node.layer_name = "Col"
        tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


MAT_STONE = material("Stone_prop", STONE, 0.0, 0.92, vertex=True)
MAT_VOID = material("Void", (0.006, 0.003, 0.003), 0.0, 1.0)
MAT_BRONZE = material("Bronze_bell", (0.2, 0.11, 0.04), 0.75, 0.5, vertex=True)
MAT_SINEW = material("Sinew", (0.055, 0.022, 0.018), 0.0, 0.85)
MAT_GLYPH = material("Glyph_light", (0.82, 0.62, 0.24), 0.0, 0.6, 1.8)
MAT_CRACK = material("Crack_light", (1.0, 0.30, 0.035), 0.0, 0.5, 1.9)


# ---------------------------------------------------------------- utilidades
def link(obj, parent=None):
    bpy.context.scene.collection.objects.link(obj)
    if parent:
        obj.parent = parent
    return obj


def empty(name, parent=None, at=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    obj.location = at
    return link(obj, parent)


def mesh_object(name, verts, faces, mat, parent=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    me.materials.append(mat)
    return link(bpy.data.objects.new(name, me), parent)


def spline(points, radii, steps):
    """Catmull-Rom pelos pontos; devolve [(posição, raio)]."""
    pts = [Vector(p) for p in points]
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2 = pts[max(i - 1, 0)], pts[i], pts[i + 1]
        p3 = pts[min(i + 2, len(pts) - 1)]
        for s in range(steps):
            t = s / steps
            q = 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                       + (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t)
            out.append((q, radii[i] + (radii[i + 1] - radii[i]) * t))
    out.append((pts[-1], radii[-1]))
    return out


def tube_data(points, radii, sides=8, steps=6):
    path = spline(points, radii, steps)
    verts, faces = [], []
    side = Vector((1, 0, 0))
    for i, (p, r) in enumerate(path):
        ahead = (path[min(i + 1, len(path) - 1)][0] - path[max(i - 1, 0)][0]).normalized()
        side = side - ahead * side.dot(ahead)
        if side.length < 1e-4:
            side = ahead.orthogonal()
        side.normalize()
        up = ahead.cross(side)
        for k in range(sides):
            a = math.tau * k / sides
            verts.append(p + (side * math.cos(a) + up * math.sin(a)) * r)
    for i in range(len(path) - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    faces.append(tuple(range(sides))[::-1])
    faces.append(tuple(range((len(path) - 1) * sides, len(path) * sides)))
    return verts, faces


def tube(name, points, radii, mat=None, parent=None, sides=8, steps=6):
    verts, faces = tube_data(points, radii, sides, steps)
    return mesh_object(name, verts, faces, mat or MAT_STONE, parent)


def ball_data(center, scale, rot=(0, 0, 0), subdiv=3):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    mat = Matrix.Translation(center) @ (
        Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
    ) @ Matrix.Diagonal((*scale, 1.0))
    bm.transform(mat)
    verts = [v.co.copy() for v in bm.verts]
    faces = [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free()
    return verts, faces


def block_data(rng, center, size, rot=(0, 0, 0), jitter=0.12):
    """Bloco talhado torto: caixa com os 8 cantos fora de esquadro."""
    mat = Matrix.Translation(center) @ (
        Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X"))
    verts = []
    for z in (-1, 1):
        for y in (-1, 1):
            for x in (-1, 1):
                v = Vector((x * size[0] / 2, y * size[1] / 2, z * size[2] / 2))
                v = Vector([c * (1 + rng.uniform(-jitter, jitter) * 2) for c in v])
                verts.append(mat @ v)
    faces = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    return verts, faces


def apply_modifiers(obj):
    graph = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(graph))
    old = obj.data
    obj.modifiers.clear()
    obj.data = me
    bpy.data.meshes.remove(old)


def fuse(name, pieces, parent, voxel, rough, tris, mat=None, seed=0, holes=(), shade=None):
    """Une as peças num só corpo fossilizado: remalha, cava as bocas, erode e pinta."""
    verts, faces = [], []
    for v, f in pieces:
        base = len(verts)
        verts += v
        faces += [tuple(i + base for i in face) for face in f]
    obj = mesh_object(name, verts, faces, mat or MAT_STONE, parent)
    mod = obj.modifiers.new("fuse", "REMESH")
    mod.mode = "VOXEL"
    mod.voxel_size = voxel
    apply_modifiers(obj)
    cutters = []
    for center, scale, rot in holes:
        cv, cf = ball_data(center, scale, rot)
        cutter = mesh_object("Cutter", cv, cf, MAT_VOID)
        cutters.append(cutter)
        cut = obj.modifiers.new("hole", "BOOLEAN")
        cut.operation = "DIFFERENCE"
        cut.solver = "EXACT"
        cut.object = cutter
    if cutters:
        apply_modifiers(obj)
        for cutter in cutters:
            bpy.data.objects.remove(cutter)
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    offset = Vector((seed * 3.17, seed * 1.31, seed * 5.77))
    moves = []
    for v in bm.verts:
        grain = noise.fractal(v.co * 22.0 + offset, 0.8, 2.0, 3)
        strata = math.sin(v.co.z * 95.0 + noise.noise(v.co * 7.0 + offset) * 4.0)
        moves.append(v.normal * (grain * rough + strata * rough * 0.28))
    for v, m in zip(bm.verts, moves):
        v.co += m
    bm.to_mesh(me)
    bm.free()
    if len(me.polygons) * 2 > tris:
        dec = obj.modifiers.new("dec", "DECIMATE")
        dec.ratio = tris / (len(me.polygons) * 2)
        apply_modifiers(obj)
        me = obj.data
    me.validate()
    me.materials.clear()
    me.materials.append(mat or MAT_STONE)
    for poly in me.polygons:
        poly.use_smooth = False
        poly.material_index = 0
    paint(obj, seed, holes, shade)
    return obj


def paint(obj, seed, holes=(), shade=None, base=STONE):
    """Cor por vértice: manchas, fundo das cavidades escuro e reentrâncias sombreadas."""
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    values = []
    for v in bm.verts:
        ring = [e.other_vert(v).co for e in v.link_edges]
        bend = 0.0
        if ring:
            mean = sum(ring, Vector()) / len(ring)
            span = sum((p - v.co).length for p in ring) / len(ring)
            bend = (mean - v.co).dot(v.normal) / max(span, 1e-5)
        k = 1.0 - max(-0.35, min(0.65, bend * 1.7))
        k *= 1.0 + 0.45 * noise.noise(v.co * 9.0 + Vector((seed, 0, 0)))
        for center, scale, _rot in holes:
            d = (v.co - Vector(center)).length / (max(scale) * 1.15)
            if d < 1.0:
                k *= 0.08 + 0.92 * d ** 3
        if shade:
            k *= shade(v.co)
        values.append(k)
    bm.free()
    attr = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for data, k in zip(attr.data, values):
        data.color = (base[0] * k, base[1] * k, base[2] * k, 1.0)
    me.color_attributes.active_color = attr


def clear(root_name):
    root = bpy.data.objects.get(root_name)
    if not root:
        return
    for obj in list(root.children_recursive) + [root]:
        bpy.data.objects.remove(obj)


# ---------------------------------------------------------------- sarcófago
def sarcophagus():
    clear("Sarcophagus")
    rng = random.Random(163)
    root = empty("Sarcophagus", at=(2.0, 0, 0))
    block = []
    # Leito de pedra que ninguém terminou de talhar: degraus tortos, um canto quebrado.
    block.append(block_data(rng, (0.0, 0.02, 0.045), (0.40, 0.70, 0.09), (0, 0, 0.05), 0.07))
    block.append(block_data(rng, (0.02, 0.06, 0.12), (0.30, 0.52, 0.09), (0.03, -0.05, -0.06), 0.09))
    block.append(block_data(rng, (-0.04, -0.23, 0.13), (0.24, 0.24, 0.13), (-0.10, 0.12, 0.35), 0.13))
    block.append(block_data(rng, (0.12, -0.31, 0.055), (0.16, 0.13, 0.09), (0.2, 0.3, -0.5), 0.16))
    fuse("Bed", block, root, 0.010, 0.0045, 2600, seed=1)
    body = []
    # Tronco que sai do bloco e se ergue torto.
    body.append(tube_data([(-0.03, -0.16, 0.16), (0.00, -0.02, 0.19), (0.03, 0.10, 0.23), (0.01, 0.20, 0.27)],
                          [0.07, 0.048, 0.075, 0.055], 10))
    # Costelas desiguais, agarrando o leito até o chão.
    ribs = [(1, 0.14, 0.255, 0.02), (1, 0.07, 0.235, 0.07), (1, 0.00, 0.205, 0.05), (1, -0.07, 0.19, 0.10),
            (-1, 0.12, 0.25, 0.13), (-1, 0.04, 0.22, 0.02), (-1, -0.04, 0.20, 0.06)]
    for side, y, z, low in ribs:
        body.append(tube_data([(0.02, y, z), (side * 0.115, y - 0.015, z + 0.035),
                               (side * 0.205, y - 0.05, z - 0.045), (side * 0.195, y - 0.075, low)],
                              [0.020, 0.017, 0.013, 0.006], 6))
    # Vértebras expostas.
    for i, y in enumerate((-0.12, -0.07, -0.02, 0.03)):
        body.append(ball_data((-0.005 + 0.012 * i, y, 0.245 + 0.012 * i), (0.022, 0.016, 0.028), (0.5, 0.2, 0.3 * i)))
    # Pescoço longo demais, caído para um lado; cabeça sem olhos.
    body.append(tube_data([(0.01, 0.19, 0.27), (-0.01, 0.27, 0.34), (0.06, 0.30, 0.43), (0.12, 0.23, 0.44)],
                          [0.040, 0.022, 0.020, 0.030], 8))
    body.append(ball_data((0.130, 0.195, 0.435), (0.072, 0.082, 0.108), (-0.30, 0.42, 0.25), 4))
    mouth = ((0.152, 0.120, 0.402), (0.027, 0.050, 0.052), (-0.30, 0.42, 0.25))
    # Um braço enorme: o cotovelo passa da cabeça e a mão arrasta no chão.
    body.append(tube_data([(-0.04, 0.14, 0.24), (-0.20, 0.22, 0.37), (-0.285, 0.10, 0.47), (-0.27, -0.06, 0.22),
                           (-0.255, -0.17, 0.065)], [0.034, 0.021, 0.027, 0.014, 0.021], 7))
    for tip, mid in [((-0.34, -0.40, 0.008), (-0.31, -0.28, 0.055)), ((-0.265, -0.43, 0.008), (-0.262, -0.30, 0.062)),
                     ((-0.185, -0.37, 0.008), (-0.215, -0.265, 0.058)), ((-0.145, -0.25, 0.010), (-0.19, -0.215, 0.055))]:
        body.append(tube_data([(-0.255, -0.17, 0.065), mid, tip], [0.016, 0.010, 0.004], 5))
    # O outro braço voltou para dentro da pedra.
    body.append(tube_data([(0.05, 0.12, 0.25), (0.17, 0.05, 0.30), (0.15, -0.08, 0.20), (0.07, -0.17, 0.15)],
                          [0.028, 0.017, 0.024, 0.030], 7))
    fuse("Figure", body, root, 0.0065, 0.0026, 6200, seed=2, holes=[mouth])
    vv, ff = ball_data((0.147, 0.140, 0.408), (0.017, 0.022, 0.031), mouth[2])
    mesh_object("Mouth", vv, ff, MAT_VOID, root)
    return root


# ---------------------------------------------------------------- sino
def bell_shell(parent):
    """Sino torto, de boca rasgada, com um rosto apertando o bronze por dentro."""
    segments, rows = 56, 32
    profile = [(0.0, 0.02), (0.08, 0.085), (0.22, 0.115), (0.50, 0.128), (0.72, 0.150), (0.88, 0.195),
               (1.0, 0.245)]
    verts, shade = [], []
    for r in range(rows + 1):
        h = r / rows
        for i, (a, ra) in enumerate(profile[:-1]):
            b, rb = profile[i + 1]
            if a <= h <= b:
                radius = ra + (rb - ra) * (h - a) / (b - a)
        for s in range(segments):
            th = math.tau * s / segments  # th = 0 na frente (-Y)
            front = math.atan2(math.sin(th), math.cos(th))
            warp = 1.0 + 0.16 * math.sin(th * 2 + 1.1) * h + 0.09 * math.sin(th * 3 - h * 5.0)
            z = -0.50 * h
            if h > 0.8:  # boca irregular: um lado escorre mais que o outro
                z -= (h - 0.8) * (0.30 * max(0.0, math.sin(th - 0.4)) ** 3 + 0.12 * noise.noise((th * 2.5, 0, 0)))
            x, y = math.sin(th) * radius * warp, -math.cos(th) * radius * warp
            x += 0.085 * h * h  # corpo entortado para um lado

            def bump(a0, h0, wa, wh):
                return math.exp(-(((front - a0) / wa) ** 2 + ((h - h0) / wh) ** 2))

            eyes = bump(-0.46, 0.40, 0.22, 0.055) + bump(0.40, 0.45, 0.19, 0.045)
            mouth = bump(-0.02, 0.72, 0.21, 0.125)
            brow = bump(-0.46, 0.30, 0.34, 0.040) + bump(0.40, 0.35, 0.30, 0.038)
            nose = bump(-0.03, 0.50, 0.10, 0.10)
            lips = bump(-0.02, 0.72, 0.38, 0.19) - mouth
            push = 0.030 * brow + 0.034 * nose + 0.022 * max(0.0, lips) - 0.045 * eyes - 0.055 * mouth
            push += 0.006 * noise.fractal(Vector((x, y, z)) * 16.0, 0.9, 2.0, 3)
            length = math.hypot(x - 0.085 * h * h, y) or 1.0
            x += (x - 0.085 * h * h) / length * push
            y += y / length * push
            verts.append(Vector((x, y, z - 0.07)))
            dark = 1.0 - 0.93 * min(1.0, 1.25 * (eyes + mouth))
            patina = 1.0 + 0.55 * noise.noise(Vector((x * 11, y * 11, z * 5)))
            shade.append(max(0.05, dark * patina))
    faces, keep_shade = [], shade
    for r in range(rows):
        h = (r + 0.5) / rows
        for s in range(segments):
            th = math.tau * (s + 0.5) / segments
            # Rasgo em zigue-zague que sobe da boca, à direita do rosto.
            centre = 0.98 + 0.17 * math.sin(h * 23.0) + 0.09 * math.sin(h * 53.0)
            width = max(0.0, (h - 0.30) / 0.70) ** 1.2 * 0.22
            if abs(math.atan2(math.sin(th - centre), math.cos(th - centre))) < width:
                continue
            a, b = r * segments + s, r * segments + (s + 1) % segments
            faces.append((a, a + segments, b + segments, b))
    shell = mesh_object("BellShell", verts, faces, MAT_BRONZE, parent)
    solid = shell.modifiers.new("thick", "SOLIDIFY")
    solid.thickness = 0.012
    solid.offset = 0.0
    apply_modifiers(shell)
    me = shell.data
    attr = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for i, data in enumerate(attr.data):
        k = keep_shade[i % len(keep_shade)]
        data.color = (0.20 * k, 0.108 * k, 0.040 * k, 1.0)
    me.color_attributes.active_color = attr
    for poly in me.polygons:
        poly.use_smooth = False
    return shell


def bell():
    clear("Bell")
    rng = random.Random(160)
    root = empty("Bell", at=(0, 0, 0))
    spine = []
    # Uma espinha gigante sobe de um lado só e se curva por cima, sem alcançar o outro.
    path = [(-0.40, 0.02, 0.0), (-0.455, 0.0, 0.36), (-0.37, 0.03, 0.74), (-0.40, 0.0, 1.05),
            (-0.22, 0.0, 1.31), (0.07, 0.0, 1.37), (0.29, -0.01, 1.27), (0.34, 0.02, 1.08), (0.27, 0.0, 0.99)]
    radii = [0.095, 0.060, 0.075, 0.058, 0.066, 0.050, 0.036, 0.022, 0.006]
    spine.append(tube_data(path, radii, 10, 8))
    walk = spline(path, radii, 8)
    for n, i in enumerate(range(4, len(walk) - 12, 4)):
        p, r = walk[i]
        ahead = (walk[i + 1][0] - walk[i - 1][0]).normalized()
        out = Vector((0, 1, 0)).cross(ahead).normalized()
        if out.x * (p.x - 0.0) + out.z * (p.z - 0.75) < 0:
            out.negate()
        spine.append(ball_data(p, (r * 1.45, r * 1.25, r * 0.62), (0, math.atan2(ahead.x, ahead.z), 0)))
        spike = r * rng.uniform(1.8, 3.4)
        spine.append(tube_data([p + out * r * 0.5, p + out * spike + Vector((0, rng.uniform(-.03, .03), 0.0)),
                                p + out * (spike * 1.3) - ahead * rng.uniform(0.01, 0.07)],
                               [r * 0.5, r * 0.25, 0.004], 6, 4))
    for end in [(-0.62, -0.16, 0.0), (-0.52, 0.22, 0.0), (-0.24, -0.20, 0.0), (-0.20, 0.13, 0.0)]:
        spine.append(tube_data([(-0.41, 0.02, 0.22), ((end[0] - 0.40) / 2, end[1] * 0.6, 0.06), end],
                               [0.050, 0.030, 0.006], 7))
    fuse("Spine", spine, root, 0.0095, 0.0038, 7000, seed=4)
    stump = []
    stump.append(tube_data([(0.41, 0.0, 0.0), (0.45, 0.02, 0.24), (0.37, -0.01, 0.43), (0.40, 0.0, 0.52)],
                           [0.092, 0.062, 0.055, 0.030], 9))
    for tip in [(0.34, -0.03, 0.62), (0.46, 0.03, 0.58)]:
        stump.append(tube_data([(0.39, 0.0, 0.46), tip], [0.030, 0.003], 6))
    for end in [(0.60, -0.12, 0.0), (0.52, 0.22, 0.0), (0.24, -0.18, 0.0)]:
        stump.append(tube_data([(0.42, 0.0, 0.17), ((end[0] + 0.42) / 2, end[1] * 0.6, 0.05), end],
                               [0.045, 0.027, 0.006], 7))
    fuse("Stump", stump, root, 0.0095, 0.0038, 2400, seed=5)
    # Os pedaços do pilar quebrado subiram e ficaram no ar.
    loose = [((0.45, 0.01, 0.72), (0.13, 0.12, 0.09), (0.35, -0.3, 0.6)),
             ((0.52, -0.02, 0.88), (0.085, 0.08, 0.10), (-0.5, 0.5, 0.2)),
             ((0.44, 0.03, 1.04), (0.055, 0.05, 0.05), (0.8, 0.2, -0.7)),
             ((0.50, 0.0, 1.17), (0.030, 0.028, 0.035), (0.2, 0.9, 0.4))]
    for i, (at, size, rot) in enumerate(loose):
        fuse("Loose%d" % i, [block_data(rng, at, size, rot, 0.2)], root, 0.007, 0.003, 260, seed=10 + i)
    swing = empty("Swing", root, (0.04, 0.0, 1.33))
    shell = bell_shell(swing)
    shell.location = (-0.04, 0.0, -0.20)
    # Tendões: o sino não está preso por ferro nenhum.
    tube("Sinew0", [(0.0, 0.0, 0.01), (-0.035, -0.02, -0.12), (-0.04, -0.01, -0.27)], [0.017, 0.007, 0.022],
         MAT_SINEW, swing, 6)
    tube("Sinew1", [(0.11, 0.01, -0.01), (0.055, 0.04, -0.14), (-0.01, 0.04, -0.29)], [0.010, 0.004, 0.014],
         MAT_SINEW, swing, 5)
    tube("Sinew2", [(-0.15, -0.01, -0.02), (-0.13, -0.05, -0.20), (-0.07, -0.05, -0.28)], [0.008, 0.003, 0.012],
         MAT_SINEW, swing, 5)
    tube("Sinew3", [(-0.22, 0.0, -0.08), (-0.25, -0.03, -0.36), (-0.205, -0.05, -0.62)], [0.007, 0.003, 0.001],
         MAT_SINEW, swing, 5)
    # O badalo é um braço com a mão aberta saindo pela boca.
    arm = [tube_data([(-0.04, 0.0, -0.33), (0.03, -0.01, -0.58), (0.01, -0.03, -0.80), (0.035, -0.05, -0.93)],
                     [0.026, 0.015, 0.021, 0.016], 7),
           ball_data((0.037, -0.052, -0.945), (0.034, 0.020, 0.036))]
    for tip, mid in [((-0.045, -0.07, -1.09), (-0.012, -0.075, -1.00)), ((0.005, -0.09, -1.16), (0.020, -0.085, -1.03)),
                     ((0.065, -0.07, -1.14), (0.058, -0.075, -1.02)), ((0.115, -0.04, -1.06), (0.082, -0.055, -0.99)),
                     ((-0.035, -0.02, -0.98), (0.000, -0.035, -0.96))]:
        arm.append(tube_data([(0.035, -0.05, -0.94), mid, tip], [0.012, 0.009, 0.003], 5))
    fuse("Clapper", arm, swing, 0.0048, 0.0014, 1800, seed=6)
    return root


# ---------------------------------------------------------------- lápides
def strokes(symbol, rng):
    """O símbolo riscado à mão: reconhecível, mas sem simetria perfeita."""
    def j(x, z, k=0.009):
        return (x + rng.uniform(-k, k), z + rng.uniform(-k, k))

    if symbol == "circle":
        pts = []
        for i in range(17):
            a = math.tau * i / 16 + 1.9
            r = 0.100 + 0.010 * math.sin(a * 2.0 + 0.6)
            pts.append(j(math.cos(a) * r, math.sin(a) * r, 0.004))
        return [pts + [j(pts[1][0] * 1.08, pts[1][1] * 1.08, 0.002)]]
    if symbol == "triangle":
        a, b, c = j(0.008, 0.122), j(-0.118, -0.082), j(0.108, -0.096)
        return [[a, b], [b, c], [c, a]]
    if symbol == "square":
        a, b, c, d = j(-0.094, 0.100), j(0.100, 0.088), j(0.090, -0.100), j(-0.104, -0.086)
        return [[a, b], [b, c], [c, d], [d, a]]
    return [[j(-0.006, 0.135), j(0.008, -0.135)], [j(-0.112, 0.028), j(0.112, 0.048)]]


def glyph(symbol, index):
    name = "Glyph_" + symbol
    clear(name)
    rng = random.Random(1610 + index)
    root = empty(name, at=(3.2 + 0.8 * index, 0, 0))
    lean = (-1, 1, -1, 1)[index]
    # Laje que parece um osso chato saindo da parede.
    n = 14
    outline = []
    for i in range(n):
        a = math.tau * i / n
        r = 1.0 + rng.uniform(-0.17, 0.20)
        x = math.cos(a) * 0.205 * r + lean * 0.05 * math.sin(a)
        z = 0.31 + math.sin(a) * 0.245 * r
        outline.append((x, max(0.07, z)))
    verts = [Vector((x, 0.005, z)) for x, z in outline] + [Vector((x * 1.04, 0.095, z)) for x, z in outline]
    faces = [tuple(range(n)), tuple(range(n, 2 * n))[::-1]]
    faces += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    slab = [(verts, faces)]
    slab.append(tube_data([(lean * 0.02, 0.06, 0.16), (-lean * 0.07, 0.04, 0.07), (-lean * 0.17, -0.02, 0.0)],
                          [0.080, 0.050, 0.016], 8))
    slab.append(tube_data([(lean * 0.06, 0.07, 0.14), (lean * 0.14, 0.0, 0.0)], [0.045, 0.012], 7))
    # Dedos que vêm de trás e se fecham sobre a face, cada lápide de um jeito.
    count = 4 + index % 2
    for k in range(count):
        side = lean if k < count - 1 else -lean
        z = 0.46 - k * 0.088 if k < count - 1 else 0.17 + rng.uniform(-0.03, 0.05)
        edge = 0.20 + rng.uniform(-0.015, 0.025)
        slab.append(tube_data([(side * 0.14, 0.095, z + 0.05), (side * (edge + 0.05), 0.035, z + 0.025),
                               (side * (edge + 0.008), -0.040, z - 0.01), (side * (edge - 0.075), -0.026, z - 0.055)],
                              [0.030, 0.022, 0.016, 0.004], 6))
    # Cabeça sem rosto dobrada sobre o topo.
    hx = -lean * (0.05 + 0.02 * index % 0.06)
    slab.append(tube_data([(hx * 0.2, 0.09, 0.47), (hx, 0.06, 0.60), (hx * 1.5, -0.01, 0.615)],
                          [0.060, 0.028, 0.030], 8))
    slab.append(ball_data((hx * 1.7, -0.045, 0.590), (0.050, 0.047, 0.072), (0.65, -lean * 0.5, 0), 4))
    mouth = ((hx * 1.7, -0.092, 0.566), (0.017, 0.026, 0.030), (0.65, -lean * 0.5, 0))

    def niche(p):
        d = math.hypot(p.x / 0.165, (p.z - 0.30) / 0.175)
        return 0.34 if d < 0.85 else min(1.0, 0.34 + (d - 0.85) * 2.6) if d < 1.1 else 1.0

    fuse("Slab_" + symbol, slab, root, 0.0068, 0.0028, 3600, seed=20 + index, holes=[mouth], shade=niche)
    verts, faces = [], []
    for line in strokes(symbol, rng):
        pts = [(x, -0.030, 0.30 + z) for x, z in line]
        if len(pts) == 2:
            a, b = Vector(pts[0]), Vector(pts[1])
            mid = (a + b) / 2 + Vector((rng.uniform(-0.008, 0.008), 0, rng.uniform(-0.008, 0.008)))
            pts, radii = [a, mid, b], [0.009, 0.016, 0.007]
        else:
            radii = [0.009 + 0.006 * math.sin(math.pi * i / (len(pts) - 1)) for i in range(len(pts))]
        v, f = tube_data(pts, radii, 6, 5)
        base = len(verts)
        verts += v
        faces += [tuple(i + base for i in face) for face in f]
    # O traço assenta sobre a pedra (nunca enterrado).
    mark = mesh_object("Mark_" + symbol, verts, faces, MAT_GLYPH, root)
    body = bpy.data.objects["Slab_" + symbol]
    bpy.context.view_layer.update()
    tree = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    lines = strokes(symbol, random.Random(0))
    depths = []
    for line in lines:
        for x, z in line:
            hit = tree.ray_cast(Vector((x, -0.5, 0.30 + z)), Vector((0, 1, 0)))[0]
            if hit:
                depths.append(hit.y)
    if depths:
        shift = min(depths) - 0.008 - (-0.030)
        mark.location.y = shift
    return root


# ---------------------------------------------------------------- ferida da parede falsa
def wound():
    """Quando revelada, a parede mostra um corte em forma de olho fechado por costelas."""
    wall = bpy.data.objects["FalseWall"]
    rock = bpy.data.objects["Rock"]
    old = bpy.data.objects.get("Cracks")
    if old:
        bpy.data.objects.remove(old)
    rng = random.Random(153)
    bpy.context.view_layer.update()
    tree = BVHTree.FromObject(rock, bpy.context.evaluated_depsgraph_get())
    groups = [([], []), ([], []), ([], [])]  # luz, vazio, pedra

    def add(group, data):
        verts, faces = groups[group]
        base = len(verts)
        verts += data[0]
        faces += [tuple(i + base for i in face) for face in data[1]]

    for face_index in range(4):
        turn = Matrix.Rotation(math.tau * face_index / 4, 4, "Z")

        def surf(u, z, lift):
            start = turn @ Vector((u, -1.2, z))
            way = turn @ Vector((0, 1, 0))
            hit = tree.ray_cast(start, way)[0]
            if hit is None:
                hit = turn @ Vector((u, -0.49, z))
            return hit - way * lift

        top, bottom = 0.86, 0.12
        offset = rng.uniform(-0.07, 0.07)
        steps = 15
        left, right, centre = [], [], []
        for i in range(steps):
            t = i / (steps - 1)
            z = bottom + (top - bottom) * t
            mid = offset + 0.06 * math.sin(t * 5.0 + face_index) + (t - 0.5) * 0.09
            half = 0.125 * math.sin(math.pi * t) ** 0.8 * (1.0 + 0.25 * math.sin(t * 17.0))
            left.append((mid - half * 1.15 + rng.uniform(-.009, .009), z))
            right.append((mid + half * 0.85 + rng.uniform(-.009, .009), z))
            centre.append((mid, z, half))
        for line in (left, right):
            pts = [surf(u, z, 0.020) for u, z in line]
            radii = [0.003 + 0.011 * math.sin(math.pi * i / (steps - 1)) for i in range(steps)]
            add(0, tube_data(pts, radii, 5, 2))
        verts = [surf(u, z, 0.012) for u, z in left] + [surf(u, z, 0.012) for u, z in right]
        faces = [(i, i + steps, i + steps + 1, i + 1) for i in range(steps - 1)]
        add(1, (verts, faces))
        # Costelas finas fechando o corte, alternadas.
        for i in range(2, steps - 2, 2):
            mid, z, half = centre[i]
            side = 1 if i % 4 else -1
            a = surf(mid + side * half * 1.35, z + 0.015, 0.014)
            b = surf(mid + side * half * 0.35, z - 0.002, 0.060)
            c = surf(mid - side * half * 0.55, z - 0.030, 0.024)
            add(2, tube_data([a, b, c], [0.015, 0.009, 0.002], 5, 4))
        # Um ponto aceso no fundo do corte.
        mid, z, half = centre[steps * 3 // 5]
        add(0, ball_data(surf(mid, z, 0.020), (0.016, 0.016, 0.027), (0, 0, math.tau * face_index / 4), 2))
        # Veias que saem da ferida.
        for i, side in [(3, -1), (6, 1), (10, -1), (12, 1)]:
            u, z = (left if side < 0 else right)[i]
            pts = [(u, z)]
            for _k in range(3):
                u += side * rng.uniform(0.045, 0.085)
                z += rng.uniform(-0.055, 0.075)
                pts.append((max(-0.46, min(0.46, u)), max(0.04, min(1.2, z))))
            add(0, tube_data([surf(u, z, 0.008) for u, z in pts], [0.0065, 0.0045, 0.003, 0.001], 4, 3))
    verts, faces, indices = [], [], []
    for group, (v, f) in enumerate(groups):
        base = len(verts)
        verts += v
        faces += [tuple(i + base for i in face) for face in f]
        indices += [group] * len(f)
    obj = mesh_object("Cracks", verts, faces, MAT_CRACK, wall)
    obj.data.materials.append(MAT_VOID)
    obj.data.materials.append(MAT_STONE)
    for poly, index in zip(obj.data.polygons, indices):
        poly.material_index = index
        poly.use_smooth = False
    paint(obj, 7, base=(0.19, 0.14, 0.08))
    return wall


def export(root, filename):
    keep = root.location.copy()
    root.location = (0, 0, 0)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    for obj in [root] + list(root.children_recursive):
        obj.hide_set(False)
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, filename + ".glb"), export_format="GLB",
                              use_selection=True, export_vertex_color="ACTIVE", export_apply=True)
    root.location = keep


def main(save=True):
    export(sarcophagus(), "sarcophagus")
    export(bell(), "bell")
    for index, symbol in enumerate(SYMBOLS):
        export(glyph(symbol, index), "glyph_" + symbol)
    export(wound(), "false_wall")
    if save:
        bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
    for obj in bpy.data.objects:
        if obj.type == "EMPTY" and obj.parent is None:
            tris = sum(len(c.data.loop_triangles) for c in obj.children_recursive if c.type == "MESH")
            print(obj.name, "tris", tris)


main()
