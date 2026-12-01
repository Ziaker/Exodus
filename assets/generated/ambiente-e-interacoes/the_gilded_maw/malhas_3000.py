"""Reduce the saved D03 studies and verify the actual evaluated vertex budget."""

import json
import sys
from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parent
OUTPUT = ROOT / "malhas_3000"
LIMIT = 3000
SCENES = ("A", "B", "C", "D")

# Each tube consists of longitudinal rows of ten vertices in the master file.
# Two numbers control sampling along the curve and around its cross-section.
TUBES = {
    "Nested seal ring": {"C": (25, 6), "D": (17, 4)},
    "Fossilized jaw rail": {"C": (14, 6), "D": (9, 4)},
    "Suspended mineral linkage": {"C": (10, 5), "D": (5, 4)},
    "Gold vein": {"C": (10, 5)},
    "Inverted fountain jet": {"B": (11, 5), "D": (7, 4)},
    "Petrified wave crest": {"B": (11, 4)},
}
SURFACES = {
    "Fused monetary bed": ((34, 28), {"B": (12, 10), "D": (9, 7)}),
    "Flooded horizon": ((65, 48), {"B": (15, 11)}),
}
COINS_PER_FIELD = {"B": 45, "D": 16}
COIN_VERTICES = {"B": 10, "D": 7}


def study_id(scene):
    return scene.name.split(" ", 1)[0]


def kinds(scene):
    return [
        obj for obj in scene.objects
        if obj.type == "MESH" and not obj.hide_render
    ]


def label(obj):
    return obj.name.split(".", 1)[0]


def indices(original, target):
    assert 2 <= target <= original, (original, target)
    return [round(i * (original - 1) / (target - 1)) for i in range(target)]


def replace_mesh(obj, verts, faces, smooth=False):
    old_mesh = obj.data
    new_mesh = bpy.data.meshes.new(old_mesh.name + " low")
    new_mesh.from_pydata(verts, [], faces)
    new_mesh.update()
    for mat in old_mesh.materials:
        new_mesh.materials.append(mat)
    if smooth:
        for face in new_mesh.polygons:
            face.use_smooth = len(face.vertices) == 4
    obj.data = new_mesh
    if not old_mesh.users:
        bpy.data.meshes.remove(old_mesh)


def simplify_tube(obj, samples, sides):
    original_sides = 10
    original_rows, remainder = divmod(len(obj.data.vertices), original_sides)
    assert not remainder and original_rows >= 2, obj.name
    ring = label(obj) == "Nested seal ring"
    if ring:
        # The master duplicates the first row at the end of each ring.
        rows = [round(row * (original_rows - 1) / samples) for row in range(samples)]
    else:
        rows = indices(original_rows, min(samples, original_rows))
    # Keep the original radius and local tube frames at the selected rows.
    cross_section = [round(side * original_sides / sides) for side in range(sides)]
    verts = [
        obj.data.vertices[row * original_sides + side].co.copy()
        for row in rows for side in cross_section
    ]
    faces = []
    steps = len(rows) if ring else len(rows) - 1
    for row in range(steps):
        start = row * sides
        next_start = ((row + 1) % len(rows)) * sides
        for side in range(sides):
            after = (side + 1) % sides
            faces.append((start + side, start + after, next_start + after, next_start + side))
    if not ring:
        faces.append(tuple(reversed(range(sides))))
        faces.append(tuple(range(len(verts) - sides, len(verts))))
    replace_mesh(obj, verts, faces, smooth=True)


def simplify_surface(obj, original, target):
    columns, rows = original
    width, height = target
    assert len(obj.data.vertices) == columns * rows, obj.name
    verts = [
        obj.data.vertices[row * columns + column].co.copy()
        for row in indices(rows, height) for column in indices(columns, width)
    ]
    faces = []
    for row in range(height - 1):
        for column in range(width - 1):
            i = row * width + column
            faces.append((i, i + 1, i + width + 1, i + width))
    replace_mesh(obj, verts, faces, smooth=True)
    obj.data.materials[0] = monetary_bed_material(obj.data.materials[0])


