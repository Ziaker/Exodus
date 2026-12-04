"""Rebuild editable Blender vault modules from the measured Survival grid."""

import argparse
from collections import Counter, defaultdict
import json
import math
from pathlib import Path
import runpy
import shutil
import struct
import sys
from uuid import uuid4

import bmesh
import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
CAPTURES = ROOT / "captures/gilded_vault_modules"
SURVIVAL = ROOT / "assets/generated/survival/the_gilded_maw"
OUTPUT = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw/Abobadas_da_Boca_Dourada.blend"
ATLAS = "Boca Dourada · planta modular"
CAMERA_REVIEW = "Exploração · visita às salas"
OCEAN_REVIEW = "Oceano dos Tesouros · visita"
ROOM_NAMES = ("Broken Mint", "Fountains of Midas", "Sea of Hoards", "Lock Cathedral", "Gilded Maw")
DIRECTIONS = ((0, -1), (1, 0), (0, 1), (-1, 0))
FACING_NAMES = ("Norte", "Leste", "Sul", "Oeste")
MAX_VERTICES = 3000
FINISHES = {"WalkableFloor": "Maw soot limestone", "EnclosingWalls": "Maw soot limestone",
            "EnclosingCeiling": "Maw black slag"}


def neighbors(tile):
    x, z = tile
    return ((x + dx, z + dz) for dx, dz in DIRECTIONS)


def to_blender(point):
    x, y, z = point
    return x, -z, y


