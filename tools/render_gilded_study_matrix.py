"""Render the §28 views from the current lightweight Blender study file."""

import importlib.util
import json
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw"
OUT = ROOT / "captures/gilded_study_matrix"
CODE = "ABCD"
COMPARISON_CAMERA = {"A": "Overall", "B": "Detail", "C": "Detail", "D": "Overall"}


def load_mesh_audit():
    spec = importlib.util.spec_from_file_location("gilded_mesh_audit", ART / "malhas_3000.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def label(object_):
    return object_.name.split(".")[0]


def select_camera(scene, name):
    scene.camera = next(object_ for object_ in scene.objects
                        if object_.type == "CAMERA" and label(object_) == name)


def render(scene, name):
    scene.render.filepath = str(OUT / f"{scene.name[0]}_{name}.png")
    bpy.ops.render.render(write_still=True, scene=scene.name)
    print(f"MATRIX_FRAME {scene.name[0]} {name}", flush=True)


def make_wire_material():
    material = bpy.data.materials.new("Matrix wireframe")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    wire = nodes.new("ShaderNodeWireframe")
    wire.use_pixel_size = True
    wire.inputs["Size"].default_value = 0.53
    ink = nodes.new("ShaderNodeValToRGB")
    ink.color_ramp.elements[0].color = (0.022, 0.018, 0.015, 1)
    ink.color_ramp.elements[1].color = (0.64, 0.43, 0.19, 1)
    light = nodes.new("ShaderNodeEmission")
    output = next(node for node in nodes if node.type == "OUTPUT_MATERIAL")
    links.new(wire.outputs["Fac"], ink.inputs["Fac"])
    links.new(ink.outputs["Color"], light.inputs["Color"])
    links.new(light.outputs[0], output.inputs["Surface"])
    return material


def shade_clay(scene):
    scene.render.engine = "BLENDER_WORKBENCH"
    shading = scene.display.shading
    shading.light = "STUDIO"
    shading.color_type = "SINGLE"
    shading.single_color = (0.61, 0.59, 0.56)
    shading.show_shadows = True
    shading.show_cavity = True


def isolate_assemblies(scene):
    ground = scene.collection.children[f"{scene.name} | Ground and horizons"]
    saved = [(object_, object_.hide_render) for object_ in ground.objects]
    try:
        for object_, _ in saved:
            object_.hide_render = label(object_) != "Black mineral shelf"
        render(scene, "procedural")
    finally:
        for object_, hidden in saved:
            object_.hide_render = hidden


def adjust_parameter(scene, code):
    objects = [object_ for object_ in scene.objects if object_.type == "MESH"]
    changed = 0
    for object_ in objects:
        name = label(object_)
        if code == "A" and name == "Displaced slab":
            level = round((object_.location.z - 1.4) / 1.95)
            object_.location.x += (1 if level % 2 else -1) * 2.2
        elif code == "B" and name == "Coin instances":
            group = next(mod.node_group for mod in object_.modifiers if mod.type == "NODES")
            cylinder = next(node for node in group.nodes if node.bl_idname == "GeometryNodeMeshCylinder")
            radius = cylinder.inputs["Radius"]
            group.links.remove(radius.links[0])
            radius.default_value = 0.23
        elif code == "C" and (name == "Black seal on mineral tooth"
                              or (name == "Mineral tooth" and object_.location.z > 4.0)):
            object_.location.z += 1.8
        elif code == "D" and name in {"Displaced slab", "Doubled buttress", "Detached transom",
                                     "Suspended ingot"}:
            object_.location.z *= 0.72
            object_.scale.z *= 0.72
        else:
            continue
        changed += 1
    return changed


def render_comparison(scene, code, audit, before):
    camera = COMPARISON_CAMERA[code]
    select_camera(scene, camera)
    if code == "B":
        # The fountain detail aims up. The radius study needs to see the
        # instance field at the bed of the channel.
        aim_camera(scene.camera, (-6.8, 3.5, 2.1), (-5.9, 10.6, -0.15), 32)
        camera = "Channel bed"
    elif code == "C":
        aim_camera(scene.camera, (-4, 6, 3.3), (-2, 17.5, 7.25), 29)
        camera = "Upper jaw"
    render(scene, "parameter_base")
    changed = adjust_parameter(scene, code)
    after = audit.measure(scene)
    if changed == 0 or before != after:
        raise ValueError((code, changed, before, after))
    render(scene, "parameter_variant")
    return {"scene": code, "baseline": before, "variation": after,
            "changed_objects": changed, "comparison_camera": camera}


def aim_camera(camera, location, target, lens):
    camera.location = location
    direction = Vector(target) - camera.location
    camera.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = lens


def main():
    expected_file = ART / "malhas_3000/The_Gilded_Maw_3000.blend"
    if Path(bpy.data.filepath).resolve() != expected_file.resolve():
        raise ValueError(f"Open {expected_file.name} before running this script")
    scenes = {scene.name[0]: scene for scene in bpy.data.scenes}
    if set(scenes) != set(CODE):
        raise ValueError(f"Expected four study scenes, got {sorted(scenes)}")
    OUT.mkdir(parents=True, exist_ok=True)
    wire = make_wire_material()
    audit = load_mesh_audit()
    rows = []

    for code in CODE:
        scene = scenes[code]
        bpy.context.window.scene = scene
        before = audit.measure(scene)
        if before["total"] != scene["evaluated_vertices"] or before["total"] > audit.LIMIT:
            raise ValueError(before)
        scene.render.use_compositing = False
        scene.render.use_sequencer = False
        for camera, view in (("POV", "raw"), ("Overall", "overall"), ("Detail", "detail")):
            select_camera(scene, camera)
            render(scene, view)
        select_camera(scene, "Overall")
        engine = scene.render.engine
        shade_clay(scene)
        render(scene, "clay")
        scene.render.engine = engine
        layer = scene.view_layers[0]
        layer.material_override = wire
        render(scene, "wire")
        layer.material_override = None
        isolate_assemblies(scene)

        rows.append(render_comparison(scene, code, audit, before))

    (OUT / "blender_audit.json").write_text(json.dumps(rows, indent=2), encoding="utf-8")
    print(f"MATRIX_DONE {len(rows)} scenes", flush=True)


if __name__ == "__main__":
    main()
