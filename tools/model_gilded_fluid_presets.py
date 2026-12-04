"""Adapters for the authored fountain, channel and coast in the Monetary Fluid library."""

from dataclasses import replace
import json
import math

import bpy
from mathutils import Matrix, Quaternion, Vector


NAMES = ("Fonte ascendente", "Reservatório invertido", "Corrente monetária", "Ondas", "Oceano de moedas")
CURRENT_FIELDS = ("Leito do fluxo monetário", "Veio do escoamento")
FOUNTAIN_FIELDS = ("Jato ascendente", "Metal líquido dentro da bacia")
SEA_FIELDS = ("Monetary sea field", "Far gold crest")
COIN_NAMES = ("Moeda na corrente ascendente", "Moeda arrastada", "Coin in the breaker")


def load_scene(path, prefix):
    with bpy.data.libraries.load(str(path)) as (source, local):
        name, = (name for name in source.scenes if name.startswith(prefix))
        local.scenes = [name]
    return local.scenes[0]


def bounds(objects):
    points = [obj.matrix_world @ Vector(p) for obj in objects for p in obj.bound_box]
    return tuple(Vector([operation(p[axis] for p in points) for axis in range(3)]) for operation in (min, max))


def matching(scene, prefixes):
    return [obj for obj in scene.objects if obj.type == "MESH" and obj.name.startswith(prefixes)]


def smooth_keys(obj):
    channels = obj.animation_data.action.layers[0].strips[0].channelbags[0]
    for curve in channels.fcurves:
        for key in curve.keyframe_points:
            key.interpolation = "LINEAR"


def centered_coin(obj):
    transform = obj.matrix_world.copy()
    low, high = bounds([obj])
    center = (low + high) / 2
    if obj.data.users > 1:
        obj.data = obj.data.copy()
    obj.data.transform(Matrix.Translation(-center) @ transform)
    obj.matrix_world = Matrix.Translation(center)
    obj["fluid_coin"] = True
    return center


def select_coins(scene, objects, count):
    selected = []
    for i in range(count):
        index = i * len(objects) // count
        coin = objects[index].copy()
        first = math.ceil(index * count / len(objects))
        end = math.ceil((index + 1) * count / len(objects))
        coin["cycle_shift"] = (i - first) / (end - first)
        scene.collection.objects.link(coin)
        selected.append(coin)
    for coin in objects:
        for group in list(coin.users_collection):
            group.objects.unlink(coin)
    return selected


def key(obj, frame, position, scale, rotation=None):
    obj.location = position
    obj.scale = (scale,) * 3
    obj.keyframe_insert(data_path="location", frame=frame)
    obj.keyframe_insert(data_path="scale", frame=frame)
    if rotation is not None:
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = rotation
        obj.keyframe_insert(data_path="rotation_quaternion", frame=frame)


def current_height(x, y):
    return -.50 + .11 * math.sin(x * 2.24 + y * 3.02) + .056 * math.sin(x * 5.18 - y * 3.2)


def source_coins(scene, objects, scene_bounds, c, reference, current, stretch):
    low, high = scene_bounds
    axis = 0 if current else 2
    travel = high[axis] - low[axis]
    frame_end = max(2, math.ceil(travel * stretch[axis][axis] / c.velocidade_visual * scene.render.fps))
    scene.frame_end = frame_end
    scale = c.escala_moedas / reference.escala_moedas
    for coin in objects:
        start = centered_coin(coin)
        phase = (start[axis] - low[axis]) / travel
        for tick in range(frame_end + 1):
            t = (phase + coin["cycle_shift"] + c.direcao * tick / frame_end) % 1.0
            position = start.copy()
            position[axis] = low[axis] + t * travel
            if current:
                position.z += current_height(position.x, position.y) - current_height(start.x, start.y)
            else:
                radius = .42 * (math.sin(math.pi * t) - math.sin(math.pi * phase))
                radial = Vector((start.x, start.y))
                delta = radial.normalized() * radius
                position.x += delta.x - .18 * (t - phase)
                position.y += delta.y + .14 * (t - phase)
            rim_distance = max(0, min(t, 1 - t) - 1 / frame_end)
            visible = min(1, rim_distance * travel / (2 * c.escala_moedas))
            key(coin, tick + 1, stretch @ position, scale * visible)
        smooth_keys(coin)


