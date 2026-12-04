"""Measure the original fluid studies against the authored Survival chambers in Blender."""

import argparse
import json
import math
from pathlib import Path
import runpy
import sys

import bpy
from mathutils.geometry import convex_hull_2d


ROOT = Path(__file__).resolve().parents[1]
MAP = ROOT / "assets/generated/survival/the_gilded_maw/map.tres"
VAULT_GRID = ROOT / "captures/gilded_vault_modules/grid_tetos.json"
OUTPUT = ROOT / "captures/gilded_fluid_placement/encaixes.json"
ASSETS = {"cascata", "redemoinho", "rio", "tunel"}


def room_dimensions():
    map_lines = MAP.read_text(encoding="utf-8").splitlines()
    layout = json.loads(next(line.removeprefix("data = ") for line in map_lines if line.startswith("data = ")))
    grid = json.loads(VAULT_GRID.read_text(encoding="utf-8"))
    assert layout["rooms"].keys() == grid["rooms"].keys()
    assert layout["room_tiles"] == grid["room_tiles"]
    assert {tuple(sorted(edge)) for edge in layout["connections"]} == {
        tuple(sorted(edge)) for edge in grid["connections"]
    }
    width, length = grid["room_tiles"]
    assert width % 2 == length % 2 == 1
    rooms = {}
    for key, room in layout["rooms"].items():
        assert room["center"] == grid["rooms"][key]["center"], key
        x, z = room["center"]
        tiles = [grid["tiles"][f"{i},{j}"] for i in range(x - width // 2, x + width // 2 + 1)
                 for j in range(z - length // 2, z + length // 2 + 1)]
        assert all(part["WalkableFloor"] for part in tiles), key
        heights = [point[1] for part in tiles for face in part.get("EnclosingCeiling", ()) for point in face]
        rooms[key] = {"roof_min": min(heights, default=None), "roof_max": max(heights, default=None),
                      "open_tiles": sum("EnclosingCeiling" not in part for part in tiles)}
    return width, length, rooms


def above_floor_points(obj, depsgraph):
    evaluated = obj.evaluated_get(depsgraph)
    mesh = evaluated.to_mesh()
    try:
        points = [evaluated.matrix_world @ vertex.co for vertex in mesh.vertices]
        visible = [point for point in points if point.z >= 0]
        for edge in mesh.edges:
            a, b = (points[index] for index in edge.vertices)
            if (a.z < 0) != (b.z < 0):
                visible.append(a.lerp(b, -a.z / (b.z - a.z)))
        return points, visible
    finally:
        evaluated.to_mesh_clear()


def hull(points):
    plane = [(point.x, point.y) for point in points]
    return [plane[index] for index in convex_hull_2d(plane)]


def spans(points, angle):
    c, s = math.cos(angle), math.sin(angle)
    u = [x * c + y * s for x, y in points]
    v = [-x * s + y * c for x, y in points]
    return max(u) - min(u), max(v) - min(v)


def min_square(points):
    quarter = math.pi / 2
    events = {0.0, quarter}
    for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1], strict=True):
        events.add(math.atan2(by - ay, bx - ax) % quarter)
    breaks = sorted(events)
    candidates = set(breaks)
    # Extreme vertices stay fixed between these edge directions. Each width is
    # concave on that interval. A minimum of their maximum is at an endpoint
    # or at a crossing of the two projected widths.
    for low, high in zip(breaks, breaks[1:]):
        angle = (low + high) / 2
        c, s = math.cos(angle), math.sin(angle)

        def extreme(axis):
            first, last = min(points, key=axis), max(points, key=axis)
            return last[0] - first[0], last[1] - first[1]

        ux, uy = extreme(lambda point: point[0] * c + point[1] * s)
        vx, vy = extreme(lambda point: -point[0] * s + point[1] * c)
        crossing = math.atan2(vy - ux, uy + vx) % math.pi
        if low < crossing < high:
            candidates.add(crossing)
    angle = min(sorted(candidates), key=lambda candidate: max(spans(points, candidate)))
    return {"side": max(spans(points, angle)), "angle_degrees": math.degrees(angle)}


def measure(scene, selected_objects):
    bpy.context.window.scene = scene
    scene.frame_set(scene.frame_start)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    solid, solid_visible, coins = [], [], []
    for obj, role in selected_objects(scene):
        if role == "coin":
            coins.append(obj)
        else:
            points, visible = above_floor_points(obj, depsgraph)
            solid.extend(points)
            solid_visible.extend(visible)
    animated_visible = solid_visible.copy()
    for frame in range(scene.frame_start, scene.frame_end + 1):
        scene.frame_set(frame)
        for coin in coins:
            _, points = above_floor_points(coin, depsgraph)
            animated_visible.extend(points)
    original_hull = hull(solid_visible)
    swept_hull = hull(animated_visible)
    return {
        "name": scene.name,
        "solid_min_z": min(point.z for point in solid),
        "above_floor_height": max(point.z for point in animated_visible),
        "above_floor_cardinal": spans(swept_hull, 0),
        "min_square_solid": min_square(original_hull),
        "min_square_with_motion": min_square(swept_hull),
        "solid_hull": original_hull,
        "animated_hull": swept_hull,
        "coins": len(coins),
        "samples": scene.frame_end - scene.frame_start + 1,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=OUTPUT)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    write_to = args.output.resolve()
    if not write_to.is_relative_to(ROOT):
        parser.error("Use an output inside the project.")
    exporter = runpy.run_path(str(ROOT / "tools/export_gilded_monetary_fluid.py"))
    width, length, rooms = room_dimensions()
    assert width == length, "The minimum-square calculation requires square chambers."
    assets = {}
    for name, key in exporter["NAMES"].items():
        if key in ASSETS:
            report = assets[key] = measure(bpy.data.scenes[name], exporter["selected_objects"])
            cardinal = report["above_floor_cardinal"]
            best = report["min_square_with_motion"]["side"]
            print(f"FLUID FIT | {key} | cardinal={cardinal[0]:.3f} × {cardinal[1]:.3f}"
                  f" | min_square={best:.3f} | height={report['above_floor_height']:.3f}"
                  f" | coins={report['coins']} | samples={report['samples']}", flush=True)
            report["fits_horizontal_chamber"] = best <= width
    assert assets.keys() == ASSETS
    write_to.parent.mkdir(parents=True, exist_ok=True)
    result = {"chamber": [width, length], "rooms": rooms, "assets": assets}
    write_to.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"FLUID FIT COMPLETE | {len(rooms)} chambers, {len(assets)} studies", flush=True)


if __name__ == "__main__":
    main()
