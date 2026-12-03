"""Assemble nested coffers from the authored doors, sockets, and engraved plates."""

import argparse
import json
from pathlib import Path
import struct
import sys
from uuid import uuid4

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


ROOT = Path(__file__).resolve().parents[1]
STUDIES = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw/interacoes_estudo"
LOCKS = STUDIES / "Midas_e_Fechaduras.blend"
ENGRAVER = STUDIES / "Gravador_da_Catedral.blend"
OUTPUT = STUDIES / "Cofres_Encaixados.blend"
CAPTURES = ROOT / "captures/gilded_recursive_locks"
MAP = ROOT / "assets/generated/survival/the_gilded_maw/map.tres"
MODES = ("chave", "inscricao", "pagamento")
SOCKETS = {"chave": "Socket for a tooth key", "inscricao": "Inscription tablet", "pagamento": "Coin slot"}


def load_scene(mode):
    source, prefix = (ENGRAVER, "Catedral · gravação") if mode == "inscricao" else (LOCKS, "D03 Lock " + mode)
    with bpy.data.libraries.load(str(source)) as (library, out):
        out.scenes = [next(name for name in library.scenes if name.startswith(prefix))]
    return out.scenes[0]


def empty(collection, name, parent=None, transform=None):
    obj = bpy.data.objects.new(name, None)
    collection.objects.link(obj)
    obj.parent = parent
    if transform is not None:
        obj.matrix_basis = transform
    return obj


def box(points):
    rows = list(points)
    return tuple(Vector(tuple(f(p[i] for p in rows) for i in range(3))) for f in (min, max))


def shape_points(obj, matrix):
    return [matrix @ v.co for v in obj.data.vertices]


def copy_mesh(obj, data, parent, collection):
    part = bpy.data.objects.new(obj.name.rsplit(".", 1)[0], data)
    collection.objects.link(part)
    part.parent = parent
    part.matrix_basis = obj.matrix_basis
    return part


def donor(scene, mode):
    bpy.context.window.scene = scene
    hinge = next(obj for obj in scene.objects if obj.name.startswith("Gate movement study"))
    scene.frame_set(scene.frame_end)
    opened = hinge.rotation_euler.z
    scene.frame_set(scene.frame_start)
    closed = hinge.rotation_euler.z
    graph = bpy.context.evaluated_depsgraph_get()
    parts = []
    for obj in scene.objects:
        if obj.type != "MESH" or obj.hide_render or obj.name.startswith("Neutral study base"):
            continue
        assert obj.parent in (None, hinge), obj.name
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(graph), preserve_all_data_layers=True, depsgraph=graph)
        parts.append((obj, mesh))
    leaf = next(obj for obj, _ in parts if obj.name.startswith("Coffer gate"))
    candidates = [obj for obj, _ in parts if obj.parent == hinge and obj.name.startswith(SOCKETS[mode])]
    socket = min(candidates, key=lambda obj: abs(sum(v.co.x for v in obj.data.vertices) / len(obj.data.vertices)))
    return {"parts": parts, "hinge": hinge, "leaf": leaf, "socket": socket,
            "frame": hinge.matrix_basis.copy(), "sweep": opened - closed}


def add_level(collection, template, mode, index, parent=None, transform=None):
    root = empty(collection, f"Cofre {index:02d} · {mode}", parent, transform)
    root["ordem"] = index
    hinge = empty(collection, f"Dobradiça {index:02d}", root, template["frame"])
    # Keep the slider off the object whose rotation is driven.
    root["abertura"] = 0.0
    root.id_properties_ui("abertura").update(min=0.0, max=1.0, description="Da posição fechada à abertura do estudo original")
    driver = hinge.driver_add("rotation_euler", 2).driver
    driver.expression = f"{hinge.rotation_euler.z!r} + u * {template['sweep']!r}"
    variable = driver.variables.new()
    variable.name = "u"
    variable.type = "SINGLE_PROP"
    variable.targets[0].id = root
    variable.targets[0].data_path = '["abertura"]'
    leaf, socket = None, None
    for original, mesh in template["parts"]:
        # Keep the tooth itself in the parent study. Its socket remains part of every coffer.
        if parent is not None and original.name.startswith("Loose tooth"):
            continue
        copy = copy_mesh(original, mesh.copy(), hinge if original.parent else root, collection)
        if original == template["leaf"]:
            leaf = copy
        if original == template["socket"]:
            socket = copy
    assert leaf and socket
    return root, hinge, leaf, socket


