"""Peças das salas da Necrópole feitas com os geradores da própria maquete.

Documento seguido: docs/NECROPOLE_SATURNINA.md e as maquetes que ele cita.
- sarcófago: `sarcophagus()` do percurso, com tampa;
- sino: o "Sino rachado" da câmara V-G do refinamento de 55 salas (sem o altar ao lado);
- lápides: a "Estela fendida" da câmara I-C, com o símbolo embutido em dourado morto;
- parede falsa: bloco de parede em rocha sedimentar; revelada, uma fenda como a da Ruptura.
Pedras, desgaste, bisel e cor por vértice são os da maquete e do exportador dela.
Cada peça fica abaixo de 2000 triângulos. Versões recusadas em v1_comum/, v2_fossil/ e v3_surreal/.

Rodar da raiz do projeto:
blender --background --factory-startup --python-exit-code 1 --python assets/generated/survival/props_source/pecas_maquete.py
"""
import importlib.util
import math
from pathlib import Path
import sys

import bpy
from mathutils import Euler, Matrix, Vector
from mathutils.noise import noise

HERE = Path(__file__).resolve().parent
STUDY = HERE.parents[1] / "ambiente-e-interacoes" / "saturnina"
OUT = HERE.parent / "props"
CELL = 4.0
LIMIT = 2000
sys.path.insert(0, str(STUDY))
from construir import Stage, library, material  # noqa: E402


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    sys.path.insert(0, str(path.parent))
    spec.loader.exec_module(module)
    sys.path.remove(str(path.parent))
    return module


sarcophagus = load("percurso_modelar", STUDY / "percurso" / "modelar.py").sarcophagus
fracture = load("ruptura_modelar", STUDY / "ruptura" / "modelar.py").fracture

mats = library()
mats["deep"] = material("Rocha da cavidade", ("221D18", "514536", "756751"), .96, 0, .13, .16)
stage = Stage("PECAS", "Peças do Survival", 873, mats)


def built(factory):
    """Objetos criados pela chamada à maquete."""
    before = set(stage.scene.collection.all_objects)
    factory()
    return [o for o in stage.scene.collection.all_objects if o not in before]


def surface(name, color=None, emission=0.0):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = .92
    if color is None:
        vertex = tree.nodes.new("ShaderNodeVertexColor")
        vertex.layer_name = "Col"
        tree.links.new(vertex.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*color, 1)
        bsdf.inputs["Emission Color"].default_value = (*color, 1)
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


STONE = "Stone_prop"


def merge(name, groups, scene, parent, origin=(0, 0, 0)):
    """Junta os objetos da maquete numa malha. groups = [(material de saída, objetos)]."""
    bpy.context.window.scene = stage.scene
    for _mat, parts in groups:
        for part in parts:
            for mod in part.modifiers:
                if mod.type == "BEVEL":
                    mod.segments = 1
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    verts, faces, colors, slots, outputs = [], [], [], [], []
    for out, parts in groups:
        outputs.append(out)
        for part in parts:
            evaluated = part.evaluated_get(deps)
            mesh = evaluated.to_mesh()
            mesh.calc_loop_triangles()
            offset = len(verts)
            verts.extend((part.matrix_world @ v.co - Vector(origin)) / CELL for v in mesh.vertices)
            for tri in mesh.loop_triangles:
                faces.append(tuple(offset + i for i in tri.vertices))
                colors.append(tuple(mesh.materials[tri.material_index].diffuse_color)[:3])
                slots.append(len(outputs) - 1)
            evaluated.to_mesh_clear()
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    for out in outputs:
        me.materials.append(out)
    tint = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    me.color_attributes.active_color = tint
    for polygon, color, slot in zip(me.polygons, colors, slots):
        polygon.material_index = slot
        for i in polygon.loop_indices:
            pt = me.vertices[me.loops[i].vertex_index].co
            tone = .92 + .24 * noise(Vector((pt.x * 4.7, pt.y * 4.4, pt.z * 7.9))) + .085 * math.sin(pt.z * 16.1)
            tint.data[i].color = tuple(max(0, min(1, v * tone)) for v in color) + (1,)
    obj = bpy.data.objects.new(name, me)
    scene.collection.objects.link(obj)
    obj.parent = parent
    for _mat, parts in groups:
        for part in parts:
            bpy.data.objects.remove(part)
    return obj