def dry_lips(scene, data, material):
    def stone(name, vertices, faces):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(vertices, (), faces)
        mesh.materials.append(material)
        obj = bpy.data.objects.new(name, mesh)
        scene.collection.objects.link(obj)
    for side, x in data["coast"].items():
        depth = data["lip_depth"] / 2
        height = data["lip_height"]
        x0, x1, y0, y1 = data["floors"][side]
        vertices = [(x + dx, y, z) for z in (0, height) for y in (y0, y1) for dx in (-depth, depth)]
        faces = ((0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4),
                 (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5))
        stone("Borda seca " + side, vertices, faces)
        stone("Piso seco " + side, ((x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0)), ((0, 1, 2, 3),))


def sea_pose(route, age, settle, recess):
    source = Vector(route["source"])
    landing = Vector(route["landing"])
    axis = Vector(route["spin_axis"])
    final = Quaternion(route["final_spin"])
    duration = route["duration"]
    rest_end = duration + settle + route["rest"]
    if age < duration:
        t = age / duration
        at = source.lerp(landing, t)
        at.z += 4 * route["height"] * t * (1 - t)
        at.y += math.sin(math.pi * t) * axis.y * .34
        mix = min(1, max(0, (t - .81) / .19))
        rotation = Quaternion(axis, route["spin_start"] + t * route["spin_travel"]).slerp(final, mix * mix * (3 - 2 * mix))
        return at, rotation, True
    if age < duration + settle:
        t = (age - duration) / settle
        landing.z += abs(math.sin(math.tau * t)) * (1 - t) * .078
        turn = Quaternion(axis, math.sin(math.tau * t) * (1 - t) * .24)
        return landing, turn @ final, True
    if age < rest_end + recess:
        t = max(0, (age - rest_end) / recess)
        landing.z -= t * t * (3 - 2 * t) * .18
        return landing, final, True
    return source, final, False


def sea_glaze():
    # Gold range, emission and roughness from sea_coin.gdshader.
    mat = bpy.data.materials.new("Reflexo das moedas do oceano")
    mat.diffuse_color = (.73, .34, .06, 1)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    surface = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    surface.inputs["Metallic"].default_value = .49
    surface.inputs["Roughness"].default_value = .28
    blend = nodes.new("ShaderNodeMixRGB")
    blend.inputs[1].default_value = mat.diffuse_color
    blend.inputs[2].default_value = (1, .8, .29, 1)
    geometry = nodes.new("ShaderNodeNewGeometry")
    inputs = []
    for output, kind in (("Normal", "NORMAL"), ("Incoming", "VECTOR")):
        transform = nodes.new("ShaderNodeVectorTransform")
        transform.vector_type = kind
        transform.convert_from = "WORLD"
        transform.convert_to = "CAMERA"
        links.new(geometry.outputs[output], transform.inputs["Vector"])
        inputs.append(transform.outputs["Vector"])
    bias = nodes.new("ShaderNodeVectorMath")
    bias.operation = "ADD"
    bias.inputs[1].default_value = (-.46, .68, .30)
    links.new(inputs[1], bias.inputs[0])
    direction = nodes.new("ShaderNodeVectorMath")
    direction.operation = "NORMALIZE"
    links.new(bias.outputs[0], direction.inputs[0])
    dot = nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    links.new(inputs[0], dot.inputs[0])
    links.new(direction.outputs[0], dot.inputs[1])
    absolute = nodes.new("ShaderNodeMath")
    absolute.operation = "ABSOLUTE"
    links.new(dot.outputs["Value"], absolute.inputs[0])
    for target, low, high in ((blend.inputs[0], 0, 1), (surface.inputs["Emission Strength"], .42, .89)):
        ramp = nodes.new("ShaderNodeMapRange")
        ramp.interpolation_type = "SMOOTHSTEP"
        for field, value in (("From Min", .26), ("From Max", .87), ("To Min", low), ("To Max", high)):
            ramp.inputs[field].default_value = value
        links.new(absolute.outputs[0], ramp.inputs["Value"])
        links.new(ramp.outputs[0], target)
    links.new(blend.outputs[0], surface.inputs["Base Color"])
    links.new(blend.outputs[0], surface.inputs["Emission Color"])
    return mat


