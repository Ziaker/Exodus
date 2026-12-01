"""Build the five open vaults and animated sky as editable Blender scenes and GLBs."""
import math
import random
from pathlib import Path

import bpy
from mathutils import Vector, noise

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/generated/survival/the_gilded_maw/blender_models"
OUT.mkdir(parents=True, exist_ok=True)


def material(name, color, metal=0, glow=0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    bsdf = next(node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = 0.83
    bsdf.inputs["Emission Color"].default_value = (*color, 1)
    bsdf.inputs["Emission Strength"].default_value = glow
    return mat


def mesh(name, verts, faces, mat, parent=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.parent = parent
    return obj


def pillar(name, x, y, rings, mat):
    # Cross sections chip, shift and twist independently along the column.
    profile = [(-0.78, -1), (0.52, -1), (1, -0.48), (1, 0.69),
               (0.62, 1), (-0.65, 1), (-1, 0.54), (-1, -0.52)]
    verts = []
    for z, radius, shift, twist in rings:
        for u, v in profile:
            verts.append((x + shift + radius * (u * math.cos(twist) - v * math.sin(twist)),
                          y + radius * (u * math.sin(twist) + v * math.cos(twist)), z))
    faces = [tuple(reversed(range(8)))]
    for base in range(0, len(verts) - 8, 8):
        for i in range(8):
            j = (i + 1) % 8
            faces.append((base + i, base + j, base + j + 8, base + i + 8))
    faces.append(tuple(range(len(verts) - 8, len(verts))))
    return mesh(name, verts, faces, mat)


def beam(name, start, end, width, mat):
    dx, dy = end[0] - start[0], end[1] - start[1]
    length = math.hypot(dx, dy)
    u, v = -dy / length * width, dx / length * width
    a, b, c, d = [(start[0] + u, start[1] + v, start[2]),
                     (start[0] - u, start[1] - v, start[2] - 0.09),
                     (end[0] - u, end[1] - v, end[2]),
                     (end[0] + u, end[1] + v, end[2] + 0.17)]
    verts = [a, b, c, d] + [(x, y, z + 0.23) for x, y, z in (a, b, c, d)]
    return mesh(name, verts, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
                              (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], mat)


def vault(index, stone, gold, copper, silver):
    names = ["Cantilevers", "Inverted aqueduct", "Broken ledger crown", "Lock gallery", "Mineral jaw"]
    bpy.context.scene.name = names[index]
    rng = random.Random(index + 41)
    corners = [(-1.62, -1.57), (1.63, -1.59), (1.59, 1.61), (-1.66, 1.56)]
    heights = [(1.96, 2.48, 1.65, 2.20), (2.48, 2.10, 2.38, 1.81),
               (1.66, 2.45, 2.21, 2.55), (2.55, 2.46, 2.55, 2.32),
               (2.28, 1.75, 2.47, 2.11)][index]
    for i, (x, y) in enumerate(corners):
        height = heights[i]
        lean = rng.uniform(-0.21, 0.21)
        pillar(f"Ruin pier {i}", x, y, [(0, .34, 0, 0), (.18, .33, .03, .11),
               (.29, .23, 0, .06), (height * .61, .19, lean * .4, -.11),
               (height, .27, lean, .36), (height + .19, .18, lean, .43)], stone)
        # The split exposes the glowing metal seam on the inward face of each pier.
        pillar(f"GoldCore{i}", x * .87, y * .87, [(.15, .07, 0, 0), (.30, .13, .05, .28),
               (.68, .07, -.025, .62), (1.00, .10, .03, .74), (1.26, .037, .01, .92)], gold)
        pillar(f"Split mineral {i}", x * .83, y * .91,
               [(0, .14, 0, 0), (.22, .16, -.03, .31), (.57 + .13 * i, .08, .08, .49)],
               [copper, silver, stone, copper][i])
    span = [((0, 1), (3, 2)), ((0, 3), (1, 2)), ((0, 1), (1, 2), (3, 2)),
            ((0, 3), (3, 2)), ((0, 1), (3, 2))][index]
    for i, j in span:
        start = (*corners[i], heights[i])
        end = (*corners[j], heights[j])
        beam(f"Fractured span {i}-{j}", start, end, .24, stone)
        if index in (1, 3):
            beam(f"Metal rail {i}-{j}", (start[0] * .78, start[1] * .78, start[2] + .25),
                 (end[0] * .78, end[1] * .78, end[2] + .16), .095, copper if index == 1 else silver)
    if index == 4:
        for i in range(9):
            x = -1.42 + i * .35
            pillar(f"Vault tooth {i}", x, -1.58, [(1.45 + rng.random() * .34, .045, 0, 0),
                   (1.86, .13, rng.uniform(-.12, .12), .32), (2.16, .18, .05, -.15)],
                   silver if i % 3 else gold)


def cloud_material():
    width, height = 512, 256
    pixels = []
    for y in range(height):
        lat = math.pi * (y + .5) / height - math.pi / 2
        for x in range(width):
            angle = math.tau * (x + .5) / width
            p = Vector((math.cos(angle) * math.cos(lat), math.sin(angle) * math.cos(lat), math.sin(lat)))
            warp = noise.noise_vector(p * 2.8) * .29
            q = p + warp
            q.z *= 3.4
            f = noise.fractal(q * 3.6, 1.0, 2.0, 5)
            filaments = .5 + .5 * math.sin(q.z * 11 + f * 4.8)
            value = max(0.0, min(1.0, .42 + .60 * f + .23 * (filaments - .5)))
            halo = value ** 2.6
            pixels.extend((.044 + .66 * halo, .019 + .36 * halo, .008 + .074 * halo, 1.0))
    img = bpy.data.images.new("Turbulent gold clouds", width, height, alpha=False)
    img.colorspace_settings.name = "Linear Rec.709"
    img.pixels.foreach_set(pixels)
    img.pack()
    mat = material("Cloud layers", (.003, .002, .001), glow=1)
    bsdf = next(node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    return mat


def sky():
    scene = bpy.context.scene
    scene.name = "Gold cloud vault"
    scene.render.fps = 30
    scene.frame_end = 360
    segments = 40
    levels = [-1.26, -.88, -.58, -.34, -.13, .17, .43, .71, 1.02, 1.27, 1.55]
    rotor = bpy.data.objects.new("Cloud drift", None)
    scene.collection.objects.link(rotor)
    faces = []
    verts = []
    for j, latitude in enumerate(levels):
        for i in range(segments):
            a = math.tau * i / segments
            b = latitude + (.10 * math.sin(a * 3 + j) + .075 * math.sin(a * 7 - j)) * math.cos(latitude)
            verts.append((23 * math.cos(b) * math.cos(a), 23 * math.cos(b) * math.sin(a), 23 * math.sin(b)))
    for j in range(len(levels) - 1):
        for i in range(segments):
            n = (i + 1) % segments
            faces.append((j * segments + i, (j + 1) * segments + i,
                          (j + 1) * segments + n, j * segments + n))
    dome = mesh("Cloud dome", verts, faces, cloud_material(), rotor)
    uv = dome.data.uv_layers.new(name="Spherical cloud map")
    for face in dome.data.polygons:
        i = face.index % segments
        j = face.index // segments
        left, right = i / segments, (i + 1) / segments
        bottom = (levels[j] + math.pi / 2) / math.pi
        top = (levels[j + 1] + math.pi / 2) / math.pi
        for loop, coord in zip(face.loop_indices, ((left, bottom), (left, top), (right, top), (right, bottom))):
            uv.data[loop].uv = coord
    for f in range(1, 362, 90):
        rotor.rotation_euler.z = (f - 1) / 360 * math.tau
        rotor.keyframe_insert(data_path="rotation_euler", frame=f)
    for action in bpy.data.actions:
        for curve in action.layers[0].strips[0].channelbags[0].fcurves:
            for key in curve.keyframe_points:
                key.interpolation = "LINEAR"
    scene.frame_set(1)


def export(scene, filename):
    bpy.context.window.scene = scene
    count = sum(len(o.data.vertices) for o in scene.objects if o.type == "MESH")
    assert count <= 3000, (filename, count)
    bpy.ops.export_scene.gltf(filepath=str(OUT / (filename + ".glb")), export_format="GLB",
                              use_active_scene=True, export_animation_mode="ACTIVE_ACTIONS")
    print(f"GLB {filename}: {count} source vertices")


def main():
    stone = material("Blackened limestone", (.105, .067, .041), 0, .13)
    gold = material("Split emissive gold", (.68, .30, .043), .23, .48)
    copper = material("Oxidized copper", (.33, .12, .055), .30, .22)
    silver = material("Silver with slag", (.37, .38, .32), .25, .19)
    for i in range(5):
        scene = bpy.data.scenes.new(f"Vault {i + 1}")
        bpy.context.window.scene = scene
        vault(i, stone, gold, copper, silver)
        export(scene, f"vault_{i + 1}")
    scene = bpy.data.scenes.new("Sky")
    bpy.context.window.scene = scene
    sky()
    export(scene, "gold_cloud_vault")
    bpy.context.window.scene = bpy.data.scenes["Cantilevers"]
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT.parent / "The_Gilded_Maw_Open_Vaults.blend"))


if __name__ == "__main__":
    main()
