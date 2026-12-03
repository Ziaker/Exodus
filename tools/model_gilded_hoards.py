"""Compress and weld the authored Sea of Hoards coins and masonry."""

import argparse
import json
import math
from pathlib import Path
import struct
import sys
from uuid import uuid4

import bmesh
import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
LIBRARY = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw"
SOURCE = LIBRARY / "Abobadas_da_Boca_Dourada_Tetos.blend"
OUTPUT = LIBRARY / "Compressao_do_Tesouro.blend"
CAPTURES = ROOT / "captures/gilded_hoards"
STAGES = ("referencia", "compressao", "fundicao", "colecao")


def bounds(points):
    values = list(points)
    return tuple(Vector(tuple(f(v[i] for v in values) for i in range(3))) for f in (min, max))


def points(obj):
    return [obj.matrix_basis @ v.co for v in obj.data.vertices]


def midpoint(low, high):
    return (low + high) / 2.


def mesh_volume(mesh):
    bm = bmesh.new()
    try:
        bm.from_mesh(mesh)
        if not bm.faces or any(not edge.is_manifold for edge in bm.edges):
            raise ValueError(f"A malha {mesh.name} precisa ser um volume fechado.")
        amount = bm.calc_volume(signed=True)
        if amount <= 0:
            raise ValueError(f"A malha {mesh.name} precisa ter volume positivo.")
        return amount
    finally:
        bm.free()


def remove(obj):
    mesh = obj.data
    bpy.data.objects.remove(obj, do_unlink=True)
    if mesh.users == 0:
        bpy.data.meshes.remove(mesh)


def flat_copy(obj, group, coordinates=None):
    clone = bpy.data.objects.new(obj.name.rsplit(".", 1)[0], obj.data.copy())
    group.objects.link(clone)
    for vert, location in zip(clone.data.vertices, points(obj) if coordinates is None else coordinates, strict=True):
        vert.co = location
    clone.data.update()
    return clone


def weld(scene, host, addition):
    """Union two intersecting solids. Return the measured overlap or preserve both shapes."""
    if scene != bpy.context.window.scene:
        raise ValueError("Abra a cena do ensaio antes de fundir as malhas.")
    if host == addition:
        raise ValueError("Selecione duas malhas distintas.")
    bpy.context.view_layer.update()
    mesh = host.data
    into_host = host.matrix_world.inverted() @ addition.matrix_world
    first = mesh_volume(mesh)
    second = mesh_volume(addition.data) * abs(into_host.to_3x3().determinant())
    expected_bounds = bounds([v.co for v in mesh.vertices] + [into_host @ v.co for v in addition.data.vertices])
    modifier = host.modifiers.new("União no metal", "BOOLEAN")
    modifier.operation = "UNION"
    modifier.solver = "EXACT"
    modifier.material_mode = "TRANSFER"
    modifier.object = addition
    try:
        graph = bpy.context.evaluated_depsgraph_get()
        merged = bpy.data.meshes.new_from_object(host.evaluated_get(graph), preserve_all_data_layers=True,
                                                 depsgraph=graph)
    finally:
        host.modifiers.remove(modifier)
    try:
        amount = mesh_volume(merged)
        overlap = first + second - amount
        if amount < max(first, second) - 1e-5:
            raise ValueError(f"A fusão com {addition.name} perdeu parte do contorno original.")
        if overlap <= 1e-6:
            bpy.data.meshes.remove(merged)
            return 0.
        observed_bounds = bounds(v.co for v in merged.vertices)
        if any((before - after).length > 1e-5 for before, after in zip(expected_bounds, observed_bounds, strict=True)):
            raise ValueError(f"A fusão com {addition.name} deslocou os limites do conjunto.")
    except Exception:
        bpy.data.meshes.remove(merged)
        raise
    host.data = merged
    if mesh.users == 0:
        bpy.data.meshes.remove(mesh)
    remove(addition)
    return overlap


def compress(obj, group, anchor, pressure):
    if not 0. <= pressure < 1.:
        raise ValueError("A pressão de compressão precisa ser menor que 1.")
    original = points(obj)
    center = midpoint(*bounds(original))
    flattened = [anchor + Vector((v.x - center.x, v.y - center.y, (1. - pressure) * (v.z - center.z)))
                 for v in original]
    clone = flat_copy(obj, group, flattened)
    clone["volume_original"] = mesh_volume(obj.data)
    clone["volume_comprimido"] = mesh_volume(clone.data)
    assert math.isclose(clone["volume_comprimido"], clone["volume_original"] * (1. - pressure), rel_tol=1e-4), obj.name
    return clone


