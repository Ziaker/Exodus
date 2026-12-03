"""Pack the existing D03 materials and produce editable samples for master brief §13."""

import json
import math
from pathlib import Path
import runpy
import sys

import bpy


ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw"
GAME = ROOT / "assets/generated/survival/the_gilded_maw"
OUT = ART / "materiais"
BLEND = OUT / "Boca_Dourada_Materiais.blend"
CAPTURES = ROOT / "captures/gilded_material_library"
PROPS = runpy.run_path(str(ROOT / "tools/model_gilded_props_study.py"))
LAND = PROPS["LIB"]
slab, pillar, tube = (LAND[key] for key in ("slab", "pillar", "tube"))
area, look_at = (PROPS[key] for key in ("area", "look_at"))
GROUP_NAME = "D03 · Acabamento mineral"
CONTROL_LABELS = ("Tom", "Rugosidade", "Metalicidade", "Escala de textura",
                  "Erosão", "Fraturamento", "Relevo", "Oxidação", "Distribuição")
CONTROL_IDS = ("tom", "rugosidade", "metalicidade", "escala", "erosao",
               "fratura", "relevo", "oxidacao", "distribuicao")

SOURCE_FILES = {
    "estudos": ART / "The_Gilded_Maw_Estudos.blend",
    "leve": ART / "malhas_3000/The_Gilded_Maw_3000.blend",
    "monumentos": GAME / "The_Gilded_Maw_Monuments.blend",
    "porta": ART / "interacoes_estudo/Midas_e_Fechaduras.blend",
    "fluxo": ART / "interacoes_estudo/Midas_Ponte_e_Fonte.blend",
    "oceano": ART / "oceano_estudo/Sea_Of_Hoards.blend",
}
SAMPLES = (
    ("ouro_bruto", "Ouro bruto", "porta", "D03 Study | Crystalline gold"),
    ("ouro_envelhecido", "Ouro envelhecido", "porta", "D03 Study | Tarnished gold"),
    ("ouro_solidificado", "Ouro solidificado", "fluxo", "Midas | tarnished"),
    ("moedas_fundidas", "Moedas fundidas", "leve", "D03 low - Monetary sediment"),
    ("pedra", "Pedra brutalista", "estudos", "D03 Stone"),
    ("bronze", "Bronze", "porta", "D03 Study | Oxidized bronze"),
    ("latao", "Latão · estudo", "estudos", "D03 Gold"),
    ("pirita", "Pirita · estudo", "estudos", "D03 Bronze"),
    ("dente", "Dentes mineralizados", "porta", "D03 Study | Mineralized tooth"),
    ("negro", "Negro oleoso", "porta", "D03 Study | Oily black"),
)


def basename(name):
    base, separator, suffix = name.rpartition(".")
    return base if separator and suffix.isdigit() else name


def source_materials():
    loaded = {}
    for collection, file in SOURCE_FILES.items():
        with bpy.data.libraries.load(str(file)) as (source, destination):
            destination.materials = [name for name in source.materials if name != "Material"]
        for mat in destination.materials:
            base = basename(mat.name)
            mat.name = f"Origem · {collection} · {base}"
            mat.asset_mark()
            mat.asset_data.description = f"Material editável preservado de {file.name}"
            mat.asset_data.tags.new("Boca Dourada")
            mat.asset_data.tags.new("Origem")
            mat["source_file"] = str(file.relative_to(ROOT)).replace("\\", "/")
            loaded[(collection, base)] = mat
    return loaded


def add_socket(tree, name, data, default=None, direction="INPUT"):
    socket = tree.interface.new_socket(name=name, in_out=direction, socket_type=data)
    if default is not None:
        socket.default_value = default
    if data == "NodeSocketFloat" and direction == "INPUT":
        socket.min_value = 0.0
        socket.max_value = 100.0 if name == "Escala de textura" else 1.0
    return socket