def volume(mesh):
    bm = bmesh.new()
    try:
        bm.from_mesh(mesh)
        assert bm.faces and all(edge.is_manifold for edge in bm.edges), mesh.name
        return bm.calc_volume()
    finally:
        bm.free()


def make_hole(collection, hinge, leaf, aperture):
    low, high = aperture
    depth = high.y - low.y
    bm = bmesh.new()
    cutter_data = bpy.data.meshes.new("Janela de corte")
    try:
        bmesh.ops.create_cube(bm, size=1)
        sizes = (high.x - low.x, 3 * depth, high.z - low.z)
        for vert in bm.verts:
            vert.co = Vector(tuple(vert.co[i] * sizes[i] + (high[i] + low[i]) / 2 for i in range(3)))
        bm.to_mesh(cutter_data)
    finally:
        bm.free()
    cutter = bpy.data.objects.new(cutter_data.name, cutter_data)
    collection.objects.link(cutter)
    cutter.parent = hinge
    source = leaf.data
    study_volume = volume(source)
    mod = leaf.modifiers.new("Vão para a folha interna", "BOOLEAN")
    mod.object = cutter
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    try:
        graph = bpy.context.evaluated_depsgraph_get()
        cut = bpy.data.meshes.new_from_object(leaf.evaluated_get(graph), preserve_all_data_layers=True, depsgraph=graph)
    finally:
        leaf.modifiers.remove(mod)
        bpy.data.objects.remove(cutter, do_unlink=True)
        bpy.data.meshes.remove(cutter_data)
    new_volume = volume(cut)
    assert 0 < new_volume < study_volume, (new_volume, study_volume)
    leaf.data = cut
    if source.users == 0:
        bpy.data.meshes.remove(source)
    leaf["volume_original"] = study_volume
    leaf["volume_perfurado"] = new_volume
    leaf["vao_local"] = [*low, *high]


def fit(outer, inner):
    _, hinge, leaf, socket = outer
    socket_low, socket_high = box(shape_points(socket, socket.matrix_basis))
    leaf_low, leaf_high = box(shape_points(leaf, leaf.matrix_basis))
    # Use the socket's original footprint, through the full thickness of the leaf.
    low = Vector((socket_low.x, leaf_low.y, socket_low.z))
    high = Vector((socket_high.x, leaf_high.y, socket_high.z))
    assert leaf_low.x < low.x < high.x < leaf_high.x and leaf_low.z < low.z < high.z < leaf_high.z
    frame = inner["frame"]
    points = []
    for original, mesh in inner["parts"]:
        if original.name.startswith("Loose tooth"):
            continue
        transform = frame @ original.matrix_basis if original.parent else original.matrix_basis
        points.extend(transform @ vert.co for vert in mesh.vertices)
    inner_low, inner_high = box(points)
    span = inner_high - inner_low
    scale = min((high.x - low.x) / span.x, (high.z - low.z) / span.z, (high.y - low.y) / span.y)
    origin = (low + high) * .5 - (inner_low + inner_high) * (.5 * scale)
    return hinge, (low, high), Matrix.Translation(origin) @ Matrix.Scale(scale, 4)


