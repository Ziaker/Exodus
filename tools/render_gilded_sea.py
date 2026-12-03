"""Present the MCP-authored Sea of Hoards library as a standalone Blender project."""

from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw/oceano_estudo"
CAPTURES = ROOT / "captures/gilded_sea_source"


def facing(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def add_camera(scene, name, position, target, lens):
    camera = bpy.data.objects.new(name, bpy.data.cameras.new(name))
    scene.collection.objects.link(camera)
    camera.location = position
    facing(camera, target)
    camera.data.lens = lens
    camera.data.clip_end = 200
    return camera


def main():
    scene = next(s for s in bpy.data.scenes if s.name.startswith("D03 · Drowned horizon"))
    bpy.context.window.scene = scene
    source_camera = scene.camera
    source_camera.location = (16.5, 0, 64 / 304)
    facing(source_camera, (32, 0, .25))
    source_camera.data.lens = 28
    source_camera.data.clip_end = 120
    aerial = add_camera(scene, "Coast and drowned towers", (6, 39, 29), (35, -3, .2), 40)
    world = bpy.data.worlds.new("Ocher distant light")
    world.use_nodes = True
    background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs["Color"].default_value = (.065, .035, .012, 1.0)
    background.inputs["Strength"].default_value = .53
    scene.world = world
    sun_data = bpy.data.lights.new("Low ochre sun", "SUN")
    sun_data.energy = 2.1
    sun_data.color = (1.0, .76, .51)
    sun_data.angle = .21
    sun = bpy.data.objects.new(sun_data.name, sun_data)
    scene.collection.objects.link(sun)
    sun.location = (41, -11, 12)
    facing(sun, (21, 8, 0))
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 850
    scene.render.resolution_y = 480
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    OUT.mkdir(parents=True, exist_ok=True)
    CAPTURES.mkdir(parents=True, exist_ok=True)
    for camera, name in ((source_camera, "ocean_eye"), (aerial, "ocean_aerial")):
        scene.camera = camera
        scene.render.filepath = str(CAPTURES / (name + ".png"))
        bpy.ops.render.render(write_still=True, scene=scene.name)
    scene.camera = source_camera
    lookout = next(s for s in bpy.data.scenes if s.name.startswith("D03 · Coastal lookout"))
    bpy.context.window.scene = lookout
    lookout.world = world
    lookout.collection.objects.link(sun)
    lookout.render.engine = scene.render.engine
    lookout.render.resolution_x = scene.render.resolution_x
    lookout.render.resolution_y = scene.render.resolution_y
    lookout.render.resolution_percentage = 100
    lookout.render.image_settings.file_format = "PNG"
    lookout.render.filepath = str(CAPTURES / "lookout_module.png")
    bpy.ops.render.render(write_still=True, scene=lookout.name)
    bpy.context.window.scene = scene
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "Sea_Of_Hoards.blend"), copy=True)


if __name__ == "__main__":
    main()
