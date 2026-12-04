"""Bake the authored door, bridge and fountain states into budgeted 3D modules."""

import argparse
import json
from pathlib import Path
import runpy
import sys

import bpy


ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/generated/ambiente-e-interacoes/the_gilded_maw/interacoes_estudo"
SOURCES = {
    "porta": ("Midas_e_Fechaduras.blend", "D03 Midas ", "transmutation_study"),
    "ponte": ("Midas_Ponte_e_Fonte.blend", "Ponte ", "joins_both_banks"),
    "fonte": ("Midas_Ponte_e_Fonte.blend", "Fonte ", "fills_mouth"),
}
PRESENTATION = (
    "Neutral study base",
    "Base de rocha submersa",
    "Ruína mineral",
    "Laje elevada acima da vista",
)
STAGES = 6
BAKE = runpy.run_path(str(ROOT / "tools/export_gilded_battle_stage.py"))


def model_objects(scene):
    return [obj for obj in scene.objects
            if obj.type == "MESH" and not obj.hide_render and not obj.name.startswith(PRESENTATION)]


def split_geometry(scene, tag):
    bpy.context.window.scene = scene
    graph = bpy.context.evaluated_depsgraph_get()
    current = []
    loops = 0
    for obj in model_objects(scene):
        evaluated = obj.evaluated_get(graph)
        piece = BAKE["object_geometry"](evaluated, evaluated.matrix_world.copy())
        if not piece["faces"]:
            continue
        assert 0 < piece["loops"] <= BAKE["LIMIT"], (scene.name, obj.name, piece["loops"])
        if obj.get(tag):
            yield [piece], tag
            continue
        if current and loops + piece["loops"] > BAKE["LIMIT"]:
            yield current, ""
            current, loops = [], 0
        current.append(piece)
        loops += piece["loops"]
    if current:
        yield current, ""


def export_state(scene, name, tag, folder, atlas_size):
    geometry = list(split_geometry(scene, tag))
    parts = []
    for index, (pieces, flag) in enumerate(geometry, 1):
        piece_name = f"{name}_{index:02d}"
        stage = bpy.data.scenes.new(piece_name)
        bpy.context.window.scene = stage
        model = BAKE["join_geometry"](piece_name, pieces, stage, atlas_size)
        BAKE["bake_materials"](model, stage, atlas_size)
        output = folder / (piece_name + ".glb")
        result = bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB",
                                           use_active_scene=True, export_animations=False)
        assert "FINISHED" in result, output
        info = BAKE["inspect"](output)
        info["source_objects"] = len(pieces)
        if flag:
            info["source_tag"] = flag
        parts.append(info)
        bpy.context.window.scene = scene
        bpy.data.scenes.remove(stage)
    assert sum(part["source_objects"] for part in parts) == len(model_objects(scene)), scene.name
    return {"id": name, "blender_scene": scene.name, "parts": parts}


def export_family(family, folder, atlas_size):
    source, scene_prefix, geometry_tag = SOURCES[family]
    with bpy.data.libraries.load(str(ART / source), link=False) as (available, loaded):
        loaded.scenes = [name for name in available.scenes if name.startswith(scene_prefix)]
    scenes = sorted(loaded.scenes, key=lambda scene: int(scene.name[len(scene_prefix):].split()[0]))
    assert len(scenes) == STAGES, (source, scene_prefix, len(scenes))
    states = []
    for index, scene in enumerate(scenes, 1):
        state = export_state(scene, f"{family}_{index:02d}", geometry_tag, folder, atlas_size)
        tagged = sum(bool(part.get("source_tag")) for part in state["parts"])
        assert tagged == int(family == "porta" or index >= STAGES - 1), (family, index, tagged)
        print(f"D03 MIDAS GLB | {state['id']} | {len(state['parts'])} pieces", flush=True)
        states.append(state)
    return {"family": family, "source": source, "atlas_size": atlas_size, "states": states}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--family", choices=SOURCES, required=True)
    parser.add_argument("--atlas-size", type=int, choices=(256, 512), required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    folder = args.output.resolve()
    if not folder.is_relative_to(ROOT):
        parser.error("Keep exports inside the project.")
    folder.mkdir(parents=True, exist_ok=True)
    result = export_family(args.family, folder, args.atlas_size)
    (folder / f"{args.family}.json").write_text(
        json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
