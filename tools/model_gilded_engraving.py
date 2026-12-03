"""Cut an editable inscription into a copy of the D03 lock study."""

import argparse
import json
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
STUDIES = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw/interacoes_estudo"
SOURCE = STUDIES / "Midas_e_Fechaduras.blend"
OUTPUT = STUDIES / "Gravador_da_Catedral.blend"
CAPTURES = ROOT / "captures/gilded_engraver"
PROPERTIES = (
    ("profundidade", .018, .004, .038, "Profundidade do corte no eixo local Y"),
    ("largura", 1.0, .55, 1.60, "Largura relativa dos traços"),
    ("escala", 1.0, .60, 1.20, "Escala do conjunto em X e Z"),
    ("desvio_x", 0.0, -.035, .035, "Posição do conjunto no eixo X"),
    ("desvio_z", 0.0, -.040, .040, "Posição do conjunto no eixo Z"),
)


def point_bounds(obj):
    if len(obj.data.vertices) == 0:
        raise ValueError(f"No geometry for {obj.name}")
    bounds = [tuple(v.co) for v in obj.data.vertices]
    return tuple(min(v[i] for v in bounds) for i in range(3)), tuple(max(v[i] for v in bounds) for i in range(3))


def middle(low, high):
    return (Vector(low) + Vector(high)) * .5


def driver(obj, data, component, controller, prop, expression):
    track = obj.driver_add(data, component).driver
    var = track.variables.new()
    var.name = "p"
    var.type = "SINGLE_PROP"
    var.targets[0].id = controller
    var.targets[0].data_path = f'["{prop}"]'
    track.expression = expression


def capsule(name, points, collection, placement, controller, ink):
    x0, z0, x1, z1, width = points
    vx, vz = x1 - x0, z1 - z0
    length = math.hypot(vx, vz)
    if length < .001 or not .004 <= width <= .055:
        raise ValueError(f"Invalid engraving segment {points}")
    radius = width * .5
    # Rounded ends and a smaller tip make the incision taper into the plaque.
    sections = [
        (x + radius * math.cos(a), radius * math.sin(a))
        for x, angles in ((length * .5, (-90, -30, 30, 90)), (-length * .5, (90, 150, 210, 270)))
        for a in (math.radians(d) for d in angles)
    ]
    rings = [(y, [(x, z * k) for x, z in sections]) for y, k in ((-3, 1.0), (.20, 1.0), (1, .48))]
    verts = [(x, y, z) for y, ring in rings for x, z in ring]
    n = len(sections)
    faces = [tuple(range(n)), tuple(reversed(range(n * 2, n * 3)))]
    for ring in range(2):
        start = n * ring
        for i in range(n):
            j = (i + 1) % n
            faces.append((start + j, start + i, start + i + n, start + j + n))
    geometry = bpy.data.meshes.new(name)
    geometry.from_pydata(verts, [], faces)
    geometry.update()
    obj = bpy.data.objects.new(name, geometry)
    collection.objects.link(obj)
    geometry.materials.append(ink)
    obj.parent = placement
    obj.location = ((x0 + x1) * .5, 0, (z0 + z1) * .5)
    obj.rotation_euler.y = -math.atan2(vz, vx)
    obj.display_type = "WIRE"
    obj.hide_render = True
    obj.hide_set(True)
    driver(obj, "scale", 1, controller, "profundidade", "p")
    driver(obj, "scale", 2, controller, "largura", "p")


