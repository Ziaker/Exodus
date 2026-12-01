"""Renderiza 10 enquadramentos por zona a partir das maquetes leves aprovadas.

Uso:
blender --background The_Gilded_Maw_3000.blend --python render_room_backgrounds.py
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix


ROOT = Path(__file__).resolve().parents[4]
OUT = ROOT / "assets" / "generated" / "survival" / "the_gilded_maw" / "room_backgrounds"
OUT.mkdir(parents=True, exist_ok=True)

SCENES = {
    "I": "A - Impossible Brutalism",
    "II": "B - The Monetary Flood",
    "III": "C - The Architecture of Possession",
    "IV": "D - The Gilded Maw",
    "V": "D - The Gilded Maw",
}

# Deslocamentos pequenos no espaço local da câmera preservam o corredor central e a
# área reservada aos personagens 2D. São variações do POV já existente, não novas cenas.
POV_PRESETS = (
    (0.00, 0.00, 0.00, 0.0, 0.0, 29.0),
    (-0.28, 0.00, 0.08, -2.8, 0.0, 30.0),
    (0.28, 0.00, 0.08, 2.8, 0.0, 30.0),
    (-0.46, 0.04, -0.10, -5.2, 0.8, 28.0),
    (0.46, -0.03, -0.10, 5.2, -0.8, 28.0),
    (-0.18, 0.05, 0.18, -2.0, 1.5, 31.0),
)

# As quatro salas laterais usam a câmera de detalhe existente na própria maquete.
# Isso muda o assunto arquitetônico, não apenas o recorte do mesmo corredor.
DETAIL_PRESETS = (
    (0.00, 0.00, 3.00, 0.0, 0.0, 30.0),
    (-0.40, 0.08, 3.70, -4.5, 1.0, 28.0),
    (0.40, -0.04, 3.70, 4.5, -1.0, 28.0),
    (0.00, 0.14, 4.35, 0.0, 1.8, 26.0),
)


def camera_matrix(base: Matrix, preset: tuple[float, ...], zone: str) -> Matrix:
    x, y, z, yaw, pitch, _lens = preset
    # A quinta zona aproxima a câmera da Boca; IV permanece a vista mais ampla do
    # mesmo estudo aprovado, evitando dois conjuntos de imagens idênticos.
    zone_push = -0.48 if zone == "V" else 0.0
    transform = Matrix.Translation((x, y, z + zone_push))
    transform @= Matrix.Rotation(math.radians(yaw), 4, "Y")
    transform @= Matrix.Rotation(math.radians(pitch), 4, "X")
    return base @ transform


def render_zone(zone: str, scene_name: str, alternate_only: bool) -> None:
    scene = bpy.data.scenes[scene_name]
    bpy.context.window.scene = scene
    pov_camera = scene.camera
    detail_camera = next((obj for obj in scene.objects if obj.type == "CAMERA" and obj.name.startswith("Detail")), None)
    if pov_camera is None or detail_camera is None:
        raise RuntimeError(f"Scene without POV camera: {scene_name}")
    original_camera = scene.camera
    scene.render.resolution_x = 880
    scene.render.resolution_y = 495
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 45
    if scene.render.engine == "CYCLES":
        scene.cycles.samples = 10
        scene.cycles.use_denoising = True
    presets = tuple(enumerate(POV_PRESETS)) + tuple((index + 6, preset) for index, preset in enumerate(DETAIL_PRESETS))
    for index, preset in presets:
        if alternate_only and index < 6:
            continue
        camera = pov_camera if index < 6 else detail_camera
        scene.camera = camera
        base_matrix = camera.matrix_world.copy()
        base_lens = camera.data.lens
        camera.matrix_world = camera_matrix(base_matrix, preset, zone)
        camera.data.lens = float(preset[5]) + (2.0 if zone == "V" else 0.0)
        scene.render.filepath = str(OUT / f"{zone}_{index:02d}.png")
        bpy.ops.render.render(write_still=True)
        print(f"ROOM_BACKGROUND {zone}_{index:02d}.png")
        camera.matrix_world = base_matrix
        camera.data.lens = base_lens
    scene.camera = original_camera


alternate_only = "--alternate-only" in sys.argv
for zone, scene_name in SCENES.items():
    render_zone(zone, scene_name, alternate_only)

render_count = len(SCENES) * (len(DETAIL_PRESETS) if alternate_only else len(POV_PRESETS) + len(DETAIL_PRESETS))
print(f"ROOM_BACKGROUNDS_DONE count={render_count} out={OUT}")
