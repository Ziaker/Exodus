"""Editable Blender models implementing the five spatial briefs in section 14."""
import math
import json
import random
import runpy
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Vector, noise

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/generated/survival/the_gilded_maw/landmarks"
LIB = runpy.run_path(str(ROOT / "tools/model_gilded_open_vaults.py"))
mesh, material, pillar = (LIB[k] for k in ("mesh", "material", "pillar"))
NAMES = ("Broken Mint", "Fountains of Midas", "Sea of Hoards", "Lock Cathedral", "Gilded Maw")


def slab(name, at, dimensions, angle, mat, seed):
    rng = random.Random(seed)
    vertices = []
    for z in (-1, 1):
        for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            u = (x + rng.uniform(-.18, .18)) * dimensions[0] / 2
            v = (y + rng.uniform(-.18, .18)) * dimensions[1] / 2
            vertices.append((at[0] + u * math.cos(angle) - v * math.sin(angle),
                             at[1] + u * math.sin(angle) + v * math.cos(angle),
                             at[2] + (z + rng.uniform(-.24, .24)) * dimensions[2] / 2))
    return mesh(name, vertices, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
                                  (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], mat)


def tube(name, points, radius, mat, sides=8):
    verts, faces = [], []
    for i, (point, width) in enumerate(zip(points, radius)):
        tangent = (Vector(points[(i + 1) % len(points)]) - Vector(points[i - 1])).normalized()
        axis = tangent.cross(Vector((0, 1, 0))).normalized()
        if axis.length < .01:
            axis = tangent.cross(Vector((1, 0, 0))).normalized()
        other = tangent.cross(axis)
        for j in range(sides):
            theta = math.tau * j / sides
            verts.append(Vector(point) + width * (axis * math.cos(theta) + other * math.sin(theta)))
        if i:
            for j in range(sides):
                a = (i - 1) * sides
                k = (j + 1) % sides
                faces.append((a + j, a + k, a + sides + k, a + sides + j))
    faces.extend((tuple(reversed(range(sides))), tuple(range(len(verts) - sides, len(verts)))))
    return mesh(name, verts, faces, mat)


def wheel(name, x, y, z, radius, width, mat, wobble):
    points = [(x + radius * math.cos(a), y + wobble * math.sin(a * 2), z + radius * math.sin(a))
              for a in (math.tau * k / 16 for k in range(17))]
    return tube(name, points, [width] * len(points), mat, 5)


def fractured_light(name, x, y, height, m):
    pillar("Stone footing " + name, x, y, [(0, .25, 0, .08), (.21, .20, -.03, .2),
           (height, .13, .14, .49)], m["stone"])
    pillar("GoldCore" + name, x * .94, y * .92, [(.06, .08, 0, .2), (.32, .12, -.04, .6),
           (height * .7, .08, .03, .82), (height, .035, .12, .9)], m["light"])


def crust(mat):
    """Bake discoloration into a repeatable Blender texture for the exported GLB."""
    shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    color = tuple(shader.inputs["Base Color"].default_value[:3])
    size = 96
    pixels = []
    for y in range(size):
        b = math.tau * y / size
        for x in range(size):
            a = math.tau * x / size
            p = Vector((math.cos(a) * (2 + .7 * math.cos(b)),
                        math.sin(a) * (2 + .7 * math.cos(b)), math.sin(b) * .95))
            n = noise.fractal(p, 1.0, 2.0, 4)
            seams = math.sin(b * 8 + n * 3.1 + math.sin(a * 2))
            scale = max(.54, 1.16 + n * .47 + .13 * seams)
            pixels.extend(tuple(channel * scale for channel in color) + (1.0,))
    img = bpy.data.images.new(mat.name + " weathering", size, size)
    img.colorspace_settings.name = "Linear Rec.709"
    img.pixels.foreach_set(pixels)
    img.pack()
    image = mat.node_tree.nodes.new("ShaderNodeTexImage")
    image.image = img
    mat.node_tree.links.new(image.outputs["Color"], shader.inputs["Base Color"])


