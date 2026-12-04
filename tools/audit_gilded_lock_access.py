"""Check which hypothetical closed passages preserve the authored Gilded Maw route."""

import argparse
from collections import Counter, deque
from itertools import combinations
import json
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/generated/survival/the_gilded_maw/map.tres"
OUTPUT = ROOT / "captures/gilded_lock_access/acessos.json"
STEPS = ((0, -1), (1, 0), (0, 1), (-1, 0))


def reach(start, neighbors, blocked=frozenset()):
    visited = {start}
    pending = deque((start,))
    while pending:
        node = pending.popleft()
        for other in neighbors[node]:
            if other not in visited and other not in blocked:
                visited.add(other)
                pending.append(other)
    return visited


def corridors(layout, neighbors):
    width, length = layout["room_tiles"]
    owners = {}
    rooms = layout["rooms"]
    for name, room in rooms.items():
        x, z = room["center"]
        assert width % 2 == length % 2 == 1
        cells = {(i, j) for i in range(x - width // 2, x + width // 2 + 1)
                 for j in range(z - length // 2, z + length // 2 + 1)}
        assert not cells.intersection(owners) and cells <= neighbors.keys(), name
        owners.update(dict.fromkeys(cells, name))
    for cell, owner in owners.items():
        assert all(owners.get(other, owner) == owner for other in neighbors[cell]), cell

    connected = {}
    remainder = neighbors.keys() - owners.keys()
    while remainder:
        seed = min(remainder)
        component = reach(seed, neighbors, owners.keys())
        remainder.difference_update(component)
        mouths = [(cell, other) for cell in component for other in neighbors[cell] if other in owners]
        assert len(mouths) == 2, (component, mouths)
        edge = tuple(sorted(owners[other] for _, other in mouths))
        assert edge[0] != edge[1] and edge not in connected, edge
        assert all(len(neighbors[cell]) == 2 for cell in component), edge
        # A single interruption anywhere in this unbranched, single-cell-wide
        # passage closes the same connection. Use one cell to test the floor.
        connected[edge] = sorted(component)[len(component) // 2]
    return connected


def audit(layout, stairs=()):
    rooms = layout["rooms"]
    edges = sorted(tuple(sorted(pair)) for pair in layout["connections"])
    floor = {(x, z) for z, row in enumerate(layout["rows"]) for x, char in enumerate(row) if char != "#"}
    adjacent = {cell: tuple(neighbor for dx, dz in STEPS
                if (neighbor := (cell[0] + dx, cell[1] + dz)) in floor) for cell in floor}
    passage = corridors(layout, adjacent)
    assert set(edges) == passage.keys()
    entrance = tuple(layout["entrance"])
    centers = {tuple(room["center"]): name for name, room in rooms.items()}
    assert len(centers) == len(rooms) and entrance in centers
    assert reach(entrance, adjacent) == floor
    arena = centers[tuple(layout["arena"])]
    spine = {name for name, room in rooms.items() if room["kind"] == "spine"}
    axis_edges = {(a, b) for a, b in edges if a in spine and b in spine}
    single, pairs = [], []
    for targets, closure_size in ((single, 1), (pairs, 2)):
        for closed in combinations(edges, closure_size):
            room_neighbors = {name: [] for name in rooms}
            for edge in edges:
                if edge not in closed:
                    a, b = edge
                    room_neighbors[a].append(b)
                    room_neighbors[b].append(a)
            reachable = reach(centers[entrance], room_neighbors)
            blocked_floor = {passage[edge] for edge in closed}
            reachable_cells = reach(entrance, adjacent, blocked_floor)
            assert reachable == {name for cell, name in centers.items() if cell in reachable_cells}, closed
            targets.append({"closed": closed, "direct_axis_open": not axis_edges.intersection(closed),
                            "arena_reachable": arena in reachable, "unreachable": sorted(rooms.keys() - reachable)})
    result = {"entrance": centers[entrance], "arena": arena, "floor_cells": len(floor),
              "rooms": len(rooms), "connections": len(edges), "axis_connections": len(axis_edges),
              "passages": [{"rooms": edge, "check_cell": passage[edge]} for edge in edges],
              "single": single, "pairs": pairs}
    if stairs:
        placements = {frozenset(map(tuple, run["cells"])) for run in stairs}
        optional = [case for case in single + pairs if case["direct_axis_open"]]
        for placement in placements:
            assert len(placement) == 2 and placement <= floor and not placement.intersection(centers)
            for case in optional:
                blocked = placement | {passage[edge] for edge in case["closed"]}
                cells = reach(entrance, adjacent, blocked)
                actual_rooms = {name for cell, name in centers.items() if cell in cells}
                assert actual_rooms == rooms.keys() - case["unreachable"], (placement, case)
        result["stair_checks"] = {"seeds": len(stairs), "placements": len(placements),
                                  "cases": len(placements) * len(optional)}
    return result


def cross_sections(passages, grid):
    assert {tuple(sorted(edge)) for edge in grid["connections"]} == {
        tuple(record["rooms"]) for record in passages
    }
    counts = Counter()
    for passage in passages:
        x, z = passage["check_cell"]
        tile = grid["tiles"][f"{x},{z}"]
        widths = []
        for axis in (0, 2):
            sides = [face[0][axis] for face in tile["EnclosingWalls"]
                     if max(point[axis] for point in face) - min(point[axis] for point in face) < 0.0001]
            if len(sides) == 2:
                widths.append(abs(sides[0] - sides[1]))
        assert len(widths) == 1, passage
        roof = [point[1] for face in tile["EnclosingCeiling"] for point in face]
        floor = [point[1] for face in tile["WalkableFloor"] for point in face]
        assert roof and floor, passage
        minimum_height = min(roof) - max(floor)
        maximum_height = max(roof) - min(floor)
        span = tuple(round(number, 4) for number in (widths[0], minimum_height, maximum_height))
        counts[span] += 1
        passage["clearance"] = dict(zip(("width", "min_height", "max_height"), span, strict=True))
    return [{"width": width, "min_height": low, "max_height": high, "count": count}
            for (width, low, high), count in sorted(counts.items())]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--grid", type=Path, help="Measured floor, walls and roofs from export_gilded_vault_grid.gd")
    parser.add_argument("--stairs", type=Path, help="Sampled stair cells from the authored Survival layout")
    options = parser.parse_args()
    lines = SOURCE.read_text(encoding="utf-8").splitlines()
    layout = json.loads(next(line.removeprefix("data = ") for line in lines if line.startswith("data = ")))
    stairs = json.loads(options.stairs.read_text(encoding="utf-8")) if options.stairs else ()
    results = audit(layout, stairs)
    single = results["single"]
    pairs = results["pairs"]
    axis_open = [case for case in pairs if case["direct_axis_open"]]
    isolated = [case for case in axis_open if case["unreachable"]]
    assert all(case["arena_reachable"] for case in axis_open)
    for case in isolated:
        unreachable = set(case["unreachable"])
        assert all((a in unreachable) != (b in unreachable) for a, b in case["closed"])
    if options.grid is not None:
        grid = json.loads(options.grid.read_text(encoding="utf-8"))
        assert grid["room_tiles"] == layout["room_tiles"]
        assert {name: item["center"] for name, item in grid["rooms"].items()} == {
            name: item["center"] for name, item in layout["rooms"].items()
        }
        results["cross_sections"] = cross_sections(results["passages"], grid)
        print("GILDED PASSAGE CLEARANCE |", results["cross_sections"])
    if stairs:
        print("GILDED PASSAGE AND STAIRS |", results["stair_checks"])
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(json.dumps(results, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"GILDED LOCK ACCESS | {results['rooms']} rooms, {results['connections']} passages, "
          f"{results['floor_cells']} floor cells")
    print(f"SINGLES | {len(single)} cuts | arena unreachable={sum(not case['arena_reachable'] for case in single)}"
          f" | axis interrupted but arena reachable={sum(not case['direct_axis_open'] and case['arena_reachable'] for case in single)}"
          f" | optional={sum(case['direct_axis_open'] for case in single)}")
    counts = {n: sum(len(case["unreachable"]) == n for case in isolated)
              for n in sorted({len(case["unreachable"]) for case in isolated})}
    print(f"PAIRS | {len(pairs)} cuts | direct axis open={len(axis_open)} | isolated lateral rooms={counts}")


if __name__ == "__main__":
    main()
