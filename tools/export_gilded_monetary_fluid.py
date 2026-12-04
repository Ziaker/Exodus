"""Export the nine authored Blender studies as animated Godot source assets."""

import argparse
import json
import math
from pathlib import Path
import runpy
import struct
import sys

import bpy


ROOT = Path(__file__).resolve().parents[1]
CRUST = runpy.run_path(str(ROOT / "tools/model_gilded_landmarks.py"))["crust"]
NAMES = {
    "Cascata de moedas": "cascata", "Redemoinho": "redemoinho",
    "Rio parcialmente solidificado": "rio", "Túnel de ondas suspensas": "tunel",
    "Fonte ascendente": "fonte", "Reservatório invertido": "reservatorio",
    "Corrente monetária": "corrente", "Ondas": "ondas", "Oceano de moedas": "oceano",
}
MARINE = {"ondas", "oceano"}
STRUCTURE = ("Crosta mineral", "Contraforte de pedra", "Boca do vertedouro", "Veio do fluxo",
             "Bacia aberta", "Borda metálica", "Reservatório invertido", "Boca em bronze",
             "Borda seca", "Piso seco", "Drowned horizon tower")


def selected_objects(scene):
    for obj in scene.objects:
        if obj.type != "MESH":
            continue
        name = obj.name
        if obj.get("fluid_coin") or name.startswith("Moeda instanciada"):
            yield obj, "coin"
        elif obj.get("fluid_surface") or name.startswith("Superfície de metal corrente"):
            yield obj, "flow"
        elif name.startswith(STRUCTURE):
            yield obj, "stone"


def mineral_projection(obj):
    if obj.data.uv_layers:
        return
    layer = obj.data.uv_layers.new(name="Mineral projection")
    for loop in obj.data.loops:
        x, y, z = obj.data.vertices[loop.vertex_index].co
        layer.uv[loop.index].vector = (x * .90 + z * .27, y * 1.14 + z * .76)


def keep_transform_invertible(obj):
    # An invisible coin still needs a nonsingular transform for Godot's glTF reader.
    minimum = 0.00001
    action = obj.animation_data.action
    curves = action.layers[0].strips[0].channelbags[0].fcurves
    for curve in curves:
        if curve.data_path != "scale":
            continue
        for key in curve.keyframe_points:
            key.co.y = max(minimum, key.co.y)
        curve.update()
    obj.scale = [max(minimum, value) for value in obj.scale]


