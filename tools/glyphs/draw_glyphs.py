"""Draws the button pictures (#1050): brass-rimmed dark enamel caps in the HUD's style.

Every button, key and mouse part the game names is one SVG in assets/placeholder/hud/glyphs/,
and scripts/input/glyph_art.gd is the table of them that the game reads. Change a drawing here
and run it again:

    py tools/glyphs/draw_glyphs.py

The letters are drawn as strokes, because Godot's SVG reader draws no text. To use a painted
picture instead, point its line in glyph_art.gd at the new file (and drop it from this script).
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/placeholder/hud/glyphs"
TABLE = ROOT / "scripts/input/glyph_art.gd"

INK = "#171319"
IVORY = "#fff1cc"
H = 64

# Strokes on a grid 4 wide and 6 tall.
LETTERS = {
    "A": "M0 6L2 0L4 6M0.8 4H3.2", "B": "M0 0V6H2.6Q4 6 4 4.5Q4 3 2.6 3H0M0 0H2.4Q3.7 0 3.7 1.5Q3.7 3 2.4 3",
    "C": "M4 1Q3.2 0 2 0Q0 0 0 3Q0 6 2 6Q3.2 6 4 5", "D": "M0 0V6H1.6Q4 6 4 3Q4 0 1.6 0H0",
    "E": "M4 0H0V6H4M0 3H3", "F": "M4 0H0V6M0 3H3", "G": "M4 1Q3.2 0 2 0Q0 0 0 3Q0 6 2 6Q4 6 4 3.4H2.4",
    "H": "M0 0V6M4 0V6M0 3H4", "I": "M1 0H3M2 0V6M1 6H3", "J": "M4 0V4.4Q4 6 2 6Q0 6 0 4.4",
    "K": "M0 0V6M4 0L0 3.6M1.4 2.6L4 6", "L": "M0 0V6H3.8", "M": "M0 6V0L2 3.4L4 0V6",
    "N": "M0 6V0L4 6V0", "O": "M2 0Q4 0 4 3Q4 6 2 6Q0 6 0 3Q0 0 2 0Z",
    "P": "M0 6V0H2.4Q4 0 4 1.7Q4 3.4 2.4 3.4H0", "Q": "M2 0Q4 0 4 3Q4 6 2 6Q0 6 0 3Q0 0 2 0ZM2.4 4.2L4.2 6.4",
    "R": "M0 6V0H2.4Q4 0 4 1.6Q4 3.2 2.4 3.2H0M2 3.2L4 6",
    "S": "M3.8 0.8Q3.1 0 2 0Q0.2 0 0.2 1.5Q0.2 2.6 2 3Q3.9 3.4 3.9 4.6Q3.9 6 2 6Q0.7 6 0 5.1",
    "T": "M0 0H4M2 0V6", "U": "M0 0V4Q0 6 2 6Q4 6 4 4V0", "V": "M0 0L2 6L4 0",
    "W": "M0 0L1 6L2 2L3 6L4 0", "X": "M0 0L4 6M4 0L0 6", "Y": "M0 0L2 3L4 0M2 3V6",
    "Z": "M0 0H4L0 6H4", "0": "M2 0Q4 0 4 3Q4 6 2 6Q0 6 0 3Q0 0 2 0ZM0.9 4.4L3.1 1.6",
    "1": "M0.8 1.3L2.2 0V6M0.8 6H3.6", "2": "M0.2 1.3Q0.6 0 2 0Q3.9 0 3.9 1.7Q3.9 2.8 2 4.2L0 6H4",
    "3": "M0.2 0H3.8L1.8 2.4Q4 2.4 4 4.2Q4 6 2 6Q0.7 6 0 5.1", "4": "M3 6V0L0 4.2H4",
    "5": "M3.6 0H0.4L0.2 2.8Q0.9 2.2 2 2.2Q4 2.2 4 4.1Q4 6 2 6Q0.8 6 0 5.2",
    "6": "M3.4 0Q0 1.6 0 4Q0 6 2 6Q4 6 4 4.2Q4 2.5 2 2.5Q0.6 2.5 0.1 3.6", "7": "M0 0H4L1.4 6",
    "8": "M2 0Q3.7 0 3.7 1.5Q3.7 3 2 3Q0.3 3 0.3 1.5Q0.3 0 2 0ZM2 3Q4 3 4 4.5Q4 6 2 6Q0 6 0 4.5Q0 3 2 3Z",
    "9": "M0.6 6Q4 4.4 4 2Q4 0 2 0Q0 0 0 1.8Q0 3.5 2 3.5Q3.4 3.5 3.9 2.4",
    "-": "M0.4 3H3.6", "=": "M0.4 2H3.6M0.4 4H3.6", "+": "M0.2 3H3.8M2 1.2V4.8",
}


def stroke(d, colour=IVORY, width=5.0, under=0.0, move=(0, 0), scale=1.0):
    """A stroked path, with a darker line under it if asked."""
    place = f' transform="translate({move[0]:.2f} {move[1]:.2f}) scale({scale:.3f})"' if scale != 1.0 or move != (0, 0) else ""
    common = f'fill="none" stroke-linecap="round" stroke-linejoin="round"'
    out = ""
    if under:
        out += f'<path d="{d}"{place} {common} stroke="{INK}" stroke-width="{(width + under) / scale:.2f}"/>'
    return out + f'<path d="{d}"{place} {common} stroke="{colour}" stroke-width="{width / scale:.2f}"/>'


def word(text, centre, size, colour=IVORY, width=4.6):
    """Letters [size] tall, centred on [centre]."""
    scale = size / 6.0
    each, gap = 4 * scale, 2.0 * scale if len(text) > 2 else 2.4 * scale
    total = each * len(text) + gap * (len(text) - 1)
    x, y = centre[0] - total / 2, centre[1] - size / 2
    out = ""
    for letter in text:
        nudge = 1.0 * scale if letter == "1" else 0
        out += stroke(LETTERS[letter], colour, width, move=(x - nudge * 0, y), scale=scale)
        x += each + gap
    return out


def word_width(text, size):
    scale = size / 6.0
    return 4 * scale * len(text) + (2.0 if len(text) > 2 else 2.4) * scale * (len(text) - 1)


def svg(wide, body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{wide}" height="{H}" viewBox="0 0 {wide} {H}">\n'
            ' <defs>\n'
            '  <linearGradient id="lip" x1="0" y1="0" x2=".25" y2="1"><stop stop-color="#ffe3a1"/>'
            '<stop offset=".35" stop-color="#c1935e"/><stop offset=".8" stop-color="#7a5138"/>'
            '<stop offset="1" stop-color="#d8a463"/></linearGradient>\n'
            '  <linearGradient id="enamel" x1=".4" y1="0" x2=".6" y2="1"><stop stop-color="#17121a"/>'
            '<stop offset="1" stop-color="#3c2a2a"/></linearGradient>\n'
            ' </defs>\n'
            f' {body}\n</svg>\n')


def plate(shape):
    """A cap in the outline [shape]: ink round the outside, so it stands off a bright sky,
    a brass lip, and dark enamel inside."""
    return (shape.format(f'fill="url(#lip)" stroke="{INK}" stroke-width="4"'))


def round_cap(symbol):
    return svg(H, f'<circle cx="32" cy="32" r="29" fill="url(#lip)" stroke="{INK}" stroke-width="4"/>'
                  f'<circle cx="32" cy="32" r="23.5" fill="url(#enamel)" stroke="#21131a" stroke-width="2"/>'
                  f'{symbol}')


def outline_cap(wide, outer, inner, symbol):
    return svg(wide, f'<path d="{outer}" fill="url(#lip)" stroke="{INK}" stroke-width="4" stroke-linejoin="round"/>'
                     f'<path d="{inner}" fill="url(#enamel)" stroke="#21131a" stroke-width="2" stroke-linejoin="round"/>'
                     f'{symbol}')


def box(x, y, w, h, r):
    return (f"M{x + r} {y}H{x + w - r}Q{x + w} {y} {x + w} {y + r}V{y + h - r}Q{x + w} {y + h} {x + w - r} {y + h}"
            f"H{x + r}Q{x} {y + h} {x} {y + h - r}V{y + r}Q{x} {y} {x + r} {y}Z")


def key_cap(wide, symbol):
    """A keyboard key: square-cornered, with a deeper foot."""
    return outline_cap(wide, box(3, 4, wide - 6, 56, 10), box(8, 8, wide - 16, 43, 7), symbol)


def key(text):
    size = 24 if len(text) == 1 else 19
    wide = max(H, int(word_width(text, size) + 30))
    return key_cap(wide, word(text, (wide / 2, 29.5), size, width=5.0 if len(text) == 1 else 4.2))


def shoulder(text, right):
    """A bumper: a low bar, rounded over its outer corner."""
    wide = 84
    outer = "M4 52V34Q4 12 34 12H74Q80 12 80 20V46Q80 52 74 52Z"
    inner = "M9 47V34Q9 17 34 17H73Q75 17 75 20V45Q75 47 73 47Z"
    if right:
        outer = "M80 52V34Q80 12 50 12H10Q4 12 4 20V46Q4 52 10 52Z"
        inner = "M75 47V34Q75 17 50 17H11Q9 17 9 20V45Q9 47 11 47Z"
    return outline_cap(wide, outer, inner, word(text, (wide / 2, 32), 20, width=4.6))


def trigger(text):
    """A trigger: tall, domed on top and drawn in underneath."""
    wide = 72
    outer = "M10 60Q4 60 6 46L10 22Q14 3 36 3Q58 3 62 22L66 46Q68 60 62 60Z"
    inner = "M13 55Q9.5 55 11 46L15 23Q18 8 36 8Q54 8 57 23L61 46Q62.5 55 59 55Z"
    return outline_cap(wide, outer, inner, word(text, (wide / 2, 34), 19, width=4.4))


def stick(letter):
    """A stick from above: a notched ring round its cap."""
    ticks = stroke("M32 6V10M32 54V58M6 32H10M54 32H58", IVORY, 3.4)
    return round_cap(f'<circle cx="32" cy="32" r="16" fill="#4a3632" stroke="#c1935e" stroke-width="3"/>'
                     f'{ticks}{word(letter, (32, 32), 17, width=4.4)}')


def stick_click(letter):
    """A stick pushed in: the same, with an arrow pressing down on it."""
    arrow = stroke("M32 9V20M26 15L32 21L38 15", "#ffb450", 4.6, under=3)
    return round_cap(f'<circle cx="32" cy="39" r="13" fill="#4a3632" stroke="#c1935e" stroke-width="3"/>'
                     f'{word(letter, (32, 39), 14, width=4.0)}{arrow}')


def dpad(lit=None):
    """The D-pad, with the arm that's meant filled bright and pointed."""
    cross = "M24 6H40V24H58V40H40V58H24V40H6V24H24Z"
    body = f'<path d="{cross}" fill="url(#enamel)" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>'
    body += f'<path d="{cross}" fill="none" stroke="url(#lip)" stroke-width="4.5" stroke-linejoin="round"/>'
    arms = {"up": "M32 9L39 20V25H25V20Z", "down": "M32 55L25 44V39H39V44Z",
            "left": "M9 32L20 25H25V39H20Z", "right": "M55 32L44 39H39V25H44Z"}
    for name, d in arms.items():
        if lit is None:
            body += f'<path d="{d}" fill="#8d6d55"/>'
        elif name == lit:
            body += f'<path d="{d}" fill="{IVORY}" stroke="{INK}" stroke-width="1.5"/>'
    return svg(H, body)


