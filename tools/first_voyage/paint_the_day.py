"""Writes First Voyage's day of light (data/first_voyage/days/) from the looks the island already has.

    py tools/first_voyage/paint_the_day.py

Midday, the sunset steps and the moonlit night are the island's own. The hours between them are
mixed here, and the dawn is painted here. Change a colour or an hour below and run it again; or
edit sky_day.tres in the Inspector, and don't run it again.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data/first_voyage/days"
TAU = 6.283185
NUMBER = re.compile(r"-?\d+(?:\.\d+)?(?:e-?\d+)?")


def read(path):
    values = {}
    text = (ROOT / path).read_text(encoding="utf8")
    for line in text.splitlines():
        found = re.match(r'"([\w:]+)": (.+?),?$', line)
        if found:
            values[found[1]] = parse(found[2])
    return values


def parse(text):
    kind = text.split("(")[0] if "(" in text else "float"
    return kind, [float(n) for n in NUMBER.findall(text[len(kind):] if "(" in text else text)]


def mix(a, b, t):
    out = {}
    for key in {**a, **b}:
        x, y = a.get(key, DUSK.get(key)), b.get(key, DUSK.get(key))
        out[key] = (y[0], [p + (q - p) * t for p, q in zip(x[1], y[1])])
    return out


def colour(hexed, lift=1.0):
    return "Color", [int(hexed[i:i + 2], 16) / 255 * lift for i in (0, 2, 4)] + [1.0]


def number(value):
    return "float", [value]


def aim(look, yaw, pitch, light_pitch=None):
    """Where the sun or the moon stands. The light never comes in flatter than the dusk's."""
    look = dict(look)
    look["sky_sun:rotation"] = ("Vector3", [pitch, yaw, 0.0])
    look["sun:rotation"] = ("Vector3", [min(pitch, -0.26) if light_pitch is None else light_pitch, yaw, 0.0])
    return look


def sky(look, zenith, high, mid, horizon, away, glow, lit, shade, shadow, rim, sun):
    """A sky, and the sea that mirrors it."""
    look = dict(look)
    names = dict(zenith_color=zenith, high_color=high, mid_color=mid, horizon_color=horizon,
            horizon_away_color=away, glow_color=glow, lit_color=lit, shade_color=shade,
            shadow_color=shadow, rim_color=rim, sun_color=sun)
    for name, tint in names.items():
        look["sky:" + name] = colour(tint)
    look["water:horizon_haze_color"] = colour(horizon)
    look["water:horizon_haze_color_away"] = colour(away)
    look["water:sky_horizon"] = colour(away, 0.86)
    look["water:sky_mid"] = colour(high, 0.86)
    look["water:sky_zenith"] = colour(zenith, 0.92)
    look["water:sky_sun_color"] = colour(sun)
    look["water:glitter_color"] = colour(sun)
    look["water:sky_cloud_lit"] = colour(lit)
    look["water:sky_cloud_shade"] = colour(shade, 0.9)
    return look