def hoard_core(crest, masonry, coin, burial):
    original = points(crest)
    low, high = bounds(original)
    column_low, column_high = bounds(v for obj in masonry for v in points(obj))
    center = midpoint(low, high)
    column = midpoint(column_low, column_high)
    coin_low, coin_high = bounds(points(coin))
    width = column_high.x - column_low.x + (coin_high.x - coin_low.x)
    height = column_low.z + burial * (column_high.z - column_low.z)
    # The current meets the tower on the side facing the stone causeway.
    front = column_low.x if column.x > 0 else column_high.x
    return [Vector((front + (v.x - center.x) * width / (high.x - low.x), v.y + column.y - center.y,
                    height * (v.z - low.z) / (high.z - low.z))) for v in original], height


def collect(objects, size_reference, group):
    low, high = bounds(v for obj in objects for v in points(obj))
    coin_min, coin_max = bounds(points(size_reference))
    limit = max(coin_max.x - coin_min.x, coin_max.y - coin_min.y)
    scale = limit / max(high - low)
    center = midpoint(low, high)
    base = Vector((center.x, center.y, low.z))
    artifact = bpy.data.collections.new("Torre em miniatura")
    group.children.link(artifact)
    artifact.asset_mark()
    artifact["escala"] = scale
    artifact["referencia_diametro"] = limit
    pieces = [flat_copy(obj, artifact, ((v - base) * scale for v in points(obj))) for obj in objects]
    low, high = bounds(v for obj in pieces for v in points(obj))
    assert math.isclose(max(high - low), limit, abs_tol=1e-6) and abs(low.z) < 1e-6
    coin_origin = midpoint(coin_min, coin_max)
    coin_origin.z = coin_min.z
    offset = Vector((high.x - (coin_min.x - coin_origin.x) + (coin_max.z - coin_min.z), 0, 0))
    comparison = flat_copy(size_reference, group, (v - coin_origin + offset for v in points(size_reference)))
    comparison.name = "Moeda de referência"
    return artifact


def source_geometry(side):
    with bpy.data.libraries.load(str(SOURCE)) as (_, out):
        out.scenes = ["Inspeção · III-P3"]
    source = out.scenes[0]
    shell = next(obj.instance_collection for obj in source.objects if obj.instance_collection)
    court = next(obj.instance_collection for obj in shell.objects if obj.instance_collection)
    coins = sorted((obj for obj in court.objects if obj.name.startswith(f"Coin sediment {side} ")),
                   key=lambda obj: int(obj.name.rsplit(" ", 1)[-1].split(".")[0]))
    masonry = sorted((obj for obj in court.objects if obj.name.startswith(f"Submerged tower {side} ")),
                     key=lambda obj: int(obj.name.rsplit(" ", 1)[-1].split(".")[0]))
    crest = next(obj for obj in court.objects if obj.name.startswith(f"Solid monetary swell {side} {side}."))
    assert len(coins) == 12 and len(masonry) == 3 and len(crest.data.vertices) == 6 * len(coins)
    return source, coins, masonry, crest


def build_scene(source, label):
    scene = bpy.data.scenes.new("Oceano dos Tesouros · " + label)
    scene["hoard_stage"] = label
    scene.world = source.world
    group = bpy.data.collections.new("Peças · " + label)
    scene.collection.children.link(group)
    for obj in source.objects:
        if obj.type == "LIGHT":
            scene.collection.objects.link(obj)
    scene.render.resolution_x, scene.render.resolution_y = 720, 450
    bpy.context.window.scene = scene
    return scene, group


def frame(scene, group, look, shared_points=None):
    vertices = shared_points if shared_points is not None else [v for obj in group.all_objects for v in points(obj)]
    target = midpoint(*bounds(vertices))
    camera = scene.camera
    if camera is None:
        data = bpy.data.cameras.new("Câmera de inspeção")
        camera = bpy.data.objects.new(data.name, data)
        scene.collection.objects.link(camera)
    data = camera.data
    camera.location = target + look
    camera.rotation_euler = (-look).to_track_quat("-Z", "Y").to_euler()
    view = camera.rotation_euler.to_matrix()
    projection = view.transposed()
    low, high = bounds(projection @ v for v in vertices)
    mid = midpoint(low, high)
    depth = (projection @ camera.location).z
    camera.location = view @ Vector((mid.x, mid.y, depth))
    data.type = "ORTHO"
    aspect = scene.render.resolution_x / scene.render.resolution_y
    data.ortho_scale = max(high.x - low.x, (high.y - low.y) * aspect) * 1.13
    scene.camera = camera