def sea_coins(scene, objects, data, c, reference, stretch):
    def serial(name):
        coast, index = name.split(".")[0].split()[-2:]
        return int(coast), int(index.split("_")[0])
    routes = {serial(route["id"]): route for route in data["routes"]}
    speed = c.velocidade_visual / reference.velocidade_visual
    scene.frame_end = max(2, math.ceil(max(route["period"] for route in routes.values()) * scene.render.fps / speed))
    glaze = sea_glaze()
    for obj in objects:
        route = routes[serial(obj.name)]
        centered_coin(obj)
        obj.data.materials.clear()
        obj.data.materials.append(glaze)
        obj["dry_landing"] = list(stretch @ Vector(route["landing"]))
        for tick in range(scene.frame_end + 1):
            seconds = tick / scene.render.fps * speed
            age = (route["phase"] + obj["cycle_shift"] * route["period"] + seconds) % route["period"]
            pos, rot, visible = sea_pose(route, age, data["settle"], data["recess"])
            size = route["scale"] * c.escala_moedas / reference.escala_moedas if visible else 0
            key(obj, tick + 1, stretch @ pos, size, rot)
        smooth_keys(obj)


def assign_flow(objects, scene, flow_material, c, scene_bounds, axis):
    low, high = scene_bounds
    cache = {}
    for obj in objects:
        uv = obj.data.uv_layers.get("Course") or obj.data.uv_layers.new(name="Course")
        cross = 1 if axis == 0 else 0
        for i, loop in enumerate(obj.data.loops):
            co = obj.matrix_world @ obj.data.vertices[loop.vertex_index].co
            uv.uv[i].vector = ((co[cross] - low[cross]) / max(high[cross] - low[cross], .001),
                               (co[axis] - low[axis]) / max(high[axis] - low[axis], .001))
        for i, mat in enumerate(obj.data.materials):
            if mat not in cache:
                cache[mat] = flow_material(mat, c, scene)
            obj.data.materials[i] = cache[mat]
        obj["fluid_surface"] = True
        for polygon in obj.data.polygons:
            polygon.use_smooth = True


def sea_swell(obj, scene, c, reference):
    obj.shape_key_add(name="Malha autoral")
    roll = obj.shape_key_add(name="Crista deslocada")
    rise = obj.shape_key_add(name="Elevação alternada")
    speed = math.tau * c.direcao / scene.frame_end
    height = (.10 if obj.name.startswith("Far gold crest") else .28) * c.amplitude / reference.amplitude
    height *= 1 - c.solidificacao
    for i, v in enumerate(obj.data.vertices):
        x, y, _ = obj.matrix_world @ v.co
        phase = abs(x) * .84 - y * .52
        roll.data[i].co.z += height * math.sin(phase)
        rise.data[i].co.z += height * math.cos(phase)
    for block, expression in ((roll, f"cos((frame - 1) * {speed!r}) - 1"),
                              (rise, f"sin((frame - 1) * {speed!r})")):
        block.slider_min = -2.0
        block.driver_add("value").driver.expression = expression


def aim(camera, target):
    camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()