DUSK = {k: parse(v) for k, v in {
    "sun:rotation": "Vector3(-0.26, -2.53, 0)", "sky_sun:rotation": "Vector3(-0.0122, -2.76266, 0)",
    "sun:light_color": "Color(1, 0.82, 0.63, 1)", "sun:light_energy": "2.2",
    "fill:light_color": "Color(0.65, 0.7, 0.82, 1)", "fill:light_energy": "0.27",
    "env:tonemap_exposure": "1.0",
    "env:ambient_light_color": "Color(0.34, 0.38, 0.62, 1)", "env:ambient_light_energy": "0.36",
    "env:fog_light_color": "Color(0.32, 0.28, 0.5, 1)", "env:fog_sun_scatter": "0.12",
    "grade:colors": "PackedColorArray(0, 0, 0.03, 1, 0.34, 0.34, 0.37, 1, 0.72, 0.7, 0.67, 1, 1, 0.97, 0.9, 1)",
    "sky:zenith_color": "Color(0.17, 0.13, 0.33, 1)", "sky:high_color": "Color(0.3, 0.22, 0.48, 1)",
    "sky:mid_color": "Color(0.5, 0.3, 0.52, 1)", "sky:horizon_color": "Color(1, 0.56, 0.26, 1)",
    "sky:horizon_away_color": "Color(0.6, 0.36, 0.52, 1)", "sky:glow_color": "Color(1, 0.42, 0.15, 1)",
    "sky:sun_color": "Color(1, 0.78, 0.42, 1)", "sky:lit_color": "Color(1, 0.5, 0.27, 1)",
    "sky:shade_color": "Color(0.55, 0.34, 0.58, 1)", "sky:shadow_color": "Color(0.26, 0.19, 0.42, 1)",
    "sky:rim_color": "Color(1, 0.76, 0.42, 1)", "water:sky_horizon": "Color(0.3, 0.27, 0.52, 1)",
    "water:sky_mid": "Color(0.16, 0.18, 0.4, 1)", "water:sky_zenith": "Color(0.12, 0.14, 0.32, 1)",
    "water:horizon_haze_color": "Color(1, 0.56, 0.26, 1)",
    "water:horizon_haze_color_away": "Color(0.6, 0.36, 0.52, 1)",
    "water:sky_sun_color": "Color(1, 0.6, 0.28, 1)", "water:glitter_color": "Color(1, 0.58, 0.22, 1)",
    "water:sky_reflection": "Color(0.41, 0.4, 0.5, 1)", "water:far_color": "Color(0.26, 0.2, 0.38, 1)",
    "water:deep_color": "Color(0.03, 0.05, 0.16, 1)", "water:crest_color": "Color(0.2, 0.17, 0.36, 1)",
    "water:sky_cloud_lit": "Color(0.95, 0.5, 0.33, 1)", "water:sky_cloud_shade": "Color(0.4, 0.27, 0.5, 1)",
    "sun:light_volumetric_fog_energy": "1.0", "sky_sun:light_color": "Color(1, 0.78, 0.52, 1)",
    "sky_sun:light_energy": "1.1", "sky:sun_strength": "3.0", "sky:sun_size": "1.5",
    "sky:glow_strength": "0.7", "sky:glow_tightness": "14.0", "sky:below_color": "Color(0.3, 0.24, 0.4, 1)",
    "water:foam_color": "Color(0.86, 0.8, 0.82, 1)",
}.items()}

midday = read("data/reef/midday_land.tres")
steps = [read("data/art/evening/%s.tres" % n) for n in ("0_sunset", "1_low_sun", "2_sinking", "3_last_light")]
# The storm's rain writes these two; the sea hasn't got them here.
night = {k: v for k, v in read("data/art/night/night.tres").items() if not k.startswith("water:rain")}

SUNSET_YAW = -2.763 + TAU


def setting(look):
    pitch = look["sky_sun:rotation"][1][0]
    return aim(look, SUNSET_YAW, pitch, look["sun:rotation"][1][0])


moonlit = dict(night)
moonlit["sun:light_energy"] = number(0.62)
moonlit["env:ambient_light_energy"] = number(0.62)
moonlit["env:ambient_light_color"] = colour("5a68a4")
moonlit["fill:light_energy"] = number(0.18)
dark = dict(moonlit)
dark["sky_sun:light_energy"] = number(0.0)
dark["sun:light_energy"] = number(0.0)
# With no moon up, the sky has to do the moon's work or the paths are lost.
dark["env:ambient_light_energy"] = number(1.15)
dark["sky:sun_strength"] = number(0.0)
dark["sky:glow_strength"] = number(0.0)
dark["water:sky_sun_color"] = colour("2a3350")
dark["water:glitter_color"] = colour("2c3858")

first = sky(mix(night, DUSK, 0.45), "2b3a6b", "5a659c", "a98bb4", "f0b7a4", "9a8cb8", "ffb48c",
        "f2b8b4", "8b7fae", "4d4f80", "ffd9c0", "ffd9b0")