def piece(name):
    scene = bpy.data.scenes.new("Peça " + name)
    root = bpy.data.objects.new(name, None)
    scene.collection.objects.link(root)
    return scene, root


def export(scene, filename):
    total = 0
    for obj in scene.collection.all_objects:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            total += len(obj.data.loop_triangles)
    assert total < LIMIT, (filename, total)
    bpy.context.window.scene = scene
    bpy.ops.export_scene.gltf(filepath=str(OUT / (filename + ".glb")), export_format="GLB", use_active_scene=True,
                              export_vertex_color="ACTIVE", export_cameras=False, export_lights=False)
    bpy.context.window.scene = stage.scene
    print("PECA", filename, total, "triangulos")


# ---------------------------------------------------------------- sarcófago (com tampa)
scene, root = piece("Sarcophagus")
# Comprimento de um dos sarcófagos fechados da avenida; cabe numa casa.
merge("Stone", [(surface(STONE), built(lambda: sarcophagus(stage, 0.0, 0.0, 2.82, False)))], scene, root)
export(scene, "sarcophagus")

# ---------------------------------------------------------------- sino rachado (V-G)
scene, root = piece("Bell")
CENTRE = (-3.37, 3.67, 0)


def frame():
    for i, x in enumerate((-5.30, -1.74)):
        stage.pillar(x, 3.67, 0, 3.42 - .17 * i, 1.20, i == 1)
    stage.block("Verga sobre o sino", (-3.37, 3.67, 4.21), (5.19, 1.07, .58), "wood", wear=.14, rot=-.10)


def hanging():
    stage.shaft("Elo comprido do sino", (-3.37, 3.67, 4.08), (-3.37, 3.67, 3.28), .088, .085, "lead", "Objetos", 8)
    stage.lathe("Sino com a borda aberta", (-3.37, 3.67, 1.86),
                [(.98, 0), (.79, .27), (.58, .66), (.27, 1.24), (.21, 1.45),
                 (.12, 1.45), (.18, 1.22), (.45, .65), (.67, .26), (.83, 0)],
                "bronze", "Objetos", 24, (4.46, .63), (.12, -.14, .32))


merge("Frame", [(surface(STONE), built(frame))], scene, root, CENTRE)
swing = bpy.data.objects.new("Swing", None)
scene.collection.objects.link(swing)
swing.parent = root
PIVOT = (-3.37, 3.67, 4.08)
swing.location = tuple((Vector(PIVOT) - Vector(CENTRE)) / CELL)
merge("BellShell", [(surface(STONE), built(hanging))], scene, swing, PIVOT)
export(scene, "bell")

# ---------------------------------------------------------------- lápides (estela fendida, I-C)
GOLD = surface("Glyph_gold", (.62, .43, .13), .75)
OUTLINES = {
    "circle": [[(math.cos(math.tau * i / 14 + math.pi / 2) * .40, math.sin(math.tau * i / 14 + math.pi / 2) * .40)
                for i in range(15)]],
    "triangle": [[(0, .46), (-.43, -.31), (.43, -.31), (0, .46)]],
    "square": [[(-.35, .35), (.35, .35), (.35, -.35), (-.35, -.35), (-.35, .35)]],
    "cross": [[(0, .48), (0, -.48)], [(-.37, .13), (.37, .13)]],
}
FACE = -.525
HEIGHT = 1.0  # centro do símbolo, em unidades da maquete