def monetary_bed_material(base):
    """Retain the surface shimmer of the dense hoard as shader relief."""
    name = "D03 low - Monetary sediment"
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    mat = base.copy()
    mat.name = name
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    coords = next(node for node in nodes if node.type == "TEX_COORD")
    shader = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    voronoi = nodes.new("ShaderNodeTexVoronoi")
    voronoi.inputs["Scale"].default_value = 5.5
    links.new(coords.outputs["Object"], voronoi.inputs["Vector"])
    imprint = nodes.new("ShaderNodeValToRGB")
    imprint.color_ramp.elements[0].position = .24
    imprint.color_ramp.elements[0].color = (1, 1, 1, 1)
    imprint.color_ramp.elements[1].position = .29
    imprint.color_ramp.elements[1].color = (0, 0, 0, 1)
    links.new(voronoi.outputs["Distance"], imprint.inputs["Fac"])
    clusters = nodes.new("ShaderNodeTexNoise")
    clusters.inputs["Scale"].default_value = .63
    links.new(coords.outputs["Object"], clusters.inputs["Vector"])
    threshold = nodes.new("ShaderNodeMath")
    threshold.operation = "GREATER_THAN"
    threshold.inputs[1].default_value = .46
    links.new(clusters.outputs["Fac"], threshold.inputs[0])
    mask = nodes.new("ShaderNodeMath")
    mask.operation = "MULTIPLY"
    links.new(imprint.outputs["Color"], mask.inputs[0])
    links.new(threshold.outputs[0], mask.inputs[1])
    glaze = nodes.new("ShaderNodeMixRGB")
    links.new(mask.outputs[0], glaze.inputs["Fac"])
    links.new(shader.inputs["Base Color"].links[0].from_socket, glaze.inputs[1])
    glaze.inputs[2].default_value = (.55, .40, .15, 1)
    links.new(glaze.outputs[0], shader.inputs["Base Color"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = .045
    bump.inputs["Strength"].default_value = .38
    links.new(mask.outputs[0], bump.inputs["Height"])
    links.new(shader.inputs["Normal"].links[0].from_socket, bump.inputs["Normal"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    return mat


def simplify_coins(obj, study):
    count = COINS_PER_FIELD[study]
    verts = [obj.data.vertices[i].co.copy() for i in indices(len(obj.data.vertices), count)]
    replace_mesh(obj, verts, [])
    tree = next(mod.node_group for mod in obj.modifiers if mod.type == "NODES")
    cylinder = next(node for node in tree.nodes if node.bl_idname == "GeometryNodeMeshCylinder")
    if study == "B":
        cylinder.inputs["Vertices"].default_value = COIN_VERTICES[study] // 2
        return
    # The arena reads these as distant coin faces, so reserve depth for the
    # architecture and use two-sided, filled disks for the currency.
    radius = cylinder.inputs["Radius"].links[0].from_socket
    material_input = cylinder.outputs["Mesh"].links[0].to_socket
    disk = tree.nodes.new("GeometryNodeMeshCircle")
    disk.fill_type = "NGON"
    disk.inputs["Vertices"].default_value = COIN_VERTICES[study]
    tree.nodes.remove(cylinder)
    tree.links.new(radius, disk.inputs["Radius"])
    tree.links.new(disk.outputs["Mesh"], material_input)


def simplify(scene):
    study = study_id(scene)
    for obj in kinds(scene):
        name = label(obj)
        for modifier in tuple(obj.modifiers):
            if modifier.type == "BEVEL":
                if (study == "A" and name == "Distant fossil skyline") or (study == "C" and name == "Mineral tooth"):
                    modifier.segments = 1
                elif study != "A":
                    obj.modifiers.remove(modifier)
        if name in TUBES:
            simplify_tube(obj, *TUBES[name][study])
        elif name in SURFACES:
            original, target = SURFACES[name]
            simplify_surface(obj, original, target[study])
        elif name == "Coin instances":
            simplify_coins(obj, study)
    scene["vertex_limit"] = LIMIT


def measure(scene):
    """Evaluate all meshes and temporarily realize coin instances to count each one."""
    bpy.context.window.scene = scene
    meshes = kinds(scene)
    coins = [obj for obj in meshes if label(obj) == "Coin instances"]
    depsgraph = bpy.context.evaluated_depsgraph_get()
    solid_count = sum(len(obj.evaluated_get(depsgraph).data.vertices) for obj in meshes if obj not in coins)
    links = []
    try:
        for obj in coins:
            tree = next(mod.node_group for mod in obj.modifiers if mod.type == "NODES")
            outlet = next(node for node in tree.nodes if node.type == "GROUP_OUTPUT")
            link = outlet.inputs["Geometry"].links[0]
            source, target = link.from_socket, link.to_socket
            tree.links.remove(link)
            realize = tree.nodes.new("GeometryNodeRealizeInstances")
            tree.links.new(source, realize.inputs["Geometry"])
            tree.links.new(realize.outputs["Geometry"], target)
            links.append((tree, realize, source, target))
        depsgraph = bpy.context.evaluated_depsgraph_get()
        coin_count = sum(len(obj.evaluated_get(depsgraph).data.vertices) for obj in coins)
    finally:
        for tree, realize, source, target in links:
            tree.nodes.remove(realize)
            tree.links.new(source, target)
    assert coin_count == sum(len(obj.data.vertices) * COIN_VERTICES[study_id(scene)] for obj in coins)
    return {"scene": study_id(scene), "solid": solid_count, "coins": coin_count,
            "total": solid_count + coin_count}


def capture(scenes):
    dest = OUTPUT / "capturas"
    dest.mkdir(exist_ok=True)
    for scene in scenes:
        original = scene.camera
        views = ("POV", "Top", "Midas") if study_id(scene) == "C" else ("POV", "Top")
        for view in views:
            scene.camera = next(obj for obj in scene.objects if obj.type == "CAMERA" and label(obj) == view)
            scene.render.filepath = str(dest / f"{study_id(scene)}_{view.lower()}.png")
            bpy.ops.render.render(write_still=True, scene=scene.name)
        scene.camera = original


def main():
    scenes = sorted(bpy.data.scenes, key=study_id)
    assert tuple(map(study_id, scenes)) == SCENES
    verify = "--verify" in sys.argv
    if verify:
        assert all(scene.get("vertex_limit") == LIMIT for scene in scenes)
    else:
        for scene in scenes:
            simplify(scene)
    counts = [measure(scene) for scene in scenes]
    print("D03_VERTEX_AUDIT " + json.dumps(counts), flush=True)
    assert all(row["total"] <= LIMIT for row in counts), counts
    if verify:
        assert all(scene["evaluated_vertices"] == row["total"] for scene, row in zip(scenes, counts))
        return
    for scene, row in zip(scenes, counts):
        scene["evaluated_vertices"] = row["total"]
    bpy.context.window.scene = scenes[-1]
    OUTPUT.mkdir(exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT / "The_Gilded_Maw_3000.blend"), copy=True)
    if "--capture" in sys.argv:
        capture(scenes)


if __name__ == "__main__":
    main()