def partition(contract, tiles):
    half_x, half_z = (int(n) // 2 for n in contract["room_tiles"])
    owners = {}
    rooms = {}
    for name, data in contract["rooms"].items():
        x, z = map(int, data["center"])
        floor = {(i, j) for i in range(x - half_x, x + half_x + 1)
                 for j in range(z - half_z, z + half_z + 1)}
        assert not floor.intersection(owners) and floor <= tiles.keys(), name
        owners.update(dict.fromkeys(floor, name))
        rooms[name] = ((x, z), floor)

    paths = {}
    remaining = tiles.keys() - owners.keys()
    while remaining:
        origin = min(remaining, key=lambda p: (p[1], p[0]))
        component = {origin}
        visited = [origin]
        remaining.remove(origin)
        for tile in visited:
            adjacent = set(neighbors(tile)) & remaining
            component.update(adjacent)
            remaining.difference_update(adjacent)
            visited.extend(adjacent)
        endpoints = {owners[t] for tile in component for t in neighbors(tile) if t in owners}
        assert len(endpoints) == 2 and all("EnclosingCeiling" in tiles[t] for t in component), origin
        name = "--".join(sorted(endpoints))
        assert name not in paths, name
        paths[name] = (origin, component)
    assert paths.keys() == {"--".join(sorted(pair)) for pair in contract["connections"]}
    return rooms, paths


def source_scene(resource):
    if resource == "sea_lookout":
        return "D03 · Coastal lookout"
    kind, zone, variant = resource.split("_")
    assert kind == "zone", resource
    return f"D03 · {ROOM_NAMES[int(zone) - 1]} · {int(variant) + 1}"


def instance(collection, parent, label, at=(0, 0, 0)):
    obj = bpy.data.objects.new(label, None)
    parent.objects.link(obj)
    obj.instance_type = "COLLECTION"
    obj.instance_collection = collection
    obj.location = at
    return obj


def import_meshes(path, name):
    assert path.is_file(), path
    previous = bpy.context.window.scene
    scene = bpy.data.scenes.new(name)
    bpy.context.window.scene = scene
    assert "FINISHED" in bpy.ops.import_scene.gltf(filepath=str(path)), path
    return scene, previous


def detach_meshes(scene, name):
    group = bpy.data.collections.new(name)
    for source in scene.objects:
        if source.type == "MESH":
            obj = source.copy()
            obj.parent = None
            obj.matrix_world = source.matrix_world
            group.objects.link(obj)
    assert group.objects, name
    return group


def load_landmarks(resources):
    names = {resource: source_scene(resource) for resource in sorted(resources)}
    with bpy.data.libraries.load(str(SURVIVAL / "The_Gilded_Maw_Monuments.blend")) as (source, out):
        matches = {name.rsplit(".", 1)[0] if name.rsplit(".", 1)[-1].isdigit() else name: name
                   for name in source.scenes}
        available = {key: matches[name] for key, name in names.items() if name in matches}
        out.scenes = list(available.values())
    collections = {}
    previous = bpy.context.window.scene
    scenes = dict(zip(available, out.scenes))
    for resource in names:
        scene = scenes.get(resource)
        if scene is None:
            # Some later landmarks are published as a GLB only in the older source library.
            scene, _ = import_meshes(SURVIVAL / "landmarks" / (resource + ".glb"), resource)
        collections[resource] = detach_meshes(scene, resource)
        bpy.context.window.scene = previous
        bpy.data.scenes.remove(scene)
    return collections


def shell_faces(quad):
    points = [Vector(to_blender(point)) for point in quad]
    normal = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
    if abs(normal.dot(points[3] - points[0])) > 1e-5:
        # The Godot quad was wound in reverse when exported. Preserve its original diagonal.
        return ((points[1], points[2], points[3]), (points[0], points[1], points[3]))
    return (points,)


def make_surface(collection, part, quads, origin):
    points, faces = {}, []
    for quad in quads:
        for source in shell_faces(quad):
            face = []
            for point in source:
                local = tuple(a - b for a, b in zip(point, origin))
                face.append(points.setdefault(local, len(points)))
            faces.append(face)
    mesh = bpy.data.meshes.new(f"{collection.name} · {part}")
    mesh.from_pydata(list(points), [], faces)
    mesh.update()
    obj = bpy.data.objects.new(part, mesh)
    collection.objects.link(obj)
    finish = next(mat for mat in bpy.data.materials if mat.name.split(".", 1)[0] == FINISHES[part])
    mesh.materials.append(finish)
    obj["shell_part"] = part


def create_spot(module, origin, placement):
    data = bpy.data.lights.new("Foco dourado", "SPOT")
    data.color = placement["color"]
    data.energy = placement["energy"]
    data.spot_size = math.radians(2 * placement["angle"])
    data.cutoff_distance = placement["range"]
    data.use_custom_distance = True
    obj = bpy.data.objects.new("Foco dourado", data)
    module.objects.link(obj)
    obj["godot_spot"] = True
    obj.location = Vector(to_blender(placement["at"])) - Vector(origin)
    obj.rotation_euler = Vector(to_blender(placement["direction"])).to_track_quat("-Z", "Y").to_euler()


def create_module(name, anchor, area, tiles, landmarks, room, spots):
    module = bpy.data.collections.new(name)
    module.asset_mark()
    module["grid_id"] = name
    module.asset_data.description = " | ".join(("Court" if room else "Passage", name,
                                                f"{len(area)} walkable cells"))
    origin = to_blender((anchor[0], 0, anchor[1]))
    for part in FINISHES:
        quads = [quad for tile in sorted(area) for quad in tiles[tile].get(part, ())]
        if quads:
            make_surface(module, part, quads, origin)
    if room:
        offset = Vector(to_blender(room["position"])) - Vector(origin)
        marker = instance(landmarks[room["resource"]], module, "BlenderVault", offset)
        marker.rotation_euler.z = room["yaw"]
    for tile in sorted(area):
        for placement in spots.get(tile, ()):
            create_spot(module, origin, placement)
    return module, origin


def camera(scene, name, at, target):
    lens = bpy.data.cameras.new(name)
    obj = bpy.data.objects.new(name, lens)
    scene.collection.objects.link(obj)
    obj.location = at
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
    return obj


def ortho(scene, name, at, target, span):
    obj = camera(scene, name, at, target)
    obj.data.type = "ORTHO"
    obj.data.ortho_scale = span
    obj.data.clip_end = 300
    return obj


def preview_lighting(scene):
    # Neutral illumination for inspecting mesh. The game lights its imported vaults itself.
    data = bpy.data.lights.new("Luz de inspeção", "SUN")
    data.energy = 2
    lamp = bpy.data.objects.new(data.name, data)
    scene.collection.objects.link(lamp)
    lamp.rotation_euler = (.42, -.33, .15)
    scene.world = bpy.data.worlds.new("Inspeção de malha")
    scene.world.use_nodes = True
    ambient = next(node for node in scene.world.node_tree.nodes if node.type == "BACKGROUND")
    ambient.inputs["Color"].default_value = (.14, .14, .14, 1)
    ambient.inputs["Strength"].default_value = .55


def inspection_camera(scene, module):
    target = Vector((0, 0, 0))
    obj = ortho(scene, "Geometria", target + Vector((4, -6, 7)), target, 1)
    view = obj.rotation_euler.to_matrix()
    projection = view.transposed()
    points = []
    for child in module.objects:
        parts = child.instance_collection.objects if child.instance_collection else [child]
        for part in parts:
            if part.type != "MESH":
                continue
            transform = child.matrix_basis @ part.matrix_basis if part != child else part.matrix_basis
            points.extend(projection @ (transform @ vertex.co) for vertex in part.data.vertices)
    x0, x1 = min(p.x for p in points), max(p.x for p in points)
    y0, y1 = min(p.y for p in points), max(p.y for p in points)
    aspect = scene.render.resolution_x / scene.render.resolution_y
    obj.location += view @ Vector(((x1 + x0) * .5, (y1 + y0) * .5, 0))
    obj.data.ortho_scale = max(x1 - x0, (y1 - y0) * aspect) * 1.13
    return obj


def cutaway(module):
    group = bpy.data.collections.new(module.name + " · inspeção sem teto")
    for obj in module.objects:
        if obj.get("shell_part") != "EnclosingCeiling":
            group.objects.link(obj)
    return group


def setup_views(scene, atlas, modules, contract, tiles, rooms, paths):
    locations = [obj.location for obj in atlas.objects]
    mid_x = (min(p.x for p in locations) + max(p.x for p in locations)) * .5
    mid_y = (min(p.y for p in locations) + max(p.y for p in locations)) * .5
    scene.camera = ortho(scene, "Planta ortográfica", (mid_x, mid_y, 35), (mid_x, mid_y, 0), 204)
    scene.render.resolution_x, scene.render.resolution_y = 460, 1240
    preview_lighting(scene)

    sky_scene, previous = import_meshes(SURVIVAL / "blender_models/gold_cloud_vault.glb", "Céu de origem")
    sky = detach_meshes(sky_scene, "Cúpula dourada do Survival")
    bpy.context.window.scene = previous
    bpy.data.scenes.remove(sky_scene)

    room_names = contract["anchors"] + [k for k, v in contract["rooms"].items() if v["resource"] == "sea_lookout"]
    sample_path = "--".join(sorted(contract["connections"][0]))
    for key in room_names + [sample_path]:
        module, position = modules[key]
        view = bpy.data.scenes.new("Inspeção · " + key)
        roofed = any(obj.get("shell_part") == "EnclosingCeiling" for obj in module.objects)
        specimen = cutaway(module) if roofed else module
        instance(specimen, view.collection, key)
        view["review_id"] = key
        view.render.resolution_x, view.render.resolution_y = 640, 420
        view.camera = inspection_camera(view, specimen)
        preview_lighting(view)
        if roofed and contract.get("spots"):
            roof = bpy.data.scenes.new("Cobertura · " + key)
            roof["review_id"] = "teto_" + key
            instance(module, roof.collection, key)
            roof.render.resolution_x, roof.render.resolution_y = 640, 420
            roof.camera = inspection_camera(roof, module)
            preview_lighting(roof)
        if key not in paths:
            _, floor = rooms[key]
            center = tuple(int(v) for v in contract["rooms"][key]["center"])
            inside, outside = next((p, q) for p in sorted(floor) for q in neighbors(p)
                                   if q not in floor and q in tiles)
            step = Vector(to_blender((outside[0] - inside[0], 0, outside[1] - inside[1])))
            edge = Vector(to_blender((inside[0] - center[0], 0, inside[1] - center[1])))
            eye = contract["camera"]
            # From the threshold toward the court, the half-tile offset is behind the facing.
            at = edge + step * eye["offset"][2] + Vector((0, 0, eye["offset"][1]))
            stage = bpy.data.scenes.new("Exploração · " + key)
            stage["pov_id"] = key
            stage.render.resolution_x, stage.render.resolution_y = eye["width"], eye["height"]
            instance(atlas, stage.collection, "Planta montada", -Vector(position))
            dome = instance(sky, stage.collection, "Cúpula dourada", at)
            dome.scale *= 3
            preview_lighting(stage)
            pov = camera(stage, "Câmera do Survival · " + key, at, at - step)
            pov.data.sensor_fit = "VERTICAL"
            pov.data.lens = pov.data.sensor_height / (2 * math.tan(math.radians(eye["fov"]) / 2))
            pov.data.clip_start, pov.data.clip_end = eye["near"], eye["far"]
            stage.camera = pov


def review_poses(contract):
    map_path = SURVIVAL / "map.tres"
    layout = json.loads(next(line.removeprefix("data = ") for line in map_path.read_text(encoding="utf-8").splitlines()
                             if line.startswith("data = ")))
    atlas_path = ROOT / "captures/gilded_render_audit/room_atlas_teto/rooms.json"
    atlas = json.loads(atlas_path.read_text(encoding="utf-8"))
    assert contract["rooms"].keys() == layout["rooms"].keys() == {room["id"] for room in atlas["rooms"]}
    assert atlas["order"] == layout["zone_order"]
    assert {tuple(sorted(pair)) for pair in contract["connections"]} == {
        tuple(sorted(pair)) for pair in layout["connections"]
    }
    poses = {}
    for room in atlas["rooms"]:
        name = room["id"]
        assert room["center"] == contract["rooms"][name]["center"] == layout["rooms"][name]["center"], name
        for direction, label in zip(DIRECTIONS, FACING_NAMES, strict=True):
            poses[f"{name} · {label}"] = (room["center"], direction)
    for coast in atlas["coast"]:
        name = coast["room"]
        room = contract["rooms"][name]
        assert room["resource"] == "sea_lookout", name
        cell = coast["cell"]
        center = room["center"]
        difference = Vector((cell[0] - center[0], cell[1] - center[1]))
        direction = tuple(int(component) for component in difference.normalized())
        assert direction in DIRECTIONS and ",".join(map(str, cell)) in contract["tiles"], coast
        poses[f"{name} · Mirante · {FACING_NAMES[DIRECTIONS.index(direction)]}"] = (cell, direction)
    assert len(poses) == len(layout["rooms"]) * len(DIRECTIONS) + len(atlas["coast"])
    return poses


def camera_pose(cell, direction, eye):
    heading = Vector(to_blender((direction[0], 0, direction[1])))
    side = heading.cross(Vector((0, 0, 1)))
    offset_x, offset_y, offset_z = eye["offset"]
    position = Vector(to_blender((cell[0], offset_y, cell[1]))) + side * offset_x - heading * offset_z
    return position, heading


def ocean_origin(contract):
    rims = [room["center"] for room in contract["rooms"].values() if room["resource"] == "sea_lookout"]
    assert len(rims) == 2
    (x1, z1), (x2, z2) = rims
    return Vector(to_blender(((x1 + x2) / 2, 0, (z1 + z2) / 2)))


def include_review_ocean(scene, contract):
    path = OUTPUT.parent / "oceano_estudo/Fluido_Monetario.blend"
    with bpy.data.libraries.load(str(path), link=False) as (available, appended):
        assert "Oceano de moedas" in available.scenes
        appended.scenes = ["Oceano de moedas"]
    ocean = appended.scenes[0]
    scene.render.fps, scene.render.fps_base = ocean.render.fps, ocean.render.fps_base
    geometry = bpy.data.collections.new(OCEAN_REVIEW)
    for obj in ocean.objects:
        if obj.type == "MESH" and not obj.name.startswith(("Borda seca ", "Piso seco ")):
            geometry.objects.link(obj)
    instance(geometry, scene.collection, OCEAN_REVIEW, ocean_origin(contract))
    bpy.data.scenes.remove(ocean)


def build_camera_review(contract, output):
    poses = review_poses(contract)
    atlas = bpy.data.collections["Planta · encaixes do Survival"]
    source = bpy.data.scenes["Exploração · " + contract["anchors"][0]]
    scene = bpy.data.scenes.new(CAMERA_REVIEW)
    scene.world = source.world
    scene.render.engine = source.render.engine
    eye = contract["camera"]
    scene.render.resolution_x, scene.render.resolution_y = eye["width"], eye["height"]
    scene.render.resolution_percentage = 100
    instance(atlas, scene.collection, "Planta montada · visita")
    include_review_ocean(scene, contract)
    source_dome = source.objects["Cúpula dourada"]
    dome = instance(source_dome.instance_collection, scene.collection, "Cúpula dourada · visita")
    dome.scale = source_dome.scale
    for light in source.objects:
        if light.type == "LIGHT":
            scene.collection.objects.link(light)
    for frame, (label, (cell, direction)) in enumerate(poses.items(), start=1):
        position, heading = camera_pose(cell, direction, eye)
        pov = camera(scene, label, position, position + heading)
        pov.data.sensor_fit = "VERTICAL"
        pov.data.lens = pov.data.sensor_height / (2 * math.tan(math.radians(eye["fov"]) / 2))
        pov.data.clip_start, pov.data.clip_end = eye["near"], eye["far"]
        marker = scene.timeline_markers.new(label, frame=frame)
        marker.camera = pov
        dome.location = position
        dome.keyframe_insert(data_path="location", frame=frame)
    scene.frame_start = 1
    scene.frame_end = len(poses)
    bpy.context.window.scene = scene
    scene.frame_set(scene.frame_start)
    scene.camera = scene.timeline_markers[0].camera
    verify_camera_review(contract)
    scene.frame_set(scene.frame_start)
    prefs = bpy.context.preferences.filepaths
    previous = prefs.file_preview_type, prefs.save_version
    prefs.file_preview_type = "NONE"
    prefs.save_version = 0
    try:
        assert "FINISHED" in bpy.ops.wm.save_as_mainfile(filepath=str(output), copy=True, compress=True)
    finally:
        prefs.file_preview_type, prefs.save_version = previous


def verify_camera_review(contract):
    scene = bpy.data.scenes[CAMERA_REVIEW]
    poses = review_poses(contract)
    assert (scene.frame_start, scene.frame_end, len(scene.timeline_markers)) == (1, len(poses), len(poses))
    assembly = scene.objects["Planta montada · visita"]
    assert assembly.instance_collection == bpy.data.collections["Planta · encaixes do Survival"]
    assert len(assembly.instance_collection.objects) == len(contract["rooms"]) + len(contract["connections"])
    dome = scene.objects["Cúpula dourada · visita"]
    ocean = scene.objects[OCEAN_REVIEW]
    assert (ocean.location - ocean_origin(contract)).length < 1e-5
    ocean_objects = tuple(ocean.instance_collection.objects)
    water = [obj for obj in ocean_objects if obj.name.startswith(("Monetary sea field", "Far gold crest"))]
    assert sum(obj.name.startswith("Monetary sea field") for obj in water) == 2
    assert sum(obj.name.startswith("Far gold crest") for obj in water) == 4
    coins = [obj for obj in ocean_objects if obj.get("fluid_coin")]
    assert len(coins) == 14 and all(obj.animation_data and obj.animation_data.action for obj in coins)
    coin_positions = [set() for _ in coins]
    wave_states = [set() for _ in water]
    eye = contract["camera"]
    assert (scene.render.resolution_x, scene.render.resolution_y) == (eye["width"], eye["height"])
    for frame, (label, (cell, direction)) in enumerate(poses.items(), start=1):
        marker = scene.timeline_markers[label]
        assert marker.frame == frame and marker.camera is not None, label
        scene.frame_set(frame)
        pov = marker.camera
        position, heading = camera_pose(cell, direction, eye)
        assert scene.camera == pov and (pov.location - position).length < 1e-5, label
        assert (pov.rotation_euler.to_matrix() @ Vector((0, 0, -1))).dot(heading) > .99999, label
        assert (dome.location - position).length < 1e-5, label
        lens = pov.data
        assert math.isclose(math.degrees(2 * math.atan(lens.sensor_height / (2 * lens.lens))),
                            eye["fov"], abs_tol=1e-4), label
        assert math.isclose(lens.clip_start, eye["near"]) and math.isclose(lens.clip_end, eye["far"]), label
        for positions, coin in zip(coin_positions, coins, strict=True):
            positions.add(tuple(round(axis, 4) for axis in coin.location))
        for states, wave in zip(wave_states, water, strict=True):
            states.add(tuple(round(key.value, 4) for key in wave.data.shape_keys.key_blocks))
    assert all(len(positions) > 1 for positions in coin_positions)
    assert all(len(states) > 1 for states in wave_states)
    scene.frame_set(scene.frame_start)
    print(f"D03 CAMERA REVIEW | {len(contract['rooms'])} rooms, {len(poses)} verified camera poses, "
          f"{len(assembly.instance_collection.objects)} original modules, {len(coins)} animated coast coins", flush=True)


def geometry_key(part, points):
    return part, tuple(tuple(round(axis, 4) for axis in point) for point in points)


def verify(contract, tiles):
    atlas = bpy.data.scenes[ATLAS]
    expected = Counter(geometry_key(part, face) for cell in tiles.values() for part, quads in cell.items()
                       for quad in quads for face in shell_faces(quad))
    expected_spots = Counter(spot_key(Vector(to_blender(item["at"])),
                                      Vector(to_blender(item["direction"])).normalized(),
                                      math.radians(2 * item["angle"]), item["energy"], item["range"], item["color"])
                             for item in contract.get("spots", ()))
    actual = Counter()
    actual_spots = Counter()
    limits = {}
    origins = {}
    for place in atlas.objects:
        if place.instance_collection is None:
            continue
        collection = place.instance_collection
        key = collection["grid_id"]
        origins[key] = [place.location.x, place.location.z, -place.location.y]
        vertices = 0
        for obj in collection.objects:
            if obj.type == "MESH":
                vertices += len(obj.data.vertices)
                for face in obj.data.polygons:
                    points = [obj.data.vertices[i].co + place.location for i in face.vertices]
                    actual[geometry_key(obj["shell_part"], points)] += 1
            elif obj.get("godot_spot"):
                direction = obj.rotation_euler.to_matrix() @ Vector((0, 0, -1))
                data = obj.data
                actual_spots[spot_key(obj.location + place.location, direction, data.spot_size, data.energy,
                                      data.cutoff_distance, data.color)] += 1
            elif obj.instance_collection is not None:
                room = contract["rooms"][key]
                assert obj.instance_collection.name == room["resource"], key
                assert math.isclose(obj.rotation_euler.z, room["yaw"], abs_tol=1e-5), key
                assert (obj.location + place.location - Vector(to_blender(room["position"]))).length < 1e-5, key
                vertices += sum(len(mesh.data.vertices) for mesh in obj.instance_collection.objects)
        limits[key] = vertices
        assert 0 < vertices <= MAX_VERTICES, (key, vertices)
    assert actual == expected, (len(actual - expected), len(expected - actual))
    assert actual_spots == expected_spots, (len(actual_spots - expected_spots), len(expected_spots - actual_spots))
    assert len(limits) == len(contract["rooms"]) + len(contract["connections"])
    peak = max(limits, key=limits.get)
    quads = sum(contract["quads"].values())
    spots = sum(actual_spots.values())
    print(f"D03 VAULT MODULES | {len(limits)} modules, {quads} runtime quads, {spots} gold spots, "
          f"peak {limits[peak]} vertices ({peak})", flush=True)
    return {"modules": limits, "module_origins": origins, "quad_count": quads,
            "polygon_count": sum(actual.values()), "gold_spots": spots}


def spot_key(at, direction, angle, energy, reach, color):
    return tuple(round(value, 3) for value in (*at, *direction, angle, energy, reach, *color))


def plane_areas(mesh):
    planes = defaultdict(float)
    for face in mesh.polygons:
        normal = face.normal
        point = mesh.vertices[face.vertices[0]].co
        key = tuple(round(value, 4) for value in (*normal, normal.dot(point)))
        planes[key] += face.area
    return planes


def simplify_surface(source):
    mesh = source.copy()
    bm = bmesh.new()
    try:
        bm.from_mesh(source)
        bmesh.ops.dissolve_limit(bm, angle_limit=0.001, use_dissolve_boundaries=False,
                                 verts=list(bm.verts), edges=list(bm.edges))
        bm.to_mesh(mesh)
        mesh.update()
        before, after = plane_areas(source), plane_areas(mesh)
        assert before.keys() == after.keys(), (source.name, before, after)
        assert all(math.isclose(area, after[plane], rel_tol=1e-5, abs_tol=1e-5)
                   for plane, area in before.items()), source.name
    except Exception:
        bpy.data.meshes.remove(mesh)
        raise
    finally:
        bm.free()
    return mesh


def export_glb(path):
    result = bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB",
                                       use_active_scene=True, export_animations=False)
    assert "FINISHED" in result, path
    blob = path.read_bytes()
    json_length = struct.unpack_from("<I", blob, 12)[0]
    gltf = json.loads(blob[20:20 + json_length])
    used = {primitive["attributes"]["POSITION"] for mesh in gltf["meshes"]
            for primitive in mesh["primitives"]}
    return sum(gltf["accessors"][index]["count"] for index in used)