def finish_group():
    tree = bpy.data.node_groups.new(GROUP_NAME, "ShaderNodeTree")
    for name, default in (("Base da fonte", (.55, .39, .19, 1)), ("Tom", (1, 1, 1, 1)),
                          ("Tom da oxidação", (.28, .21, .13, 1))):
        add_socket(tree, name, "NodeSocketColor", default)
    for name, default in (("Rugosidade", .5), ("Metalicidade", .5), ("Escala de textura", 8.0),
                          ("Erosão", 0.0), ("Fraturamento", 0.0), ("Relevo", 0.0),
                          ("Oxidação", 0.0), ("Distribuição", .5)):
        add_socket(tree, name, "NodeSocketFloat", default)
    add_socket(tree, "Cor", "NodeSocketColor", direction="OUTPUT")
    for name in ("Rugosidade", "Metalicidade", "Altura", "Força do relevo"):
        add_socket(tree, name, "NodeSocketFloat", direction="OUTPUT")
    nodes, wire = tree.nodes, tree.links
    inp = nodes.new("NodeGroupInput")
    output = nodes.new("NodeGroupOutput")
    inp.location = (-820, 60)
    output.location = (590, 130)

    coords = nodes.new("ShaderNodeTexCoord")
    coords.location = (-820, -310)
    noise = nodes.new("ShaderNodeTexNoise")
    noise.location = (-600, -190)
    cells = nodes.new("ShaderNodeTexVoronoi")
    cells.feature = "DISTANCE_TO_EDGE"
    cells.location = (-600, -470)
    for texture in (noise, cells):
        wire.new(coords.outputs["Object"], texture.inputs["Vector"])
        wire.new(inp.outputs["Escala de textura"], texture.inputs["Scale"])

    def maths(label, operation, first, second, location, clamp=False):
        node = nodes.new("ShaderNodeMath")
        node.operation = operation
        node.label = label
        node.location = location
        node.use_clamp = clamp
        for channel, value in zip(node.inputs, (first, second)):
            if isinstance(value, (float, int)):
                channel.default_value = value
            else:
                wire.new(value, channel)
        return node.outputs[0]

    spots = maths("Distribuição", "SUBTRACT", noise.outputs["Fac"], inp.outputs["Distribuição"], (-365, -180))
    coverage = maths("Faixa de pátina", "ADD", spots, .17, (-175, -180))
    patches = maths("Máscara de pátina", "MULTIPLY", coverage, 4.0, (10, -180), clamp=True)
    oxidation = maths("Oxidação", "MULTIPLY", patches, inp.outputs["Oxidação"], (10, -180))
    erosion = maths("Erosão", "MULTIPLY", noise.outputs["Fac"], inp.outputs["Erosão"], (-177, -370))
    cracks = maths("Fraturas", "MULTIPLY", cells.outputs["Distance"], inp.outputs["Fraturamento"], (-365, -470))
    height = maths("Relevo", "ADD", erosion, cracks, (190, -400))
    rough = maths("Desgaste da rugosidade", "ADD", inp.outputs["Rugosidade"], erosion, (205, -20))

    tint = nodes.new("ShaderNodeMixRGB")
    tint.blend_type = "MULTIPLY"
    tint.inputs[0].default_value = 1.0
    tint.location = (-340, 150)
    wire.new(inp.outputs["Base da fonte"], tint.inputs[1])
    wire.new(inp.outputs["Tom"], tint.inputs[2])
    patina = nodes.new("ShaderNodeMixRGB")
    patina.use_clamp = True
    patina.location = (210, 150)
    wire.new(oxidation, patina.inputs[0])
    wire.new(tint.outputs[0], patina.inputs[1])
    wire.new(inp.outputs["Tom da oxidação"], patina.inputs[2])
    wire.new(patina.outputs[0], output.inputs["Cor"])
    wire.new(rough, output.inputs["Rugosidade"])
    wire.new(inp.outputs["Metalicidade"], output.inputs["Metalicidade"])
    wire.new(inp.outputs["Relevo"], output.inputs["Força do relevo"])
    wire.new(height, output.inputs["Altura"])
    return tree


def finish_copy(source, label, tree, tones):
    mat = source.copy()
    mat.name = f"D03 · {label}"
    mat.asset_mark()
    mat.asset_data.tags.new("Boca Dourada")
    mat.asset_data.tags.new("Amostra editável")
    mat.asset_data.description = f"Amostra §13 derivada de {source.name}"
    mat["source_material"] = source.name
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    surface = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    control = nodes.new("ShaderNodeGroup")
    control.node_tree = tree
    control.label = "Controles da Boca Dourada"
    control.location = (surface.location.x - 250, surface.location.y - 250)
    control.width = 230
    source_ramp = next((node for node in nodes if node.type == "VALTORGB"), None)
    if source_ramp is not None:
        control.inputs["Tom da oxidação"].default_value = source_ramp.color_ramp.elements[0].color

    for name, output, target in (("Base da fonte", "Cor", "Base Color"),
                                 ("Rugosidade", "Rugosidade", "Roughness"),
                                 ("Metalicidade", "Metalicidade", "Metallic")):
        shader_input = surface.inputs[target]
        old = shader_input.links[0].from_socket if shader_input.is_linked else None
        if old is not None:
            links.new(old, control.inputs[name])
        else:
            control.inputs[name].default_value = shader_input.default_value
        links.new(control.outputs[output], shader_input)

    bump = nodes.new("ShaderNodeBump")
    bump.location = (surface.location.x - 170, surface.location.y - 670)
    bump.inputs["Distance"].default_value = .055
    normal = surface.inputs["Normal"]
    if normal.is_linked:
        links.new(normal.links[0].from_socket, bump.inputs["Normal"])
    links.new(control.outputs["Altura"], bump.inputs["Height"])
    links.new(control.outputs["Força do relevo"], bump.inputs["Strength"])
    links.new(bump.outputs["Normal"], normal)
    # Experimental lab references derive their roughness / metal response from
    # another existing material. The copied original remains in the library.
    for name, value in tones.items():
        control.inputs[name].default_value = value
    return mat