for index, symbol in enumerate(("circle", "triangle", "square", "cross")):
    name = "Glyph_" + symbol
    scene, root = piece(name)
    side = (1, -1, 1, -1)[index]
    stone_parts = built(lambda: fracture(stage, "Estela fendida", (0, 0, .13),
                                         [(-.95, -.21), (.75, -.1), (.91, 2.0), (.52, 3.69), (-.23, 4.30), (-.92, 3.65)],
                                         1.05, "lime", (.21 * side, -.20)))
    fragment = built(lambda: fracture(stage, "Fragmento baixo", (1.15 * side, -.55, .30),
                                      [(-.42, -.26), (.34, -.27), (.15, .34), (-.31, .26)], .55, "deep",
                                      (-.08 * side, .02)))
    fragment[0].rotation_euler = (.16, -.41 * side, .21 * side)

    def inlay():
        for line in OUTLINES[symbol]:
            for (x0, z0), (x1, z1) in zip(line, line[1:]):
                length = math.hypot(x1 - x0, z1 - z0)
                bar = stage.block("Trilha gravada", ((x0 + x1) / 2, FACE - .025, HEIGHT + (z0 + z1) / 2),
                                  (length + .09, .08, .095), "gold", wear=.004)
                bar.rotation_euler = (0, -math.atan2(z1 - z0, x1 - x0), 0)
                for mod in list(bar.modifiers):
                    bar.modifiers.remove(mod)

    # A estela se inclina um pouco; o símbolo acompanha a face.
    marks = built(inlay)
    bpy.context.view_layer.update()
    lean = Euler((0, -.07 * side, 0)).to_matrix().to_4x4()
    for part in stone_parts + marks:
        part.matrix_world = lean @ part.matrix_basis
    merge("Stele", [(surface(STONE), stone_parts + fragment)], scene, root)
    merge("Mark_" + symbol, [(GOLD, marks)], scene, root)
    export(scene, "glyph_" + symbol)

# ---------------------------------------------------------------- parede falsa
scene, root = piece("FalseWall")
# Do tamanho exato da casa e sem bisel, para não desenhar um contorno que entregue a parede.
rock = built(lambda: stage.block("Parede funerária do perímetro", (0, 0, 2.8), (4.03, 4.03, 5.6), "strata",
                                 taper=1.0, wear=.006))
for part in rock:
    for mod in list(part.modifiers):
        part.modifiers.remove(mod)
merge("Rock", [(surface(STONE), rock)], scene, root)
AMBER = surface("Crack_light", (.80, .36, .05), 1.0)
OPENING = [(-.20, .06), (.12, .05), (.02, .72), (.36, 1.22), (.10, 1.78), (.27, 2.42), (-.02, 3.30), (-.07, 2.50),
           (-.27, 1.90), (-.04, 1.30), (-.34, .75)]
THREAD = [(-.07, .12), (.03, .12), (-.07, .73), (.20, 1.23), (-.03, 1.80), (.12, 2.40), (-.02, 3.05), (-.06, 2.45),
          (-.15, 1.82), (.09, 1.25), (-.17, .73)]
cavity, light = [], []
for face_index in range(4):
    turn = Matrix.Rotation(math.tau * face_index / 4, 4, "Z")
    for contour, mat, depth, bucket in ((OPENING, "dark", 2.015, cavity), (THREAD, "gold", 2.038, light)):
        parts = built(lambda: fracture(stage, "Fenda", (0, 0, 0), contour, .05, mat))
        bpy.context.view_layer.update()
        for part in parts:
            for mod in list(part.modifiers):
                part.modifiers.remove(mod)
            # A lâmina posterior irregular não pode afundar a face visível.
            for v in part.data.vertices:
                if v.co.y > 0:
                    v.co.y = .025
            part.matrix_world = turn @ Matrix.Translation((0, -depth, 0))
        bucket.extend(parts)
merge("Cracks", [(surface(STONE), cavity), (AMBER, light)], scene, root)
export(scene, "false_wall")
