"""Generate two editable monolith stacks for the Broken Mint art study."""

import argparse
from collections import Counter
from dataclasses import asdict, dataclass, fields, replace
from itertools import zip_longest
import json
import math
from pathlib import Path
import random
import runpy
import sys

import bmesh
import bpy
from mathutils import Euler, Vector


ROOT = Path(__file__).resolve().parents[1]
LIBRARY = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw"
SOURCE = LIBRARY / "Abobadas_da_Boca_Dourada.blend"
OUTPUT = LIBRARY / "Monolitos_da_Cunhagem.blend"
CAPTURES = ROOT / "captures/gilded_monoliths"
STUDIES = ("base", "fratura", "suspensao")
FACES = ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5),
         (2, 3, 7, 6), (3, 0, 4, 7))
ORDER = ((-1, -1), (1, -1), (1, 1), (-1, 1))
surface_uv = runpy.run_path(str(ROOT / "tools/model_gilded_landmarks.py"))["surface_uv"]


@dataclass(frozen=True)
class Settings:
    seed: int = 2
    blocos: int = 10
    dimensoes: tuple = (1.55, .95, .44)
    escala: float = 1
    deslocamento_horizontal: float = .19
    deslocamento_vertical: float = 0
    rotacao: float = 1
    assimetria: float = 0
    intersecao: float = 1 - .43 / .44
    suspensao: float = 0
    densidade: float = 1
    proporcao_ouro: float = .4
    fraturamento: float = 0
    erosao: float = 0

    def validate(self):
        if type(self.seed) is not int or type(self.blocos) is not int or not 1 <= self.blocos <= 28:
            raise ValueError("seed inteiro e de 1 a 28 blocos")
        if len(self.dimensoes) != 3 or any(not math.isfinite(v) or not .05 <= v <= 12 for v in self.dimensoes):
            raise ValueError("dimensoes requer largura, profundidade e espessura entre 0.05 e 12")
        for name in ("assimetria", "proporcao_ouro", "fraturamento", "erosao"):
            if not 0 <= getattr(self, name) <= 1:
                raise ValueError(f"{name} deve ficar entre 0 e 1")
        if not -.85 <= self.intersecao <= .85:
            raise ValueError("intersecao deve ficar entre -0.85 e 0.85")
        for name in ("escala", "densidade"):
            if not .05 <= getattr(self, name) <= 4:
                raise ValueError(f"{name} deve ficar entre 0.05 e 4")
        for name in ("deslocamento_horizontal", "deslocamento_vertical", "rotacao", "suspensao"):
            if not 0 <= getattr(self, name) <= 4:
                raise ValueError(f"{name} deve ficar entre 0 e 4")


def point_key(point):
    return tuple(round(v, 6) for v in point)


def clip(faces, normal, threshold):
    """Keep the half-space n·p <= t and seal the new face."""
    result, cut, intersections = [], {}, {}
    for face in faces:
        kept = []
        for a, b in zip(face, face[1:] + face[:1]):
            da, db = a.dot(normal) - threshold, b.dot(normal) - threshold
            if da <= 0:
                kept.append(a)
            if (da <= 0) != (db <= 0):
                key = tuple(sorted((id(a), id(b))))
                if key not in intersections:
                    if abs(da) < 1e-7:
                        intersections[key] = a
                    elif abs(db) < 1e-7:
                        intersections[key] = b
                    else:
                        intersections[key] = a.lerp(b, da / (da - db))
                point = intersections[key]
                kept.append(point)
                cut[id(point)] = point
        if len(kept) >= 3:
            result.append(kept)
    if len(cut) >= 3:
        cap = list(cut.values())
        center = sum(cap, Vector()) / len(cap)
        tangent = normal.cross(Vector((0, 0, 1)))
        if tangent.length_squared < 1e-8:
            tangent = normal.cross(Vector((0, 1, 0)))
        tangent.normalize()
        across = normal.normalized().cross(tangent)
        cap.sort(key=lambda p: math.atan2((p - center).dot(across), (p - center).dot(tangent)))
        result.append(cap)
    return result


