"""Frame the existing Mandible study for a Survival battle composition review."""

import argparse
from collections import deque
from pathlib import Path
import sys

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/generated/survival"
STUDY_SEED = 17106
ROOM = "Mandíbula · ambiente"
REVIEW = "Mandíbula · composição com figuras 2D"
# First wardens-only D3 formation recorded by audit_gilded_macca_curve.gd.
FORMATION = ("lakshmi", "orobas", "vritra")
# Nominal viewport and unscaled sprite box from playable_hud.gd.
SCREEN = (544, 416)
FIELD_LEFT, FIELD_WIDTH = 7, 530
SPRITE_WIDTH, SPRITE_HEIGHT = 156, 166
SPRITE_BOTTOM = 82 - 32 / 1.5 + 24 + 210 - 206 + SPRITE_HEIGHT
GAP = 10


def sprite_mask(character):
    source = bpy.data.images.load(str(ART / f"{character}.png"))
    width, height = source.size
    pixels = list(source.pixels)
    solid = {(x, y) for y in range(height) for x in range(width) if pixels[4 * (y * width + x) + 3] > 0}
    assert solid, character
    lo_x, hi_x = min(x for x, _ in solid), max(x for x, _ in solid)
    lo_y, hi_y = min(y for _, y in solid), max(y for _, y in solid)
    bounds = (hi_x - lo_x + 1, hi_y - lo_y + 1)
    # The HUD fills transparent holes that are inaccessible from the bounding image edge.
    candidates = {(x, y) for y in range(lo_y, hi_y + 1) for x in range(lo_x, hi_x + 1)} - solid
    outside = {p for p in candidates if p[0] in (lo_x, hi_x) or p[1] in (lo_y, hi_y)}
    pending = deque(outside)
    while pending:
        x, y = pending.popleft()
        for point in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if point in candidates and point not in outside:
                outside.add(point)
                pending.append(point)
    image = bpy.data.images.new(f"Silhueta 2D · {character}", *bounds, alpha=True)
    image.pixels = [value for y in range(lo_y, hi_y + 1) for x in range(lo_x, hi_x + 1)
                    for value in (0, 0, 0, float((x, y) not in outside))]
    image.pack()
    bpy.data.images.remove(source)
    return image


def sprite_plane(scene, index, character):
    image = sprite_mask(character)
    width, height = image.size
    column = (FIELD_WIDTH - GAP * (len(FORMATION) + 1)) // len(FORMATION)
    center = FIELD_LEFT + GAP + index * (column + GAP) + column / 2
    scale = min(SPRITE_WIDTH / width, SPRITE_HEIGHT / height)
    width, height = width * scale, height * scale
    frame = scene.camera.data.view_frame(scene=scene)
    depth = scene.camera.data.clip_start * 2
    ratio = depth / abs(frame[0].z)
    lo_x, hi_x = min(p.x for p in frame) * ratio, max(p.x for p in frame) * ratio
    lo_y, hi_y = min(p.y for p in frame) * ratio, max(p.y for p in frame) * ratio
    left, right = (lo_x + (hi_x - lo_x) * edge / SCREEN[0] for edge in (center - width / 2, center + width / 2))
    bottom, top = (hi_y - (hi_y - lo_y) * edge / SCREEN[1] for edge in (SPRITE_BOTTOM, SPRITE_BOTTOM - height))
    mesh = bpy.data.meshes.new(image.name)
    mesh.from_pydata([(left, bottom, -depth), (right, bottom, -depth),
                     (right, top, -depth), (left, top, -depth)], (), [(0, 1, 2, 3)])
    uv = mesh.uv_layers.new()
    for loop, point in zip(uv.data, ((0, 0), (1, 0), (1, 1), (0, 1)), strict=True):
        loop.uv = point
    material = bpy.data.materials.new(image.name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    alpha = nodes.new("ShaderNodeTexImage")
    alpha.image = image
    alpha.interpolation = "Closest"
    mix = nodes.new("ShaderNodeMixShader")
    clear = nodes.new("ShaderNodeBsdfTransparent")
    ink = nodes.new("ShaderNodeEmission")
    ink.inputs["Color"].default_value = (0, 0, 0, 1)
    links.new(alpha.outputs["Alpha"], mix.inputs[0])
    links.new(clear.outputs[0], mix.inputs[1])
    links.new(ink.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], output.inputs["Surface"])
    mesh.materials.append(material)
    obj = bpy.data.objects.new(image.name, mesh)
    obj.parent = scene.camera
    obj["revisao_2d"] = character
    obj.visible_shadow = False
    scene.collection.objects.link(obj)


