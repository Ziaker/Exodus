#!/usr/bin/env python3
"""Roda o laboratorio de IA em N processos do Godot ao mesmo tempo e soma os relatorios.

Uso: python tools/ai_lab_parallel.py <lutas> <bot> <motor> [semente=7] [processos=8] [nome] [utility] [desligadas]
Cada processo joga uma fatia contigua de indices (mesmos cenarios de uma rodada unica) e usa save proprio.
"""
import json
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

GODOT = "Godot_v4.7.2-stable_win64_console.exe"
ROOT = Path(__file__).resolve().parent.parent


def run_slice(args):
    n, start, bot, motor, seed, commit, name, mode, off = args
    cmd = [str(ROOT / GODOT), "--headless", "--fixed-fps", "60", "--path", str(ROOT), "-s", "tools/ai_lab.gd", "--",
           str(n), str(seed), bot, motor, commit, name, str(start), "trace", mode, off] + (["twins"] if __import__("os").environ.get("AI_LAB_TWINS") else [])
    low = 0x00004000 if sys.platform == "win32" else 0  # BELOW_NORMAL: não disputa a CPU com o que o usuário está fazendo
    out = subprocess.run(cmd, capture_output=True, text=True, encoding="utf8", errors="replace", cwd=ROOT, creationflags=low).stdout
    report = None
    for line in out.splitlines():
        if "AI LAB REPORT:" in line:
            report = json.loads(line.split("AI LAB REPORT:", 1)[1])
    stuck = [l[:400] for l in out.splitlines() if "AI LAB STUCK" in l]
    broken = "TREE_BROKEN" in out
    return report, stuck, broken


def merge(a, b):
    for k, v in b.items():
        if isinstance(v, dict):
            merge(a.setdefault(k, {}), v)
        elif isinstance(v, (int, float)) and not isinstance(v, bool):
            a[k] = a.get(k, 0) + v
        else:
            a.setdefault(k, v)


def main():
    total = int(sys.argv[1])
    bot = sys.argv[2].upper()
    motor = sys.argv[3].upper()
    seed = int(sys.argv[4]) if len(sys.argv) > 4 else 7
    procs = int(sys.argv[5]) if len(sys.argv) > 5 else 3  # padrão gentil: ~150 MB e 1 núcleo por processo
    base = sys.argv[6] if len(sys.argv) > 6 else f"par_{bot}_{motor}_{total}"
    mode = sys.argv[7] if len(sys.argv) > 7 else "baseline"  # "utility" liga a Fase 2
    off = sys.argv[8] if len(sys.argv) > 8 else "-"  # ablação: considerações desligadas, separadas por vírgula
    commit = subprocess.run(["git", "rev-parse", "--short", "HEAD"], capture_output=True, text=True, cwd=ROOT).stdout.strip()
    size = -(-total // procs)
    jobs = []
    for p in range(procs):
        start = p * size
        n = min(size, total - start)
        if n > 0:
            jobs.append((n, start, bot, motor, seed, commit, f"{base}_{p}", mode, off))
    with ThreadPoolExecutor(max_workers=procs) as ex:
        results = list(ex.map(run_slice, jobs))
    if any(r[2] for r in results) or any(r[0] is None for r in results):
        print("AI LAB PARALLEL: FAILED (tree broken or a slice produced no report)")
        sys.exit(2)
    merged, stuck = {}, []
    for rep, st, _ in results:
        stuck += st
        rep["counter_hits"] = round(rep.get("counter_hit_rate", 0) * rep.get("counter_rolls", 0))
        # taxas e percentis nao se somam: recalcula depois a partir das contagens
        for drop in ("decision_usec", "wall_ms", "win_rate", "counter_hit_rate", "max_candidates", "name", "seed"):
            rep.pop(drop, None)
        merge(merged, rep)
    s = merged["summary"]
    merged["win_rate"] = round(s["wins"] / max(1, s["battles"]), 3)
    merged["counter_hit_rate"] = round(merged.get("counter_hits", 0) / max(1, merged.get("counter_rolls", 0)), 3) \
        if "counter_hits" in merged else None
    merged["commit"], merged["processes"] = commit, len(jobs)
    print("AI LAB PARALLEL REPORT:", json.dumps({k: v for k, v in merged.items() if k != "by_cell"}))
    for line in stuck:
        print(line)
    print(f"AI LAB PARALLEL RESULT: {s['battles']} battles, {s['wins']} wins, {s['deaths']} deaths, "
          f"{s['timeouts']} timeouts, {s['errors']} errors, {merged.get('violations', 0)} violations")
    sys.exit(1 if (s["timeouts"] or s["errors"] or merged.get("violations", 0)) else 0)


if __name__ == "__main__":
    main()