def mouse(part):
    """A mouse, with the part that's meant lit."""
    shell = "M32 4C48 4 54 16 54 30V38C54 52 45 60 32 60C19 60 10 52 10 38V30C10 16 16 4 32 4Z"
    body = f'<path d="{shell}" fill="url(#enamel)" stroke="{INK}" stroke-width="9"/>'
    body += f'<path d="{shell}" fill="none" stroke="url(#lip)" stroke-width="4.5"/>'
    lit = {"left": "M29.5 8C18 9 14 18 14 30H29.5Z", "right": "M34.5 8C46 9 50 18 50 30H34.5Z"}
    if part in lit:
        body += f'<path d="{lit[part]}" fill="{IVORY}"/>'
    body += stroke("M12 31H52M32 6V31", "#c1935e", 2.6)
    if part in ("middle", "wheel"):
        body += f'<rect x="26" y="10" width="12" height="20" rx="6" fill="{IVORY}" stroke="{INK}" stroke-width="2"/>'
    if part == "wheel":
        body += stroke("M24 43L32 37L40 43M24 48L32 54L40 48", IVORY, 4.2)
    if part == "move":
        body += stroke("M32 37V55M23 46H41M28 40L32 36L36 40M28 52L32 56L36 52M26 42L22 46L26 50M38 42L42 46L38 50",
                       IVORY, 3.4)
    return svg(H, body)