def export_assembled_parts(placement, module, key, output, scratch, combined_count):
    # Godot already loads the stone envelope and the monument independently.
    shell = bpy.data.collections.new(key + " · casco")
    art = bpy.data.collections.new(key + " · monumento")
    for obj in module.objects:
        (shell if obj.get("shell_part") else art).objects.link(obj)
    assert shell.objects and art.objects
    counts = {}
    staged = {}
    try:
        for asset, group in ((key, art), (key + "_casco", shell)):
            placement.instance_collection = group
            staged[asset] = scratch.with_name(f"{scratch.stem}_{asset}.glb")
            counts[asset] = export_glb(staged[asset])
            assert 0 < counts[asset] <= MAX_VERTICES, (asset, counts[asset])
        assert sum(counts.values()) == combined_count, (key, combined_count, counts)
        if output:
            for asset, path in staged.items():
                shutil.copyfile(path, output / (asset + ".glb"))
    finally:
        placement.instance_collection = module
        bpy.data.collections.remove(shell)
        bpy.data.collections.remove(art)
        for path in staged.values():
            path.unlink(missing_ok=True)
    return counts


def verify_exports(modules, output=None):
    atlas = bpy.data.scenes[ATLAS]
    placements = {obj.instance_collection["grid_id"]: obj
              for obj in atlas.objects if obj.instance_collection is not None}
    project_uv = runpy.run_path(str(ROOT / "tools/model_gilded_landmarks.py"))["project_mineral_uv"]
    previous = bpy.context.window.scene
    scene = bpy.data.scenes.new("Inspeção de exportação")
    bpy.context.window.scene = scene
    obj = instance(placements[next(iter(modules))].instance_collection, scene.collection, "Module")
    counts = {}
    split_layout = {}
    scratch = CAPTURES / f"_export_check_{uuid4().hex}.glb"
    try:
        for key, original_vertices in modules.items():
            placement = placements[key]
            group = placement.instance_collection
            obj.instance_collection = group
            originals = {part: part.data for part in group.objects if part.get("shell_part")}
            try:
                for part, source in originals.items():
                    part.data = simplify_surface(source)
                    project_uv(part.data, placement.location)
                staged_vertices = original_vertices + sum(len(part.data.vertices) - len(source.vertices)
                                                          for part, source in originals.items())
                count = export_glb(scratch)
                assert staged_vertices <= count, (key, staged_vertices, count)
                if count > MAX_VERTICES:
                    parts = export_assembled_parts(obj, group, key, output, scratch, count)
                    counts.update(parts)
                    split_layout[key] = list(parts)
                else:
                    counts[key] = count
                    if output:
                        shutil.copyfile(scratch, output / (key + ".glb"))
            finally:
                for part, source in originals.items():
                    staged = part.data
                    part.data = source
                    if staged != source:
                        bpy.data.meshes.remove(staged)
    finally:
        bpy.context.window.scene = previous
        bpy.data.scenes.remove(scene)
        scratch.unlink(missing_ok=True)
    peak = max(counts, key=counts.get)
    print(f"D03 VAULT GLB | {len(counts)} exports, {len(split_layout)} envelopes exported separately, "
          f"peak {counts[peak]} vertices ({peak})", flush=True)
    return counts, split_layout


