"""Makes the takes of each move, as .npz and .bvh, with a picture of each move's takes.

Run by `moves.py takes`, in Kimodo's own Python: make_takes.py FOLDER TAKES SEED MOVE ...
"""
import json
import os
import sys
import time

import numpy as np
import psutil
import torch
from PIL import Image, ImageDraw

free = torch.cuda.mem_get_info()[0] / 1e9
ram = psutil.virtual_memory().available / 1e9
where = "cuda" if free > 19 else "cpu"
print("graphics memory free %.1f GB, RAM free %.1f GB: reading prompts on %s" % (free, ram, where), flush=True)
if where == "cpu" and ram < 18:
    raise SystemExit("NOT ENOUGH MEMORY: free some graphics memory or RAM first")
os.environ["TEXT_ENCODER_DEVICE"] = where
os.environ["TEXT_ENCODER_MODE"] = "local"
# Kimodo reads those two as it loads.
from kimodo import load_model  # noqa: E402
from kimodo.exports.bvh import save_motion_bvh  # noqa: E402
from kimodo.skeleton import global_rots_to_local_rots  # noqa: E402

OUT, TAKES, SEED = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
with open(OUT + "/moves.json", encoding="utf-8") as handle:
    MOVES = json.load(handle)
MOVES = {move: MOVES[move] for move in sys.argv[4:]}
LIMBS = ["Hips Spine1 Spine2 Chest Neck1 Head HeadEnd", "Chest LeftShoulder LeftArm LeftForeArm LeftHand",
         "Chest RightShoulder RightArm RightForeArm RightHand", "Hips LeftLeg LeftShin LeftFoot LeftToeBase",
         "Hips RightLeg RightShin RightFoot RightToeBase"]
start = time.time()
model = load_model("Kimodo-SOMA-RP-v1.2", device="cuda:0")
skeleton = model.skeleton.somaskel77.to("cuda:0")
names = list(skeleton.bone_order_names)
print("loaded in %.0f s" % (time.time() - start), flush=True)
for move, (prompt, seconds) in MOVES.items():
    # Seeded for each move, so one can be made again without the others.
    torch.manual_seed(SEED)
    np.random.seed(SEED)
    start = time.time()
    made = model([prompt], [int(seconds * model.fps)], constraint_lst=[], num_denoising_steps=100,
                 num_samples=TAKES, multi_prompt=True, post_processing=True, return_numpy=True)
    sheet = Image.new("RGB", (10 * 130, TAKES * 190), "white")
    pen = ImageDraw.Draw(sheet)
    for take in range(TAKES):
        spots = made["posed_joints"][take]
        turns = torch.from_numpy(made["global_rot_mats"][take]).to("cuda:0")
        stem = "%s/%s_%02d" % (OUT, move, take)
        np.savez(stem + ".npz", posed_joints=spots, foot_contacts=made["foot_contacts"][take])
        save_motion_bvh(stem + ".bvh", global_rots_to_local_rots(turns, skeleton),
                        torch.from_numpy(spots).to("cuda:0")[:, skeleton.root_idx], skeleton=skeleton,
                        fps=model.fps, standard_tpose=True)
        pen.text((4, take * 190 + 2), "take %d" % take, fill="black")
        for col, frame in enumerate(np.linspace(0, len(spots) - 1, 10).astype(int)):
            pose = spots[frame]
            hips = pose[names.index("Hips")]
            pen.text((col * 130 + 70, take * 190 + 2), "f%d" % frame, fill="gray")

            # Seen from the front and to one side.
            def at(name, pose=pose, hips=hips, col=col, take=take):
                p = pose[names.index(name)]
                x = (p[0] - hips[0]) * .6 + (p[2] - hips[2]) * .8
                return col * 130 + 65 + x * 92, take * 190 + 182 - p[1] * 92
            for limb, colour in zip(LIMBS, ("black", "crimson", "royalblue", "crimson", "royalblue")):
                pen.line([at(n) for n in limb.split()], fill=colour, width=3)
    sheet.save("%s/%s.png" % (OUT, move))
    print("%s: %d takes in %.0f s" % (move, TAKES, time.time() - start), flush=True)
print("DONE", flush=True)
