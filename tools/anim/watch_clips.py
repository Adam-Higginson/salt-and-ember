"""The harbour garrison's own clips, one performance for each of them: Bram easy and heavy, Commander Sarr
exact and sparing, Wilf too quick and too correct.

    blender -b --factory-startup -P tools/anim/watch_clips.py -- WHO CLIP[,CLIP...]|all
        --idle IDLE.json [--out FOLDER] [--look FOLDER] [--seats FILE.json]

IDLE.json is that person's own standing pose, from watch_dump.gd. --out writes a .glb for each clip;
--look draws contact sheets with what they hold in their hands, to be judged before anything is imported;
--seats writes down where each held thing is. Places are (left, ahead, up) in metres from where they stand.

The sitting, sleeping and standing work is in watch_seat.py, watch_bunk.py and watch_duty.py, and Sarr's
walk and her cap in watch_cap.py (which wants her own walk in IDLE.json too). What the
house and the day have to keep to:
- A seat is SEAT high and its middle is BACK behind where they stand; a table's edge is EDGE ahead of them.
- A bunk's middle is BED behind them, its mattress SEAT high, its foot towards their left.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "character", "watch"))

import watch_bunk  # noqa: E402,F401
import watch_cap  # noqa: E402,F401
import watch_duty  # noqa: E402,F401
import watch_kimodo  # noqa: E402,F401
import watch_seat  # noqa: E402,F401
import watch_rig as rig  # noqa: E402
from watch_act import save_seats, seats, sheet  # noqa: E402
from watch_hands import ART, CLIPS, NOW  # noqa: E402

ALL_ROUND = [((0, .02, .86), .95, 0, 0), ((0, .02, .86), .95, 90, 0)]


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    opts = {args[i][2:]: args[i + 1] for i in range(len(args) - 1) if args[i].startswith("--")}
    who = NOW["who"] = args[0]
    body = rig.Body(who, os.environ.get("WATCH_MODEL") or f"{ART}characters/watch_{who}/watch_{who}.glb", opts["idle"], None)
    body.moves = opts["idle"]
    names = [n for n, (_, whose) in CLIPS.items() if who in whose] if args[1] == "all" else args[1].split(",")
    for name in names:
        made = CLIPS[name][0](body)
        for act in made if isinstance(made, (list, tuple)) else [made]:
            if opts.get("only", act.name) != act.name:
                continue
            frames = act.frames()
            print("CLIP", who, act.name, f"{act.length:.2f}s", act.strains(), flush=True)
            if "look" in opts:
                n = int(opts.get("n", 8))
                end = act.length * (1 - (1 / n if act.loops else 0))
                times = [float(t) for t in opts["at"].split(",")] if "at" in opts else [end * i / (n - 1) for i in range(n)]
                views = eval(opts["view"]) if "view" in opts else getattr(act, "views", ALL_ROUND)
                os.makedirs(opts["look"], exist_ok=True)
                sheet(act, act.frames(True) if act.carried else frames, os.path.join(opts["look"], f"{who}_{act.name}.png"), times, views, int(opts.get("size", 300)), "paint" in opts)
            if "seats" in opts and act.held:
                save_seats(opts["seats"], act.name, seats(act, frames))
            if "out" in opts:
                os.makedirs(opts["out"], exist_ok=True)
                rig.write(body, act.name, frames, os.path.join(opts["out"], act.name + ".glb"))


main()
