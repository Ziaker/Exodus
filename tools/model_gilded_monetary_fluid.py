"""Build the nine §12.3 forms as editable, animated Blender studies."""

from dataclasses import dataclass, replace
import json
import math
from pathlib import Path
import random
import runpy
import sys

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw/oceano_estudo"
OUT = ART / "Fluido_Monetario.blend"
CAPTURES = ROOT / "captures/gilded_monetary_operator"
MIDAS = runpy.run_path(str(ROOT / "tools/model_gilded_midas_landscape.py"))
PRESETS = runpy.run_path(str(ROOT / "tools/model_gilded_fluid_presets.py"))
mesh = MIDAS["mesh"]
TAU = math.tau


@dataclass(frozen=True)
class Controls:
    # Measurements shared with the existing room, fountain, channel and ocean models.
    densidade: int = 20                   # Coins in the Midas channel study.
    velocidade_visual: float = 1.16       # Gold current, longitudinal pace.
    direcao: int = 1                      # Follow the guide from inlet to outlet.
    turbulencia: float = .15               # Lateral deviation of the Midas channel veins.
    altura: float = 2.37                   # Taller inverted fountain.
    largura: float = 3.68                 # Midas channel, eight intervals of .46.
    comprimento: float = 5.0              # Width of an authored Survival chamber.
    amplitude: float = .56                # Solid monetary swell, base variant.
    escala_moedas: float = .10             # Caught coin radius in the fountain.
    proporcao_moedas: float = 20 * math.pi * .10 ** 2 / (3.68 * 5.0)
    brilho: float = .19                    # Mineral seam emission in the Midas palette.
    solidificacao: float = .5             # Midpoint between original and assimilated.

    def validate(self):
        positive = (self.velocidade_visual, self.altura, self.largura, self.comprimento, self.escala_moedas)
        if not all(math.isfinite(value) and value > 0 for value in positive):
            raise ValueError("Dimensions, speed and coin scale must be positive and finite")
        if type(self.densidade) is not int or not 0 <= self.densidade <= 100:
            raise ValueError("Density must be an integer between 0 and 100 for the mesh budget")
        if self.direcao not in (-1, 1):
            raise ValueError("Direction must be -1 or 1")
        for key in ("proporcao_moedas", "solidificacao"):
            if not 0 <= getattr(self, key) <= 1:
                raise ValueError(f"{key} must be between 0 and 1")
        for key in ("brilho", "turbulencia", "amplitude"):
            value = getattr(self, key)
            if not math.isfinite(value) or value < 0:
                raise ValueError(f"{key} must be non-negative and finite")


def cascade(c, u, v):
    across = 2 * v - 1
    # The lip leads down into the catch basin, deforming into a broad lower apron.
    return (across * c.largura * (.31 + .19 * u) + c.turbulencia * math.sin(TAU * u + v),
            c.comprimento * (u ** 2.4 - .5),
            c.altura * (1 - u) ** 1.8 + c.amplitude * (1 - u) * math.sin(v * TAU * 1.6))


def eddy(c, u, v):
    angle = TAU * u
    radius = .15 + .85 * v
    rim = c.amplitude * v * math.sin(angle * 3 + v * TAU)
    return (c.largura / 2 * radius * math.cos(angle), c.comprimento / 2 * radius * math.sin(angle),
            c.altura * .31 * v ** 3 + rim)


def river(c, u, v):
    center = c.turbulencia * math.sin(TAU * u * 1.9)
    return ((v - .5) * c.largura + center, (u - .5) * c.comprimento,
            c.amplitude * .19 * math.sin(TAU * (1.9 * u + v)))


def tunnel(c, u, v):
    arc = (v - .5) * math.pi
    fold = c.turbulencia * math.sin(TAU * u * 1.38 + arc * 2)
    crest = c.altura + c.amplitude * math.sin(TAU * u * .84)
    leaned = math.cos(arc) * math.cos(arc - 1)
    return (math.sin(arc) * c.largura / 2 + fold + c.amplitude * leaned,
            (u - .5) * c.comprimento, math.cos(arc) * crest)