def sculpt_sample(key, mat, materials):
    stone = materials["pedra"]
    raw = materials["ouro_bruto"]
    slab("Matriz de pedra", (0, .08, -.12), (2.8, 1.92, .25), -.07, stone, 35)
    if key in {"ouro_bruto", "pirita"}:
        heights = (0.66, 1.01, .57, .38, .49, .22, .38)
        for i, h in enumerate(heights):
            x = (i % 4 - 1.4) * .50
            y = .39 * math.sin(i * 1.70)
            if key == "pirita":
                slab("Cristal cúbico interligado", (x, y, h * .33), (h, h, h),
                     math.tau * i / 17, mat, 80 + i)
            else:
                pillar("Afloramento de ouro bruto", x, y, [(0, .33, .0, .1), (h * .45, .39, -.12, .58),
                       (h, .18, .13, 1.10), (h * 1.1, .07, .18, .85)], mat)
        return
    if key in {"ouro_solidificado", "moedas_fundidas"}:
        for i in range(4):
            path = [(-1.32 + j * .20, -.57 + i * .35 + .14 * math.sin(j * .55 + i),
                     .20 + .23 * math.sin(j * .21 + i * .85) ** 2) for j in range(14)]
            tube("Metal detido em fluxo", path, [.12 + i * .021] * len(path), mat, 7)
        if key == "moedas_fundidas":
            mint = runpy.run_path(str(ROOT / "tools/model_gilded_midas_landscape.py"))["cast_coin"]
            for i in range(12):
                x, y = -1.13 + (i % 6) * .45, -.30 + (i // 6) * .59
                mint("Meia moeda legível", (x, y, .29 + .14 * math.sin(i * 2.39)),
                     .132, (math.sin(i * 1.3) * .74, math.cos(i * 2.1), 1.0), raw)
        return
    if key == "dente":
        for i in range(4):
            x = (i - 1.5) * .58
            h = .80 + .30 * math.sin(i * 2.12)
            pillar("Marfim fraturado", x, .13 * math.sin(i), [(0, .33, 0, 0), (.20, .31, .03, .36),
                    (h * .73, .21, -.09, .78), (h, .075, .11, 1.12)], mat)
            tube("Ouro incrustado na junção", [(x-.22, -.08, .17), (x-.07, -.25, .21),
                    (x+.04, -.24, .41)], [.043, .045, .025], raw, 6)
        return
    for i in range(4):
        slab("Superfície envelhecida de estudo", (-.30 + .20*i, .12*math.sin(i * 2), .13 + .20*i),
             (2.26 - .34*i, 1.28 - .17*i, .23 + .046*i), -.12 + .144*i, mat, 510+i)
    if key in {"bronze", "latao"}:
        for i in range(3):
            slab("Marcas de trabalho no metal", (-.49 + .32*i, -.66 + .29*i, .39 + .169*i),
                 (.32, .14, .035), -.21, materials["negro"], 675+i)


def present(scene, key, label, mat, materials):
    bpy.context.window.scene = scene
    scene["sample"] = key
    scene["label"] = label
    scene["sample_material"] = mat.name
    sculpt_sample(key, mat, materials)
    scene.world = bpy.data.worlds.new("Estúdio mineral")
    scene.world.use_nodes = True
    background = next(node for node in scene.world.node_tree.nodes if node.type == "BACKGROUND")
    background.inputs["Color"].default_value = (.12, .086, .054, 1)
    background.inputs["Strength"].default_value = .38
    area(scene, "Luz de relevo", (-2.4, -3.8, 3.8), (1.0, .78, .52), 680, 3.7)
    area(scene, "Contraluz de material", (2.3, 1.7, 3.7), (.92, .84, .68), 690, 2.9)
    area(scene, "Rebatedor frio", (3.1, -2, 3.2), (.57, .68, 1), 245, 3.5)
    data = bpy.data.cameras.new("Câmera comum de amostras")
    camera = bpy.data.objects.new(data.name, data)
    scene.collection.objects.link(camera)
    camera.location = (2.7, -4.9, 3.08)
    look_at(camera, (0, 0, .35))
    data.lens = 47
    scene.camera = camera
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 560, 350
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"


def inspect():
    manifest = []
    for scene in sorted(bpy.data.scenes, key=lambda value: value.name):
        if "sample" not in scene:
            continue
        mat = bpy.data.materials[scene["sample_material"]]
        control = next(node for node in mat.node_tree.nodes if node.type == "GROUP" and node.node_tree.name == GROUP_NAME)
        for name in CONTROL_LABELS:
            assert name in control.inputs and not control.inputs[name].is_linked, (scene.name, name)
        names = {link.from_socket.name for link in mat.node_tree.links if link.from_node == control}
        assert names == {"Cor", "Rugosidade", "Metalicidade", "Altura", "Força do relevo"}, (scene.name, names)
        assert scene.camera is not None
        assert mat.asset_data is not None
        bpy.context.window.scene = scene
        graph = bpy.context.evaluated_depsgraph_get()
        count = sum(len(obj.evaluated_get(graph).data.vertices) for obj in scene.objects if obj.type == "MESH")
        assert 0 < count <= 3000, (scene.name, count)
        manifest.append({"family": scene["sample"], "label": scene["label"], "material": mat.name,
                         "origin": mat["source_material"], "vertices": count})
    assert len(manifest) == len(SAMPLES)
    origins = [mat for mat in bpy.data.materials if mat.name.startswith("Origem ·")]
    for mat in origins:
        assert mat.asset_data is not None
        for image in (node.image for node in mat.node_tree.nodes if node.type == "TEX_IMAGE"):
            assert image.packed_file is not None or image.source == "GENERATED", image.name
    print("D03 MATERIAL LIBRARY", len(manifest), "samples", len(origins), "source assets",
          "max vertices", max(row["vertices"] for row in manifest), flush=True)
    return manifest


def build():
    sources = source_materials()
    group = finish_group()
    mats = {}
    bronze = next(node for node in sources[("porta", "D03 Study | Oxidized bronze")].node_tree.nodes
                  if node.type == "BSDF_PRINCIPLED")
    for key, label, origin, source in SAMPLES:
        tones = {"Rugosidade": bronze.inputs["Roughness"].default_value} if key == "latao" else {}
        mats[key] = finish_copy(sources[(origin, source)], label, group, tones)
    scenes = []
    for i, (key, label, _, _) in enumerate(SAMPLES, 1):
        scene = bpy.data.scenes.new(f"{i:02d} · {label}")
        present(scene, key, label, mats[key], mats)
        scenes.append(scene)
    for scene in tuple(bpy.data.scenes):
        if scene not in scenes:
            bpy.data.scenes.remove(scene)
    manifest = inspect()
    bpy.context.window.scene = scenes[0]
    OUT.mkdir(parents=True, exist_ok=True)
    CAPTURES.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND), copy=True, compress=True)
    (CAPTURES / "materials.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print("D03 MATERIAL LIBRARY SAVED", BLEND, flush=True)


def render():
    inspect()
    for scene in sorted(bpy.data.scenes, key=lambda value: value.name):
        scene.render.filepath = str(CAPTURES / f"{scene['sample']}.png")
        bpy.ops.render.render(write_still=True, scene=scene.name)
        print("D03 MATERIAL FRAME", scene["sample"], flush=True)


def audit_controls():
    inspect()
    scene = next(scene for scene in bpy.data.scenes if scene["sample"] == "ouro_envelhecido")
    material = bpy.data.materials[scene["sample_material"]]
    controls = next(node for node in material.node_tree.nodes if node.type == "GROUP" and node.node_tree.name == GROUP_NAME)
    # Activate the optional finish so scale and distribution are measurable.
    # These numbers exist only in the render audit and are never saved.
    finish_levels = {"Erosão": .31, "Fraturamento": .43, "Relevo": .61, "Oxidação": .46}
    probes = ((.55, .44, .29, 1), .21, .19, 22.0, .87, .95, .0, .95, .19)
    for name, value in finish_levels.items():
        controls.inputs[name].default_value = value
    output = CAPTURES / "controle"
    output.mkdir(exist_ok=True)
    scene.render.filepath = str(output / "base.png")
    bpy.ops.render.render(write_still=True, scene=scene.name)
    for name, id_, new_value in zip(CONTROL_LABELS, CONTROL_IDS, probes):
        old_value = controls.inputs[name].default_value
        if name == "Tom":
            old_value = tuple(old_value)
        controls.inputs[name].default_value = new_value
        scene.render.filepath = str(output / (id_ + ".png"))
        bpy.ops.render.render(write_still=True, scene=scene.name)
        controls.inputs[name].default_value = old_value
        print("D03 MATERIAL CONTROL", id_, flush=True)


if __name__ == "__main__":
    if "--verify-library" in sys.argv:
        inspect()
    elif "--audit-controls" in sys.argv or "--render-library" in sys.argv:
        if "--render-library" in sys.argv:
            render()
        if "--audit-controls" in sys.argv:
            audit_controls()
    else:
        build()