first["sun:light_energy"] = number(0.7)
first["sun:light_color"] = colour("ffc4b0")
first["env:ambient_light_color"] = colour("7f88bd")
first["env:ambient_light_energy"] = number(0.5)
first["env:fog_light_color"] = colour("79749f")
first["water:far_color"] = colour("5f6690")
first["water:deep_color"] = colour("0e2a49")
first["water:foam_color"] = colour("c8c4d6")
dawn = sky(mix(steps[0], midday, 0.25), "4c79b8", "86a6d6", "f3c3b8", "ffe0a6", "dcbcc8", "ffcf96",
        "ffe6cf", "c7a8bd", "8788b4", "fff0cf", "fff0c4")
dawn["sun:light_energy"] = number(2.6)
dawn["sun:light_color"] = colour("ffd2a0")
dawn["env:ambient_light_color"] = colour("8f9cc8")
dawn["env:fog_light_color"] = colour("c3a8ae")
dawn["water:far_color"] = colour("8f93b4")
early = mix(dawn, midday, 0.5)
early["sun:light_energy"] = number(2.8)
early["sun:light_color"] = colour("ffe2b4")
morning = mix(dawn, midday, 0.88)
# The evening's sun is set for a low, warm light. Overhead it bleaches the stone.
morning["sun:light_energy"] = number(2.5)
morning["env:tonemap_exposure"] = number(0.9)
midday = dict(midday)
midday["sun:light_energy"] = number(2.25)
midday["env:tonemap_exposure"] = number(0.86)
afternoon = mix(midday, steps[0], 0.42)
afternoon["sun:light_energy"] = number(2.8)
after = mix(DUSK, night, 0.62)
for part in ("sky_sun:light_energy", "sun:light_energy", "sky:sun_strength", "sky:glow_strength"):
    after[part] = number(0.0)
after["env:ambient_light_energy"] = number(1.1)
after["water:glitter_color"] = colour("4a4a72")

# minute, name, land, lamps, windows, dark, the turn after it, the reef's own hour
HOURS = [
    (0, "night", aim(moonlit, 3.05, -0.95), 1, 1, 1, False, "moon"),
    (255, "small_hours", aim(moonlit, 3.78, -0.36), 1, 1, 1, False, "moon"),
    (290, "moonset", aim(dark, 3.92, -0.1), 1, 1, 1, True, "gloom"),
    (335, "first_light", aim(first, 2.12, 0.06), 0.85, 0.7, 0.55, False, "first"),
    (370, "dawn", aim(dawn, 2.2, -0.06), 0.0, 0.3, 0.15, False, "dawn"),
    (440, "early", aim(early, 2.36, -0.32), 0, 0.0, 0, False, "early"),
    (570, "morning", aim(morning, 2.65, -0.64), 0, 0, 0, False, "morning"),
    (750, "midday", aim(midday, 3.02, -0.93), 0, 0, 0, False, "midday"),
    (960, "afternoon", aim(afternoon, 3.32, -0.56), 0, 0.0, 0, False, "late"),
    (1095, "sunset", setting(steps[0]), 0, 0.22, 0, False, "sunset"),
    (1130, "low_sun", setting(steps[1]), 0, 0.4, 0, False, "sunset"),
    (1155, "sinking", setting(steps[2]), 0.0, 0.6, 0.05, False, "sunset"),
    (1175, "last_light", setting(steps[3]), 0.35, 0.8, 0.12, False, "ember"),
    (1190, "dusk", setting(DUSK), 1, 1, 0.2, False, "ember"),
    (1230, "afterglow", aim(after, SUNSET_YAW, 0.12), 1, 1, 0.7, True, "gloom"),
    (1275, "moonrise", aim(moonlit, 2.3, -0.24), 1, 1, 1, False, "moon"),
]


def reef(path):
    found = {}
    for line in (ROOT / path).read_text(encoding="utf8").splitlines():
        pair = re.match(r"(\w+) = (.+)$", line)
        if pair and pair[1] not in ("script", "label", "land", "evening", "night", "rain", "spray_own_colours"):
            found[pair[1]] = parse(pair[2])
    return found