def build(modes, output):
    originals = {mode: load_scene(mode) for mode in dict.fromkeys(modes)}
    templates = {mode: donor(scene, mode) for mode, scene in originals.items()}
    stage = originals[modes[0]]
    bpy.context.window.scene = stage
    stage.name = "Catedral · cofres encaixados"
    for obj in tuple(stage.objects):
        if obj.type in ("CAMERA", "LIGHT") or obj.name.startswith("Neutral study base"):
            continue
        for old_group in tuple(obj.users_collection):
            if obj.name in stage.objects and old_group.objects.get(obj.name):
                old_group.objects.unlink(obj)
    module = bpy.data.collections.new("Cofres encadeados")
    stage.collection.children.link(module)
    module.asset_mark()
    previous = None
    for index, mode in enumerate(modes, start=1):
        hinge, transform = None, None
        if previous:
            hinge, aperture, transform = fit(previous, templates[mode])
            make_hole(module, hinge, previous[2], aperture)
        previous = add_level(module, templates[mode], mode, index, hinge, transform)
    stage["cofres"] = module.name
    stage["modalidades"] = json.dumps(modes)
    stage.frame_set(1)
    for scene in tuple(bpy.data.scenes):
        if scene != stage:
            bpy.data.scenes.remove(scene)
    verify(stage)
    verify_glb(stage)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.region_3d.view_perspective = "CAMERA"
    bpy.context.preferences.filepaths.save_version = 0
    assert "FINISHED" in bpy.ops.wm.save_as_mainfile(filepath=str(output), copy=True, compress=True)


def rebuild(scene, values):
    roots = sorted((obj for obj in scene.objects if obj.get("ordem")), key=lambda obj: obj["ordem"])
    for root, value in zip(roots, values, strict=True):
        root["abertura"] = value
        root.update_tag()
    bpy.context.view_layer.update()
    return roots


def verify(scene):
    modes = json.loads(scene["modalidades"])
    module = bpy.data.collections[scene["cofres"]]
    roots = rebuild(scene, [0.] * len(modes))
    leaves = [obj for obj in module.objects if obj.name.startswith("Coffer gate")]
    assert len(leaves) == len(roots) == len(modes)
    origin = [obj.matrix_world.copy() for obj in leaves]
    for i, leaf in enumerate(leaves[:-1]):
        assert leaf["volume_perfurado"] < leaf["volume_original"]
        low, high = Vector(leaf["vao_local"][:3]), Vector(leaf["vao_local"][3:])
        center = (low + high) * .5
        bvh = BVHTree.FromPolygons(shape_points(leaf, leaf.matrix_basis), [p.vertices for p in leaf.data.polygons])
        assert bvh.ray_cast(Vector((center.x, low.y - (high.y - low.y), center.z)), Vector((0, 1, 0)))[0] is None
        assert leaves[i + 1].parent.parent.parent == leaf.parent
    for i in range(len(roots)):
        states = [0.] * len(roots)
        states[i] = 1.
        rebuild(scene, states)
        assert all(leaves[j].matrix_world == origin[j] for j in range(i)), i
        assert all(leaves[j].matrix_world != origin[j] for j in range(i, len(roots))), i
    samples = 0
    for i, (outer, inner) in enumerate(zip(leaves, leaves[1:])):
        for outer_value in (0., 1.):
            states = [0.] * len(roots)
            states[i] = outer_value
            for frame in range(9):
                states[i + 1] = frame / 8
                rebuild(scene, states)
                trees = [BVHTree.FromPolygons(shape_points(leaf, leaf.matrix_world), [p.vertices for p in leaf.data.polygons])
                         for leaf in (outer, inner)]
                assert not trees[0].overlap(trees[1]), (i + 1, outer_value, states[i + 1])
                samples += 1
    rebuild(scene, [0.] * len(roots))
    layout = json.loads(next(row.removeprefix("data = ") for row in MAP.read_text(encoding="utf-8").splitlines()
                             if row.startswith("data = ")))
    floor = layout["room_tiles"]
    low, high = box(v for obj in module.objects if obj.type == "MESH" for v in shape_points(obj, obj.matrix_world))
    span = high - low
    assert span.x <= floor[0] and span.y <= floor[1], (span, floor)
    print(f"D03 NESTED LOCKS | {len(roots)} independent hinges, {len(roots) - 1} open apertures, "
          f"{samples} clearance poses", flush=True)
    print(f"D03 NESTED BOUNDS | {span.x:.2f} × {span.y:.2f} × {span.z:.2f} in a {floor[0]} × {floor[1]} room footprint", flush=True)


