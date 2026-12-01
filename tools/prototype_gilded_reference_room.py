from __future__ import annotations

import math
import random
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(r"C:\Users\zerke\OneDrive\Área de Trabalho\Exodus")
OUT_IMAGE = ROOT / "captures" / "the_gilded_maw_reference_room.png"
OUT_BLEND = ROOT / "assets" / "generated" / "ambiente-e-interacoes" / "the_gilded_maw" / "malhas_3000" / "The_Gilded_Maw_reference_room.blend"
RNG = random.Random(31703)


def create_isolated_scene() -> bpy.types.Scene:
    # Never touch the user's currently open scene. Rebuilding only this namespaced
    # prototype makes repeated runs safe while preserving every unrelated object.
    old = bpy.data.scenes.get("Gilded Maw Reference Room")
    if old is not None:
        bpy.data.scenes.remove(old)
    scene = bpy.data.scenes.new("Gilded Maw Reference Room")
    bpy.context.window.scene = scene
    return scene


def material(name: str, base: tuple[float, float, float, float], roughness: float,
             metallic: float = 0.0, emission: tuple[float, float, float, float] | None = None,
             emission_strength: float = 0.0, noise_scale: float = 4.0, bump_strength: float = 0.2) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.inputs["Base Color"].default_value = base
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    if emission is not None:
        shader.inputs["Emission Color"].default_value = emission
        shader.inputs["Emission Strength"].default_value = emission_strength
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 2.0
    noise.inputs["Roughness"].default_value = 0.72
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.22
    ramp.color_ramp.elements[0].color = tuple(max(0.0, c * 0.42) for c in base[:3]) + (1.0,)
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = tuple(min(1.0, c * 1.16) for c in base[:3]) + (1.0,)
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.18
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], shader.inputs["Base Color"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    links.new(shader.outputs["BSDF"], out.inputs["Surface"])
    return mat


def cube(name: str, loc, scale, mat, rot=(0.0, 0.0, 0.0), bevel=0.05, warp=0.0):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if warp:
        for vertex in obj.data.vertices:
            vertex.co.x += RNG.uniform(-warp, warp)
            vertex.co.y += RNG.uniform(-warp, warp)
            vertex.co.z += RNG.uniform(-warp, warp)
    obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("eroded edges", "BEVEL")
        mod.width = bevel
        mod.segments = 1
    return obj


def arch_block(name: str, angle: float, radius: float, center, mat, depth=0.55, size=0.68):
    x = center[0] + math.sin(angle) * radius
    z = center[2] + math.cos(angle) * radius
    return cube(name, (x, center[1], z), (size, depth, size * 0.72), mat,
                rot=(0.0, angle, -angle), bevel=0.08, warp=0.07)


def coin(name: str, loc, radius: float, mat, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=radius, depth=0.055,
                                        location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def look_at(obj: bpy.types.Object, target: tuple[float, float, float]) -> None:
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def add_light(name, kind, loc, color, energy, size=1.0, target=None):
    data = bpy.data.lights.new(name, kind)
    data.color = color
    data.energy = energy
    if kind == "AREA":
        data.shape = "DISK"
        data.size = size
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = loc
    obj.visible_camera = False
    if target is not None:
        look_at(obj, target)
    return obj


def build_room() -> None:
    scene = create_isolated_scene()
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 816
    scene.render.resolution_y = 624
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    scene.render.filepath = str(OUT_IMAGE)
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.look = "AgX - Medium High Contrast"
    # The mandatory overworld filter crushes midtones; this exposure is authored for
    # the in-game result rather than for the unfiltered Blender preview.
    scene.view_settings.exposure = 1.35
    scene.world = bpy.data.worlds.new("Gilded Maw Reference World")
    scene.world.color = (0.004, 0.005, 0.004)

    stone = material("dead limestone", (0.115, 0.105, 0.085, 1), 0.96, noise_scale=3.1, bump_strength=0.42)
    soot = material("soot-black stone", (0.027, 0.026, 0.021, 1), 0.98, noise_scale=5.4, bump_strength=0.38)
    tarnish = material("tarnished gold", (0.23, 0.145, 0.035, 1), 0.8, 0.68, noise_scale=6.2, bump_strength=0.34)
    lit_gold = material("sick gold fissure", (0.29, 0.18, 0.035, 1), 0.73, 0.54,
                        (0.88, 0.32, 0.025, 1), 0.42, noise_scale=7.8, bump_strength=0.27)
    verdigris = material("verdigris bronze", (0.035, 0.105, 0.075, 1), 0.86, 0.56, noise_scale=8.0, bump_strength=0.36)
    copper = material("buried copper", (0.28, 0.072, 0.02, 1), 0.8, 0.64, noise_scale=7.2, bump_strength=0.3)
    silver = material("blackened silver", (0.29, 0.30, 0.27, 1), 0.72, 0.78, noise_scale=8.6, bump_strength=0.27)

    # Enclosed stage: floor, rear wall, side walls and a low ceiling all enter the frame.
    cube("Floor bed", (0, 2.0, -0.38), (7.6, 7.0, 0.35), soot, bevel=0.0, warp=0.03)
    for row in range(5):
        for col in range(6):
            x = -5.0 + col * 2.0 + RNG.uniform(-0.08, 0.08)
            y = -1.3 + row * 2.25 + RNG.uniform(-0.08, 0.08)
            z = RNG.uniform(-0.03, 0.05)
            cube(f"worn slab {row:02d}-{col:02d}", (x, y, z),
                 (0.91 + RNG.uniform(-0.07, 0.04), 1.02 + RNG.uniform(-0.08, 0.04), 0.09),
                 stone if (row + col) % 4 else soot,
                 rot=(RNG.uniform(-0.015, 0.015), RNG.uniform(-0.018, 0.018), RNG.uniform(-0.025, 0.025)),
                 bevel=0.035, warp=0.035)

    cube("rear wall", (0, 8.45, 3.2), (7.5, 0.52, 3.45), soot, bevel=0.11, warp=0.08)
    cube("left wall", (-7.1, 2.2, 3.05), (0.52, 6.75, 3.3), stone, rot=(0.0, 0.0, -0.02), bevel=0.12, warp=0.09)
    cube("right wall", (7.1, 2.2, 3.05), (0.52, 6.75, 3.3), stone, rot=(0.0, 0.0, 0.025), bevel=0.12, warp=0.09)
    cube("broken ceiling left", (-3.95, 2.7, 6.18), (3.22, 5.55, 0.26), soot,
         rot=(0.025, -0.05, 0.03), bevel=0.08, warp=0.11)
    cube("broken ceiling right", (4.05, 3.25, 6.35), (2.95, 4.65, 0.25), soot,
         rot=(-0.035, 0.07, -0.04), bevel=0.08, warp=0.11)
    cube("ceiling scar behind gap", (0.0, 3.7, 6.62), (1.5, 4.35, 0.18), soot,
         rot=(0.015, 0.0, -0.025), bevel=0.06, warp=0.08)

    # Rear focal architecture: a vault / mouth / lock, read as ancient masonry rather than clean ingots.
    center = (0.0, 8.0, 2.25)
    for i in range(11):
        angle = -1.18 + i * (2.36 / 10.0)
        arch_block(f"vault voussoir {i:02d}", angle, 3.15, center, tarnish if i % 3 else stone,
                   depth=0.78, size=0.62 + (0.08 if i in (0, 10) else 0.0))
    cube("vault left pier", (-3.0, 7.88, 1.6), (0.7, 0.78, 1.65), stone,
         rot=(0.02, -0.03, -0.08), bevel=0.1, warp=0.08)
    cube("vault right pier", (3.0, 7.88, 1.6), (0.7, 0.78, 1.65), stone,
         rot=(-0.02, 0.04, 0.08), bevel=0.1, warp=0.08)
    cube("sealed inner door", (0, 8.0, 1.65), (2.18, 0.66, 1.75), verdigris, bevel=0.12, warp=0.06)
    for ring in range(2):
        for i in range(8):
            angle = i * math.tau / 8.0 + ring * 0.17
            radius = 0.72 + ring * 0.63
            x = math.cos(angle) * radius
            z = 1.7 + math.sin(angle) * radius
            cube(f"broken lock {ring}-{i}", (x, 7.24, z),
                 (0.15 + ring * 0.025, 0.13, 0.3), lit_gold if (i + ring) % 5 == 0 else tarnish,
                 rot=(angle * 0.35, angle, angle), bevel=0.035, warp=0.025)

    # Layered side architecture creates depth without narrowing the center reserved for sprites.
    for side in (-1, 1):
        for depth in range(3):
            x = side * (5.9 - depth * 0.38)
            y = 5.9 - depth * 2.25
            cube(f"side buttress {side}-{depth}", (x, y, 2.05 + depth * 0.12),
                 (0.58, 0.92, 2.15), stone if depth % 2 else soot,
                 rot=(0.0, side * (0.05 + depth * 0.025), side * (0.04 - depth * 0.012)),
                 bevel=0.09, warp=0.075)
            cube(f"embedded gold {side}-{depth}", (x - side * 0.5, y - 0.12, 1.22 + depth * 0.44),
                 (0.17, 0.5, 0.26 + depth * 0.06), lit_gold,
                 rot=(side * 0.12, depth * 0.14, side * (0.18 + depth * 0.08)), bevel=0.045, warp=0.04)

    # Hanging crooked scale: foreground silhouette and greed motif, above character space.
    cube("hanging beam", (1.15, 2.75, 5.18), (2.35, 0.12, 0.15), verdigris,
         rot=(0.06, 0.18, -0.11), bevel=0.035, warp=0.025)
    for side in (-1, 1):
        x = 1.15 + side * 1.65
        cube(f"chain {side}", (x, 2.78, 4.05 - (0.22 if side > 0 else 0)), (0.045, 0.045, 1.0), tarnish,
             rot=(0.04 * side, 0.0, 0.05 * side), bevel=0.018, warp=0.01)
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.82 if side < 0 else 0.58,
                                            depth=0.12, location=(x, 2.78, 3.0 - (0.45 if side > 0 else 0)),
                                            rotation=(math.pi / 2, 0, 0))
        pan = bpy.context.object
        pan.name = f"scale pan {side}"
        pan.data.materials.append(tarnish)
        bevel = pan.modifiers.new("eroded rim", "BEVEL")
        bevel.width = 0.045
        bevel.segments = 1

    # Debris and tiny gold seams anchor the foreground without becoming a close wall.
    for i in range(10):
        side = -1 if i % 2 == 0 else 1
        x = side * RNG.uniform(4.1, 6.25)
        y = RNG.uniform(-1.1, 5.8)
        cube(f"fallen masonry {i:02d}", (x, y, RNG.uniform(0.08, 0.22)),
             (RNG.uniform(0.25, 0.72), RNG.uniform(0.18, 0.48), RNG.uniform(0.12, 0.28)),
             stone if i % 3 else tarnish,
             rot=(RNG.uniform(-0.3, 0.3), RNG.uniform(-0.3, 0.3), RNG.uniform(-0.5, 0.5)),
             bevel=0.045, warp=0.06)
    for i in range(7):
        cube(f"floor gold seam {i:02d}", (-3.15 + i * 1.05, 4.65 + math.sin(i) * 0.38, 0.12),
             (0.34, 0.06, 0.025), lit_gold, rot=(0.0, 0.0, -0.42 + i * 0.16), bevel=0.018, warp=0.018)

    # Material history on the floor: separate, dirty piles of the three approved metals.
    # They sit in the lateral thirds so four 2D figures can still occupy the central aisle.
    metal_piles = (
        ("gold", tarnish, (-3.95, 3.7), 0.47),
        ("copper", copper, (-4.25, 1.05), 0.5),
        ("silver", silver, (4.15, 1.55), 0.49),
    )
    for label, mat, origin, radius in metal_piles:
        for i in range(7):
            angle = i * 2.27 + (0.4 if label == "silver" else 0.0)
            x = origin[0] + math.cos(angle) * (0.18 + 0.09 * i)
            y = origin[1] + math.sin(angle) * (0.13 + 0.075 * i)
            coin(f"{label} floor coin {i:02d}", (x, y, 0.16 + i * 0.016), radius * (0.72 + 0.06 * (i % 3)), mat,
                 rot=(RNG.uniform(-0.12, 0.12), RNG.uniform(-0.12, 0.12), angle * 0.31))

    # Broken coffer and debt tablets supply the object-level storytelling present in the
    # pre-rendered references without turning the room into an open blockout.
    cube("half-buried coffer", (-5.5, 5.65, 0.42), (0.72, 0.46, 0.36), soot,
         rot=(0.04, -0.08, -0.24), bevel=0.07, warp=0.055)
    cube("coffer torn band", (-5.44, 5.38, 0.52), (0.76, 0.10, 0.09), tarnish,
         rot=(0.08, -0.08, -0.24), bevel=0.025, warp=0.02)
    for i, mat in enumerate((copper, silver, tarnish, copper)):
        side = -1.0 if i < 2 else 1.0
        cube(f"discarded debt tablet {i:02d}", (side * (5.5 - 0.35 * (i % 2)), 3.15 + 0.58 * i, 0.24),
             (0.34, 0.48, 0.055), mat,
             rot=(RNG.uniform(-0.12, 0.12), RNG.uniform(-0.16, 0.16), side * (0.32 + i * 0.18)),
             bevel=0.028, warp=0.025)

    # Fixed frontal dungeon-crawler camera, but composed like a PS1 pre-rendered room.
    camera_data = bpy.data.cameras.new("Player view")
    camera = bpy.data.objects.new("Player view", camera_data)
    scene.collection.objects.link(camera)
    camera.location = (0.0, -7.6, 2.25)
    camera_data.lens = 31.0
    camera_data.sensor_width = 36.0
    look_at(camera, (0.0, 3.35, 2.05))
    scene.camera = camera

    add_light("cold ceiling residue", "AREA", (-2.8, 1.0, 5.7), (0.15, 0.22, 0.18), 410, 4.5, (0, 2.0, 0.4))
    add_light("camera fill", "AREA", (0.0, -5.8, 3.8), (0.20, 0.24, 0.20), 205, 5.5, (0, 3.6, 1.35))
    add_light("vault gold bounce", "AREA", (0.0, 6.7, 3.2), (1.0, 0.29, 0.035), 225, 2.6, (0, 2.8, 1.2))
    add_light("vault readability", "AREA", (-4.6, 5.2, 4.1), (0.30, 0.25, 0.16), 115, 3.2, (0, 7.7, 2.1))
    left_light = add_light("left fissure", "POINT", (-5.0, 3.2, 1.25), (0.95, 0.28, 0.035), 42, 1.0)
    left_light.data.shadow_soft_size = 1.0
    right_light = add_light("right fissure", "POINT", (5.0, 4.7, 1.7), (0.95, 0.26, 0.03), 34, 1.0)
    right_light.data.shadow_soft_size = 0.9

    scene.render.filepath = str(OUT_IMAGE)
    OUT_IMAGE.parent.mkdir(parents=True, exist_ok=True)
    OUT_BLEND.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.render.render(write_still=True)

    depsgraph = bpy.context.evaluated_depsgraph_get()
    total = 0
    for obj in scene.objects:
        if obj.type == "MESH":
            evaluated = obj.evaluated_get(depsgraph)
            mesh = evaluated.to_mesh()
            total += len(mesh.vertices)
            evaluated.to_mesh_clear()
    print(f"REFERENCE_ROOM_RENDER={OUT_IMAGE}")
    print(f"REFERENCE_ROOM_BLEND={OUT_BLEND}")
    print(f"EVALUATED_VERTICES={total}")
    if total > 3000:
        raise RuntimeError(f"Reference room exceeds 3000 evaluated vertices: {total}")
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND), copy=True)


build_room()