def build(contract, tiles, output=OUTPUT):
    rooms, paths = partition(contract, tiles)
    scene = bpy.context.window.scene
    for obj in tuple(scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    scene.name = ATLAS
    atlas = bpy.data.collections.new("Planta · encaixes do Survival")
    scene.collection.children.link(atlas)
    landmarks = load_landmarks({room["resource"] for room in contract["rooms"].values()})
    modules = {}
    spots = defaultdict(list)
    for item in contract.get("spots", ()):
        tile = (round(item["at"][0]), round(item["at"][2]))
        assert tile in tiles, item
        spots[tile].append(item)
    for key, (origin, area) in (rooms | paths).items():
        modules[key] = create_module(key, origin, area, tiles, landmarks, contract["rooms"].get(key), spots)
        group, position = modules[key]
        instance(group, atlas, key, position)
    setup_views(scene, atlas, modules, contract, tiles, rooms, paths)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.clip_end = 500
                area.spaces.active.region_3d.view_perspective = "CAMERA"
    verify(contract, tiles)
    bpy.context.preferences.filepaths.save_version = 0
    assert "FINISHED" in bpy.ops.wm.save_as_mainfile(filepath=str(output), copy=True, compress=True)


def render(inspection, pov, output):
    for scene in bpy.data.scenes:
        if scene.name == ATLAS:
            label = "planta"
        elif scene.get("review_id"):
            label = scene["review_id"]
            if label not in inspection:
                continue
        elif pov and scene.get("pov_id") == pov:
            label = pov + "_pov"
        else:
            continue
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 8
        scene.cycles.use_denoising = True
        scene.render.filepath = str(output / (label + "_raw.png"))
        bpy.ops.render.render(scene=scene.name, write_still=True)


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--verify", action="store_true")
    args.add_argument("--check-glb", action="store_true")
    args.add_argument("--glb-dir", type=Path)
    args.add_argument("--render", nargs="*", metavar="ID")
    args.add_argument("--pov")
    args.add_argument("--grid-label")
    camera_options = args.add_mutually_exclusive_group()
    camera_options.add_argument("--review-cameras", action="store_true")
    camera_options.add_argument("--verify-review-cameras", action="store_true")
    args.add_argument("--output", type=Path, default=OUTPUT)
    options = args.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    label = options.grid_label
    if label and (not label.isascii() or not label.isidentifier()):
        args.error("The grid label must be an ASCII identifier.")
    review = options.verify or options.check_glb or options.glb_dir or options.render is not None
    target = options.output.resolve()
    if not target.is_relative_to(ROOT) or (
        not review and not options.verify_review_cameras and label and target == OUTPUT.resolve()
    ):
        args.error("Choose a separate Blender output inside the project for a labelled grid.")
    contract_path = CAPTURES / (f"grid_{label}.json" if label else "grid.json")
    captures = CAPTURES / label if label else CAPTURES
    contract = json.loads(contract_path.read_text(encoding="utf-8"))
    tiles = {tuple(map(int, name.split(","))): part for name, part in contract["tiles"].items()}
    if options.review_cameras:
        if target == OUTPUT.resolve() or target == Path(bpy.data.filepath).resolve():
            args.error("Choose a separate output file for the camera review.")
        verify(contract, tiles)
        build_camera_review(contract, target)
        return
    if options.verify_review_cameras:
        verify(contract, tiles)
        verify_camera_review(contract)
        return
    if review:
        report = verify(contract, tiles)
        if options.check_glb or options.glb_dir:
            if options.glb_dir:
                options.glb_dir = options.glb_dir.resolve()
                if not options.glb_dir.is_relative_to(ROOT):
                    args.error("Choose an export directory inside the project.")
                options.glb_dir.mkdir(parents=True, exist_ok=True)
            report["export_vertices"], report["glb_assembly"] = verify_exports(report["modules"], options.glb_dir)
        captures.mkdir(parents=True, exist_ok=True)
        (captures / "model.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
        if options.render is not None:
            render(options.render, options.pov, captures)
    else:
        build(contract, tiles, target)


if __name__ == "__main__":
    main()
