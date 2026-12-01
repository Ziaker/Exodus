"""Generate the deterministic authored grid and top-down audit image for Dungeon III."""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/generated/survival/the_gilded_maw"
WIDTH, HEIGHT = 41, 197
ZONE_BASES = {"V": 5, "IV": 45, "III": 85, "II": 125, "I": 165}
ZONE_ORDER = ["I", "II", "III", "IV", "V"]
LOCAL = {
    "P1": (15, 25), "P2": (25, 25), "P3": (25, 15),
    "P4": (15, 15), "P5": (15, 5), "P6": (25, 5),
    "L1": (35, 25), "L2": (35, 15),
    "L3": (5, 15), "L4": (5, 5),
}
ZONE_EDGES = [
    ("P1", "P2"), ("P2", "P3"), ("P3", "P4"),
    ("P4", "P5"), ("P5", "P6"),
    ("P2", "L1"), ("L1", "L2"), ("L2", "P3"),
    ("P4", "L3"), ("L3", "L4"), ("L4", "P5"),
]


def center(zone: str, room: str) -> tuple[int, int]:
    x, y = LOCAL[room]
    if ZONE_ORDER.index(zone) % 2 == 1:
        x = 40 - x
    return x, ZONE_BASES[zone] + y


def carve_line(grid: list[list[str]], a: tuple[int, int], b: tuple[int, int]) -> None:
    x, y = a
    bx, by = b
    while x != bx:
        grid[y][x] = "."
        x += 1 if bx > x else -1
    while y != by:
        grid[y][x] = "."
        y += 1 if by > y else -1
    grid[y][x] = "."


def build() -> dict:
    grid = [["#"] * WIDTH for _ in range(HEIGHT)]
    rooms: dict[str, dict] = {}
    connections: list[list[str]] = []
    for zone in ZONE_ORDER:
        for room in LOCAL:
            x, y = center(zone, room)
            room_id = f"{zone}-{room}"
            rooms[room_id] = {
                "zone": zone,
                "kind": "spine" if room.startswith("P") else "lateral",
                "center": [x, y],
            }
            for yy in range(y - 2, y + 3):
                for xx in range(x - 2, x + 3):
                    grid[yy][xx] = "."
        for first, second in ZONE_EDGES:
            carve_line(grid, center(zone, first), center(zone, second))
            connections.append([f"{zone}-{first}", f"{zone}-{second}"])
    for lower, upper in zip(ZONE_ORDER, ZONE_ORDER[1:]):
        carve_line(grid, center(lower, "P6"), center(upper, "P1"))
        connections.append([f"{lower}-P6", f"{upper}-P1"])

    entrance = center("I", "P1")
    arena = center("V", "P6")
    grid[entrance[1]][entrance[0]] = "S"
    return {
        "size": [WIDTH, HEIGHT],
        "entrance": list(entrance),
        "arena": list(arena),
        "rows": ["".join(row) for row in grid],
        "rooms": rooms,
        "connections": connections,
        "zone_order": ZONE_ORDER,
        "zone_anchors": [
            {"code": zone, "cell": list(center(zone, "P3"))} for zone in ZONE_ORDER
        ],
        "room_tiles": [5, 5],
    }


def write_resource(data: dict) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    compact = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    (OUT / "map.tres").write_text(
        '[gd_resource type="JSON" format=3]\n\n[resource]\ndata = ' + compact + "\n",
        encoding="utf-8",
    )


def write_preview(data: dict) -> None:
    scale = 4
    image = Image.new("RGB", (WIDTH * scale, HEIGHT * scale), "#100e0b")
    draw = ImageDraw.Draw(image)
    zone_colors = {"I": "#5b4421", "II": "#725529", "III": "#8c6d32", "IV": "#a4863d", "V": "#c0a550"}
    for y, row in enumerate(data["rows"]):
        zone = "V" if y < 40 else "IV" if y < 80 else "III" if y < 120 else "II" if y < 160 else "I"
        for x, tile in enumerate(row):
            if tile != "#":
                draw.rectangle((x * scale, y * scale, (x + 1) * scale - 1, (y + 1) * scale - 1), fill=zone_colors[zone])
    for room_id, room in data["rooms"].items():
        x, y = room["center"]
        outline = "#f2dc91" if room["kind"] == "spine" else "#7cd39a"
        draw.rectangle(((x - 2) * scale, (y - 2) * scale, (x + 3) * scale - 1, (y + 3) * scale - 1), outline=outline, width=2)
    ex, ey = data["entrance"]
    ax, ay = data["arena"]
    draw.ellipse(((ex - 1) * scale, (ey - 1) * scale, (ex + 2) * scale, (ey + 2) * scale), fill="#ffffff")
    draw.ellipse(((ax - 1) * scale, (ay - 1) * scale, (ax + 2) * scale, (ay + 2) * scale), fill="#e44545")
    image.resize((WIDTH * 6, HEIGHT * 6), Image.Resampling.NEAREST).save(OUT / "planta_top_down.png")


if __name__ == "__main__":
    result = build()
    write_resource(result)
    write_preview(result)
    print(f"Gilded Maw map: {len(result['rooms'])} rooms, {WIDTH}x{HEIGHT}")