def verify_glb(scene):
    stages = bpy.data.scenes.new("Cofres · exportação")
    stages.collection.children.link(bpy.data.collections[scene["cofres"]])
    bpy.context.window.scene = stages
    path = CAPTURES / f"_check_{uuid4().hex}.glb"
    try:
        assert "FINISHED" in bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB",
                                                       use_active_scene=True, export_animations=False)
        data = path.read_bytes()
        gltf = json.loads(data[20:20 + struct.unpack_from("<I", data, 12)[0]])
        positions = {p["attributes"]["POSITION"] for mesh in gltf["meshes"] for p in mesh["primitives"]}
        count = sum(gltf["accessors"][index]["count"] for index in positions)
        assert 0 < count <= 3000, count
        print(f"D03 NESTED GLB | {count} vertices", flush=True)
    finally:
        path.unlink(missing_ok=True)
        bpy.context.window.scene = scene
        bpy.data.scenes.remove(stages)


def render(scene):
    count = len(json.loads(scene["modalidades"]))
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    for name, states in (("fechado", [0.] * count), ("externo", [1.] + [0.] * (count - 1)), ("abertos", [1.] * count)):
        rebuild(scene, states)
        scene.render.filepath = str(CAPTURES / f"{name}_raw.png")
        bpy.ops.render.render(scene=scene.name, write_still=True)
    render_details(scene, count)


def render_details(scene, count):
    rebuild(scene, [1.] + [0.] * (count - 1))
    outer = next(obj for obj in bpy.data.collections[scene["cofres"]].objects if obj.get("vao_local"))
    low, high = Vector(outer["vao_local"][:3]), Vector(outer["vao_local"][3:])
    target = outer.parent.matrix_world @ ((low + high) * .5)
    rotation = outer.parent.matrix_world.to_quaternion()
    origin = rotation @ (scene.camera.rotation_euler.to_matrix() @ Vector((0, 0, 1)))
    blend = bpy.data.cameras.new("Detalhe da folha interna")
    blend.type = "ORTHO"
    aspect = scene.render.resolution_x / scene.render.resolution_y
    blend.ortho_scale = max(high.x - low.x, (high.z - low.z) * aspect) * 1.13
    camera = bpy.data.objects.new(blend.name, blend)
    scene.collection.objects.link(camera)
    camera.location = target + origin * blend.ortho_scale
    camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = camera
    for label, value in (("interno_fechado", 0.), ("interno_aberto", 1.)):
        rebuild(scene, [1., value] + [0.] * (count - 2))
        scene.render.filepath = str(CAPTURES / f"{label}_raw.png")
        bpy.ops.render.render(scene=scene.name, write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--modos", nargs="+", choices=MODES)
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--render", action="store_true")
    opts = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    CAPTURES.mkdir(parents=True, exist_ok=True)
    if opts.verify or opts.render:
        scene = bpy.context.scene
        verify(scene)
        verify_glb(scene)
        if opts.render:
            render(scene)
    else:
        if not opts.modos or len(opts.modos) < 2:
            parser.error("Informe pelo menos duas modalidades em --modos.")
        output = opts.output.resolve()
        if output in (LOCKS.resolve(), ENGRAVER.resolve()) or not output.is_relative_to(ROOT):
            parser.error("Escolha outro arquivo dentro do projeto.")
        build(opts.modos, output)


if __name__ == "__main__":
    main()