def export_material(source):
    result = source.copy()
    if not result.use_nodes:
        return result
    shader = next(n for n in result.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    if shader.inputs["Base Color"].is_linked:
        link = shader.inputs["Base Color"].links[0]
        if link.from_node.type != "TEX_IMAGE":
            result.node_tree.links.remove(link)
            CRUST(result)
    for key in ("Emission Strength", "Emission Color", "Normal"):
        for link in tuple(shader.inputs[key].links):
            result.node_tree.links.remove(link)
    return result


def as_godot(vector):
    return [vector.x, vector.z, -vector.y]


def camera_spec(scene):
    cameras = {}
    eye = next(obj for obj in scene.objects if obj.get("role") == "exploration")
    for key, camera in (("general", scene.camera), ("exploration", eye)):
        basis = camera.matrix_world.to_3x3()
        aspect = scene.render.resolution_x / scene.render.resolution_y
        angle = 2 * math.atan(math.tan(camera.data.angle_x / 2) / aspect)
        cameras[key] = {"eye": as_godot(camera.matrix_world.translation),
                        "forward": as_godot(-basis.col[2]), "fov": math.degrees(angle),
                        "near": camera.data.clip_start, "far": camera.data.clip_end}
    return cameras


def light_spec(scene):
    lights = [obj for obj in scene.objects if obj.type == "LIGHT"]
    power = sum(light.data.energy for light in lights)
    return [{"position": as_godot(light.matrix_world.translation),
             "forward": as_godot(-light.matrix_world.to_3x3().col[2]),
             "color": list(light.data.color), "sun": light.data.type == "SUN",
             "share": light.data.energy / power} for light in lights] if power else []


def world_spec(scene):
    background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    return {"color": list(background.inputs["Color"].default_value),
            "strength": background.inputs["Strength"].default_value}


def read_glb(path):
    data = path.read_bytes()
    assert data[:4] == b"glTF"
    length, kind = struct.unpack_from("<I4s", data, 12)
    assert kind == b"JSON"
    return json.loads(data[20:20 + length])


def export_scene(scene, key, output, materials):
    bpy.context.window.scene = scene
    cameras = camera_spec(scene)
    lights = light_spec(scene)
    selection = list(selected_objects(scene))
    assert selection, scene.name
    bpy.ops.object.select_all(action="DESELECT")
    mesh_roles = {}
    for index, (obj, role) in enumerate(selection):
        obj.name = f"D03_{key}_{role}_{index:03d}"
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        for modifier in list(obj.modifiers):
            if obj.data.shape_keys is not None:
                raise ValueError(f"Unapplied modifier would affect a morph in {obj.name}")
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        course = obj.data.uv_layers.find("Course")
        if role == "coin":
            keep_transform_invertible(obj)
        mineral_projection(obj)
        palette = [list(source.diffuse_color) if source is not None else [1, 1, 1, 1]
                   for source in obj.data.materials]
        for i, source in enumerate(obj.data.materials):
            if source is None:
                continue
            if source not in materials:
                converted = export_material(source)
                materials[source] = converted
                materials[converted] = converted
            obj.data.materials[i] = materials[source]
        mesh_roles[obj.name] = {"kind": role, "course_uv": course, "palette": palette}
        if obj.get("dry_landing") is not None:
            x, y, z = obj["dry_landing"]
            mesh_roles[obj.name]["landing"] = [x, z, -y]
    Path(output).mkdir(parents=True, exist_ok=True)
    path = output / (key + ".glb")
    bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, use_active_scene=True,
                              export_format="GLB", export_animations=True, export_animation_mode="SCENE",
                              export_anim_scene_split_object=False,
                              export_apply=False, export_morph=True, export_morph_animation=True,
                              export_anim_slide_to_zero=True, export_morph_reset_sk_data=True)
    data = read_glb(path)
    counts = [sum(data["accessors"][p["attributes"]["POSITION"]]["count"] for p in m["primitives"])
              for m in data["meshes"]]
    vertices = sum(counts[n["mesh"]] for n in data["nodes"] if "mesh" in n)
    channels = [channel["target"]["path"] for anim in data["animations"] for channel in anim["channels"]]
    assert "translation" in channels and "scale" in channels and len(data["animations"]) == 1, path
    assert key not in MARINE or "weights" in channels, f"Lost the animated waves in {key}"
    assert vertices <= 3000, f"{key} exported {vertices} vertices"
    for node in data["nodes"]:
        if "mesh" not in node:
            continue
        role = mesh_roles[node["name"]]
        for primitive in data["meshes"][node["mesh"]]["primitives"]:
            attrs = primitive["attributes"]
            assert "NORMAL" in attrs, node["name"]
            if role["kind"] == "flow":
                assert f"TEXCOORD_{role['course_uv']}" in attrs, node["name"]
    print(f"FLUID EXPORT | {key} | {vertices} vertices | {len(channels)} animation channels", flush=True)
    return {"asset": key, "name": scene.name, "vertices": vertices, "meshes": mesh_roles,
            "cameras": cameras, "lights": lights, "world": world_spec(scene),
            "marine": key in MARINE, "motion_channels": len(channels),
            "glow": scene["brilho"] * (1 - scene["solidificacao"] if scene.get("Fluido fonte") else 1),
            "grain": scene["comprimento"] / scene["escala_moedas"],
            "turbulence": scene["turbulencia"] / (scene["escala_moedas"] + scene["turbulencia"]),
            "direction": -scene["direcao"] if key in MARINE else scene["direcao"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    output = args.output.resolve()
    materials = {}
    manifest = [export_scene(bpy.data.scenes[name], key, output, materials) for name, key in NAMES.items()]
    (output / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
