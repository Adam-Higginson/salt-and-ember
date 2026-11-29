"""Turns a rowing clip's JSON (from prep_rowing_clip.py) into a StrokeData
resource the game commits (#291): the stroke's timing and curves, so the boat
rows the same without the gitignored art.

    python tools/anim/stroke_data.py \
        assets/third_party/meshy/motion_tests/R2_stroke.json \
        data/rowing/relaxed_stroke.tres

The rest moment is where the oars pass square on the recovery (the swing
crosses zero going back towards the catch): body upright, hands over the knees.
"""
import json
import sys


def rest_time(times, swing, finish):
    """The first moment after the finish where the swing rises through 0."""
    for i in range(1, len(times)):
        if times[i - 1] < finish:
            continue
        if swing[i - 1] < 0.0 <= swing[i]:
            share = -swing[i - 1] / (swing[i] - swing[i - 1])
            return times[i - 1] + share * (times[i] - times[i - 1])
    return finish + (times[-1] - finish) * 0.5


def floats(values):
    return ", ".join("%g" % round(v, 4) for v in values)


def main():
    source, out = sys.argv[1], sys.argv[2]
    with open(source, encoding="utf8") as f:
        clip = json.load(f)
    samples = clip["samples"]
    times = samples["time"]
    rest = rest_time(times, samples["swing"], clip["finish"])
    travel = max(samples["hand_fore"]) - min(samples["hand_fore"])
    lift = clip["hand_height_drive"] - clip["hand_height_recovery"]
    lean = clip["measured"]["lean_degrees"]
    text = f"""[gd_resource type="Resource" script_class="StrokeData" format=3]

[ext_resource type="Script" path="res://scripts/sea/stroke_data.gd" id="1_stroke"]

[resource]
script = ExtResource("1_stroke")
clip = &"{clip["clip"]}"
length = {clip["length"]:g}
finish = {clip["finish"]:g}
blade_in = {clip["blade_in"]:g}
blade_out = {clip["blade_out"]:g}
rest = {round(rest, 4):g}
fps = {clip["fps"]:g}
reach = PackedFloat32Array({floats(samples["reach"])})
blade = PackedFloat32Array({floats(samples["blade"])})
hand_lift_share = {round(lift / travel, 4):g}
catch_lean_degrees = {lean["catch_forward"]:g}
finish_lean_degrees = {-lean["finish_back"]:g}
"""
    with open(out, "w", encoding="utf8", newline="\n") as f:
        f.write(text)
    print("wrote %s: %.2f s, rest at %.3f s, lift share %.3f" % (out, clip["length"], rest,
                                                                 lift / travel))


if __name__ == "__main__":
    main()