def build(side, pressure, burial):
    source, coins, masonry, crest = source_geometry(side)
    look = source.camera.rotation_euler.to_matrix() @ Vector((0, 0, 5))
    look.x = -side * abs(look.x)
    scenes = []
    reference, stock = build_scene(source, "referencia")
    reference["parts"] = stock.name
    scenes.append(reference)
    flat_copy(crest, stock)["hoard_role"] = "crest"
    for role, objects in (("masonry", masonry), ("coin", coins)):
        for index, obj in enumerate(objects):
            piece = flat_copy(obj, stock)
            piece["hoard_role"], piece["order"] = role, index
    frame(reference, stock, look)
    for label in STAGES:
        if label == "referencia":
            continue
        scene, group = build_scene(source, label)
        scene["parts"] = group.name
        scenes.append(scene)
        if label == "colecao":
            scene["colecao"] = collect(masonry, coins[0], group).name
        else:
            scene["referencia"] = stock.name
            scene["pressao"] = pressure
            scene["soterramento"] = burial
            for key, prompt in (("pressao", "Redução da espessura das moedas"), ("soterramento", "Altura relativa da crista na torre")):
                scene.id_properties_ui(key).update(min=0., max=1., description=prompt)
            regenerate(scene)
        frame(scene, group, look)
    compared = [(scene, bpy.data.collections[scene["parts"]]) for scene in scenes if scene["hoard_stage"] != "colecao"]
    vertices = [v for _, group in compared for obj in group.all_objects for v in points(obj)]
    for scene, group in compared:
        frame(scene, group, look, vertices)
    bpy.context.window.scene = scenes[2]
    for scene in tuple(bpy.data.scenes):
        if scene not in scenes:
            bpy.data.scenes.remove(scene)
    return scenes


def prepare_mass(scene, group, crest, masonry, coins, pressure, burial):
    core, height = hoard_core(crest, masonry, coins[0], burial)
    anchors = [(core[i + 3] + core[i + 4]) * .5 for i in range(0, len(core), 6)]
    mass = flat_copy(crest, group, core)
    mass.name = "Massa de moeda e pedra"
    mass["altura_soterramento"] = height
    loose_coins = [compress(obj, group, at, pressure) for obj, at in zip(coins, anchors, strict=True)]
    stones = [flat_copy(obj, group) for obj in masonry]
    mass["volume_crista"] = mesh_volume(mass.data)
    measured = {"espessura_relativa": 1. - pressure}
    if scene["hoard_stage"] == "fundicao":
        measured["moedas_fundidas"] = sum(weld(scene, mass, part) > 0 for part in loose_coins)
        measured["blocos_fundidos"] = sum(weld(scene, mass, part) > 0 for part in stones)
        if not measured["moedas_fundidas"] or not measured["blocos_fundidos"]:
            raise ValueError("O ensaio precisa incluir contato entre a crista, as moedas e a torre.")
        mass["volume_fundido"] = mesh_volume(mass.data)
    return measured


def regenerate(scene):
    """Rebuild the selected study from the preserved authored solids and scene controls."""
    if scene != bpy.context.window.scene or scene.get("hoard_stage") not in ("compressao", "fundicao"):
        raise ValueError("Abra uma cena de compressão ou fundição antes de reconstruir.")
    pressure, burial = (float(scene[key]) for key in ("pressao", "soterramento"))
    if not 0. < pressure < 1. or not 0. < burial < 1.:
        raise ValueError("Use valores acima de 0 e abaixo de 1 para pressão e soterramento.")
    original = bpy.data.collections[scene["referencia"]]
    crest = next(obj for obj in original.objects if obj.get("hoard_role") == "crest")
    masonry, coins = (sorted((obj for obj in original.objects if obj.get("hoard_role") == role),
                             key=lambda obj: obj["order"]) for role in ("masonry", "coin"))
    current = bpy.data.collections[scene["parts"]]
    temporary = bpy.data.collections.new("Hoard · reconstrução")
    scene.collection.children.link(temporary)
    try:
        measurements = prepare_mass(scene, temporary, crest, masonry, coins, pressure, burial)
        glb_vertices(scene, temporary)
        for obj in tuple(current.objects):
            remove(obj)
        for obj in tuple(temporary.objects):
            current.objects.link(obj)
            temporary.objects.unlink(obj)
        for key, value in measurements.items():
            scene[key] = value
        if scene.camera:
            look = scene.camera.rotation_euler.to_matrix() @ Vector((0, 0, 5))
            frame(scene, current, look)
    finally:
        for obj in tuple(temporary.objects):
            remove(obj)
        bpy.data.collections.remove(temporary)
    return current