def face(symbol, colour):
    return round_cap(word(symbol, (32, 32), 24, colour, 6.0))


def shape(d, colour):
    return round_cap(stroke(d, colour, 5.6, under=3.5))


def pill(symbol):
    """The two small buttons in the middle of a pad."""
    return outline_cap(H, box(3, 11, 58, 42, 20), box(8, 16, 48, 32, 15), symbol)


def pictures():
    """Every picture as name: (svg, what it is called in words)."""
    out = {}
    for colour, letter in [("#a6dfa5", "A"), ("#ff947c", "B"), ("#93d1ff", "X"), ("#ffdc79", "Y")]:
        out[f"xbox_{letter.lower()}"] = (face(letter, colour), letter)
    out["ps_cross"] = (shape("M22 22L42 42M42 22L22 42", "#7fb0ff"), "Cross")
    out["ps_circle"] = (shape("M32 19.5A12.5 12.5 0 1 1 31.9 19.5Z", "#ff7a70"), "Circle")
    out["ps_square"] = (shape("M21 21H43V43H21Z", "#f592df"), "Square")
    out["ps_triangle"] = (shape("M32 18L45 41H19Z", "#62e0a8"), "Triangle")
    for letter in "ABXY":
        out[f"switch_{letter.lower()}"] = (face(letter, IVORY), letter)
    for name, text, right in [("xbox_lb", "LB", False), ("xbox_rb", "RB", True), ("ps_l1", "L1", False),
                              ("ps_r1", "R1", True), ("switch_l", "L", False), ("switch_r", "R", True)]:
        out[name] = (shoulder(text, right), text)
    for name, text in [("xbox_lt", "LT"), ("xbox_rt", "RT"), ("ps_l2", "L2"), ("ps_r2", "R2"),
                       ("switch_zl", "ZL"), ("switch_zr", "ZR")]:
        out[name] = (trigger(text), text)
    for letter, side in [("L", "Left"), ("R", "Right")]:
        out[f"stick_{letter.lower()}"] = (stick(letter), f"{side} stick")
        out[f"stick_{letter.lower()}s"] = (stick_click(letter), f"{letter}S")
    out["ps_l3"] = (stick_click("L"), "L3")
    out["ps_r3"] = (stick_click("R"), "R3")
    out["dpad"] = (dpad(), "D-pad")
    for way in ["up", "down", "left", "right"]:
        out[f"dpad_{way}"] = (dpad(way), f"D-pad {way.title()}")
    # View: two panes. Menu: three lines.
    out["xbox_view"] = (pill(stroke("M19 26H35V34H19ZM29 31H45V40H29Z", IVORY, 3.6)), "View")
    out["xbox_menu"] = (pill(stroke("M22 25H42M22 32H42M22 39H42", IVORY, 4.0)), "Menu")
    out["ps_create"] = (pill(stroke("M32 22V30M22 26L27 33M42 26L37 33M22 41H42", IVORY, 4.0)), "Create")
    out["ps_options"] = (pill(stroke("M23 25H41M23 32H41M23 39H41", IVORY, 4.0)), "Options")
    out["switch_minus"] = (pill(stroke("M22 32H42", IVORY, 6.0)), "-")
    out["switch_plus"] = (pill(stroke("M22 32H42M32 22V42", IVORY, 6.0)), "+")
    keys = {letter: letter for letter in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"}
    keys.update({"Minus": "-", "Equal": "=", "Shift": "Shift", "Tab": "Tab", "Esc": "Esc", "Enter": "Enter",
                 "Space": "Space", "Ctrl": "Ctrl", "Alt": "Alt"})
    keys.update({f"F{number}": f"F{number}" for number in range(1, 13)})
    for name, text in keys.items():
        out[f"key_{name.lower()}"] = (key(text.upper()), name if name not in ("Minus", "Equal") else text)
    for name, d in [("Up", "M32 41V18M23 27L32 18L41 27"), ("Down", "M32 18V41M23 32L32 41L41 32"),
                    ("Left", "M44 29.5H20M29 20.5L20 29.5L29 38.5"), ("Right", "M20 29.5H44M35 20.5L44 29.5L35 38.5")]:
        out[f"key_{name.lower()}"] = (key_cap(H, stroke(d, IVORY, 5.0)), name)
    for part, called in [("left", "LMB"), ("right", "RMB"), ("middle", "MMB"), ("wheel", "Wheel"), ("move", "Mouse")]:
        out[f"mouse_{part}"] = (mouse(part), called)
    return out


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    drawn = pictures()
    for old in OUT.glob("*.svg"):
        if old.stem not in drawn:
            old.unlink()
            Path(f"{old}.import").unlink(missing_ok=True)
    for name, (text, _) in drawn.items():
        (OUT / f"{name}.svg").write_text(text, encoding="utf-8", newline="\n")
    lines = ['class_name GlyphArt', 'extends RefCounted',
             '## Every button picture, by name, and what it is called in words. The one place a picture is',
             '## swapped: point its line at another file and no screen changes. Written by',
             '## tools/glyphs/draw_glyphs.py, which draws the pictures.', '', '']
    lines.append('const PICTURES: Dictionary[String, Texture2D] = {')
    lines += [f'\t"{name}": preload("res://assets/placeholder/hud/glyphs/{name}.svg"),' for name in drawn]
    lines += ['}', '', 'const WORDS: Dictionary[String, String] = {']
    lines += [f'\t"{name}": "{called}",' for name, (_, called) in drawn.items()]
    lines += ['}', '']
    TABLE.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(f"{len(drawn)} pictures")


if __name__ == "__main__":
    main()