def engrave(scene, plate, strokes, ink, mode="decorativo", clue_id=""):
    if not isinstance(clue_id, str) or mode not in {"decorativo", "pista"} \
            or bool(clue_id.strip()) != (mode == "pista"):
        raise ValueError("A pista requires its explicit ID; decorative plates take no ID.")
    if not strokes or len(strokes) > 24 or any(len(segment) != 5 or not all(map(math.isfinite, segment)) for segment in strokes):
        raise ValueError("Expected 1–24 strokes as [x0, z0, x1, z1, width].")
    low, high = point_bounds(plate)
    center = middle(low, high)
    face_y = min(v.co.y for v in plate.data.vertices)
    for vertex in plate.data.vertices:
        if vertex.co.y < center.y:
            vertex.co.y = face_y
    plate.data.update()
    plate.data.materials.append(ink)
    plate["uso"] = mode
    if mode == "pista":
        plate["pista_id"] = clue_id
    plate["controle_frontal"] = True
    cutters = bpy.data.collections.new(f"Traços · {plate.name}")
    scene.collection.children.link(cutters)
    control = bpy.data.objects.new(f"Controle · {plate.name}", None)
    scene.collection.objects.link(control)
    control.parent = plate.parent
    control.empty_display_size = .14
    control.location = plate.location + Vector((center.x, face_y, center.z))
    for key, initial, minimum, maximum, help_ in PROPERTIES:
        control[key] = initial
        control.id_properties_ui(key).update(min=minimum, max=maximum, description=help_)
    placement = bpy.data.objects.new(f"Posição dos traços · {plate.name}", None)
    scene.collection.objects.link(placement)
    placement.parent = control
    placement.hide_set(True)
    mod = plate.modifiers.new("Gravação em baixo-relevo", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.operand_type = "COLLECTION"
    mod.collection = cutters
    mod.solver = "EXACT"
    mod.use_self = True
    mod.material_mode = "TRANSFER"
    for i, segment in enumerate(strokes):
        capsule(f"Traço {i + 1:02d} · {plate.name}", segment, cutters, placement, control, ink)
    driver(placement, "scale", 0, control, "escala", "p")
    driver(placement, "scale", 2, control, "escala", "p")
    driver(placement, "location", 0, control, "desvio_x", "p")
    driver(placement, "location", 2, control, "desvio_z", "p")
    plate["controle"] = control.name
    return control


def stroke_layout(plate, meshes):
    low, high = point_bounds(plate)
    center = middle(low, high)
    output = []
    for mark in meshes:
        low, high = point_bounds(mark)
        local = middle(low, high)
        output.append([local.x - center.x, low[2] - center.z,
                       local.x - center.x, high[2] - center.z, high[0] - low[0]])
    return output


def camera(scene, name, at, target, focal):
    lens = bpy.data.cameras.new(name)
    lens.lens = focal
    obj = bpy.data.objects.new(name, lens)
    scene.collection.objects.link(obj)
    obj.location = at
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
    obj["engraving_view"] = name
    return obj


def volume(obj, graph=None):
    mesh = obj.evaluated_get(graph).data if graph is not None else obj.data
    points = len(mesh.vertices)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    amount = abs(bm.calc_volume(signed=True))
    bm.free()
    return amount, points


def check_model(scene):
    bpy.context.window.scene = scene
    graph = bpy.context.evaluated_depsgraph_get()
    count = 0
    rows = []
    for obj in scene.objects:
        if obj.type != "MESH" or obj.hide_render:
            continue
        before, _ = volume(obj)
        after, evaluated_vertices = volume(obj, graph)
        count += evaluated_vertices
        if obj.get("controle_frontal"):
            assert 0 < after < before, (obj.name, before, after)
            assert ("pista_id" in obj) == (obj["uso"] == "pista")
            rows.append({"plate": obj.name, "uncut_volume": before, "cut_volume": after, "vertices": evaluated_vertices})
    assert rows and 0 < count <= 3000, (rows, count)
    print("D03 ENGRAVING", len(rows), "incised plaques", count, "evaluated vertices", flush=True)
    return {"scene": scene.name, "vertices": count, "plaques": rows}


def check_controls(plaque, control):
    def set_property(key, value):
        control[key] = value
        control.update_tag()
        return bpy.context.evaluated_depsgraph_get()

    def measurement(graph):
        original = [vertex.co.copy() for vertex in plaque.data.vertices]
        front = min(point.y for point in original)
        back = max(point.y for point in original)
        edge = [vertex.co for vertex in plaque.evaluated_get(graph).data.vertices
                if front + .001 < vertex.co.y < back - .001
                and not any((vertex.co - point).length_squared < 1e-10 for point in original)]
        assert edge, plaque.name
        minimum = [min(v[axis] for v in edge) for axis in (0, 2)]
        maximum = [max(v[axis] for v in edge) for axis in (0, 2)]
        midpoint = [(a + b) * .5 for a, b in zip(minimum, maximum)]
        size = [b - a for a, b in zip(minimum, maximum)]
        return midpoint, size

    graph = bpy.context.evaluated_depsgraph_get()
    baseline_volume, _ = volume(plaque, graph)
    baseline_center, baseline_size = measurement(graph)
    wide_volume, _ = volume(plaque, set_property("largura", 1.35))
    set_property("largura", 1.0)
    _, narrow = measurement(set_property("escala", .75))
    set_property("escala", 1.0)
    moved_x, _ = measurement(set_property("desvio_x", .012))
    set_property("desvio_x", 0.0)
    moved_z, _ = measurement(set_property("desvio_z", -.013))
    set_property("desvio_z", 0.0)
    assert wide_volume < baseline_volume
    assert all(small < original for small, original in zip(narrow, baseline_size)), (narrow, baseline_size)
    assert math.isclose(moved_x[0] - baseline_center[0], .012, abs_tol=.001), (moved_x, baseline_center)
    assert math.isclose(moved_z[1] - baseline_center[1], -.013, abs_tol=.001), (moved_z, baseline_center)
    print("D03 CONTROLS | width, scale, X and Z checked", flush=True)


def build(out, layout_path):
    with bpy.data.libraries.load(str(SOURCE)) as (stock, destination):
        key = next(name for name in stock.scenes if name.startswith("D03 Lock inscricao"))
        destination.scenes = [key]
    scene = destination.scenes[0]
    bpy.context.window.scene = scene
    scene.frame_set(1)
    scene.name = "Catedral · gravação em baixo-relevo"
    plates = [o for o in scene.objects if o.name.startswith("Inscription tablet")]
    traces = [o for o in scene.objects if o.get("decorative_study")]
    assert len(plates) == 5 and traces
    associated = {plate: [] for plate in plates}
    for trace in traces:
        candidates = [plate for plate in plates if plate.parent == trace.parent]
        near = min(candidates, key=lambda p: (middle(*point_bounds(p)) - middle(*point_bounds(trace))).length_squared)
        associated[near].append(trace)
    ink = traces[0].data.materials[0]
    for plate, original in associated.items():
        engrave(scene, plate, stroke_layout(plate, original), ink)
    center = min((p for p in plates if p.parent is not None),
                 key=lambda p: abs((middle(*point_bounds(p)) + p.location + p.parent.location).x))
    scene["central_plate"] = center.name
    if layout_path:
        # An explicit, author-supplied inscription gets its own display surface.
        layout = json.loads(layout_path.read_text(encoding="utf-8"))
        plate = bpy.data.objects.new("Placa do motivo fornecido", center.data.copy())
        scene.collection.objects.link(plate)
        plate.location = center.location + Vector((-.79, -.08, -.73))
        engrave(scene, plate, layout["strokes"], ink, layout["mode"], layout.get("clue_id", ""))
    for trace in traces:
        bpy.data.objects.remove(trace, do_unlink=True)
    for other in tuple(bpy.data.scenes):
        if other != scene:
            bpy.data.scenes.remove(other)
    scene.camera = camera(scene, "Exploração", (0, -3.65, 1.29), (0, -.16, 1.17), 42)
    camera(scene, "Detalhe", (.36, -1.08, 1.27), (.01, -.29, 1.12), 57)
    scene.render.resolution_x, scene.render.resolution_y = 720, 450
    check_model(scene)
    out.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(out), copy=True, compress=True)


