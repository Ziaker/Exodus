"""Editable environmental Midas studies for the channel crossing and inverted fountain."""

import json
import math
import random
import runpy
import sys
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw/interacoes_estudo"
CAPTURES = ROOT / "captures/gilded_midas_landscape"
LIBRARY = CAPTURES / "Midas_Ambiental_Biblioteca.blend"
SOURCE = ART / "Midas_Ponte_e_Fonte.blend"
PROPS = runpy.run_path(str(ROOT / "tools/model_gilded_props_study.py"))
LIB = PROPS["LIB"]
mesh, slab, tube, pillar = (LIB[key] for key in ("mesh", "slab", "tube", "pillar"))
look_at, area, weather, material = (PROPS[key] for key in ("look_at", "area", "weather", "material"))
STAGES = ("Original", "Veios", "Incrustação", "Expansão", "Deformação", "Assimilação")
FAMILIES = ("Ponte", "Fonte")


def palette():
    values = {
        "ground": ((.057, .041, .032), .12, 0),
        "stone": ((.163, .126, .093), .08, 0),
        "dark": ((.090, .065, .049), .35, 0),
        "copper": ((.307, .109, .043), .73, 0),
        "silver": ((.280, .268, .222), .78, 0),
        "tarnished": ((.383, .209, .055), .77, 0),
        "gold": ((.700, .421, .095), .73, 0),
        "seam": ((.705, .405, .105), .43, .19),
    }
    mats = {}
    for key, (color, metallic, emission) in values.items():
        mat = material("Midas | " + key, color, metallic, emission)
        weather(mat)
        shader = next(node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
        shader.inputs["Roughness"].default_value = .53 if metallic > .50 else .76
        mats[key] = mat
    return mats


def create_camera(scene, name, position, target, lens):
    data = bpy.data.cameras.new(name)
    camera = bpy.data.objects.new(name, data)
    scene.collection.objects.link(camera)
    camera.location = position
    data.lens = lens
    look_at(camera, target)
    return camera


def presentation(scene, family, mat):
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 720
    scene.render.resolution_y = 450
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.world = bpy.data.worlds.new("Câmara mineral")
    scene.world.use_nodes = True
    background = next(node for node in scene.world.node_tree.nodes if node.type == "BACKGROUND")
    background.inputs["Color"].default_value = (.16, .102, .063, 1)
    background.inputs["Strength"].default_value = .40
    slab("Base de rocha submersa", (0, 1, -1.02), (23, 24, .42), .12, mat["ground"], 12)
    for i, (x, y) in enumerate(((-5.6, 3.5), (-3.9, 4.7), (3.5, 4.1), (5.7, 2.4))):
        height = (2.8, 1.6, 3.4, 2.2)[i]
        pillar("Ruína mineral", x, y, [(-.82, .66, 0, 0), (.27, .63, .12, .15),
               (.96, .49, .3, -.22), (height, .45, -.34, .48)], mat["stone"])
    slab("Laje elevada acima da vista", (3.1, 4.1, 3.57), (3.7, .83, .47), -.43, mat["dark"], 10)
    area(scene, "Luz de abertura", (-1.8, -2.7, 6.2), (1, .78, .48), 1180, 4.5)
    area(scene, "Luz de contraforte", (4.4, 4.0, 4.0), (1, .56, .26), 875, 3.2)
    area(scene, "Reflexo mineral", (4, -3.8, 2.7), (.65, .74, .94), 340, 4.0)
    if family == "Ponte":
        standard = create_camera(scene, "Comparação", (5.0, -7.8, 4.2), (0, .15, .22), 35)
        pov = create_camera(scene, "Exploração", (-.35, -5.1, 1.88), (0, 3.4, .48), 31)
    else:
        standard = create_camera(scene, "Comparação", (4.9, -7.1, 3.15), (.1, .1, 1.55), 42)
        pov = create_camera(scene, "Exploração", (-.32, -5.25, 1.65), (.0, .28, 1.67), 35)
    standard["role"] = "comparison"
    pov["role"] = "exploration"
    scene.camera = standard


def cast_coin(name, center, radius, axis, mat):
    direction = Vector(axis).normalized()
    along = direction.cross(Vector((0, 1, 0))).normalized()
    if along.length < .02:
        along = direction.cross(Vector((1, 0, 0))).normalized()
    across = direction.cross(along)
    center = Vector(center)
    points = [
        center + radius * (along * math.cos(a) + across * math.sin(a)) + direction * depth
        for depth in (-.013, .013)
        for a in (math.tau * i / 7 for i in range(7))
    ]
    faces = [tuple(reversed(range(7))), tuple(range(7, 14))]
    for i in range(7):
        j = (i + 1) % 7
        faces.append((i, j, j + 7, i + 7))
    mesh(name, points, faces, mat)


def river_bed(mat):
    points = []
    for i in range(25):
        x = -6.7 + i * .55
        for j in range(9):
            y = -1.81 + j * .46
            z = -.50 + .11 * math.sin(x * 2.24 + y * 3.02) + .056 * math.sin(x * 5.18 - y * 3.2)
            points.append((x, y + .12 * math.sin(x * .64), z))
    faces = [(a, a + 9, a + 10, a + 1) for a in range(24 * 9) if a % 9 != 8]
    water = mesh("Leito do fluxo monetário", points, faces, mat["tarnished"])
    water.data.materials.append(mat["copper"])
    water.data.materials.append(mat["gold"])
    for i, face in enumerate(water.data.polygons):
        face.material_index = 2 if i % 19 == 7 else int(i % 6 in (0, 1))
    for j in range(5):
        y = -.92 + j * .47
        path = [(x, y + .15 * math.sin(x * 1.9 + j), -.43 + .09 * math.cos(x * 2.1 + j))
                for x in (-5.1 + i * .52 for i in range(21))]
        tube("Veio do escoamento", path, [.035 + .009 * j] * len(path), mat["copper" if j % 2 else "gold"], 5)
    rng = random.Random(403)
    for i in range(20):
        x, y = rng.uniform(-4.9, 4.9), rng.uniform(-1.36, 1.36)
        cast_coin("Moeda arrastada", (x, y, -.31 + rng.random() * .10), rng.uniform(.067, .125),
                  (rng.uniform(-.5, .5), rng.uniform(-.5, .5), 1), mat[("gold", "silver", "copper")[i % 3]])


def mineral_deck(name, start, end, stage, mat):
    points, sides = [], 8
    for i in range(17):
        t = i / 16
        y = start + (end - start) * t
        center = .22 * math.sin(y * 1.42) + .08 * math.sin(y * 4.0 + .1)
        full = stage >= 4
        width = (.28 + .12 * stage) * (1 if full else (1 - .84 * t ** 1.8))
        surface = .25 + (.32 if full else -.13) * max(0, 1 - (y / 2.4) ** 2)
        surface += .039 * math.sin(i * 2.7)
        ribs = [(-1, -.11), (-.86, .01), (-.43, .052), (.28, .01),
                (.69, .015), (1, -.085), (.63, -.32), (-.62, -.27)]
        for factor, z in ribs:
            points.append((center + factor * width, y, surface + z * (1.0 + stage * .13)))
    faces = []
    for row in range(16):
        a = row * sides
        for i in range(sides):
            j = (i + 1) % sides
            face = (a + i, a + j, a + sides + j, a + sides + i)
            faces.append(face if end > start else tuple(reversed(face)))
    faces.extend((tuple(range(sides)), tuple(reversed(range(len(points) - sides, len(points))))))
    deck = mesh(name, points, faces, mat["tarnished"])
    deck.data.materials.append(mat["gold"])
    deck.data.materials.append(mat["copper"])
    for i, face in enumerate(deck.data.polygons[:sides * 16]):
        band = i % sides
        face.material_index = (1 if i // sides % 3 != 0 else 0) if band in (1, 2, 3) else 2
    return deck


def bridge(stage, mat):
    river_bed(mat)
    for side in (-1, 1):
        for i in range(7):
            x = (i - 3) * 1.57
            slab("Margem cortada", (x, side * (2.78 + .09 * math.sin(i * 4.1)), -.28),
                 (1.81, 2.19, 1.11), .10 * math.sin(i * 2), mat["stone"], 74 + side * i)
        for i in range(5):
            y = side * (1.90 + i * .58)
            slab("Piso de entrada", (-.09 * i, y, .30), (1.43, .61, .17),
                 side * .065 * i, mat["dark"], 85 + i)
        if stage:
            curve = [(side * (.89 - .15 * i), side * (2.94 - .18 * i), .402 + .021 * math.sin(i))
                     for i in range(7)]
            tube("Rachadura de Midas na entrada", curve, [.029] * len(curve), mat["seam"], 5)
        if stage in (2, 3):
            end = side * (1.06 if stage == 2 else .32)
            mineral_deck("Língua cristalizada parcial", side * 2.13, end, stage, mat)
        if stage >= 2:
            for k in range(3 + stage * 2):
                x = .70 * math.sin(k * 2.39 + side)
                y = side * (1.40 + (k % 6) * .21)
                h = .16 + stage * .043 + .12 * math.sin(k * 1.7)
                slab("Acúmulo mineral entre metal e rocha", (x, y, .37 + .055 * math.sin(k * 1.3)),
                     (.13 + .05 * stage, .22, h),
                     .43 * k, mat["gold" if k % 3 else "copper"], 148 + side * k)
    if stage >= 4:
        span = mineral_deck("Travessia solidificada de margem a margem", -2.40, 2.40, stage, mat)
        span["joins_both_banks"] = True
        for side in (-1, 1):
            for j in range(2 if stage == 4 else 4):
                points = [(side * (.55 + .06 * j) + .20 * math.sin(y * 1.42),
                           y, -.11 - .16 * j + .26 * max(0, 1 - (y / 2.4) ** 2))
                          for y in (-2.30 + i * .2875 for i in range(17))]
                tube("Estria fossilizada abaixo da travessia", points, [.061 + .017 * j] * len(points),
                     mat["copper" if j % 2 else "tarnished"], 5)
    if stage == 5:
        for side in (-1, 1):
            for i in range(4):
                slab("Travessia incorporada à margem", ((i - 1.5) * .43, side * (2.03 + .14 * i), .35),
                     (.56, .82, .30 + .10 * i), .20 * math.sin(i), mat["tarnished"], 54 + side * i)


def vessel(name, profile, center, tilt, mat, closed_profile=False, inverted=False):
    points, sides = [], 15
    for z, radius, drift in profile:
        for i in range(sides):
            a = math.tau * i / sides
            x = radius * math.cos(a) * (1 + .085 * math.sin(a * 5))
            y = radius * math.sin(a) * (.93 + .048 * math.sin(a * 7))
            points.append((center[0] + x + drift, center[1] + y, z + tilt * x))
    faces = [] if closed_profile else [tuple(reversed(range(sides)))]
    for row in range(len(profile) if closed_profile else len(profile) - 1):
        a = row * sides
        b = ((row + 1) % len(profile)) * sides
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((a + i, a + j, b + j, b + i))
    if not closed_profile:
        faces.append(tuple(range(len(points) - sides, len(points))))
    if inverted:
        faces = [tuple(reversed(face)) for face in faces]
    return mesh(name, points, faces, mat)


def fountain(stage, mat):
    basin = [(0, .84, 0), (.19, 1.13, 0), (.37, 1.40, 0), (.55, 1.31, 0),
             (.49, 1.05, 0), (.24, .80, 0)]
    vessel("Bacia aberta da fonte", basin, (0, 0), .04, mat["stone"])
    vessel("Borda metálica da bacia", [(.37, 1.36, 0), (.46, 1.36, 0), (.49, 1.27, 0),
           (.43, 1.21, 0)], (0, 0), .04, mat["copper"], closed_profile=True)
    vessel("Metal líquido dentro da bacia", [(.25, .81, 0), (.31, .93, 0)], (0, 0), .04, mat["tarnished"])
    slab("Piso sob a fonte", (0, .05, -.16), (5.9, 5.6, .28), .18, mat["ground"], 238)
    pillar("Contraforte perto do reservatório", 1.90, 1.03, [(0, .36, 0, .13), (.51, .41, -.14, .25),
           (1.5, .31, .28, .61), (2.22, .46, -.07, .35), (3.2, .54, -.16, .10)], mat["dark"])
    sink = .15 * max(0, stage - 3)
    crown = [(3.66-sink, .58, .13), (3.55-sink, .80, .12), (3.17-sink, 1.34, -.10),
             (3.03-sink, 1.24, -.07), (3.07-sink, 1.04, -.07), (3.27-sink, .76, .01),
             (3.48-sink, .46, .10)]
    vessel("Reservatório invertido", crown, (-.20, .20), -.17,
           mat["tarnished" if stage == 5 else "stone"], inverted=True)
    rim = [(3.03-sink, 1.22, -.07), (3.15-sink, 1.34, -.10), (3.18-sink, 1.23, -.10),
           (3.06-sink, 1.04, -.07)]
    vessel("Boca em bronze do reservatório", rim, (-.20, .20), -.17, mat["copper"], closed_profile=True)

    for j in range(7):
        phase = j * math.tau / 7
        points = []
        for i in range(15):
            t = i / 14
            radius = .52 + (.42 - .045 * stage) * math.sin(t * math.pi)
            a = phase + t * (.90 - stage * .105)
            points.append((radius * math.cos(a) - .18 * t, radius * math.sin(a) + .14 * t,
                           .30 + t * (2.88-sink) + .08 * math.sin(t * 11 + phase)))
        widths = [.045 + .014 * math.cos(i * 1.47 + j) + stage ** 2 * .0040 for i in range(len(points))]
        tube("Jato ascendente retido" if stage >= 4 else "Jato ascendente", points, widths,
             mat["tarnished" if stage >= 4 and j % 2 else "gold"], 6)

    for i in range(22 if stage < 4 else 8):
        t = (i + .8) / (23 if stage < 4 else 10)
        a = i * 2.39
        radius = .72 + .38 * math.sin(i * 1.07)
        cast_coin("Moeda na corrente ascendente", (radius * math.cos(a), radius * math.sin(a), .39 + t * 2.6),
                  .09 + .03 * math.sin(i * 4.3), (math.sin(a), math.cos(a), .50),
                  mat[("gold", "copper", "silver")[i % 3]])

    if stage:
        for j in range(3):
            path = [(1.348 * math.cos(a), 1.241 * math.sin(a), .41 + .05 * math.cos(a))
                    for a in (j * 2.12 + i * .077 for i in range(9))]
            tube("Veio na borda da bacia", path, [.021] * len(path), mat["seam"], 5)
    if stage >= 2:
        for i in range(14):
            a = i * 2.39996
            t = (i % 6) / 6
            width = .16 + .034 * stage + .09 * math.sin(i)
            height = width * (1 + stage * .19)
            at = (.95 * math.cos(a), .86 * math.sin(a), .32 + t * (.31 + stage * .08))
            pillar("Cristal entre a bacia e o fluxo", at[0], at[1],
                   [(at[2] - height, width * .77, .01, a), (at[2], width, 0, a + .16),
                    (at[2] + height, width * .19, .09, a + .40)],
                   mat["gold" if i % 3 else "tarnished"])
    if stage >= 3:
        core = [(.31, .50, 0, .0), (.79, .55, .06, .25), (1.43, .42, -.04, .58),
                (2.12, .39, -.26, .89), (2.78-sink, .54, -.20, 1.2), (3.10-sink, .66, -.15, 1.23)]
        scale = (.47, .73, 1.0)[stage - 3]
        pillar("Coluna contínua interrompe a boca", 0, .08,
               [(z, r * scale, x, twist) for z, r, x, twist in core], mat["tarnished"])
    if stage >= 4:
        lid = vessel("Obstrução mineral da boca", [(2.92-sink, .61, -.05), (3.05-sink, 1.02, -.07),
                     (3.23-sink, .73, .03)], (-.20, .20), -.17, mat["tarnished"])
        lid["fills_mouth"] = True
    if stage == 5:
        for j in range(5):
            points = [(t * 1.53 - .21, .18 + t * .80 + .12 * math.sin(j + t * 3),
                       2.90 - t * (.31 + .28 * j)) for t in (i / 10 for i in range(11))]
            tube("O reservatório se funde ao contraforte", points,
                 [.115 + .021 * i for i in range(len(points))], mat["tarnished" if j % 2 else "gold"], 6)


def audit(scenes):
    report = []
    for scene in scenes:
        bpy.context.window.scene = scene
        graph = bpy.context.evaluated_depsgraph_get()
        evaluated = 0
        for object_ in scene.objects:
            if object_.type == "MESH":
                evaluated += len(object_.evaluated_get(graph).data.vertices)
        stage = scene["midas_stage"]
        if not 0 < evaluated <= 3000:
            raise ValueError((scene.name, evaluated))
        spans = [o for o in scene.objects if o.get("joins_both_banks")]
        filled = [o for o in scene.objects if o.get("fills_mouth")]
        if scene["family"] == "Ponte":
            assert bool(spans) == (stage >= 4), scene.name
            if spans:
                ends = [v.co.y for v in spans[0].data.vertices]
                assert min(ends) < -2.35 and max(ends) > 2.35, scene.name
        else:
            assert bool(filled) == (stage >= 4), scene.name
        report.append({"scene": scene.name, "vertices": evaluated, "continuous_deck": bool(spans),
                       "blocked_fountain_mouth": bool(filled)})
    assert len(report) == 12, len(report)
    return report


def build():
    origin = bpy.context.window.scene
    scenes = []
    mats = palette()
    try:
        for family, model in zip(FAMILIES, (bridge, fountain)):
            for stage, label in enumerate(STAGES):
                scene = bpy.data.scenes.new(f"{family} {stage + 1} · {label}")
                bpy.context.window.scene = scene
                scene["family"] = family
                scene["midas_stage"] = stage
                scene["capture_id"] = f"{family.lower()}_{stage + 1}"
                scene["study_note"] = "Estado cenográfico experimental da Maldição de Midas."
                model(stage, mats)
                presentation(scene, family, mats)
                scenes.append(scene)
        report = audit(scenes)
        CAPTURES.mkdir(parents=True, exist_ok=True)
        bpy.data.libraries.write(str(LIBRARY), set(scenes), fake_user=True, compress=True)
        print("MIDAS LANDSCAPE BUILT", len(scenes), max(row["vertices"] for row in report), LIBRARY)
    finally:
        bpy.context.window.scene = origin


def review():
    scenes = sorted((s for s in bpy.data.scenes if "midas_stage" in s), key=lambda s: s["capture_id"])
    report = audit(scenes)
    if "--verify-study" in sys.argv:
        print("MIDAS LANDSCAPE VERIFIED", len(scenes), max(row["vertices"] for row in report))
        return
    for scene in scenes:
        bpy.context.window.scene = scene
        scene.render.filepath = str(CAPTURES / f"{scene['capture_id']}.png")
        bpy.ops.render.render(write_still=True, scene=scene.name)
        print("MIDAS LANDSCAPE FRAME", scene["capture_id"], flush=True)
        if scene["midas_stage"] not in (0, 5):
            continue
        previous = scene.camera
        scene.camera = next(camera for camera in scene.objects if camera.get("role") == "exploration")
        scene.render.filepath = str(CAPTURES / f"{scene['capture_id']}_pov_raw.png")
        bpy.ops.render.render(write_still=True, scene=scene.name)
        scene.camera = previous
    bpy.context.window.scene = next(s for s in scenes if s["capture_id"] == "ponte_6")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE), copy=True, compress=True)
    (CAPTURES / "model_audit.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print("MIDAS LANDSCAPE RENDERED", len(report), "max vertices", max(row["vertices"] for row in report), flush=True)


if __name__ == "__main__":
    if "--render-study" in sys.argv or "--verify-study" in sys.argv:
        review()
    else:
        build()
