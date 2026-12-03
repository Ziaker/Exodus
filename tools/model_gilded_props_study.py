"""Blender-only Midas and Golden Locks studies from prompt sections 12, 15 and 20."""

import math
import runpy
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw/interacoes_estudo"
SOURCE = OUTPUT / "Midas_e_Fechaduras.blend"
LIBRARY = ROOT / "captures/gilded_prop_studies/D03_Study_Library.blend"
CAPTURES = ROOT / "captures/gilded_prop_studies"
LIB = runpy.run_path(str(ROOT / "tools/model_gilded_landmarks.py"))
material, slab, pillar, wheel = (LIB[name] for name in ("material", "slab", "pillar", "wheel"))

MIDAS = ("original", "veias", "incrustacao", "expansao", "deformacao", "assimilacao")
LOCKS = ("inscricao", "chave", "pagamento")


def look_at(obj, point):
    obj.rotation_euler = (Vector(point) - obj.location).to_track_quat("-Z", "Y").to_euler()


def area(scene, name, at, color, power, size):
    data = bpy.data.lights.new(name, "AREA")
    data.energy, data.color, data.shape, data.size = power, color, "DISK", size
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = at
    look_at(obj, (0, 0, 1.1))


def weather(mat):
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    base = tuple(shader.inputs["Base Color"].default_value)
    coords = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 8.0
    noise.inputs["Detail"].default_value = 4.0
    noise.inputs["Roughness"].default_value = .73
    links.new(coords.outputs["Object"], noise.inputs["Vector"])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = .21
    ramp.color_ramp.elements[0].color = tuple(c * .18 for c in base[:3]) + (1,)
    ramp.color_ramp.elements[1].position = .78
    ramp.color_ramp.elements[1].color = tuple(c * 1.19 for c in base[:3]) + (1,)
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], shader.inputs["Base Color"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = .27
    bump.inputs["Distance"].default_value = .055
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])


def stage(scene, mat):
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 400
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.world = bpy.data.worlds.new("D03 · Dark mineral environment")
    scene.world.use_nodes = True
    background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs["Color"].default_value = (.025, .019, .014, 1)
    background.inputs["Strength"].default_value = .27
    slab("Neutral study base", (0, 0, -.13), (10.5, 8, .19), 0, mat["ground"], 55)
    data = bpy.data.cameras.new("Fixed comparison camera")
    camera = bpy.data.objects.new(data.name, data)
    scene.collection.objects.link(camera)
    camera.location = (2.6, -6.7, 2.82)
    look_at(camera, (0, 0, 1.16))
    data.lens = 40
    scene.camera = camera
    area(scene, "Amber lateral light", (-3, -3, 5), (1, .69, .38), 690, 4.1)
    area(scene, "Silver exterior light", (2, 3, 4.4), (.64, .72, 1), 550, 3.0)
    area(scene, "Soft frontal light", (2, -4, 2.6), (1, .83, .63), 185, 2.2)


def gate_frame(mat):
    for side in (-1, 1):
        slab("Basalt threshold foot", (side * 1.04, .0, .12), (.51, .72, .25), side * .11, mat["stone"], 4 + side)
        for layer in range(4):
            slab("Displaced jamb", (side * (.93 + layer * .04), .04 * layer, .37 + .47 * layer),
                 (.41 + .06 * (layer % 2), .47, .52), side * (.09 + .06 * layer), mat["stone"], layer + side * 7)
    slab("Cracked lintel", (.28, .10, 2.21), (2.44, .62, .36), -.16, mat["stone"], 13)