def surface_uv(scene):
    for obj in scene.objects:
        if obj.type == "MESH":
            project_mineral_uv(obj.data)


def project_mineral_uv(mesh, origin=(0, 0, 0)):
    uv = mesh.uv_layers.new(name="Mineral projection")
    for face in mesh.polygons:
        dominant = max(range(3), key=lambda axis: abs(face.normal[axis]))
        u, v = [axis for axis in range(3) if axis != dominant]
        for loop in face.loop_indices:
            vertex = mesh.vertices[mesh.loops[loop].vertex_index].co
            uv.data[loop].uv = ((vertex[u] + origin[u]) * .9, (vertex[v] + origin[v]) * 1.14)


def swell(name, path, mat):
    verts, faces = [], []
    for i, (x, y, z) in enumerate(path):
        width = min(1.0, .10 + min(i, len(path) - 1 - i) * .29)
        verts.extend(((x - .38 * width, y, -.045), (x + .38 * width, y, -.045),
                      (x + .29 * width, y, z * .41), (x + .15 * width, y, z * .92),
                      (x - .14 * width, y, z), (x - .33 * width, y, z * .56)))
        if i:
            for j in range(6):
                a = (i - 1) * 6
                k = (j + 1) % 6
                faces.append((a + j, a + 6 + j, a + 6 + k, a + k))
    faces.extend((tuple(range(6)), tuple(reversed(range(len(verts) - 6, len(verts))))))
    ob = mesh(name, verts, faces, mat)
    if path[0][1] > path[-1][1]:
        import bmesh
        data = bmesh.new()
        data.from_mesh(ob.data)
        bmesh.ops.reverse_faces(data, faces=list(data.faces))
        data.to_mesh(ob.data)
        data.free()
    return ob


def mint(variant, m):
    for side in (-1, 1):
        y = side * (1.46 + variant * .12)
        for i in range(5):
            at = (side * (1.38 - i * .19), y + .19 * math.sin(i * 2.5), .46 + .43 * i)
            slab(f"Dislocated ingot {side} {i}", at, (1.55 + i * .29, .95, .44),
                 side * (.17 + .22 * i), m["gold"] if i in (1, 4) else m["stone"], i + side * 10 + variant)
        fractured_light(str(side), side * 1.45, y, .76, m)
    if variant != 1:
        slab("Unsupported mint ceiling", (.44, -.47, 2.4), (3.72, .81, .42), -.56,
             m["black"], 32)


def fountains(variant, m):
    for j, (x, y) in enumerate(((-1.63, 1.65), (1.63, -1.65))):
        h = 2.37 - j * .36
        pillar(f"Inverted reservoir {j}", x, y, [(h - .2, .87, 0, .19), (h, .81, -.05, .4),
               (h + .55, .37, .19, .61)], m["stone"])
        pillar(f"Catch basin {j}", x, y, [(0, .57, 0, 0), (.14, .66, 0, .18),
               (.21, .58, 0, .11)], m["black"])
        for k in range(2 + (variant == 2)):
            path = [(x + .16 * k * math.sin(i * .43), y + .1 * k * math.sin(i * .68 + j),
                     .15 + i * h / 8) for i in range(9)]
            tube(f"Ascending money spine {j} {k}", path, [.054 + .028 * math.sin(i + k) for i in range(9)],
                 m["light"] if k == 1 else m["gold"], 5)
        for i in range(8 + (variant == 1)):
            t = i / (7 + (variant == 1))
            at = (x + .31 * math.sin(i * 2.5), y + .27 * math.cos(i * 1.9), .21 + t * h)
            pillar(f"Caught coin {j} {i}", at[0], at[1], [(at[2], .10, 0, .3),
                   (at[2] + .025, .10, .02, .3)], m["gold"] if i % 3 else m["copper"])
        fractured_light(str(j), x * 1.18, y, .68, m)


