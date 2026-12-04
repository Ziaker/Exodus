"""Inspect the GLB geometry and native scene files loaded by the authored third stratum."""

import argparse
import json
from pathlib import Path
import struct


ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets/generated/survival/the_gilded_maw"
OUTPUT = ROOT / "captures/gilded_render_audit/assets.json"


def glb_json(path):
    data = path.read_bytes()
    magic, version, length = struct.unpack_from("<4sII", data)
    json_size, kind = struct.unpack_from("<I4s", data, 12)
    if magic != b"glTF" or version != 2 or length != len(data) or kind != b"JSON":
        raise ValueError(f"Invalid GLB header: {path}")
    return json.loads(data[20:20 + json_size])


def review(path):
    glb = glb_json(path)
    accessors = glb["accessors"]
    vertices = triangles = uv_sets = normal_sets = 0
    material_slots = set()
    bounds = []
    for mesh in glb["meshes"]:
        for surface in mesh["primitives"]:
            attrs = surface["attributes"]
            position = accessors[attrs["POSITION"]]
            count = position["count"]
            if surface.get("mode", 4) != 4 or position["type"] != "VEC3":
                raise ValueError(f"Unexpected topology: {path}")
            indices = accessors[surface["indices"]]["count"] if "indices" in surface else count
            if indices <= 0 or indices % 3:
                raise ValueError(f"Incomplete triangle: {path}")
            vertices += count
            triangles += indices // 3
            bounds.append((position["min"], position["max"]))
            for name, dimension in (("NORMAL", "VEC3"), ("TEXCOORD_0", "VEC2")):
                layout = accessors[attrs[name]]
                if layout["count"] != count or layout["type"] != dimension:
                    raise ValueError(f"Broken {name} layout: {path}")
            uv_sets += 1
            normal_sets += 1
            material_slots.add(surface.get("material", -1))
    if vertices <= 0 or vertices > 3000 or -1 in material_slots:
        raise ValueError(f"Budget or materials mismatch in {path}: {vertices} vertices")
    images = glb.get("images", [])
    if any("bufferView" not in source for source in images):
        raise ValueError(f"An image is external in {path}")
    scenes = path.with_suffix(".scn")
    if not scenes.is_file() or scenes.stat().st_size == 0:
        raise ValueError(f"Missing native scene: {scenes}")
    return {
        "id": path.stem, "glb": str(path.relative_to(ROOT)), "scn": str(scenes.relative_to(ROOT)),
        "vertices": vertices, "triangles": triangles, "surfaces": uv_sets,
        "materials": len(material_slots), "uv_sets": uv_sets, "normal_sets": normal_sets,
        "embedded_images": len(images), "animations": len(glb.get("animations", [])),
        "glb_bytes": path.stat().st_size, "scn_bytes": scenes.stat().st_size,
        "local_position_min": [min(low[i] for low, _ in bounds) for i in range(3)],
        "local_position_max": [max(high[i] for _, high in bounds) for i in range(3)],
    }


def review_exports(folder, expected, native_folder=None):
    paths = {path.stem: path for path in folder.glob("*.glb")}
    if paths.keys() != expected.keys():
        raise ValueError(f"{folder}: missing {sorted(expected.keys() - paths.keys())}, "
                         f"unexpected {sorted(paths.keys() - expected.keys())}")
    rows = []
    for name, (vertices, motion_channels) in expected.items():
        path = paths[name]
        glb = glb_json(path)
        accessors = glb["accessors"]
        mesh_counts = [
            sum(accessors[surface["attributes"]["POSITION"]]["count"] for surface in mesh["primitives"])
            for mesh in glb["meshes"]
        ]
        exported_vertices = sum(mesh_counts[node["mesh"]] for node in glb["nodes"] if "mesh" in node)
        if exported_vertices != vertices or not 0 < exported_vertices <= 3000:
            raise ValueError(f"{path}: {exported_vertices} vertices, expected {vertices} within budget")
        if any("bufferView" not in image for image in glb.get("images", [])):
            raise ValueError(f"{path} references an external image")
        exported_channels = sum(len(animation["channels"]) for animation in glb.get("animations", []))
        if motion_channels is not None and exported_channels != motion_channels:
            raise ValueError(f"{path}: {exported_channels} motion channels, expected {motion_channels}")
        row = {"id": name, "vertices": exported_vertices, "motion_channels": exported_channels}
        if native_folder is not None:
            native = native_folder / f"{name}.scn"
            if not native.is_file() or native.stat().st_size == 0:
                raise ValueError(f"Missing native scene: {native}")
            row["scn_bytes"] = native.stat().st_size
        rows.append(row)
    print("GILDED EXPORTS", folder.name, len(rows),
          "max_vertices", max(row["vertices"] for row in rows),
          "motion_channels", sum(row["motion_channels"] for row in rows))
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native-report", type=Path, help="runtime.json from the Godot render audit")
    parser.add_argument("--vault-exports", type=Path, help="vault export folder containing model.json and glb/")
    parser.add_argument("--fluid-exports", type=Path, help="fluid export folder containing the GLBs and manifest.json")
    args = parser.parse_args()
    names = [f"zone_{zone}_{variation}" for zone in range(1, 6) for variation in range(3)]
    models = [ASSETS / "landmarks" / f"{name}.glb" for name in (*names, "sea_horizon", "sea_lookout")]
    models.append(ASSETS / "blender_models/gold_cloud_vault.glb")
    catalog = [review(path) for path in models]
    if args.native_report:
        natives = json.loads(args.native_report.read_text(encoding="utf-8"))["native_models"]
        by_name = {Path(row["scene"]).stem: row for row in natives}
        if set(by_name) != {row["id"] for row in catalog}:
            raise ValueError("Godot and GLB catalogs disagree about which models are active")
        for model in catalog:
            native = by_name[model["id"]]
            for glb_key, godot_key in (("vertices", "vertices"), ("triangles", "triangles"),
                                       ("surfaces", "surfaces"), ("uv_sets", "uv_surfaces"),
                                       ("normal_sets", "normal_surfaces")):
                if model[glb_key] != native[godot_key]:
                    raise ValueError(f"{model['id']} changed {godot_key} when packed as a native scene")
            model["native"] = native
        print("GILDED NATIVE PARITY", len(natives), "matching geometries")
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(json.dumps(catalog, indent=2), encoding="utf-8")
    print("GILDED ASSETS", len(catalog), "GLBs with native scenes",
          "max_vertices", max(row["vertices"] for row in catalog),
          "max_triangles", max(row["triangles"] for row in catalog),
          "surfaces", sum(row["surfaces"] for row in catalog))
    if args.vault_exports:
        with (args.vault_exports / "model.json").open(encoding="utf-8") as manifest:
            vault = json.load(manifest)
        expected = {name: (vertices, None) for name, vertices in vault["export_vertices"].items()}
        parts = {part for assembly in vault["glb_assembly"].values() for part in assembly}
        if not parts <= expected.keys():
            raise ValueError("Vault assembly references missing exports")
        rows = review_exports(args.vault_exports / "glb", expected)
        (OUTPUT.parent / "vault_exports.json").write_text(json.dumps(rows, indent=2), encoding="utf-8")
    if args.fluid_exports:
        with (args.fluid_exports / "manifest.json").open(encoding="utf-8") as manifest:
            fluid = json.load(manifest)
        expected = {row["asset"]: (row["vertices"], row["motion_channels"]) for row in fluid}
        rows = review_exports(args.fluid_exports, expected, ASSETS / "monetary_fluid")
        (OUTPUT.parent / "fluid_exports.json").write_text(json.dumps(rows, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
