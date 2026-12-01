from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parents[4]
OUT = ROOT / "captures" / "the_gilded_maw_prerender_spike" / "alternate_cameras"
OUT.mkdir(parents=True, exist_ok=True)

zones = {
    "I": ("A - Impossible Brutalism", "Detail"),
    "II": ("B - The Monetary Flood", "Detail.001"),
    "III": ("C - The Architecture of Possession", "Detail.002"),
    "IV": ("D - The Gilded Maw", "Detail.003"),
    "V": ("D - The Gilded Maw", "Overall.003"),
}

for zone, (scene_name, camera_name) in zones.items():
    scene = bpy.data.scenes[scene_name]
    bpy.context.window.scene = scene
    scene.camera = scene.objects[camera_name]
    scene.render.resolution_x = 880
    scene.render.resolution_y = 495
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    if scene.render.engine == "CYCLES":
        scene.cycles.samples = 10
        scene.cycles.use_denoising = True
    scene.render.filepath = str(OUT / f"{zone}.png")
    bpy.ops.render.render(write_still=True)
    print("ALTERNATE_CAMERA", zone, camera_name)