def review(scene, render):
    BASELINE = .018
    CAPTURES.mkdir(parents=True, exist_ok=True)
    result = check_model(scene)
    plaque = scene.objects[scene["central_plate"]]
    control = scene.objects[plaque["controle"]]
    if render:
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 10
        scene.cycles.use_denoising = True
        scene.camera = next(o for o in scene.objects if o.get("engraving_view") == "Exploração")
        scene.render.filepath = str(CAPTURES / "exploracao_raw.png")
        bpy.ops.render.render(write_still=True, scene=scene.name)
    scene.camera = next(o for o in scene.objects if o.get("engraving_view") == "Detalhe")
    for label, depth in (("raso", .007), ("profundo", .032)):
        control["profundidade"] = depth
        control.update_tag()
        graph = bpy.context.evaluated_depsgraph_get()
        amount, _ = volume(plaque, graph)
        result[label] = amount
        if render:
            scene.render.filepath = str(CAPTURES / (label + "_raw.png"))
            bpy.ops.render.render(write_still=True, scene=scene.name)
    assert result["profundo"] < result["raso"] < volume(plaque)[0], result
    control["profundidade"] = BASELINE
    control.update_tag()
    print("D03 DEPTH CHECK", result["raso"], "to", result["profundo"], flush=True)
    check_controls(plaque, control)
    if render:
        (CAPTURES / "engraving.json").write_text(json.dumps(result, indent=2, ensure_ascii=False), encoding="utf-8")


def main():
    arguments = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--render", action="store_true")
    cli.add_argument("--verify", action="store_true")
    cli.add_argument("--layout", type=Path)
    cli.add_argument("--output", type=Path)
    args = cli.parse_args(arguments)
    if args.render or args.verify:
        review(bpy.context.scene, args.render)
    else:
        if args.layout and not args.output:
            cli.error("Choose a separate --output when adding a supplied motif.")
        target = (args.output or OUTPUT).resolve()
        if target == SOURCE.resolve() or not target.is_relative_to(ROOT):
            cli.error("Choose an output inside the project, distinct from the source study.")
        build(target, args.layout)


if __name__ == "__main__":
    main()
