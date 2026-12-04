"""Export the existing 3D battle study with UVs and baked surface materials."""

import argparse
import json
import math
from pathlib import Path
import runpy
import sys

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
SOURCE = "Mandíbula · ambiente"
LIMIT = 3000
COORDINATES = "Coordinates in the authored object"
ATLAS_SIZE = 512
GLB_JSON = runpy.run_path(str(ROOT / "tools/audit_gilded_maw_assets.py"))["glb_json"]


def object_geometry(obj, transform):
    mesh = obj.to_mesh()
    try:
        coordinates = [tuple(vertex.co) for vertex in mesh.vertices]
        return {
            "world": [tuple(transform @ vertex.co) for vertex in mesh.vertices],
            "coordinates": coordinates,
            "faces": [tuple(face.vertices) for face in mesh.polygons],
            "smooth": [face.use_smooth for face in mesh.polygons],
            "materials": [mesh.materials[face.material_index].original for face in mesh.polygons],
            "loops": len(mesh.loops),
        }
    finally:
        obj.to_mesh_clear()


def groups(scene):
    bpy.context.window.scene = scene
    graph = bpy.context.evaluated_depsgraph_get()
    placement = {obj.name: collection.name for collection in scene.collection.children for obj in collection.objects}
    parts = {}
    for instance in graph.object_instances:
        obj = instance.object
        if obj.type != "MESH":
            continue
        owner = (instance.parent if instance.is_instance else obj).original
        category = placement.get(owner.name)
        if category is None or owner.hide_render:
            continue
        geometry = object_geometry(obj, instance.matrix_world)
        if geometry["faces"]:
            parts.setdefault(category, []).append(geometry)

    for category, items in parts.items():
        current = []
        loops = 0
        for item in items:
            assert 0 < item["loops"] <= LIMIT
            if current and loops + item["loops"] > LIMIT:
                yield category, current
                current, loops = [], 0
            current.append(item)
            loops += item["loops"]
        if current:
            yield category, current


def join_geometry(name, pieces, scene, atlas_size):
    world, coordinates, faces, smooth, faces_materials = [], [], [], [], []
    for piece in pieces:
        begin = len(world)
        faces.extend(tuple(index + begin for index in face) for face in piece["faces"])
        world.extend(piece["world"])
        coordinates.extend(piece["coordinates"])
        smooth.extend(piece["smooth"])
        faces_materials.extend(piece["materials"])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(world, (), faces)
    mesh.update()
    attribute = mesh.attributes.new(COORDINATES, "FLOAT_VECTOR", "POINT")
    attribute.data.foreach_set("vector", [coordinate for vertex in coordinates for coordinate in vertex])
    materials = {}
    for face, source, shade in zip(mesh.polygons, faces_materials, smooth, strict=True):
        if source not in materials:
            materials[source] = len(mesh.materials)
            mesh.materials.append(source.copy())
        face.material_index = materials[source]
        face.use_smooth = shade
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=4 / atlas_size)
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


def image_node(tree, image):
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    tree.nodes.active = node
    return node


def bake_materials(obj, scene, atlas_size):
    # Work with copied materials. The 3D coordinate attribute preserves each
    # original mesh's local noise coordinates even after merging the drawables.
    albedo = bpy.data.images.new(obj.name + " · cor", atlas_size, atlas_size)
    normals = bpy.data.images.new(obj.name + " · relevo", atlas_size, atlas_size)
    normals.colorspace_settings.name = "Non-Color"
    materials = []
    for material in obj.data.materials:
        tree = material.node_tree
        principled = next(node for node in tree.nodes if node.type == "BSDF_PRINCIPLED")
        output = next(node for node in tree.nodes if node.type == "OUTPUT_MATERIAL")
        position = next(node for node in tree.nodes if node.type == "TEX_COORD")
        attr = tree.nodes.new("ShaderNodeAttribute")
        attr.attribute_name = COORDINATES
        for link in list(position.outputs["Object"].links):
            tree.links.new(attr.outputs["Vector"], link.to_socket)
        materials.append((tree, principled, output))
        base = principled.inputs["Base Color"]
        emit = tree.nodes.new("ShaderNodeEmission")
        if base.is_linked:
            tree.links.new(base.links[0].from_socket, emit.inputs["Color"])
        else:
            emit.inputs["Color"].default_value = base.default_value
        tree.links.new(emit.outputs[0], output.inputs["Surface"])
        image_node(tree, albedo)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    assert "FINISHED" in bpy.ops.object.bake(type="EMIT", margin=4)
    for tree, principled, output in materials:
        tree.links.new(principled.outputs[0], output.inputs["Surface"])
        image_node(tree, normals)
    assert "FINISHED" in bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", margin=4)
    for tree, principled, output in materials:
        for node in list(tree.nodes):
            if node not in (principled, output):
                tree.nodes.remove(node)
        color = image_node(tree, albedo)
        relief = image_node(tree, normals)
        normal_map = tree.nodes.new("ShaderNodeNormalMap")
        tree.links.new(color.outputs["Color"], principled.inputs["Base Color"])
        tree.links.new(relief.outputs["Color"], normal_map.inputs["Color"])
        tree.links.new(normal_map.outputs["Normal"], principled.inputs["Normal"])
    for image in (albedo, normals):
        image.pack()