def camera_setup(scene, name, stretch):
    if name in NAMES[3:]:
        general = next(o for o in scene.objects if o.name.startswith("Coast and drowned towers"))
        eye = scene.camera
        if name == "Ondas":
            # Detail of the two near east crests, in the existing shore orientation.
            crest = matching(scene, ("Far gold crest 1 0",))[0]
            low, high = bounds([crest])
            target = (low + high) / 2
            general.location = eye.location + Vector((0, (high.y - low.y) / 2, high.z))
            aim(general, target)
            aim(eye, target)
        scene.camera = general
    else:
        eye = next(o for o in scene.objects if o.get("role") == "exploration")
        if name == "Reservatório invertido":
            low, high = bounds(matching(scene, ("Reservatório invertido",)))
            for camera in (scene.camera, eye):
                aim(camera, (low + high) / 2)
    eye["role"] = "exploration"
    for camera in (scene.camera, eye):
        forward = camera.rotation_euler.to_matrix() @ Vector((0, 0, -1))
        camera.location = stretch @ camera.location
        aim(camera, camera.location + stretch @ forward)


def build_presets(art, overrides, Controls, flow_material):
    sources = art.parent / "interacoes_estudo/Midas_Ponte_e_Fonte.blend"
    sea_file = art / "Sea_Of_Hoards.blend"
    routes = json.loads((art / "sea_coin_tracks.json").read_text(encoding="utf-8"))
    scenes = []
    for name in NAMES:
        sea = name in NAMES[3:]
        current = name == "Corrente monetária"
        source = "Ponte" if current else "Fonte"
        requested = overrides.get(name, {})
        state = requested.get("solidificacao", 0)
        if not 0 <= state <= 1:
            raise ValueError("Solidification must be between 0 and 1")
        stage = round(5 * state)
        scene = load_scene(sea_file, "D03 · Drowned horizon") if sea else load_scene(sources, f"{source} {stage + 1} ·")
        scene.name = name
        bpy.context.window.scene = scene
        fields = matching(scene, SEA_FIELDS if sea else CURRENT_FIELDS if current else FOUNTAIN_FIELDS)
        coins = matching(scene, COIN_NAMES)
        low, high = bounds(fields)
        span = high - low
        ref = Controls(densidade=len(coins), largura=span.y if current else span.x,
                       comprimento=span.x if current else span.y, altura=span.z, solidificacao=0)
        c = replace(ref, **requested)
        c.validate()
        count = min(100, round(c.densidade * c.proporcao_moedas / ref.proporcao_moedas))
        copy_coins = select_coins(scene, coins, count if state < 1 else 0)
        x = c.comprimento / ref.comprimento if current else c.largura / ref.largura
        y = c.largura / ref.largura if current else c.comprimento / ref.comprimento
        stretch = Matrix.Diagonal(Vector((x, y, c.altura / ref.altura)))
        if sea:
            stone = matching(scene, ("Drowned horizon tower",))[0].data.materials[0]
            dry_lips(scene, routes, stone)
            sea_coins(scene, copy_coins, routes, c, ref, stretch)
        else:
            source_coins(scene, copy_coins, (low, high), c, ref, current, stretch)
        shading = replace(c, direcao=-c.direcao if sea else c.direcao, brilho=c.brilho * (1-state))
        assign_flow(fields, scene, flow_material, shading, (low, high), 1 if sea else 0 if current else 2)
        camera_setup(scene, name, stretch)
        for obj in matching(scene, ("",)):
            if obj.get("fluid_coin"):
                continue
            obj.matrix_world = stretch.to_4x4() @ obj.matrix_world
            if obj.get("fluid_surface"):
                for vertex in obj.data.vertices:
                    vertex.co.z += (c.amplitude-ref.amplitude) * math.sin(vertex.co.y * .52)
                    vertex.co.x += (c.turbulencia-ref.turbulencia) * math.sin(vertex.co.z * 1.38 + vertex.co.y * .41)
        if sea:
            for obj in fields:
                sea_swell(obj, scene, c, ref)
        for label, value in vars(c).items():
            scene[label] = value
        scene["Fluido monetário"] = "§12.3 · " + name
        scene["Fluido fonte"] = (sea_file if sea else sources).name
        scene.frame_set(round(scene.frame_end / 3))
        scenes.append(scene)
    return scenes
