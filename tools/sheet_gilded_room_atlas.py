"""Check the Godot room capture and assemble contact sheets for the five zones."""

import argparse
from collections import Counter
from itertools import combinations
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageStat


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "captures/gilded_render_audit/room_atlas"
MAP = ROOT / "assets/generated/survival/the_gilded_maw/map.tres"
SIZE = (804, 490)
FACING = ("Norte", "Leste", "Sul", "Oeste")
BACKGROUND = "#191410"
INK = "#f4e4ca"
ACCENT = "#c5a97f"


def read_map():
    resource = MAP.read_text(encoding="utf-8")
    return json.loads(next(line.removeprefix("data = ") for line in resource.splitlines() if line.startswith("data = ")))


def open_frame(directory, name):
    assert Path(name).name == name, name
    with Image.open(directory / name) as source:
        assert source.size == SIZE, (name, source.size, SIZE)
        frame = source.convert("RGB")
    assert max(ImageStat.Stat(frame).stddev) > 5, name
    return frame


def room_order(room):
    return room["kind"] != "spine", int(room["id"][-1])


def center_sample(frame):
    # Keep the floor, wall and skyline. Exclude the clock and automap at the edge.
    w, h = frame.size
    crop = frame.crop((w // 5, 0, w * 4 // 5, h))
    return crop.convert("L").resize((128, 96), Image.Resampling.BOX)


def contact_sheet(directory, zone, rooms, font):
    image = Image.new("RGB", (864, 44 + len(rooms) * 122), BACKGROUND)
    draw = ImageDraw.Draw(image)
    draw.text((9, 8), f"Zona {zone}", font=font, fill=INK)
    for i, label in enumerate(FACING):
        draw.text((95 + i * 192, 8), label, font=font, fill=ACCENT)
    for row, room in enumerate(rooms):
        y = 44 + row * 122
        draw.text((9, y + 12), room["id"], font=font, fill=INK)
        for col, file in enumerate(room["frames"]):
            frame = open_frame(directory, file)
            frame.thumbnail((184, 113), Image.Resampling.LANCZOS)
            image.paste(frame, (95 + col * 192, y))
    image.save(directory / f"zona_{zone}.png")


def write_overview(directory, layout, rooms, coast, font):
    image = Image.new("RGB", (858, 575), BACKGROUND)
    draw = ImageDraw.Draw(image)
    views = []
    for anchor in layout["zone_anchors"]:
        sample = next(room for room in rooms if room["center"] == anchor["cell"])
        views.append((sample["id"], sample["frames"][0]))
    views.extend((f"Mirante {item['room']}", item["frame"]) for item in coast)
    for i, (label, file) in enumerate(views):
        x, y = (i % 3) * 285 + 8, (i // 3) * 188 + 6
        draw.text((x, y), label, font=font, fill=INK)
        view = open_frame(directory, file)
        view.thumbnail((270, 165), Image.Resampling.LANCZOS)
        image.paste(view, (x, y + 20))
    image.save(directory / "panorama.png")


def compare_rooms(rooms, small):
    pairs = []
    for a, b in combinations(rooms, 2):
        for direction, label in enumerate(FACING):
            first, second = small[a["id"], direction], small[b["id"], direction]
            delta = ImageStat.Stat(ImageChops.difference(first, second)).mean[0] / 255
            pairs.append({"rooms": [a["id"], b["id"]], "direction": label,
                          "luma_mean_delta": round(delta, 6),
                          "same_landmark": (a["model"], a["yaw"]) == (b["model"], b["yaw"])})
    return sorted(pairs, key=lambda pair: pair["luma_mean_delta"])[:3]


def run(directory):
    layout = read_map()
    capture = json.loads((directory / "rooms.json").read_text(encoding="utf-8"))
    rooms = capture["rooms"]
    assert capture["order"] == layout["zone_order"]
    assert len(rooms) == len(layout["rooms"])
    assert {room["id"] for room in rooms} == layout["rooms"].keys()
    coastline = capture["coast"]
    assert len(coastline) == 2 and len({item["room"] for item in coastline}) == 2
    font = ImageFont.truetype("DejaVuSans.ttf", 15)
    samples, frame_count, files = {}, 0, set()
    for room in rooms:
        expected = layout["rooms"][room["id"]]
        assert all(room[key] == expected[key] for key in ("zone", "center", "kind")), room["id"]
        assert len(room["frames"]) == len(FACING) and not files.intersection(room["frames"]), room["id"]
        files.update(room["frames"])
        for direction, file in enumerate(room["frames"]):
            assert file == f"{room['id']}_{direction}.png", file
            samples[room["id"], direction] = center_sample(open_frame(directory, file))
        frame_count += len(FACING)
    for item in coastline:
        assert item["frame"] not in files
        open_frame(directory, item["frame"])
    report = {}
    for zone in capture["order"]:
        group = sorted((room for room in rooms if room["zone"] == zone), key=room_order)
        kinds = Counter(room["kind"] for room in group)
        counts = Counter(room["model"] for room in group)
        assert group and kinds == Counter(room["kind"] for room in layout["rooms"].values() if room["zone"] == zone), zone
        report[zone] = {"room_counts": dict(kinds), "landmark_reuse": dict(counts),
                        "closest_same_direction": compare_rooms(group, samples)}
        contact_sheet(directory, zone, group, font)
    write_overview(directory, layout, rooms, coastline, font)
    (directory / "visual_review.json").write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"ROOM ATLAS CHECKED | {len(rooms)} rooms, {frame_count} center frames, {len(coastline)} coast frames, {SIZE}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--atlas-label")
    label = parser.parse_args().atlas_label
    if label and (not label.isascii() or not label.isidentifier()):
        parser.error("The atlas label must be an ASCII identifier.")
    run(OUT.with_name(OUT.name + "_" + label) if label else OUT)