def midas(stage_index, mat):
    gate_frame(mat)
    deform = max(0, stage_index - 3)
    leaf = slab("The same gate leaf", (.025 * stage_index, .02, 1.06 - .09 * deform),
                (1.53 + .13 * deform, .22 + .12 * deform, 1.82 - .10 * deform),
                -.06 * deform, mat["stone"] if stage_index < 5 else mat["old_gold"], 7)
    leaf["transmutation_study"] = MIDAS[stage_index]
    if not stage_index:
        return
    for k in range(3 + stage_index * 2):
        a = k * 2.399
        r = .12 + .052 * k
        offset = (r * math.cos(a), -.115 - .035 * deform, 1.12 + r * math.sin(a) * 1.4)
        length = .17 + .059 * k
        if stage_index < 3 or k % 2 == 0:
            seam = slab("Exposed gold seam", offset, (length, .024, .018 + .009 * stage_index),
                        0, mat["seam"], k)
            rotation = Matrix.Rotation(a, 3, "Y")
            for vertex in seam.data.vertices:
                vertex.co = Vector(offset) + rotation @ (vertex.co - Vector(offset))
        if stage_index >= 2:
            width = .08 + .036 * stage_index + .018 * (k % 3)
            slab("Mineral growth across the pivot", (offset[0], -.17 - .027 * k * deform, offset[2]),
                 (width, width * (1 + deform * .21), width * (1.14 + deform * .6)),
                 a * .27, mat["raw_gold"] if k % 3 == 0 else mat["old_gold"], k + 83)
    if stage_index >= 3:
        for k in range(stage_index + 2):
            angle = k * .73
            slab("Fused mineral tongue", (.55 + .10 * math.cos(angle), -.20 - .065 * k, .26 + .19 * k),
                 (.17 + stage_index * .045, .12 + .045 * k, .21 + .08 * deform),
                 angle, mat["raw_gold"] if k % 3 == 1 else mat["old_gold"], 64 + k)
    if stage_index == 5:
        for k in range(6):
            slab("Gate joined to jamb", (.79 + .07 * math.sin(k), -.11 - .04 * k, .26 + k * .31),
                 (.62, .32 + .055 * k, .28 + (k % 2) * .17), -.30 + k * .14,
                 mat["old_gold"], 88 + k)


def glyph_plate(x, z, symbol, mat):
    slab("Inscription tablet", (x, -.245, z), (.26, .08, .33), 0, mat["bronze"], 75 + symbol)
    # These strokes are placeholders for the art study, not a combination or a script.
    for i in range(2 + symbol):
        mark = slab("Abstract incised stroke", (x - .075 + i * .047, -.29, z + .015 * (-1) ** i),
                    (.018, .018, .17 - .016 * i), 0, mat["ground"], 12 + i)
        mark["decorative_study"] = True


def lock(kind, mat, scene):
    gate_frame(mat)
    hinge = bpy.data.objects.new("Gate movement study", None)
    scene.collection.objects.link(hinge)
    fixed = set(scene.objects)
    slab("Coffer gate", (0, -.075, 1.04), (1.61, .30, 1.82), -.025, mat["old_gold"], 103)
    if kind == "inscricao":
        for i in range(3):
            glyph_plate(-.40 + i * .41, 1.12, i, mat)
    elif kind == "chave":
        wheel("Socket for a tooth key", 0, -.28, 1.13, .29, .058, mat["bronze"], .01)
        slab("Key socket", (0, -.316, 1.08), (.092, .018, .27), .04, mat["ground"], 11)
    else:
        slab("Coin slot above the trough", (.04, -.31, 1.13), (.43, .077, .073), -.04, mat["ground"], 71)
        for side in (-1, 1):
            slab("Broken lip of payment trough", (side * .31, -.52, .80), (.13, .57, .33), side * .19, mat["old_gold"], 21 + side)
        slab("Payment trough bed", (0, -.61, .69), (.69, .61, .14), -.02, mat["bronze"], 44)
        for i in range(4):
            pillar("Deposited coin study", .13 * math.cos(i * 2.4), -.8 + .11 * math.sin(i * 2.4),
                   [(.77 + .016 * i, .061, 0, .3), (.795 + .016 * i, .061, 0, .3)], mat["raw_gold"])
    hinge.location.x = -.79
    for obj in set(scene.objects) - fixed:
        obj.parent = hinge
        obj.location.x += .79
    if kind == "inscricao":
        glyph_plate(-1.19, .68, 1, mat)
        glyph_plate(1.17, .84, 2, mat)
    elif kind == "chave":
        pillar("Loose tooth-shaped key study", 1.46, -.7,
               [(.12, .08, .04, .24), (.24, .14, 0, .17), (.46, .10, -.06, .58)], mat["ivory"])
    # The presentation keyframes show the same leaf moving. They set no timing in-game.
    for frame, opening in ((1, 0), (18, 0), (58, -1.35)):
        hinge.rotation_euler.z = opening
        hinge.keyframe_insert(data_path="rotation_euler", frame=frame)
    scene.frame_end = 58
    scene.frame_set(1)