def inspect(path):
    glb = GLB_JSON(path)
    accessors = glb["accessors"]
    vertices = triangles = 0
    for mesh in glb["meshes"]:
        for primitive in mesh["primitives"]:
            attrs = primitive["attributes"]
            assert {"POSITION", "NORMAL", "TEXCOORD_0"} <= attrs.keys(), path
            assert primitive.get("mode", 4) == 4 and "material" in primitive, path
            vertices += accessors[attrs["POSITION"]]["count"]
            triangles += accessors[primitive["indices"]]["count"] // 3
    assert 0 < vertices <= LIMIT, (path.name, vertices)
    assert len(glb.get("images", ())) == 2 and all("bufferView" in image for image in glb["images"]), path
    print(f"D03 ARENA GLB | {path.name} | {vertices} vertices | {triangles} triangles", flush=True)
    return {"file": path.name, "vertices": vertices, "triangles": triangles,
            "surfaces": sum(len(mesh["primitives"]) for mesh in glb["meshes"])}


def stage_frame(scene):
    def y_up(vector):
        x, y, z = vector
        return (x, z, -y)

    camera = scene.camera
    lens = camera.data
    return {
        "size": [scene.render.resolution_x, scene.render.resolution_y],
        "camera": {
            "position": y_up(camera.matrix_world.translation),
            "forward": y_up(camera.matrix_world.to_quaternion() @ Vector((0, 0, -1))),
            "vertical_fov": math.degrees(2 * math.atan(lens.sensor_height / (2 * lens.lens))),
            "shift": [lens.shift_x, lens.shift_y],
            "near": lens.clip_start,
            "far": lens.clip_end,
        },
        "blender_lights": [{
            "name": obj.name, "type": obj.data.type, "position": y_up(obj.matrix_world.translation),
            "forward": y_up(obj.matrix_world.to_quaternion() @ Vector((0, 0, -1))),
            "color": list(obj.data.color), "energy": obj.data.energy,
        } for obj in scene.objects if obj.type == "LIGHT"],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--atlas-size", type=int, default=ATLAS_SIZE)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if args.atlas_size <= 8:
        parser.error("The texture atlas must be wider than its 4-pixel margins.")
    out = args.output.resolve()
    if not out.is_relative_to(ROOT):
        parser.error("Keep the stage exports inside the project.")
    out.mkdir(parents=True, exist_ok=True)
    source = bpy.data.scenes[SOURCE]
    chunks = list(groups(source))
    frame = stage_frame(source)
    assert len(chunks) > 1
    result = []
    for index, (category, mesh_parts) in enumerate(chunks, start=1):
        name = f"mandibula_{index:02d}"
        stage = bpy.data.scenes.new(name)
        bpy.context.window.scene = stage
        obj = join_geometry(name, mesh_parts, stage, args.atlas_size)
        bake_materials(obj, stage, args.atlas_size)
        path = out / (name + ".glb")
        assert "FINISHED" in bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB",
                                                      use_active_scene=True, export_animations=False)
        info = inspect(path)
        info["collection"] = category
        info["parts"] = len(mesh_parts)
        result.append(info)
        bpy.context.window.scene = source
        bpy.data.scenes.remove(stage)
    (out / "manifest.json").write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (out / "enquadramento.json").write_text(json.dumps(frame, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