PROFILES = {"Cascata de moedas": cascade, "Redemoinho": eddy,
            "Rio parcialmente solidificado": river, "Túnel de ondas suspensas": tunnel}


def section(scene, name, fn, mat, samples, rails, invert=False):
    points = [fn(i / samples, j / rails) for i in range(samples + 1) for j in range(rails + 1)]
    stride = rails + 1
    faces = []
    for i in range(samples):
        for j in range(rails):
            start = i * stride + j
            face = (start, start + 1, start + stride + 1, start + stride)
            faces.append(face[::-1] if invert else face)
    obj = mesh(name, points, faces, mat)
    assert obj.name in scene.objects
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    uv = obj.data.uv_layers.new(name="Course")
    for index, loop in enumerate(obj.data.loops):
        i, j = divmod(loop.vertex_index, stride)
        uv.uv[index].vector = (j / rails, i / samples)
    return obj


def flowing_material(donor, c, scene):
    material = donor.copy()
    material.name = "Metal corrente | " + scene.name
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    principled = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    coord = nodes.new("ShaderNodeUVMap")
    coord.uv_map = "Course"
    mapping = nodes.new("ShaderNodeMapping")
    coefficient = -c.direcao / scene.frame_end
    mapping.inputs["Location"].driver_add("default_value", 1).driver.expression = f"(frame - 1) * {coefficient!r}"
    separate = nodes.new("ShaderNodeSeparateXYZ")
    angle = nodes.new("ShaderNodeMath")
    angle.operation = "MULTIPLY"
    angle.inputs[1].default_value = TAU
    loop = nodes.new("ShaderNodeCombineXYZ")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = c.comprimento / c.escala_moedas
    noise.inputs["Roughness"].default_value = c.turbulencia / (c.escala_moedas + c.turbulencia)
    multiply = nodes.new("ShaderNodeMath")
    multiply.operation = "MULTIPLY"
    multiply.inputs[1].default_value = c.brilho
    links.new(coord.outputs["UV"], mapping.inputs["Vector"])
    links.new(mapping.outputs["Vector"], separate.inputs["Vector"])
    links.new(separate.outputs["Y"], angle.inputs[0])
    links.new(separate.outputs["X"], loop.inputs["X"])
    for operation, axis in (("SINE", "Y"), ("COSINE", "Z")):
        wave = nodes.new("ShaderNodeMath")
        wave.operation = operation
        links.new(angle.outputs[0], wave.inputs[0])
        links.new(wave.outputs[0], loop.inputs[axis])
    links.new(loop.outputs[0], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], multiply.inputs[0])
    links.new(multiply.outputs[0], principled.inputs["Emission Strength"])
    principled.inputs["Emission Color"].default_value = donor.diffuse_color
    return material


def frozen_point(profile, c, side, u, v):
    coverage = c.solidificacao * (.15 + .41 * math.sin(math.pi * u))
    across = coverage * v if side < 0 else 1 - coverage * v
    x, y, z = profile(c, u, across)
    uplift = c.amplitude * c.solidificacao * (1 - v) * (1 + math.sin(TAU * u * 2.1 + side))
    return x, y, z + uplift + c.escala_moedas * c.solidificacao


def frozen_sections(scene, profile, c, mat):
    if not c.solidificacao:
        return
    # Keep an open channel. The original form remains visible as a bank swallowed by metal.
    for side in (-1, 1):
        bank = section(scene, "Crosta mineral", lambda u, v: frozen_point(profile, c, side, u, v),
                       mat, 20, 4, side > 0)
        shell = bank.modifiers.new("Massa solidificada", "SOLIDIFY")
        shell.thickness = c.amplitude * c.solidificacao