def ocean(variant, m):
    for side in (-1, 1):
        # Crests surround the stone causeway and roll over a drowned tower.
        x = side * (1.71 + .08 * variant)
        for bank in (-1, 1):
            path = [(x + side * .39 * math.sin(i * .66), bank * (.86 + i * .14),
                     .23 + (.56 + .15 * variant) * math.sin(i * .26) ** 2) for i in range(12)]
            swell(f"Solid monetary swell {side} {bank}", path, m["gold"])
        for k in range(3):
            slab(f"Submerged tower {side} {k}", (x + side * .26, side * 1.67, .41 + .49 * k),
                 (.89 + k * .13, .86, .64), side * (.32 + .11 * k), m["stone"], k + 10 * side)
        for i in range(12):
            y = (-1 if i < 6 else 1) * (.72 + (i % 6) * .32)
            at = (x + .46 * math.sin(i * 2.1), y, .12 + .43 * math.sin(i * .34) ** 2)
            pillar(f"Coin sediment {side} {i}", at[0], y, [(at[2], .13, 0, .3), (at[2]+.035, .12, .02, .6)],
                   (m["gold"], m["copper"], m["silver"])[i % 3])
        fractured_light(str(side), x, side * 1.19, .72, m)
    slab("Broken promontory over hoard", (.49, 1.36, 1.51), (2.72, .79, .42), .42, m["black"], 54)