def build():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    previous = bpy.context.window.scene
    mats = {
        "ground": material("D03 Study | Oily black", (.022, .014, .009), .28),
        "stone": material("D03 Study | Moulded basalt", (.122, .091, .064)),
        "bronze": material("D03 Study | Oxidized bronze", (.231, .108, .041), .53),
        "old_gold": material("D03 Study | Tarnished gold", (.366, .213, .056), .66),
        "raw_gold": material("D03 Study | Crystalline gold", (.677, .433, .094), .61),
        "seam": material("D03 Study | Exposed seam", (.64, .34, .058), .37, .22),
        "ivory": material("D03 Study | Mineralized tooth", (.51, .44, .31), .24),
    }
    for mat in mats.values():
        weather(mat)
    scenes = set()
    try:
        for i, name in enumerate(MIDAS):
            scene = bpy.data.scenes.new(f"D03 Midas {i + 1} {name}")
            bpy.context.window.scene = scene
            scene["capture_id"] = f"midas_{i + 1}_{name}"
            midas(i, mats)
            stage(scene, mats)
            scenes.add(scene)
        for kind in LOCKS:
            scene = bpy.data.scenes.new(f"D03 Lock {kind}")
            bpy.context.window.scene = scene
            scene["capture_id"] = "lock_" + kind
            lock(kind, mats, scene)
            stage(scene, mats)
            scenes.add(scene)
        counts = {s.name: sum(len(o.data.vertices) for o in s.objects if o.type == "MESH") for s in scenes}
        assert len(scenes) == 9 and max(counts.values()) <= 3000, counts
        LIBRARY.parent.mkdir(parents=True, exist_ok=True)
        bpy.data.libraries.write(str(LIBRARY), scenes, fake_user=True, compress=True)
        print(f"Study scene count: {len(scenes)}. Max source vertices: {max(counts.values())}. {LIBRARY}")
    finally:
        bpy.context.window.scene = previous


def render():
    CAPTURES.mkdir(parents=True, exist_ok=True)
    studies = [s for s in bpy.data.scenes if s.get("capture_id")]
    assert len(studies) == 9
    for scene in studies:
        bpy.context.window.scene = scene
        capture_id = scene.get("capture_id")
        if capture_id:
            scene.frame_set(1)
            scene.render.filepath = str(CAPTURES / (capture_id + ".png"))
            bpy.ops.render.render(write_still=True, scene=scene.name)
            if capture_id.startswith("lock_"):
                hinge = next(o for o in scene.objects if o.name.startswith("Gate movement study"))
                assert abs(hinge.rotation_euler.z) < .01, (capture_id, hinge.rotation_euler.z)
                scene.frame_set(scene.frame_end)
                assert abs(hinge.rotation_euler.z + 1.35) < .01, (capture_id, hinge.rotation_euler.z)
                scene.render.filepath = str(CAPTURES / (capture_id + "_aberta.png"))
                bpy.ops.render.render(write_still=True, scene=scene.name)
                scene.frame_set(1)
    bpy.context.window.scene = next(s for s in studies if s.get("capture_id") == "midas_1_original")
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE), copy=True)


if __name__ == "__main__":
    if "--render-studies" in sys.argv:
        render()
    else:
        build()