def rock_abutments(scene, profile, c, mat):
    # Let the channel and the crest emerge from rock, down to the original Midas floor.
    for edge in (0, 1):
        def down_to_floor(u, v):
            x, y, z = profile(c, u, edge)
            erosion = math.sin(TAU * u * 4 + edge) * c.turbulencia
            offset = (1 - v) * ((1.5 + erosion) * c.amplitude)
            side = 1 if edge else -1
            if profile is eddy:
                return x * (1 + offset * side), y * (1 + offset * side), -.81 + v * (z + .81)
            return x + side * offset, y, -.81 + v * (z + .81)
        section(scene, "Contraforte de pedra", down_to_floor, mat, 30, 3, edge == 0)
    if profile is cascade:
        def cut(u, v):
            x, y, z = profile(c, 0, u)
            return x, y - c.amplitude * (1 - v), -.81 + (z + .81) * v
        section(scene, "Boca do vertedouro", cut, mat, 18, 4)


def engraved_currents(scene, profile, c, mat):
    # Five narrow paths echo the sculpted veins of the existing channel.
    for index in range(5):
        def vein(u, v):
            if profile is eddy:
                bearing = index / 5 + c.direcao * u + (v - .5) * c.escala_moedas / c.largura
                x, y, z = eddy(c, bearing, 1 - u)
            else:
                lane = .5 + (index - 2) / 12 + (v - .5) * c.escala_moedas / c.largura
                x, y, z = profile(c, u, lane)
            return x, y, z + c.escala_moedas * .25 * (-1 if profile is tunnel else 1)
        section(scene, "Veio do fluxo", vein, mat, 28, 1)


def coin_mesh(name, mat):
    verts = [(math.cos(TAU * i / 7), math.sin(TAU * i / 7), z)
             for z in (-.125, .125) for i in range(7)]
    faces = [tuple(reversed(range(7))), tuple(range(7, 14))]
    faces += [(i, (i + 1) % 7, (i + 1) % 7 + 7, i + 7) for i in range(7)]
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, (), faces)
    data.materials.append(mat)
    return data


def coin_position(profile, c, t, lane):
    if profile is eddy:
        return eddy(c, (lane + c.direcao * t) % 1.0, 1.0 - t)
    return profile(c, t if c.direcao == 1 else 1.0 - t, lane)


def animate_coins(scene, profile, c, palette):
    reference = Controls()
    count = min(100, round(c.densidade * c.proporcao_moedas / reference.proporcao_moedas))
    templates = [coin_mesh("Moeda de " + color, palette[color]) for color in ("gold", "copper", "silver")]
    rng = random.Random(403)  # Existing Midas channel seed.
    transport = math.hypot(c.comprimento, c.altura) if profile is cascade else c.comprimento
    period = max(2, math.ceil(transport / c.velocidade_visual * scene.render.fps))
    scene.frame_end = period
    for index in range(count if c.solidificacao < 1 else 0):
        obj = bpy.data.objects.new("Moeda instanciada", templates[index % len(templates)])
        scene.collection.objects.link(obj)
        lane = .5 + .72 * (1 - c.solidificacao) * (rng.random() - .5)
        if profile is eddy:
            lane = index / count
        phase = index / count
        obj.rotation_euler = (.63 * math.sin(TAU * lane), .41 * math.cos(TAU * phase), TAU * lane)
        for frame in range(period + 1):
            t = (frame / period + phase) % 1.0
            here = Vector(coin_position(profile, c, t, lane))
            ahead = Vector(coin_position(profile, c, min(t + .001, 1.0), lane))
            across = Vector(coin_position(profile, c, t, lane + .001))
            normal = (across - here).cross(ahead - here).normalized()
            if normal.z < 0:
                normal.negate()
            skin = -1 if profile is tunnel else 1
            obj.location = here + normal * c.escala_moedas * skin
            to_seam = max(0, min(t, 1.0 - t) - 1.0 / period)
            fade = min(1.0, to_seam * transport / (2.0 * c.escala_moedas))
            obj.scale = (c.escala_moedas * fade,) * 3
            obj.keyframe_insert(data_path="location", frame=frame + 1)
            obj.keyframe_insert(data_path="scale", frame=frame + 1)
        channelbag = obj.animation_data.action.layers[0].strips[0].channelbags[0]
        for curve in channelbag.fcurves:
            for key in curve.keyframe_points:
                key.interpolation = "LINEAR"