def ocean_horizon(m):
    for side in (-1, 1):
        label = "east" if side > 0 else "west"
        # Start underneath the stone lip and continue up to the distant sky dome.
        distances = [17.5, 18.7, 20.1, 21.8, 23.0, 24.3, 26.0, 28.1, 30.6, 34.3,
                     38.5, 43.8, 50.6, 60, 72]
        heights = [-.26, -.20, -.14, -.12, .03, -.13, .15, -.18, .24, -.02, .33, .09, .43, .26, .36]
        slices = 19
        vertices, faces = [], []
        for strip, (distance, height) in enumerate(zip(distances, heights)):
            for j in range(slices):
                y = -30 + j * 3.35
                bending = math.sin(y * .24 + strip * .55)
                x = distance + min(strip * .32, 1.7) * bending
                z = height + (.05 + .18 * min(strip / 6, 1)) * math.sin(y * .41 - strip * .81)
                vertices.append((side * x, y, z))
                if strip and j:
                    k = len(vertices) - 1
                    face = (k - slices - 1, k - 1, k, k - slices)
                    faces.append(face if side > 0 else tuple(reversed(face)))
        field = mesh("Monetary sea field " + label, vertices, faces, m["gold"])
        field.data.materials.append(m["copper"])
        for polygon in field.data.polygons:
            polygon.use_smooth = True
            polygon.material_index = int((polygon.index // (slices - 1)) % 4 == 2)

        # A frozen breaker coheres around the near tower, in front of the smaller relics.
        for breaker in range(2):
            points = []
            faces = []
            for j in range(15):
                y = -16.0 + 1.02 * j + 24.0 * breaker
                steep = math.sin(math.pi * j / 14.0) ** 1.4
                root = 25.0 + breaker * 13 + 2.1 * math.sin(j * .29)
                points.extend([
                    (side * (root - 1.6), y, -.09),
                    (side * (root - .76), y, .14 + 1.1 * steep),
                    (side * (root + .09), y, .16 + 2.21 * steep),
                    (side * (root - .49), y, .18 + 2.74 * steep),
                    (side * (root + .8), y, -.08),
                ])
                if j:
                    base = (j - 1) * 5
                    for k in range(4):
                        face = (base + k, base + k + 1, base + k + 6, base + k + 5)
                        faces.append(face if side > 0 else tuple(reversed(face)))
            crest = mesh(f"Far gold crest {side} {breaker}", points, faces, m["gold"])
            for polygon in crest.data.polygons:
                polygon.use_smooth = True
        for tower, (distance, y, tiers) in enumerate(((28.5, -1.2, 6), (36.5, -13, 4), (47, 17, 4))):
            x = side * distance
            for tier in range(tiers):
                slab(f"Drowned horizon tower {side} {tower} {tier}",
                     (x + side * .47 * tier, y + .29 * tier, .49 + 1.05 * tier),
                     (2.45 + tier * .18, 2.65, 1.15), tier * .22, m["stone"] if tier % 3 else m["horizon_relic"],
                     70 + tower * 5 + tier)
        for i in range(7):
            x = side * (22.6 + (i % 3) * .55)
            y = -9.6 + i * 2.55
            pillar(f"Coin in the breaker {side} {i}", x, y,
                   [(.79 + .08 * (i % 3), .21, 0, .16), (.84 + .08 * (i % 3), .20, .02, .16)],
                   m["gold"] if i % 2 else m["silver"])


def ocean_lookout(m):
    # Local -Y faces open water; the corners frame the view from the walkable center.
    for side in (-1, 1):
        x = side * 2.08
        fractured_light(f" coast {side}", x, -1.89, .54, m)
        for i in range(3):
            slab(f"Half drowned landing {side} {i}",
                 (x + side * .08 * i, 1.51 + .12 * i, .12 + .22 * i),
                 (.47 + .09 * i, .83, .23), side * (.12 + .21 * i), m["stone"], 34 + i)
        for i in range(6):
            y = -1.36 + i * .41
            pillar(f"Coins against the coastal edge {side} {i}", x - side * .19, y,
                   [(.024, .152, 0, .09), (.052, .149, .014, .16)],
                   (m["gold"], m["copper"], m["silver"])[i % 3])


def locks(variant, m):
    for j, x in enumerate((-1.62, 1.57)):
        y = 1.57 if j == 0 else -1.69
        for i in range(2 + (variant == 0)):
            wheel(f"Concentric lock {j} {i}", x, y + i * .24, 1.34 + i * .15,
                  .48 + i * .25, .065 + i * .014, m["gold"] if i == 1 else m["copper"], .12 * i)
        for k in range(8):
            a = math.tau * k / 8
            at = (x + .85 * math.cos(a), y + .05, 1.58 + .85 * math.sin(a))
            slab(f"Retaining cog {j} {k}", at, (.19, .35, .22), a, m["stone"], k)
        for i in range(4):
            slab(f"Nested vault lintel {j} {i}", (x * .54, y + i * .26, .94 + i * .21),
                 (1.7, .26, .16), .1 * i, m["black"], i)
        fractured_light(str(j), x, y + .38, .89, m)


def jaw(variant, m):
    for row in (-1, 1):
        if row < 0:
            points = [(i * .45, min(-.71, -1.69 + .16 * i * i / 4), .18 + .10 * abs(i))
                      for i in range(-5, 6) if abs(i) >= 3]
        else:
            points = [(i * .45, -1.64 + .16 * i * i / 4, 2.07 + .09 * abs(i))
                      for i in range(-5, 6)]
        for i, (x, y, z) in enumerate(points):
            lower = z - (.45 + .11 * math.sin(i * 2.48)) if row > 0 else z - .14
            upper = z + .24 if row > 0 else z + .37
            pillar(f"Tooth coffer {row} {i}", x, y, [(lower, .12, .07, .26),
                   (z, .25, 0, .46), (upper, .19, -.07, .14)], m["gold"] if i % 4 else m["silver"])
            if row > 0 and i % 2 == 0:
                slab(f"Recessed coffer seal {row} {i}", (x, y + .22, z),
                     (.17, .06, .17), 0, m["black"], i)
        if row > 0:
            tube("Fossil jawbone", points, [.31 + .06 * math.cos(k) for k in range(len(points))], m["stone"], 6)
    for side in (-1, 1):
        path = [(side * (2.12 - .16 * i), 2.17 - .21 * i, .045 + .015 * math.sin(i)) for i in range(8)]
        tube(f"Money tributary {side}", path[::2], [.065 + .02 * math.sin(i) for i in range(4)], m["gold"], 6)
        fractured_light(str(side), side * 1.85, -1.31, 1.07, m)
    wheel("Ritual orbit over mouth", 0, -1.3, 2.63 + .13 * variant, .56, .047, m["copper"], .27)


def presentation(scene):
    camera_data = bpy.data.cameras.new("Exploration camera")
    camera = bpy.data.objects.new("Exploration camera", camera_data)
    scene.collection.objects.link(camera)
    camera.location = (.04, 3.68, .43)
    camera.rotation_euler = (Vector((0, -.68, .94)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = 25
    scene.camera = camera


def export_asset(name):
    path = OUT / (name + ".glb")
    result = bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB",
                                       use_active_scene=True, export_animations=False)
    assert "FINISHED" in result, name
    blob = path.read_bytes()
    length = struct.unpack_from("<I", blob, 12)[0]
    gltf = json.loads(blob[20:20 + length])
    positions = {p["attributes"]["POSITION"] for mesh_data in gltf["meshes"]
                 for p in mesh_data["primitives"]}
    count = sum(gltf["accessors"][index]["count"] for index in positions)
    assert count <= 3000, (name, count)
    print(f"{name}: {count} GLB vertices")


def build(only_sea=False):
    OUT.mkdir(parents=True, exist_ok=True)
    previous = bpy.context.window.scene
    m = {
        "stone": material("Maw soot limestone", (.13, .094, .059), 0, .11),
        "black": material("Maw black slag", (.068, .049, .027), .14, .09),
        "gold": material("Maw tarnished gold", (.48, .265, .055), .30, .27),
        "copper": material("Maw buried copper", (.30, .103, .033), .29, .18),
        "silver": material("Maw weathered silver", (.36, .38, .32), .33, .18),
        "light": material("Maw mineral light", (.60, .31, .049), .12, .58),
        "horizon_relic": material("Distant limestone under ochre light", (.19, .123, .058), .08, .29),
    }
    for mat in m.values():
        crust(mat)
    try:
        authored = set()
        authors = () if only_sea else (mint, fountains, ocean, locks, jaw)
        for index, author in enumerate(authors):
            for variant in range(3):
                scene = bpy.data.scenes.new(f"D03 · {NAMES[index]} · {variant + 1}")
                bpy.context.window.scene = scene
                authored.add(scene)
                author(variant, m)
                surface_uv(scene)
                count = sum(len(o.data.vertices) for o in scene.objects if o.type == "MESH")
                assert count <= 3000, (scene.name, count)
                filename = f"zone_{index + 1}_{variant}"
                export_asset(filename)
                presentation(scene)
                print(f"{filename}: {count} vertices")
        sea = bpy.data.scenes.new("D03 · Drowned horizon")
        bpy.context.window.scene = sea
        authored.add(sea)
        ocean_horizon(m)
        surface_uv(sea)
        assert sum(len(o.data.vertices) for o in sea.objects if o.type == "MESH") <= 3000
        export_asset("sea_horizon")
        presentation(sea)
        lookout = bpy.data.scenes.new("D03 · Coastal lookout")
        bpy.context.window.scene = lookout
        authored.add(lookout)
        ocean_lookout(m)
        surface_uv(lookout)
        export_asset("sea_lookout")
        presentation(lookout)
        source_dir = ROOT / "captures/gilded_sea_source" if only_sea else OUT.parent
        source_dir.mkdir(parents=True, exist_ok=True)
        source_name = "Sea_Of_Hoards_Library.blend" if only_sea else "The_Gilded_Maw_Monuments.blend"
        bpy.data.libraries.write(str(source_dir / source_name), authored,
                                 fake_user=True, compress=True)
    finally:
        bpy.context.window.scene = previous


if __name__ == "__main__":
    build(only_sea="--only-sea" in sys.argv)