def glb_vertices(scene, group):
    CAPTURES.mkdir(parents=True, exist_ok=True)
    scratch_scene = bpy.data.scenes.new("Controle de exportação")
    scratch_scene.collection.children.link(group)
    bpy.context.window.scene = scratch_scene
    path = CAPTURES / f"_check_{uuid4().hex}.glb"
    try:
        assert "FINISHED" in bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB",
                                                       use_active_scene=True, export_animations=False)
        blob = path.read_bytes()
        data = json.loads(blob[20:20 + struct.unpack_from("<I", blob, 12)[0]])
        positions = {p["attributes"]["POSITION"] for mesh in data["meshes"] for p in mesh["primitives"]}
        count = sum(data["accessors"][index]["count"] for index in positions)
        assert 0 < count <= 3000, (scene.name, count)
        return count
    finally:
        path.unlink(missing_ok=True)
        bpy.context.window.scene = scene
        bpy.data.scenes.remove(scratch_scene)


def verify(report=None):
    notes = {}
    for scene in tuple(bpy.data.scenes):
        label = scene.get("hoard_stage")
        if label not in STAGES:
            continue
        group = bpy.data.collections[scene["parts"]]
        measured = {"meshes": len(group.all_objects), "glb_vertices": glb_vertices(scene, group)}
        volumes = {obj.name: mesh_volume(obj.data) for obj in group.all_objects}
        if label == "compressao":
            coins = [obj for obj in group.objects if obj.get("volume_original")]
            assert len(coins) == 12
            ratio = scene["espessura_relativa"]
            assert all(math.isclose(volumes[o.name], o["volume_original"] * ratio, rel_tol=1e-4) for o in coins)
            measured["thickness_ratio"] = ratio
        if label == "fundicao":
            host = next(obj for obj in group.objects if obj.get("volume_crista"))
            assert volumes[host.name] > host["volume_crista"]
            assert scene["moedas_fundidas"] > 0 and scene["blocos_fundidos"] > 0 and len(group.objects) < 16
            measured.update({"coins_welded": scene["moedas_fundidas"], "masonry_welded": scene["blocos_fundidos"],
                             "crest_volume": host["volume_crista"], "welded_volume": volumes[host.name]})
        if label == "colecao":
            relic = bpy.data.collections[scene["colecao"]]
            low, high = bounds(v for obj in relic.objects for v in points(obj))
            assert math.isclose(max(high - low), relic["referencia_diametro"], abs_tol=1e-6)
            measured["reference_diameter"] = relic["referencia_diametro"]
        notes[label] = measured
    assert set(notes) == set(STAGES)
    if report is not None:
        report.write_text(json.dumps(notes, indent=2), encoding="utf-8")
    print("D03 HOARD |", notes, flush=True)


def render():
    for scene in bpy.data.scenes:
        mode = scene.get("hoard_stage")
        if mode not in STAGES:
            continue
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 12
        scene.cycles.use_denoising = True
        scene.render.filepath = str(CAPTURES / (mode + "_raw.png"))
        bpy.ops.render.render(scene=scene.name, write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lado", type=int, choices=(-1, 1))
    parser.add_argument("--pressao", type=float)
    parser.add_argument("--soterramento", type=float)
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--render", action="store_true")
    opts = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    CAPTURES.mkdir(parents=True, exist_ok=True)
    if opts.verify or opts.render:
        verify(CAPTURES / "compression.json")
        if opts.render:
            render()
        return
    if opts.lado is None or opts.pressao is None or opts.soterramento is None or not (
            0 < opts.pressao < 1 and 0 < opts.soterramento < 1):
        parser.error("Informe --lado, --pressao e --soterramento. Os dois índices ficam entre 0 e 1.")
    output = opts.output.resolve()
    if output == SOURCE.resolve() or not output.is_relative_to(ROOT):
        parser.error("Escolha um arquivo de destino distinto e dentro do projeto.")
    scenes = build(opts.lado, opts.pressao, opts.soterramento)
    verify()
    bpy.context.window.scene = scenes[2]
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.region_3d.view_perspective = "CAMERA"
    bpy.context.preferences.filepaths.save_version = 0
    assert "FINISHED" in bpy.ops.wm.save_as_mainfile(filepath=str(output), copy=True, compress=True)


if __name__ == "__main__":
    main()
