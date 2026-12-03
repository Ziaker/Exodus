"""Edit the authored V-P3 dentition and keep its Survival shell in scale."""

import argparse
from collections import Counter
from pathlib import Path
import json
import math
import re
import runpy
import struct
import sys
from uuid import uuid4

import bmesh
import bpy
from mathutils import Euler, Vector


ROOT = Path(__file__).resolve().parents[1]
LIBRARY = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw"
SOURCE = LIBRARY / "Abobadas_da_Boca_Dourada_Tetos.blend"
OUTPUT = LIBRARY / "Denticao_da_Mandibula.blend"
CAPTURES = ROOT / "captures/gilded_dentition"
ROOF = "Mandíbula · cobertura"
CUTAWAY = "Mandíbula · corte e controles"
EXPLORATION = "Mandíbula · exploração"
TOOTH = re.compile(r"Tooth coffer (-?1) (\d+)(?:\.\d+)?$")
SEAL = re.compile(r"Recessed coffer seal (-?1) (\d+)(?:\.\d+)?$")
CONTROLS = {
    "tamanho": (1., .05, 4., "Escala do dente e de seu selo ao redor do encaixe"),
    "espacamento": (1., .05, 4., "Distância horizontal entre os encaixes"),
    "curvatura": (1., 0., 4., "Curvatura em planta das bancadas e do suporte"),
    "assimetria": (0., -3., 3., "Desnível lateral entre as extremidades da arcada"),
    "sobreposicao": (0., -.95, 3., "Largura lateral adicional no mesmo encaixe"),
    "desgaste": (0., 0., 1., "Recuo da ponta de cada dente"),
    "proporcao_metal": (1., 0., 1., "Fração de dentes que mantém o metal original"),
    "deformacao": (1., 0., 4., "Desvio dos anéis de cada dente em relação ao eixo"),
    "integracao_arquitetonica": (1., .05, 4., "Espessura da arcada de pedra que recebe os dentes"),
}


def mean(points):
    points = list(points)
    return sum(points, Vector((0, 0, 0))) / len(points)


def mesh_center(obj):
    return mean(vertex.co for vertex in obj.data.vertices)


def indexed(objects, pattern):
    return {tuple(map(int, match.groups())): obj for obj in objects if (match := pattern.match(obj.name))}


def sample(row, count):
    for i in range(count):
        t = (len(row) - 1) * i / (count - 1) if count > 1 else (len(row) - 1) / 2
        near = round(t)
        lower = math.floor(t)
        a = mesh_center(row[lower][1])
        b = mesh_center(row[min(lower + 1, len(row) - 1)][1])
        yield row[near], a.lerp(b, t - lower)


def read_settings(scene):
    counts = tuple(scene["quantidade"])
    if len(counts) != 2 or any(type(n) is not int or not 0 <= n <= 24 for n in counts) or not sum(counts):
        raise ValueError("Quantidade exige dois inteiros entre 0 e 24 e pelo menos um dente.")
    options = {key: float(scene[key]) for key in CONTROLS}
    for key, (_, low, high, _) in CONTROLS.items():
        if not low <= options[key] <= high:
            raise ValueError(f"{key} precisa ficar entre {low} e {high}.")
    layout = json.loads(scene["encaixes"])
    if not isinstance(layout, dict) or not all(isinstance(value, dict) for value in layout.values()):
        raise ValueError("Encaixes devem ser um objeto JSON com uma entrada por dente.")
    return counts, options, layout


def movement(center, datum, width, options):
    return Vector((center.x * options["espacamento"],
                   datum + (center.y - datum) * options["curvatura"],
                   center.z + options["assimetria"] * center.x / width))


def vector_setting(spec, key, fallback):
    value = spec.get(key, fallback)
    if not isinstance(value, (Vector, list, tuple)) or len(value) != 3:
        raise ValueError(f"{key} exige três coordenadas finitas.")
    if not all(isinstance(v, (int, float)) and math.isfinite(v) for v in value):
        raise ValueError(f"{key} exige três coordenadas finitas.")
    return Vector(value)