def configure_view(scene, profile, c, palette):
    MIDAS["presentation"](scene, "Ponte", palette)
    extent = max(c.comprimento, c.largura, c.altura)
    target = (0, 0, c.altura / 3 if profile in (cascade, tunnel) else 0)
    view = scene.camera
    view.location = (extent * 1.04, -extent * 1.49, extent * 1.14)
    MIDAS["look_at"](view, target)
    view.data.lens = 43
    configure_eye(scene, profile, c)
    scene.view_settings.view_transform = "AgX"


def configure_eye(scene, profile, c):
    eye = next(obj for obj in scene.objects if obj.get("role") == "exploration")
    target = (0, 0, c.altura / 3 if profile in (cascade, tunnel) else 0)
    if profile is eddy:
        x, y, z = frozen_point(eddy, c, 1, 0, 0)
        eye.location = (x + c.escala_moedas, y, z + 64 / 304)
        MIDAS["look_at"](eye, target)
    elif profile is river:
        eye.location = (0, -c.comprimento / 2, 64 / 304)
        MIDAS["look_at"](eye, (0, c.comprimento / 3, 0))
    elif profile is tunnel:
        eye.location = (0, -c.comprimento / 2 - c.largura / 4, 64 / 304)
        MIDAS["look_at"](eye, (0, c.comprimento / 3, target[2]))
    else:
        eye.location = (c.largura, c.comprimento / 8, 64 / 304)
        MIDAS["look_at"](eye, target)
    eye.data.lens = 27


def build(overrides=None, output=OUT, isolated=False):
    overrides = overrides or {}
    unknown = overrides.keys() - (PROFILES.keys() | set(PRESETS["NAMES"]))
    if unknown:
        raise ValueError(f"Unknown Monetary Fluid scenes: {sorted(unknown)}")
    palette = MIDAS["palette"]()
    with bpy.data.libraries.load(str(ART / "Sea_Of_Hoards.blend")) as (source, local):
        local.materials = [name for name in source.materials if name.startswith("Maw tarnished gold")]
    donor, = local.materials
    scenes = []
    for name, profile in PROFILES.items():
        controls = replace(Controls(), **overrides.get(name, {}))
        controls.validate()
        scene = bpy.data.scenes.new(name)
        bpy.context.window.scene = scene
        scenes.append(scene)
        for key, value in vars(controls).items():
            scene[key] = value
        scene["Fluido monetário"] = "§12.3 · " + name
        configure_view(scene, profile, controls, palette)
        animate_coins(scene, profile, controls, palette)
        liquid = flowing_material(donor, controls, scene)
        skin = section(scene, "Superfície de metal corrente", lambda u, v: profile(controls, u, v),
                       liquid, 40 if profile is eddy else 24, 12, profile is eddy)
        if profile in (cascade, tunnel):
            shell = skin.modifiers.new("Espessura do fluxo", "SOLIDIFY")
            shell.thickness = controls.escala_moedas
        frozen_sections(scene, profile, controls, palette["tarnished"])
        rock_abutments(scene, profile, controls, palette["dark"])
        engraved_currents(scene, profile, controls, palette["gold"])
        scene.frame_set(round(scene.frame_end / 3))
    scenes.extend(PRESETS["build_presets"](ART, overrides, Controls, flowing_material))
    bpy.context.window.scene = scenes[0]
    output = Path(output).resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    if isolated:
        for scene in list(bpy.data.scenes):
            if scene not in scenes:
                bpy.data.scenes.remove(scene)
        for screen in bpy.data.screens:
            for area in screen.areas:
                if area.type == "VIEW_3D":
                    area.spaces.active.region_3d.view_perspective = "CAMERA"
        bpy.ops.wm.save_as_mainfile(filepath=str(output), copy=True, compress=True)
    else:
        bpy.data.libraries.write(str(output), set(scenes), fake_user=True, compress=True)
    print("MONETARY FLUID |", output.name, len(scenes), "scenes")


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=OUT)
    parser.add_argument("--controls", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    build(json.loads(args.controls.read_text(encoding="utf-8")) if args.controls else None, args.output, isolated=True)