def altar_floor(scene):
    slab = max((obj for obj in scene.objects if obj.name.startswith("Walkable ribbon")),
               key=lambda obj: obj.matrix_world.translation.y)
    center = slab.matrix_world.translation.copy()
    center.z = max((slab.matrix_world @ Vector(corner)).z for corner in slab.bound_box)
    return center


def verify():
    empty = bpy.data.scenes[ROOM]
    review = bpy.data.scenes[REVIEW]
    cards = [obj for obj in review.objects if obj.get("revisao_2d")]
    assert {obj["revisao_2d"] for obj in cards} == set(FORMATION)
    assert not any(obj.get("revisao_2d") for obj in empty.objects)
    assert empty.camera == review.camera
    assert (empty.render.resolution_x, empty.render.resolution_y) == (816, 624)
    assert not bpy.data.libraries
    assert all(bpy.data.images[obj.name].packed_files for obj in cards)
    assert all(len(obj.data.vertices) == 4 and obj.parent == review.camera for obj in cards)
    previous_scene = bpy.context.window.scene
    bpy.context.window.scene = review
    bpy.context.view_layer.update()
    baseline = 1 - SPRITE_BOTTOM / SCREEN[1]
    assert abs(world_to_camera_view(review, review.camera, altar_floor(review)).y - baseline) < 1e-4
    intervals = []
    for card in cards:
        corners = [world_to_camera_view(review, review.camera, card.matrix_world @ vertex.co)
                   for vertex in card.data.vertices]
        assert all(0 < p.x < 1 and 0 < p.y < 1 and p.z > review.camera.data.clip_start for p in corners)
        assert abs(min(p.y for p in corners) - baseline) < 1e-4, card.name
        intervals.append((min(p.x for p in corners), max(p.x for p in corners)))
    intervals.sort()
    assert all(left[1] < right[0] for left, right in zip(intervals, intervals[1:]))
    bpy.context.window.scene = previous_scene
    print(f"D03 BATTLE STAGE | 2 scenes, {len(cards)} packed 2D silhouettes, {len(empty.objects)} existing objects",
          flush=True)


def build(output):
    scene = next(scene for scene in bpy.data.scenes if scene.get("study_seed") == STUDY_SEED)
    bpy.context.window.scene = scene
    for other in list(bpy.data.scenes):
        if other != scene:
            bpy.data.scenes.remove(other)
    scene.name = ROOM
    camera = scene.camera.data
    frame = camera.view_frame(scene=scene)
    half_fov = max(point.y for point in frame) / abs(frame[0].z)
    camera.sensor_fit = "VERTICAL"
    camera.lens = camera.sensor_height / (2 * half_fov)
    scene.render.resolution_x, scene.render.resolution_y = 816, 624
    scene.render.resolution_percentage = 100
    bpy.context.view_layer.update()
    baseline = 1 - SPRITE_BOTTOM / SCREEN[1]
    camera.shift_y += world_to_camera_view(scene, scene.camera, altar_floor(scene)).y - baseline
    review = scene.copy()
    review.name = REVIEW
    review.use_fake_user = True
    for index, character in enumerate(FORMATION):
        sprite_plane(review, index, character)
    bpy.context.window.scene = review
    verify()
    prefs = bpy.context.preferences.filepaths
    prefs.save_version = 0
    prefs.file_preview_type = "NONE"
    assert "FINISHED" in bpy.ops.wm.save_as_mainfile(filepath=str(output), copy=True, compress=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--verify", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if args.verify:
        verify()
        return
    if not args.output or not args.output.resolve().is_relative_to(ROOT) or args.output.resolve() == Path(bpy.data.filepath).resolve():
        parser.error("Choose a new Blender file inside the repository.")
    build(args.output.resolve())


if __name__ == "__main__":
    main()
