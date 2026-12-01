"""Peças das salas da Necrópole (sino, sarcófago, lápides dos glifos, passagem da parede falsa).

Rodar com necropole_room_props.blend aberto (usa o bloco FalseWall/Rock que está nele).
Pedido do criador (2026-11-29): estranho, ilógico, surrealista, nunca assustador; menos de
2000 polígonos por peça. Versões recusadas em v1_comum/ e v2_fossil/.
Frente no Blender = -Y (no jogo, +Z).
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

HERE = os.path.dirname(os.path.abspath(__file__))
BLEND = os.path.join(HERE, "necropole_room_props.blend")
OUT = os.path.normpath(os.path.join(HERE, "..", "props"))
LIMIT = 2000
STONE = (0.20, 0.148, 0.086)
PALE = (0.34, 0.265, 0.155)
SHADE = (0.115, 0.082, 0.05)
RED = (0.23, 0.018, 0.014)
SYMBOLS = ["circle", "triangle", "square", "cross"]


def material(name, color, metallic=0.0, rough=0.9, emit=0.0, vertex=False):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    for old in list(bsdf.inputs["Base Color"].links):
        tree.links.remove(old)
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Emission Strength"].default_value = emit
    if emit:
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    if vertex:
        node = next((n for n in tree.nodes if n.type == "VERTEX_COLOR"), None) or tree.nodes.new("ShaderNodeVertexColor")
        node.layer_name = "Col"
        tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


MAT_STONE = material("Stone_prop", STONE, 0.0, 0.92, vertex=True)
MAT_VOID = material("Void", (0.012, 0.005, 0.007), 0.0, 1.0)
MAT_BRONZE = material("Bronze_bell", (0.50, 0.31, 0.08), 0.6, 0.45, vertex=True)
MAT_ROPE = material("Rope", (0.30, 0.20, 0.09), 0.0, 0.9)
MAT_RED = material("Rubro", RED, 0.0, 0.55, 0.7)
MAT_GLYPH = material("Glyph_light", (0.80, 0.46, 0.08), 0.0, 0.6, 1.0)
MAT_CRACK = material("Crack_light", (0.85, 0.20, 0.015), 0.0, 0.5, 1.0)


class Shape:
    """Malha facetada montada peça a peça; cada face guarda a própria cor e material."""

    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.verts, self.faces, self.colors, self.slots = [], [], [], []
        self.mat = None

    def face(self, points, color):
        base = len(self.verts)
        self.verts += [Vector(p) for p in points]
        self.faces.append(tuple(range(base, base + len(points))))
        self.colors.append(color)
        self.slots.append(self.mat or MAT_STONE)

    def tone(self, color, amount=0.14):
        k = 1.0 + self.rng.uniform(-amount, amount)
        return (color[0] * k, color[1] * k, color[2] * k)

    def box(self, center, size, rot=(0, 0, 0), color=STONE, taper=1.0):
        mat = Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4()
        v = []
        for z in (-1, 1):
            k = taper if z > 0 else 1.0
            for y in (-1, 1):
                for x in (-1, 1):
                    v.append(mat @ Vector((x * size[0] / 2 * k, y * size[1] / 2 * k, z * size[2] / 2)))
        for quad, light in [((0, 2, 3, 1), 0.7), ((4, 5, 7, 6), 1.3), ((0, 1, 5, 4), 1.0),
                            ((2, 6, 7, 3), 0.85), ((0, 4, 6, 2), 0.9), ((1, 3, 7, 5), 1.1)]:
            self.face([v[i] for i in quad], self.tone((color[0] * light, color[1] * light, color[2] * light), 0.08))

    def ring(self, center, side, up, radius, sides):
        return [center + (side * math.cos(math.tau * k / sides) + up * math.sin(math.tau * k / sides)) * radius
                for k in range(sides)]

    def tube(self, points, radius, sides=5, color=STONE):
        pts = [Vector(p) for p in points]
        side = (pts[1] - pts[0]).orthogonal().normalized()
        rings = []
        for i, p in enumerate(pts):
            ahead = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            side = (side - ahead * side.dot(ahead)).normalized()
            rings.append(self.ring(p, side, ahead.cross(side), radius, sides))
        for a, b in zip(rings, rings[1:]):
            for k in range(sides):
                self.face([a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]], self.tone(color))
        self.face(rings[0][::-1], color)
        self.face(rings[-1], color)

    def lathe(self, profile, sides, color, center=(0, 0, 0)):
        """profile = [(raio, z, claridade)]; revolve em torno de Z."""
        origin = Vector(center)
        x, y = Vector((1, 0, 0)), Vector((0, 1, 0))
        rings = [(self.ring(origin + Vector((0, 0, z)), x, y, r, sides), k) for r, z, k in profile]
        for (a, ka), (b, _kb) in zip(rings, rings[1:]):
            for s in range(sides):
                self.face([a[s], a[(s + 1) % sides], b[(s + 1) % sides], b[s]],
                          self.tone((color[0] * ka, color[1] * ka, color[2] * ka), 0.1))

    def ball(self, center, radius, color=RED, rings=6, sides=10):
        profile = [(max(0.0004, radius * math.sin(math.pi * i / rings)), -radius * math.cos(math.pi * i / rings), 1.0)
                   for i in range(rings + 1)]
        self.lathe(profile, sides, color, center)

    def build(self, name, parent, mat=None):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(v) for v in self.verts], [], self.faces)
        me.update()
        mats = []
        for slot in self.slots:
            slot = mat or slot
            if slot not in mats:
                mats.append(slot)
        for slot in mats:
            me.materials.append(slot)
        attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        loop = 0
        for poly, color, slot in zip(me.polygons, self.colors, self.slots):
            poly.material_index = mats.index(mat or slot)
            for _ in poly.vertices:
                attr.data[loop].color = (*color, 1.0)
                loop += 1
        me.color_attributes.active_color = attr
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        obj.parent = parent
        return obj


def empty(name, parent=None, at=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    obj.location = at
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    return obj


def clear(root_name):
    root = bpy.data.objects.get(root_name)
    if root:
        for obj in list(root.children_recursive) + [root]:
            bpy.data.objects.remove(obj)


# ---------------------------------------------------------------- sino
def bell():
    """Um sino de boca para cima, como se fosse cair para o céu, amarrado ao chão por uma corda."""
    clear("Bell")
    root = empty("Bell")
    frame = Shape(160)
    frame.box((-0.43, 0.0, 0.035), (0.18, 0.24, 0.07), color=SHADE)
    frame.box((-0.43, 0.0, 0.67), (0.11, 0.15, 1.22), color=STONE, taper=0.82)
    # A verga só se apoia de um lado e segue reta sobre o vazio.
    frame.box((0.0, 0.0, 1.335), (1.0, 0.18, 0.11), color=STONE)
    # O outro pilar existe, mas flutua: o pé ficou no chão.
    frame.box((0.43, 0.0, 0.035), (0.18, 0.24, 0.07), color=SHADE)
    frame.box((0.445, 0.0, 0.76), (0.10, 0.14, 0.76), (0, 0.065, 0.0), STONE, taper=0.84)
    # Degraus que saem de lado do pilar, encolhendo até o nada.
    for i in range(5):
        k = 1.0 - i * 0.15
        frame.box((-0.485 - 0.04 * k, -0.012 * i, 0.30 + 0.17 * i), (0.115 * k, 0.12 * k, 0.034 * k),
                  (0, 0, 0.12 * i), PALE)
    # Um cubo que ninguém segura, em cima da verga.
    frame.box((0.30, 0.0, 1.55), (0.10, 0.10, 0.10), (0.62, 0.62, 0.3), PALE)
    frame.build("Frame", root)
    anchor = Shape(161)
    anchor.box((0.02, 0.0, 0.025), (0.17, 0.17, 0.05), (0, 0, 0.5), PALE)
    anchor.build("Anchor", root)
    rope = Shape(162)
    rope.tube([(0.02, 0.0, 0.05), (0.016, 0.0, 0.17), (0.005, 0.0, 0.30), (0.0, 0.0, 0.445)], 0.009, 5,
              (0.30, 0.20, 0.09))
    rope.build("Rope", root, MAT_ROPE)
    swing = empty("Swing", root, (0.0, 0.0, 0.44))
    shell = Shape(163)
    bronze = (0.56, 0.35, 0.09)
    # Perfil de sino (de cabeça para baixo): coroa, ombro redondo, cintura e boca bem aberta.
    shell.lathe([(0.012, 0.045, 0.8), (0.075, 0.055, 1.0), (0.118, 0.085, 1.15), (0.128, 0.13, 1.0),
                 (0.132, 0.22, 0.95), (0.150, 0.31, 1.05), (0.185, 0.38, 1.2), (0.235, 0.42, 1.45),
                 (0.240, 0.445, 1.5), (0.205, 0.45, 0.55), (0.150, 0.37, 0.22), (0.112, 0.22, 0.12),
                 (0.003, 0.11, 0.06)], 20, bronze)
    shell.lathe([(0.122, 0.105, 0.5), (0.139, 0.125, 0.5), (0.128, 0.142, 0.5)], 20, bronze)
    # Alça da coroa, onde a corda amarra.
    shell.tube([(-0.035, 0.0, 0.055), (-0.030, 0.0, 0.012), (0.0, 0.0, -0.004), (0.030, 0.0, 0.012),
                (0.035, 0.0, 0.055)], 0.011, 5, bronze)
    shell.build("BellShell", swing, MAT_BRONZE)
    # O badalo saiu e paira acima da boca, haste para baixo.
    clapper = Shape(164)
    clapper.mat = MAT_BRONZE
    clapper.tube([(0.012, 0.0, 0.505), (0.022, 0.0, 0.60)], 0.012, 6, (0.40, 0.25, 0.07))
    clapper.mat = MAT_RED
    clapper.ball((0.026, 0.0, 0.65), 0.058, rings=7, sides=12)
    clapper.build("Clapper", swing)
    return root


# ---------------------------------------------------------------- sarcófago
def sarcophagus():
    """Arca que paira sobre a própria sombra; de dentro sobe uma escada até a tampa, que virou porta."""
    clear("Sarcophagus")
    root = empty("Sarcophagus", at=(2.0, 0, 0))
    shadow = Shape(170)
    shadow.box((0.06, -0.05, 0.004), (0.40, 0.68, 0.006), (0, 0, -0.17))
    shadow.build("Shadow", root, MAT_VOID)
    chest = Shape(171)
    low = 0.085
    chest.box((0.0, 0.0, low + 0.015), (0.30, 0.58, 0.03), color=SHADE)
    for x in (-0.158, 0.158):
        chest.box((x, 0.0, low + 0.095), (0.05, 0.64, 0.15), color=STONE)
        chest.box((x * 1.04, 0.0, low + 0.182), (0.075, 0.68, 0.028), color=PALE)
    for y in (-0.305, 0.305):
        chest.box((0.0, y, low + 0.095), (0.266, 0.045, 0.15), color=STONE)
        chest.box((0.0, y * 1.045, low + 0.182), (0.25, 0.062, 0.028), color=PALE)
    # Uma única perna fina, torta, que não alcança o chão.
    chest.box((-0.12, -0.24, 0.058), (0.028, 0.028, 0.058), (0.0, -0.22, 0.0), PALE, taper=1.8)
    chest.build("Chest", root)
    inside = Shape(172)
    inside.box((0.0, 0.0, low + 0.034), (0.262, 0.545, 0.008))
    inside.build("Inside", root, MAT_VOID)
    steps = Shape(173)
    for i in range(7):
        steps.box((-0.015 + 0.002 * i * i, -0.19 + 0.073 * i, 0.15 + 0.053 * i),
                  (0.135 - 0.007 * i, 0.066, 0.022), (0, 0, -0.035 * i), PALE)
    steps.build("Steps", root)
    lid = Shape(174)
    # A tampa ficou de pé no ar, no alto da escada, como uma porta entreaberta.
    turn = (0.0, 0.07, -0.30)
    spin = Euler(turn).to_matrix()
    middle = Vector((0.085, 0.345, 0.69))
    lid.box(middle, (0.23, 0.035, 0.34), turn, STONE, taper=0.9)
    lid.box(middle + spin @ Vector((0, -0.024, 0)), (0.155, 0.014, 0.255), turn, PALE, taper=0.9)
    lid.build("Lid", root)
    orbs = Shape(175)
    orbs.ball(middle + spin @ Vector((0.045, -0.046, -0.005)), 0.017, rings=5, sides=8)
    orbs.ball((0.075, -0.25, 0.47), 0.045, rings=7, sides=12)
    orbs.build("Orbs", root, MAT_RED)
    return root


# ---------------------------------------------------------------- lápides
def symbol_lines(symbol):
    if symbol == "circle":
        return [[(math.cos(math.tau * i / 20 + 1.5708) * 0.092, math.sin(math.tau * i / 20 + 1.5708) * 0.092)
                 for i in range(21)]]
    if symbol == "triangle":
        a, b, c = (0.0, 0.105), (-0.100, -0.072), (0.100, -0.072)
        return [[a, b], [b, c], [c, a]]
    if symbol == "square":
        a, b, c, d = (-0.080, 0.080), (0.080, 0.080), (0.080, -0.080), (-0.080, -0.080)
        return [[a, b], [b, c], [c, d], [d, a]]
    return [[(0.0, 0.112), (0.0, -0.112)], [(-0.086, 0.028), (0.086, 0.028)]]


def glyph(symbol, index):
    """Uma janela solta na parede: o topo se desgarrou e o símbolo paira no meio do vão."""
    name = "Glyph_" + symbol
    clear(name)
    root = empty(name, at=(3.2 + 0.8 * index, 0, 0))
    side = (-1, 1, -1, 1)[index]
    frame = Shape(180 + index)
    # Peitoril solto do chão e ombreiras de alturas diferentes.
    frame.box((0.0, 0.035, 0.165), (0.43, 0.12, 0.05), color=PALE)
    frame.box((side * 0.185, 0.05, 0.385), (0.060, 0.09, 0.39), color=STONE, taper=0.92)
    frame.box((-side * 0.185, 0.05, 0.325), (0.060, 0.09, 0.27), color=STONE, taper=0.92)
    # O pedaço que falta na ombreira curta está mais acima, no lugar errado.
    frame.box((-side * 0.245, 0.03, 0.535), (0.060, 0.075, 0.085), (0, -side * 0.5, 0), STONE)
    # Verga desgarrada e inclinada.
    frame.box((side * 0.02, 0.045, 0.665), (0.45, 0.105, 0.055), (0, side * (0.15 + 0.025 * index), 0), PALE)
    # Escada para a janela: para antes de chegar e continua do lado de cima, no ar.
    for i in range(3):
        x = side * (0.255 - 0.055 * i)
        frame.box((x, -0.045, 0.017 + 0.036 * i), (0.075, 0.07, 0.032), color=STONE)
    for i in range(3):
        x = -side * (0.20 - 0.065 * i)
        frame.box((x, -0.005, 0.775 - 0.030 * i), (0.070, 0.065, 0.028), color=STONE)
    frame.build("Frame_" + symbol, root)
    dark = Shape(190 + index)
    dark.box((side * 0.0, 0.088, 0.385), (0.33, 0.012, 0.39))
    dark.build("Opening_" + symbol, root, MAT_VOID)
    mark = Shape(195 + index)
    for line in symbol_lines(symbol):
        mark.tube([(x, -0.028, 0.385 + z) for x, z in line], 0.013, 6, (0.85, 0.64, 0.24))
    mark.build("Mark_" + symbol, root, MAT_GLYPH)
    orb = Shape(198 + index)
    orb.ball((side * (0.16 + 0.03 * (index % 2)), -0.02, 0.82 - 0.035 * (index % 3)), 0.026, rings=5, sides=8)
    orb.build("Orb_" + symbol, root, MAT_RED)
    return root


# ---------------------------------------------------------------- parede falsa
def low_rock(wall):
    """Refaz o bloco de rocha com poucos polígonos, copiando forma e cor do bloco atual."""
    rock = bpy.data.objects["Rock"]
    rock.data.calc_loop_triangles()
    if len(rock.data.loop_triangles) <= 800:
        return rock
    me = rock.data
    bm = bmesh.new()
    bm.from_mesh(me)
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    attr = me.color_attributes["Col"]
    if attr.domain == "POINT":
        colors = [tuple(d.color) for d in attr.data]
    else:
        colors = [(0.0, 0.0, 0.0, 1.0)] * len(me.vertices)
        for loop, data in zip(me.loops, attr.data):
            colors[loop.vertex_index] = tuple(data.color)
    kd = KDTree(len(me.vertices))
    for v in me.vertices:
        kd.insert(v.co, v.index)
    kd.balance()
    lows = [min(v.co[i] for v in me.vertices) for i in range(3)]
    highs = [max(v.co[i] for v in me.vertices) for i in range(3)]
    across, tall = 7, 9
    shape = Shape(153)

    def quad(points):
        placed = [tree.find_nearest(Vector(p))[0] for p in points]
        centre = sum(placed, Vector()) / len(placed)
        near = [colors[i] for _co, i, _d in kd.find_n(centre, 4)]
        shape.face(placed, tuple(sum(c[k] for c in near) / len(near) for k in range(3)))

    def lerp(i, t):
        return lows[i] + (highs[i] - lows[i]) * t

    for i in range(across):
        a, b = i / across, (i + 1) / across
        for j in range(tall):
            c, d = lerp(2, j / tall), lerp(2, (j + 1) / tall)
            quad([(lerp(0, a), lows[1], c), (lerp(0, b), lows[1], c), (lerp(0, b), lows[1], d), (lerp(0, a), lows[1], d)])
            quad([(lerp(0, b), highs[1], c), (lerp(0, a), highs[1], c), (lerp(0, a), highs[1], d), (lerp(0, b), highs[1], d)])
            quad([(lows[0], lerp(1, b), c), (lows[0], lerp(1, a), c), (lows[0], lerp(1, a), d), (lows[0], lerp(1, b), d)])
            quad([(highs[0], lerp(1, a), c), (highs[0], lerp(1, b), c), (highs[0], lerp(1, b), d), (highs[0], lerp(1, a), d)])
        for j in range(across):
            c, d = lerp(1, j / across), lerp(1, (j + 1) / across)
            quad([(lerp(0, a), c, highs[2]), (lerp(0, b), c, highs[2]), (lerp(0, b), d, highs[2]), (lerp(0, a), d, highs[2])])
    bpy.data.objects.remove(rock)
    obj = shape.build("Rock", wall)
    obj.name = "Rock"
    return obj


def passage():
    """Revelada, a parede mostra uma porta torta desenhada em luz, com a maçaneta fora do lugar."""
    wall = bpy.data.objects["FalseWall"]
    old = bpy.data.objects.get("Cracks")
    if old:
        bpy.data.objects.remove(old)
    rock = low_rock(wall)
    bm = bmesh.new()
    bm.from_mesh(rock.data)
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    marks = Shape(201)
    for face_index in range(4):
        angle = math.tau * face_index / 4
        turn = Matrix.Rotation(angle, 4, "Z")
        way = turn @ Vector((0, 1, 0))

        def surf(u, z, lift):
            hit = tree.ray_cast(turn @ Vector((u, -1.2, z)), way)[0]
            if hit is None:
                hit = turn @ Vector((u, -0.49, z))
            return hit - way * lift

        # Porta inclinada, que começa acima do chão.
        marks.mat = MAT_CRACK
        corners = [(-0.20, 0.17), (-0.115, 0.74), (0.205, 0.665), (0.145, 0.095)]
        for (u0, z0), (u1, z1) in zip(corners, corners[1:]):
            line = [surf(u0 + (u1 - u0) * i / 6, z0 + (z1 - z0) * i / 6, 0.012) for i in range(7)]
            marks.tube(line, 0.011, 4, (1.0, 0.34, 0.05))
        # Maçaneta do lado de fora, alta demais.
        marks.mat = MAT_RED
        marks.ball(surf(0.30, 0.82, 0.045), 0.032, rings=5, sides=8)
        marks.mat = MAT_STONE
        # Dois blocos que saíram da porta e ficaram no ar.
        for u, z, size, lift, tilt in [(-0.02, 0.44, 0.095, 0.075, 0.5), (-0.29, 0.63, 0.05, 0.055, -0.7)]:
            marks.box(surf(u, z, lift), (size, size, size), (tilt * 0.5, tilt, angle + tilt * 0.6), PALE)
        # Três degraus deitados na parede, subindo de lado.
        for i in range(3):
            marks.box(surf(0.24 + 0.055 * i, 0.16 + 0.07 * i, 0.018), (0.08, 0.05, 0.022), (0, 0, angle), PALE)
    marks.build("Cracks", wall)
    return wall


def triangles(root):
    total = 0
    for obj in root.children_recursive:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            total += len(obj.data.loop_triangles)
    return total


def export(root, filename):
    count = triangles(root)
    assert count < LIMIT, (filename, count)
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
    return count


def main(save=True):
    counts = {"sarcophagus": export(sarcophagus(), "sarcophagus"), "bell": export(bell(), "bell")}
    for index, symbol in enumerate(SYMBOLS):
        counts["glyph_" + symbol] = export(glyph(symbol, index), "glyph_" + symbol)
    counts["false_wall"] = export(passage(), "false_wall")
    for mat in list(bpy.data.materials):
        if not mat.users:
            bpy.data.materials.remove(mat)
    if save:
        bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print("TRIANGLES", counts)


main()