def broken_box(rng, settings, index):
    points = [Vector((x, y, z)) for z in (-1, 1) for x, y in ORDER]
    faces = [[points[i] for i in face] for face in FACES]
    if settings.erosao:
        corners = rng.sample(points, 1 + int(settings.erosao * 6))
        for corner in corners:
            normal = Vector(tuple(axis * rng.uniform(.74, 1.42) for axis in corner))
            faces = clip(faces, normal, corner.dot(normal) - settings.erosao * rng.uniform(.65, 1.45))
    if settings.fraturamento and index % 3 == 1:
        normal = Vector((rng.uniform(.9, 1.1), rng.uniform(-.8, .8), rng.uniform(-.45, .45)))
        center = rng.uniform(-.34, .34)
        gap = settings.fraturamento * .10
        left = clip(faces, normal, center - gap)
        right = clip(faces, -normal, -center - gap)
        assert left and right
        return (left, right)
    return (faces,)


def design(settings):
    settings.validate()
    ranking = sorted(range(settings.blocos), key=lambda i: ((i // 2) % 5 not in (1, 4), (i * 13) % 29))
    gold = set(ranking[:round(settings.blocos * settings.proporcao_ouro)])
    step = settings.dimensoes[2] * (1 - settings.intersecao)
    for block in range(settings.blocos):
        side = -1 if block % 2 == 0 else 1
        index = block // 2
        rng = random.Random(settings.seed + side * 10 + index)
        lean_x = 1.38 - .19 * index
        lean_y = 1.70 / settings.densidade
        x = side * lean_x + settings.assimetria * rng.uniform(-.54, .54)
        y = side * lean_y + settings.deslocamento_horizontal * math.sin(index * 2.5)
        y += settings.assimetria * rng.uniform(-.27, .27)
        lift = (index / max(1, (settings.blocos - 1) // 2)) ** 2 * settings.suspensao
        z = .46 + index * step + lift + rng.uniform(-1, 1) * settings.deslocamento_vertical
        center = Vector((x, y, z))
        angle = side * (.17 + .22 * index) * settings.rotacao
        rotation = Euler((settings.assimetria * rng.uniform(-.13, .13),
                          settings.assimetria * rng.uniform(-.10, .10), angle)).to_matrix()
        dimension = Vector((settings.dimensoes[0] + index * .29, *settings.dimensoes[1:]))
        dimension *= .5 * settings.escala
        shapes = [[[center + rotation @ Vector(tuple(p[i] * dimension[i] for i in range(3))) for p in face]
                   for face in part] for part in broken_box(rng, settings, index)]
        yield block, block in gold, shapes


def material(prefix):
    return next(mat for mat in bpy.data.materials if mat.name.startswith(prefix))


def make_piece(group, name, faces, finish, block):
    points, indices = {}, []
    for face in faces:
        row = list(dict.fromkeys(points.setdefault(point_key(p), len(points)) for p in face))
        if len(row) >= 3:
            indices.append(row)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(list(points), [], indices)
    mesh.update()
    mesh.materials.append(finish)
    obj = bpy.data.objects.new(name, mesh)
    obj["block"] = block
    group.objects.link(obj)


def regenerate(scene):
    """Read the selected scene's custom properties and rebuild only its blocks."""
    settings = Settings(**{field.name: scene[field.name] for field in fields(Settings)})
    shapes = list(design(settings))
    group = bpy.data.collections[scene["monolith_group"]]
    spare = bpy.data.collections.new(group.name + " · atualização")
    gold, stone = material("Maw tarnished gold"), material("Maw soot limestone")
    try:
        for block, is_gold, parts in shapes:
            for part, faces in enumerate(parts):
                make_piece(spare, f"Bloco {block + 1:02d} · peça {part + 1}", faces, gold if is_gold else stone, block)
        surface_uv(spare)
        validate_mesh(spare, settings)
    except Exception:
        clear_meshes(spare)
        bpy.data.collections.remove(spare)
        raise
    clear_meshes(group)
    for piece in tuple(spare.objects):
        group.objects.link(piece)
        spare.objects.unlink(piece)
    bpy.data.collections.remove(spare)
    return group


def clear_meshes(group):
    for obj in tuple(group.objects):
        mesh = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)


def validate_mesh(group, settings):
    blocks = {}
    for obj in group.objects:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        assert all(edge.is_manifold and edge.is_contiguous for edge in bm.edges), obj.name
        assert bm.calc_volume(signed=True) > 0, obj.name
        bm.free()
        blocks[obj["block"]] = obj.data.materials[0].name.startswith("Maw tarnished gold")
    assert len(blocks) == settings.blocos
    assert sum(blocks.values()) == round(settings.blocos * settings.proporcao_ouro)
    return len(group.objects), sum(len(obj.data.vertices) for obj in group.objects)


def place_camera(scene, name, at, target, ortho=None):
    data = bpy.data.cameras.new(name)
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = at
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
    if ortho:
        data.type = "ORTHO"
        data.ortho_scale = ortho
    return obj


def load_stage():
    with bpy.data.libraries.load(str(SOURCE)) as (source, out):
        out.scenes = ["Inspeção · I-P3", "Exploração · I-P3"]
    top, eye = out.scenes
    module = next(obj.instance_collection for obj in top.objects if obj.instance_collection)
    vault = next(obj.instance_collection for obj in module.objects if obj.instance_collection)
    stage = bpy.data.collections.new("Casa da Cunhagem · trecho I-P3")
    for obj in module.objects:
        if obj.type == "MESH":
            stage.objects.link(obj)
    surface_uv(stage)
    for obj in vault.objects:
        if not obj.name.startswith(("Dislocated ingot", "Unsupported mint ceiling")):
            stage.objects.link(obj)
    return stage, top, eye


def make_scene(label, settings, stage, top, eye):
    scene = bpy.data.scenes.new(f"Cunhagem · {label}")
    scene["study"] = label
    scene.world = top.world
    scene.collection.children.link(stage)
    for obj in top.objects:
        if obj.type == "LIGHT":
            scene.collection.objects.link(obj)
    group = bpy.data.collections.new(f"Blocos · {label}")
    scene.collection.children.link(group)
    scene["monolith_group"] = group.name
    for name, value in asdict(settings).items():
        scene[name] = value
    regenerate(scene)
    scene.camera = place_camera(scene, "Oblíqua", (6, -7.5, 7.3), (0, 0, 1.55), 10)
    place_camera(scene, "Superior", (0, 0, 13), (0, 0, 0), 9.4)
    pov = eye.camera.copy()
    pov.name = "Câmera do Survival"
    scene.collection.objects.link(pov)
    sky = next(obj for obj in eye.objects if obj.name.startswith("Cúpula dourada")).copy()
    sky["study_sky"] = True
    sky.hide_render = True
    scene.collection.objects.link(sky)
    scene.render.resolution_x, scene.render.resolution_y = 720, 450
    return scene


def fit_orthographic_studies(scenes):
    points = [obj.matrix_world @ vert.co for scene in scenes for obj in scene.objects
              if obj.type == "MESH" for vert in obj.data.vertices]
    aspect = scenes[0].render.resolution_x / scenes[0].render.resolution_y
    for axis in ("Oblíqua", "Superior"):
        cameras = [next(obj for obj in scene.objects if obj.type == "CAMERA" and obj.name.startswith(axis))
                   for scene in scenes]
        basis = cameras[0].rotation_euler.to_matrix()
        projection = basis.transposed()
        local = [projection @ point for point in points]
        x0, x1 = min(p.x for p in local), max(p.x for p in local)
        y0, y1 = min(p.y for p in local), max(p.y for p in local)
        z0, z1 = min(p.z for p in local), max(p.z for p in local)
        mid = Vector(((x0 + x1) * .5, (y0 + y1) * .5, 0))
        scale = max(x1 - x0, (y1 - y0) * aspect) * 1.13
        for camera in cameras:
            depth = max((projection @ camera.location).z, z1 + 1)
            camera.location = basis @ Vector((mid.x, mid.y, depth))
            camera.data.ortho_scale = scale
            camera.data.clip_end = max(camera.data.clip_end, depth - z0 + 1)


def build(configuration=None, output=OUTPUT):
    stage, top, eye = load_stage()
    default = Settings()
    studies = {"base": default,
               "fratura": replace(default, fraturamento=.70, erosao=.64, assimetria=.24),
               "suspensao": replace(default, suspensao=1.95, intersecao=.40, assimetria=.72,
                                    deslocamento_horizontal=.48, deslocamento_vertical=.16,
                                    densidade=1.13, rotacao=1.48,
                                    fraturamento=.42, erosao=.36)}
    if configuration:
        studies["motivo fornecido"] = Settings(**json.loads(configuration.read_text(encoding="utf-8")))
    scenes = [make_scene(label, value, stage, top, eye) for label, value in studies.items()]
    fit_orthographic_studies(scenes)
    bpy.context.window.scene = scenes[0]
    for scene in tuple(bpy.data.scenes):
        if scene not in scenes:
            bpy.data.scenes.remove(scene)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.region_3d.view_perspective = "CAMERA"
    bpy.context.preferences.filepaths.save_version = 0
    assert "FINISHED" in bpy.ops.wm.save_as_mainfile(filepath=str(output), copy=True, compress=True)


def signature(config):
    return tuple((block, gold, tuple(tuple(tuple(map(point_key, face)) for face in part) for part in parts))
                 for block, gold, parts in design(config))


def verify():
    default = Settings()
    probe = {"seed": 3, "blocos": 9, "dimensoes": (1.60, 1.02, .55), "escala": .85,
             "deslocamento_horizontal": .35, "deslocamento_vertical": .20, "rotacao": .62,
             "assimetria": .61, "intersecao": .37, "suspensao": .65, "densidade": 1.22,
             "proporcao_ouro": .7, "fraturamento": .70, "erosao": .64}
    base = signature(default)
    active = replace(default, assimetria=.27, erosao=.44, fraturamento=.36)
    baseline = signature(active)
    for key, value in probe.items():
        control = baseline if key == "seed" else base
        result = signature(replace(active if key == "seed" else default, **{key: value}))
        assert result != control, key
    assert signature(active) == baseline, "seeded output changed between runs"
    assert set(probe) == {field.name for field in fields(Settings)}
    report = {}
    for scene in bpy.data.scenes:
        if not scene.get("study"):
            continue
        settings = Settings(**{field.name: scene[field.name] for field in fields(Settings)})
        group = bpy.data.collections[scene["monolith_group"]]
        before = Counter((obj["block"], tuple(tuple(v.co) for v in obj.data.vertices)) for obj in group.objects)
        regeneration = regenerate(scene)
        after = Counter((obj["block"], tuple(tuple(v.co) for v in obj.data.vertices)) for obj in regeneration.objects)
        assert before == after, scene.name
        pieces, vertices = validate_mesh(group, settings)
        total = sum(len(obj.data.vertices) for obj in scene.objects if obj.type == "MESH")
        assert 0 < total <= 3000, (scene.name, total)
        report[scene["study"]] = {"blocks": settings.blocos, "fragments": pieces,
                                  "vertices": vertices, "scene_vertices": total}
    assert set(STUDIES).issubset(report)
    print(f"D03 MONOLITHS | {len(probe)} parameters checked, closed pieces, scene counts {report}", flush=True)
    return report


def render():
    for scene in bpy.data.scenes:
        study = scene.get("study")
        if study not in STUDIES:
            continue
        scene.render.engine = "CYCLES"
        scene.cycles.device = "CPU"
        scene.cycles.samples = 10
        scene.cycles.use_denoising = True
        sky = next(obj for obj in scene.objects if obj.get("study_sky"))
        for code, camera_name in (("obliqua", "Oblíqua"), ("superior", "Superior"), ("pov", "Câmera do Survival")):
            camera = next(obj for obj in scene.objects if obj.type == "CAMERA" and obj.name.startswith(camera_name))
            scene.camera = camera
            sky.hide_render = code != "pov"
            scene.render.filepath = str(CAPTURES / f"{study}_{code}_raw.png")
            bpy.ops.render.render(scene=scene.name, write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--render", action="store_true")
    parser.add_argument("--config", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if args.verify or args.render:
        report = verify()
        CAPTURES.mkdir(parents=True, exist_ok=True)
        (CAPTURES / "monoliths.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
        if args.render:
            render()
    else:
        if args.config and not args.output:
            parser.error("Choose a separate --output for a supplied layout.")
        output = (args.output or OUTPUT).resolve()
        if not output.is_relative_to(ROOT) or output == SOURCE.resolve() or (args.config and output == OUTPUT.resolve()):
            parser.error("Choose a separate output inside the project.")
        build(args.config, output)


if __name__ == "__main__":
    main()