def duplicate(src, group, name, coordinates):
    obj = src.copy()
    obj.data = src.data.copy()
    obj.name = name
    group.objects.link(obj)
    for vertex, value in zip(obj.data.vertices, coordinates, strict=True):
        vertex.co = value
    obj.data.update()
    return obj


def original_rings(src, ring_size):
    points = [v.co for v in src.data.vertices]
    assert len(points) % ring_size == 0, src.name
    return [points[i:i + ring_size] for i in range(0, len(points), ring_size)]


def tooth_positions(src, center, row, options):
    rings = original_rings(src, 8)
    axis = mean(rings[len(rings) // 2])
    tip_index = min(range(len(rings)), key=lambda i: row * mean(rings[i]).z)
    span = max(v.co.z for v in src.data.vertices) - min(v.co.z for v in src.data.vertices)
    for index, ring in enumerate(rings):
        offset = (mean(ring) - axis) * (options["deformacao"] - 1.)
        offset.z = row * span * options["desgaste"] * .5 if index == tip_index else 0.
        for vertex in ring:
            rel = vertex - center + offset
            rel.x *= 1. + options["sobreposicao"]
            yield rel * options["tamanho"]


def add_fissure(group, tooth, label, spec, cutters, uv):
    clip, make_piece = cutters
    normal = vector_setting(spec, "normal", ())
    point = vector_setting(spec, "ponto", ())
    opening = float(spec["abertura"])
    if not normal.length_squared or not math.isfinite(opening) or opening <= 0:
        raise ValueError(f"A rachadura em {label} exige normal não nula e abertura positiva.")
    normal.normalize()
    vertices = [v.co.copy() for v in tooth.data.vertices]
    faces = [[vertices[i] for i in p.vertices] for p in tooth.data.polygons]
    threshold = normal.dot(point)
    pieces = (clip(faces, normal, threshold - opening / 2), clip(faces, -normal, -threshold - opening / 2))
    scratch = bpy.data.collections.new(label + " · corte")
    try:
        for index, faces in enumerate(pieces):
            if not faces:
                raise ValueError(f"O corte em {label} deixa um fragmento vazio.")
            make_piece(scratch, label + f" · fragmento {index + 1}", faces, tooth.data.materials[0], index)
        for piece in scratch.objects:
            bm = bmesh.new()
            try:
                bm.from_mesh(piece.data)
                if not bm.faces or not all(e.is_manifold for e in bm.edges) or bm.calc_volume() <= 0:
                    raise ValueError(f"A rachadura em {label} precisa produzir duas peças fechadas.")
            finally:
                bm.free()
        uv(scratch)
        for piece in tuple(scratch.objects):
            piece["slot"] = label
            group.objects.link(piece)
            scratch.objects.unlink(piece)
    finally:
        clear(scratch)
        bpy.data.collections.remove(scratch)
    remove_mesh(tooth)


def closed_volume(mesh):
    bm = bmesh.new()
    try:
        bm.from_mesh(mesh)
        assert bm.faces and all(edge.is_manifold for edge in bm.edges), mesh.name
        return bm.calc_volume()
    finally:
        bm.free()


def fuse(group, support, labels):
    for label in labels:
        tooth = next(obj for obj in group.objects if obj.get("slot") == label)
        volumes = (closed_volume(support.data), closed_volume(tooth.data))
        bounds = bounding_box(v.co for obj in (support, tooth) for v in obj.data.vertices)
        modifier = support.modifiers.new("Fusão com " + label, "BOOLEAN")
        modifier.operation = "UNION"
        modifier.solver = "EXACT"
        modifier.material_mode = "TRANSFER"
        modifier.object = tooth
        graph = bpy.context.evaluated_depsgraph_get()
        result = bpy.data.meshes.new_from_object(support.evaluated_get(graph), preserve_all_data_layers=True, depsgraph=graph)
        support.modifiers.remove(modifier)
        try:
            combined_volume = closed_volume(result)
            if not max(volumes) + 1e-6 < combined_volume < sum(volumes) - 1e-6:
                raise ValueError(f"{label} precisa intersectar parcialmente seu bloco para ser fundido.")
            if not all(math.isclose(a, b, abs_tol=1e-5)
                       for a, b in zip(bounds, bounding_box(v.co for v in result.vertices), strict=True)):
                raise ValueError(f"A união de {label} deslocou o contorno do bloco.")
        except Exception:
            bpy.data.meshes.remove(result)
            raise
        original = support.data
        support.data = result
        if original.users == 0:
            bpy.data.meshes.remove(original)
        remove_mesh(tooth)
    if labels:
        support["dentes_fundidos"] = labels


def bounding_box(points):
    rows = list(points)
    return tuple(extreme(point[axis] for point in rows) for axis in range(3) for extreme in (min, max))


def add_parts(group, source, counts, options, layout):
    teeth = indexed(source.objects, TOOTH)
    seals = indexed(source.objects, SEAL)
    support = next(obj for obj in source.objects if obj.name.startswith("Fossil jawbone"))
    stone = support.data.materials[0]
    upper = sorted((k, v) for k, v in teeth.items() if k[0] > 0)
    lower = sorted((k, v) for k, v in teeth.items() if k[0] < 0)
    assert upper and len(lower) % 2 == 0 and len(lower) > 0
    half = len(lower) // 2
    width = max(abs(mesh_center(v).x) for v in teeth.values())
    rows = (sample(upper, counts[0]), (*sample(lower[:half], counts[1] // 2),
                                      *sample(lower[half:], counts[1] - counts[1] // 2)))
    all_slots = [(f"{'S' if key[0] > 0 else 'I'}{i + 1:02d}", key, obj, at)
                 for row in rows for i, ((key, obj), at) in enumerate(row)]
    unknown = layout.keys() - {label for label, *_ in all_slots}
    if unknown:
        raise ValueError(f"Encaixes inexistentes {sorted(unknown)}")
    helper = runpy.run_path(str(ROOT / "tools/model_gilded_monoliths.py")) if any("rachadura" in e for e in layout.values()) else None
    metallic = round(len(all_slots) * options["proporcao_metal"])
    fused = {}
    upper_datum = mesh_center(upper[len(upper) // 2][1]).y
    lower_datum = min(mesh_center(obj).y for _, obj in lower)
    for index, (label, key, src, position) in enumerate(all_slots):
        at = movement(position, upper_datum if key[0] > 0 else lower_datum, width, options)
        settings = layout.get(label, {})
        if settings.keys() - {"posicao", "rotacao_graus", "rachadura", "fundir_com"}:
            raise ValueError(f"Propriedade de encaixe desconhecida em {label}.")
        block = settings.get("fundir_com")
        if block is not None and (not isinstance(block, str) or not block or "rachadura" in settings):
            raise ValueError(f"Escolha uma operação geométrica por dente em {label}.")
        at = vector_setting(settings, "posicao", at)
        angles = vector_setting(settings, "rotacao_graus", (0., 0., 0.))
        transform = Euler(tuple(math.radians(v) for v in angles)).to_matrix()
        center = mesh_center(src)
        obj = duplicate(src, group, label, (at + transform @ p for p in tooth_positions(src, center, key[0], options)))
        obj["slot"] = label
        if index >= metallic:
            obj.data.materials[0] = stone
        if (seal := seals.get(key)) is not None:
            duplicate(seal, group, "Selo · " + label,
                      (at + transform @ ((v.co - center) * options["tamanho"]) for v in seal.data.vertices))
        if "rachadura" in settings:
            add_fissure(group, obj, label, settings["rachadura"], (helper["clip"], helper["make_piece"]), helper["surface_uv"])
        elif block:
            fused.setdefault(block, []).append(label)
    rings = original_rings(support, len(support.data.vertices) // len(upper))
    positions = []
    for ring in rings:
        center = mean(ring)
        at = movement(center, upper_datum, width, options)
        for vertex in ring:
            offset = vertex - center
            offset.y *= options["integracao_arquitetonica"]
            offset.z *= options["integracao_arquitetonica"]
            positions.append(at + offset)
    duplicate(support, group, "Arcada de pedra", positions)
    for obj in source.objects:
        if obj not in teeth.values() and obj not in seals.values() and obj != support:
            block = obj.name.split(".", 1)[0]
            if block.startswith("Stone footing ") and block in fused:
                operand = duplicate(obj, group, block, (v.co for v in obj.data.vertices))
                fuse(group, operand, fused.pop(block))
            else:
                group.objects.link(obj)
    if fused:
        raise ValueError(f"Blocos de apoio inexistentes {sorted(fused)}")


def remove_mesh(obj):
    mesh = obj.data
    bpy.data.objects.remove(obj, do_unlink=True)
    if mesh.users == 0:
        bpy.data.meshes.remove(mesh)


def clear(group):
    for obj in tuple(group.objects):
        if obj.users_collection == (group,):
            remove_mesh(obj)
        else:
            group.objects.unlink(obj)


def regenerate(scene):
    counts, options, layout = read_settings(scene)
    source = bpy.data.collections[scene["dentition_source"]]
    target = bpy.data.collections[scene["dentition_work"]]
    temporary = bpy.data.collections.new("Dentição · temporário")
    previous = bpy.context.window.scene
    try:
        if any(spec.get("fundir_com") for spec in layout.values()):
            scene.collection.children.link(temporary)
            bpy.context.window.scene = scene
        add_parts(temporary, source, counts, options, layout)
        clear(target)
        for obj in tuple(temporary.objects):
            target.objects.link(obj)
            temporary.objects.unlink(obj)
    finally:
        bpy.context.window.scene = previous
        clear(temporary)
        bpy.data.collections.remove(temporary)
    return target


def build(output, config):
    with bpy.data.libraries.load(str(SOURCE)) as (_, result):
        result.scenes = ["Cobertura · V-P3", "Inspeção · V-P3", "Exploração · V-P3"]
    shell, cut, eye = result.scenes
    module = next(obj.instance_collection for obj in shell.objects if obj.instance_collection)
    marker = next(obj for obj in module.objects if obj.instance_collection)
    source = marker.instance_collection
    source.use_fake_user = True
    work = bpy.data.collections.new("Dentição · editável")
    marker.instance_collection = work
    teeth = indexed(source.objects, TOOTH)
    cut["dentition_source"] = source.name
    cut["dentition_work"] = work.name
    cut["quantidade"] = [sum(k[0] > 0 for k in teeth), sum(k[0] < 0 for k in teeth)]
    cut.id_properties_ui("quantidade").update(min=0, max=24, description="Dentes superiores e inferiores")
    cut["encaixes"] = "{}"
    for key, (value, low, high, description) in CONTROLS.items():
        cut[key] = value
        cut.id_properties_ui(key).update(min=low, max=high, description=description)
    if config:
        values = json.loads(config.read_text(encoding="utf-8"))
        for key, value in values.items():
            if key not in {*CONTROLS, "quantidade", "encaixes"}:
                raise ValueError(f"Controle desconhecido {key}")
            cut[key] = json.dumps(value) if key == "encaixes" else value
    regenerate(cut)
    shell.name, cut.name, eye.name = ROOF, CUTAWAY, EXPLORATION
    # The three stages share the monument in the same room and at the same scale.
    assert any(obj == marker for outer in cut.objects if outer.instance_collection for obj in outer.instance_collection.objects)
    atlas = next(obj.instance_collection for obj in eye.objects if obj.name.startswith("Planta montada"))
    assert any(obj.instance_collection == module for obj in atlas.objects)
    bpy.context.window.scene = cut
    for scene in tuple(bpy.data.scenes):
        if scene not in (shell, cut, eye):
            bpy.data.scenes.remove(scene)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.region_3d.view_perspective = "CAMERA"
    if config:
        CAPTURES.mkdir(parents=True, exist_ok=True)
        verify_glb()
    bpy.context.preferences.filepaths.save_version = 0
    assert "FINISHED" in bpy.ops.wm.save_as_mainfile(filepath=str(output), copy=True, compress=True)


def shape_key(obj):
    return (tuple(tuple(round(x, 4) for x in vertex.co) for vertex in obj.data.vertices),
            tuple(mat.name for mat in obj.data.materials))


def geometry(group):
    return Counter(shape_key(obj) for obj in group.objects)


def verify():
    scene = next(scene for scene in bpy.data.scenes if scene.get("dentition_work"))
    group = bpy.data.collections[scene["dentition_work"]]
    source = bpy.data.collections[scene["dentition_source"]]
    recorded = geometry(group)
    assert geometry(regenerate(scene)) == recorded
    controls = {key: scene[key] for key in CONTROLS}
    counts = list(scene["quantidade"])
    arrangement = scene["encaixes"]
    for key, (value, *_bounds) in CONTROLS.items():
        scene[key] = value
    original = indexed(source.objects, TOOTH)
    scene["quantidade"] = [sum(k[0] > 0 for k in original), sum(k[0] < 0 for k in original)]
    scene["encaixes"] = "{}"
    neutral = geometry(regenerate(scene))
    assert neutral == geometry(source), "the neutral controls changed the authored landmark"
    probes = {"quantidade": [10, 5], "tamanho": 1.12, "espacamento": 1.17, "curvatura": 0.,
              "assimetria": .13, "sobreposicao": .12, "desgaste": .22, "proporcao_metal": .53,
              "deformacao": 0., "integracao_arquitetonica": 1.17}
    for key, probe in probes.items():
        value = list(scene[key]) if key == "quantidade" else scene[key]
        scene[key] = probe
        assert geometry(regenerate(scene)) != neutral, key
        scene[key] = value
    scene["quantidade"] = counts
    scene["encaixes"] = arrangement
    for key, value in controls.items():
        scene[key] = value
    regenerate(scene)
    assert geometry(group) == recorded
    print("D03 DENTITION | 10 independent controls, 17 teeth, 6 seals, neutral geometry identical", flush=True)


def verify_glb():
    scene = bpy.data.scenes[ROOF]
    module = next(obj.instance_collection for obj in scene.objects if obj.instance_collection)
    stage = bpy.data.scenes.new("Export QA")
    piece = bpy.data.objects.new("Jaw", None)
    stage.collection.objects.link(piece)
    piece.instance_type = "COLLECTION"
    piece.instance_collection = module
    previous = bpy.context.window.scene
    bpy.context.window.scene = stage
    raw = CAPTURES / f"_verification_{uuid4().hex}.glb"
    try:
        assert "FINISHED" in bpy.ops.export_scene.gltf(filepath=str(raw), export_format="GLB",
                                                       use_active_scene=True, export_animations=False)
        blob = raw.read_bytes()
        header = json.loads(blob[20:20 + struct.unpack_from("<I", blob, 12)[0]])
        accessors = {p["attributes"]["POSITION"] for mesh in header["meshes"] for p in mesh["primitives"]}
        vertices = sum(header["accessors"][i]["count"] for i in accessors)
        assert 0 < vertices <= 3000, vertices
        print(f"D03 JAW GLB | {vertices} vertices in the room", flush=True)
    finally:
        raw.unlink(missing_ok=True)
        bpy.context.window.scene = previous
        bpy.data.scenes.remove(stage)


def render():
    for name, label in ((CUTAWAY, "inspecao"), (ROOF, "teto"), (EXPLORATION, "pov")):
        scene = bpy.data.scenes[name]
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 8
        scene.cycles.use_denoising = True
        scene.render.filepath = str(CAPTURES / f"{label}_raw.png")
        bpy.ops.render.render(write_still=True, scene=scene.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--render", action="store_true")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--config", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if args.verify or args.render:
        CAPTURES.mkdir(parents=True, exist_ok=True)
        verify()
        verify_glb()
        if args.render:
            render()
    else:
        output = args.output.resolve()
        if output == SOURCE.resolve() or not output.is_relative_to(ROOT) or (args.config and output == OUTPUT.resolve()):
            parser.error("Choose a separate output for a supplied arrangement.")
        build(output, args.config)


if __name__ == "__main__":
    main()
