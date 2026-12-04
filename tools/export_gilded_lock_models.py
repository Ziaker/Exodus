"""Export the authored lock mechanisms with their rigid parts and hinge poses."""

import argparse
import json
import math
from pathlib import Path
import runpy
import sys

import bpy
from mathutils import Matrix


ROOT = Path(__file__).resolve().parents[1]
NESTED = runpy.run_path(str(ROOT / "tools/model_gilded_recursive_locks.py"))
BAKE = runpy.run_path(str(ROOT / "tools/export_gilded_battle_stage.py"))
Y_UP = Matrix.Rotation(-math.pi / 2, 4, "X")
FROM_Y_UP = Y_UP.inverted()


def transform(node):
    location, rotation, scale = (Y_UP @ node.matrix_local @ FROM_Y_UP).decompose()
    return {"position": list(location), "rotation": [rotation.x, rotation.y, rotation.z, rotation.w],
            "scale": list(scale)}


def standalone(scene):
    hinge = next(obj for obj in scene.objects if obj.name.startswith("Gate movement study"))
    scene.frame_set(scene.frame_start)
    anchors = {hinge: "dobradica_01"}
    nodes = [(hinge, anchors[hinge])]
    frame_rate = scene.render.fps / scene.render.fps_base
    keys = []
    for frame in range(scene.frame_start, scene.frame_end + 1):
        scene.frame_set(frame)
        keys.append([(frame - scene.frame_start) / frame_rate, transform(hinge)["rotation"]])
    scene.frame_set(scene.frame_start)
    return nodes, {anchors[hinge]: keys}, "blender_frames"


def nested(scene):
    modes = json.loads(scene["modalidades"])
    NESTED["verify"](scene)
    roots = NESTED["rebuild"](scene, [0.] * len(modes))
    hinges = [next(obj for obj in root.children if obj.type == "EMPTY") for root in roots]
    nodes = [(obj, f"{part}_{index:02d}") for index, pair in enumerate(zip(roots, hinges), 1)
             for obj, part in zip(pair, ("estrutura", "dobradica"), strict=True)]
    tracks = {}
    for index, hinge in enumerate(hinges):
        keys = []
        for step in range(9):
            opening = [0.] * len(modes)
            opening[index] = step / 8
            NESTED["rebuild"](scene, opening)
            keys.append([opening[index], transform(hinge)["rotation"]])
        tracks[f"dobradica_{index + 1:02d}"] = keys
    NESTED["rebuild"](scene, [0.] * len(modes))
    return nodes, tracks, "normalized_opening"


def rigid_parts(scene, anchors, id_):
    graph = bpy.context.evaluated_depsgraph_get()
    groups = {}
    for obj in scene.objects:
        if obj.type != "MESH" or obj.hide_render or obj.name.startswith("Neutral study base"):
            continue
        evaluated = obj.evaluated_get(graph)
        parent = obj.parent
        assert parent is None or parent in anchors, (id_, obj.name, parent)
        space = parent.matrix_world.inverted() if parent else Matrix.Identity(4)
        piece = BAKE["object_geometry"](evaluated, space @ evaluated.matrix_world)
        assert piece["faces"], obj.name
        groups.setdefault(anchors.get(parent, ""), []).append(piece)
    return groups


def export_part(scene, id_, owner, pieces, folder, atlas_size):
    id_ += "_" + (owner or "base")
    scratch = bpy.data.scenes.new(id_)
    bpy.context.window.scene = scratch
    model = BAKE["join_geometry"](id_, pieces, scratch, atlas_size)
    BAKE["bake_materials"](model, scratch, atlas_size)
    export = folder / (id_ + ".glb")
    assert "FINISHED" in bpy.ops.export_scene.gltf(filepath=str(export), export_format="GLB",
                                                  use_active_scene=True, export_animations=False)
    data = BAKE["inspect"](export)
    data["parent"] = owner
    data["source_objects"] = len(pieces)
    bpy.context.window.scene = scene
    bpy.data.scenes.remove(scratch)
    return data


def export_scene(scene, id_, folder, atlas_size):
    bpy.context.window.scene = scene
    nodes, tracks, clock = nested(scene) if id_ == "cofres_encaixados" else standalone(scene)
    bpy.context.view_layer.update()
    anchors = dict(nodes)
    hierarchy = [{"name": id_, "parent": anchors.get(obj.parent, ""), **transform(obj)}
                 for obj, id_ in nodes]
    parts = [export_part(scene, id_, parent, pieces, folder, atlas_size)
             for parent, pieces in rigid_parts(scene, anchors, id_).items()]
    total = sum(part["vertices"] for part in parts)
    assert 0 < total <= BAKE["LIMIT"], (id_, total)
    print(f"D03 LOCK GLB | {id_}: {len(parts)} parts, {total} vertices, {len(tracks)} hinges", flush=True)
    return {"id": id_, "source_scene": scene.name, "clock": clock, "anchors": hierarchy,
            "tracks": tracks, "parts": parts}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--atlas-size", type=int, choices=(256, 512), required=True)
    options = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    folder = options.output.resolve()
    if not folder.is_relative_to(ROOT):
        parser.error("Keep exports inside the project.")
    folder.mkdir(parents=True, exist_ok=True)
    scenes = [(mode, NESTED["load_scene"](mode)) for mode in NESTED["MODES"]]
    with bpy.data.libraries.load(str(NESTED["OUTPUT"]), link=False) as (require, loaded):
        loaded.scenes = require.scenes
    assert len(loaded.scenes) == 1, loaded.scenes
    scenes.append(("cofres_encaixados", loaded.scenes[0]))
    results = [export_scene(scene, id_, folder, options.atlas_size) for id_, scene in scenes]
    (folder / "manifesto.json").write_text(json.dumps(results, ensure_ascii=False, indent=2) + "\n",
                                         encoding="utf-8")


if __name__ == "__main__":
    main()