WATER = {k: parse(v) for k, v in dict(swell="1.0", soak="Vector3(0.2, 0.052, 0.036)", murk="0.03",
        water_glow="Color(0.1, 0.52, 0.58, 1)", daylight="1.0", sunlight="Color(1, 0.86, 0.6, 1)",
        bed_light="1.35", from_air="1.0", caustics="1.0", shafts="1.0",
        sky_glow="Color(0.7, 0.6, 0.7, 1)", eyes_open="0.7", reef_shows="1.0").items()}


def water(a, b=None, t=0.0, **own):
    b = b or a
    out = {k: (v[0], [p + (q - p) * t for p, q in zip(a.get(k, v)[1], b.get(k, v)[1])]) for k, v in WATER.items()}
    out.update(own)
    return out


r = {n: reef("data/reef/looks/%s.tres" % n) for n in ("midday", "late_afternoon", "sunset", "moonlight")}
# By moonlight the way down has to stay in sight, and the shallows not outshine the lamps.
MOON = dict(r["moonlight"], caustics=number(0.24), daylight=number(0.58), bed_light=number(0.82),
        water_glow=("Color", [0.09, 0.32, 0.5, 1.0]))
REEF = {
    "moon": water(MOON),
    "gloom": water(MOON, caustics=number(0.0), shafts=number(0.0), daylight=number(0.52)),
    "first": water(r["moonlight"], r["sunset"], 0.5, caustics=number(0.15), shafts=number(0.1),
            sunlight=colour("ffc4b0"), sky_glow=colour("a58fb4"), daylight=number(0.6)),
    "dawn": water(r["sunset"], r["late_afternoon"], 0.5, sunlight=colour("ffd2a0"),
            sky_glow=colour("e2bcbc"), daylight=number(1.0)),
    "early": water(r["late_afternoon"], r["midday"], 0.4, sunlight=colour("ffe2b4")),
    "morning": water(r["late_afternoon"], r["midday"], 0.85),
    "midday": water(r["midday"]), "late": water(r["late_afternoon"]), "sunset": water(r["sunset"]),
    "ember": water(r["sunset"], r["moonlight"], 0.45, caustics=number(0.5), shafts=number(0.6)),
}


def show(value):
    kind, numbers = value
    text = ", ".join(("%.4f" % n).rstrip("0").rstrip(".") or "0" for n in numbers).replace("-0,", "0,")
    return text if kind == "float" else "%s(%s)" % (kind, text)


def write():
    OUT.mkdir(parents=True, exist_ok=True)
    lines = ['[gd_resource type="Resource" script_class="SkyDay" format=3]', ""]
    for number_, script in enumerate(("first_voyage/days/sky_day", "first_voyage/days/sky_hour",
            "intro/evening_look", "reef/reef_look"), 1):
        lines.append('[ext_resource type="Script" path="res://scripts/%s.gd" id="%d"]' % (script, number_))
    for name, look in REEF.items():
        lines += ["", '[sub_resource type="Resource" id="reef_%s"]' % name, 'script = ExtResource("4")',
                'label = "%s"' % name] + ["%s = %s" % (k, show(v)) for k, v in look.items()]
    for minute, name, look, lamps, windows, dark_, turn, under in HOURS:
        full = {**DUSK, **look}
        body = ",\n".join('"%s": %s' % (k, show(v)) for k, v in full.items())
        lines += ["", '[sub_resource type="Resource" id="land_%s"]' % name, 'script = ExtResource("3")',
                'label = "%s"' % name, "values = Dictionary[String, Variant]({\n%s\n})" % body,
                "lamps = %s" % lamps, "windows = %s" % windows]
        lines += ["", '[sub_resource type="Resource" id="at_%s"]' % name, 'script = ExtResource("2")',
                "minute = %d" % minute, 'land = SubResource("land_%s")' % name,
                'water = SubResource("reef_%s")' % under, "dark = %s" % dark_,
                "turns_after = %s" % str(turn).lower()]
    lines += ["", "[resource]", 'script = ExtResource("1")', "hours = Array[ExtResource(\"2\")]([%s])"
            % ", ".join('SubResource("at_%s")' % h[1] for h in HOURS), ""]
    (OUT / "sky_day.tres").write_text("\n".join(lines), encoding="utf8", newline="\n")


if __name__ == "__main__":
    write()
