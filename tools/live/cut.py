"""Records the cut out of one shot of the New Game film, with sound (#602).

    py tools/live/cut.py island_wide --out C:/tmp/cut.avi

The shot is played from its start under Godot's movie writer, then trimmed to a
few seconds either side of the cut. It reads the .dlg and the scene as they are
on disk. Play the result on repeat (VLC: the loop button).
"""

import argparse
import io
import json
import os
import re
import struct
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "quiet"))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "turn"))
import godot as quiet  # noqa: E402
import turn  # noqa: E402

GODOT = os.environ.get("GODOT", r"C:\Godot\godot.exe")


def chunks(data, start, end):
    """(tag, payload start, payload size) of each RIFF chunk from start to end."""
    at = start
    while at + 8 <= end:
        tag, size = data[at:at + 4], struct.unpack_from("<I", data, at + 4)[0]
        yield tag, at + 8, size
        at += 8 + size + (size & 1)


def trim(data, first, last):
    """The AVI holding frames first to last (not included) of data, their sound
    with them, and the pictures themselves."""
    movi = next((at, size) for tag, at, size in chunks(data, 12, len(data))
                if tag == b"LIST" and data[at:at + 4] == b"movi")
    frames = []  # [picture, [sound, ...]]
    for tag, at, size in chunks(data, movi[0] + 4, movi[0] + movi[1]):
        if tag[2:] in (b"dc", b"db"):
            frames.append([(tag, data[at:at + size]), []])
        elif tag[2:] == b"wb" and frames:
            frames[-1][1].append((tag, data[at:at + size]))
    kept = frames[max(first, 0):last]
    body, index, offset, sound = [b"movi"], [], 4, 0
    for picture, sounds in kept:
        for tag, payload in [picture] + sounds:
            chunk = tag + struct.pack("<I", len(payload)) + payload + b"\0" * (len(payload) & 1)
            index.append(tag + struct.pack("<III", 0x10, offset, len(payload)))
            body.append(chunk)
            offset += len(chunk)
            if tag[2:] == b"wb":
                sound += len(payload)
    # The headers, with the lengths they now have.
    head = bytearray(data[12:movi[0] - 8])

    def fix(start, end):
        kind = None
        for tag, at, size in chunks(head, start, end):
            if tag == b"LIST":
                fix(at + 4, at + size)
            elif tag == b"avih":
                struct.pack_into("<I", head, at + 16, len(kept))
            elif tag == b"strh":
                kind = bytes(head[at:at + 4])
                block = struct.unpack_from("<I", head, at + 44)[0] or 1
                length = len(kept) if kind == b"vids" else sound // block
                struct.pack_into("<I", head, at + 32, length)

    fix(0, len(head))
    movi_data = b"".join(body)
    index_data = b"".join(index)
    rest = (bytes(head) + b"LIST" + struct.pack("<I", len(movi_data)) + movi_data
            + b"idx1" + struct.pack("<I", len(index_data)) + index_data)
    whole = b"RIFF" + struct.pack("<I", 4 + len(rest)) + b"AVI " + rest
    return whole, [picture[1] for picture, _ in kept]


def read_track(path, first, last, fps):
    """The camera readings for the frames the trim kept, renumbered from the clip's start.

    The game writes one reading a drawn frame, keyed by its own absolute frame count. The
    .avi holds only frames `first` to `last`, so its frame 0 is the game's frame `first`:
    without this shift every reading would point at the wrong picture.
    """
    if not os.path.exists(path):
        return []
    out = []
    with io.open(path, encoding="utf-8") as handle:
        for line in handle:
            line = line.strip()
            if not line:
                continue
            reading = json.loads(line)
            absolute = int(reading.pop("frame"))
            if first <= absolute < last:
                index = absolute - first
                out.append(dict(frame=index, seconds=round(index / fps, 4), **reading))
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("section", help="the shot the cut comes out of")
    parser.add_argument("--out", required=True, help="the .avi to write")
    parser.add_argument("--before", type=float, default=4.0)
    parser.add_argument("--after", type=float, default=3.0)
    parser.add_argument("--patience", type=float, default=180.0,
                        help="seconds of film to wait for the cut before giving up")
    parser.add_argument("--camera", default="", help="a file of camera values, one JSON a line")
    parser.add_argument("--show", action="store_true", help="show the window while it records")
    parser.add_argument("--stills", default="", help="a folder for the pictures at the cut")
    parser.add_argument("--choices", default="",
                        help="which reply to give at each question on the way, e.g. 0,1")
    parser.add_argument("--read", type=float, default=2.5,
                        help="seconds to leave a spoken line up before turning it")
    parser.add_argument("--player", default="", choices=["boy", "girl"],
                        help="which twin is the player (the other is the sibling)")
    parser.add_argument("--track", default="",
                        help="write the camera's reading for every recorded frame here")
    args = parser.parse_args()
    project = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    fps = 30
    with tempfile.TemporaryDirectory() as folder:
        whole = os.path.join(folder, "whole.avi")
        # Godot's own backstop goes BEFORE the lone "--", or it is handed to
        # the script instead of the engine and bounds nothing. It is needed
        # because the game's own patience is no use when the game's scripts
        # don't compile: then nothing runs to call quit, and this sat drawing
        # frames for forty minutes before anyone noticed.
        backstop = int((args.patience + args.after + 20) * fps)
        command = [GODOT, "--path", project, "--write-movie", whole, "--fixed-fps", str(fps),
                   "--quit-after", str(backstop),
                   "res://tools/live/cut.tscn", "--",
                   "--section", args.section, "--after", str(args.after + 0.5),
                   "--patience", str(args.patience)]
        if args.player:
            command += ["--player", args.player]
        if args.camera:
            command += ["--camera", os.path.abspath(args.camera)]
        if args.choices:
            command += ["--choices", args.choices]
        track_at = os.path.join(folder, "track.jsonl") if args.track else ""
        if track_at:
            command += ["--track", track_at]
        command += ["--read", str(args.read)]
        with turn.take("recording a cut", queue=turn.CARD):
            ran = subprocess.run(quiet.command(command, args.show), capture_output=True, text=True,
                                 errors="replace", timeout=900)
        found = re.search(r"^CUT (\d+) (\d+) (\S+) (\d+)", ran.stdout, re.M)
        if not found or not os.path.exists(whole):
            why = [line for line in (ran.stdout + ran.stderr).splitlines()
                   if "cut:" in line or "SCRIPT ERROR" in line]
            sys.exit("\n".join(why[:5]) or "the game ended without reaching the cut")
        began, cut = int(found.group(1)), int(found.group(2))
        first = max(cut - int(args.before * fps), began)
        last = cut + int(args.after * fps)
        with open(whole, "rb") as recorded:
            trimmed, pictures = trim(recorded.read(), first, last)
        tracked = read_track(track_at, first, last, fps) if track_at else []
    with open(args.out, "wb") as out:
        out.write(trimmed)
    if args.track:
        with io.open(args.track, "w", encoding="utf-8", newline="\n") as out:
            for reading in tracked:
                out.write(json.dumps(reading) + "\n")
    at = cut - first
    turned = int(found.group(4))
    # Say when the pace is this tool's doing: it turns a waiting line after
    # --read seconds, because nobody is reading one in a recording.
    pace = ", turning %d line%s itself" % (turned, "" if turned == 1 else "s") if turned else ""
    print("%s: %.1f s, the cut to %s at %.1f s%s" % (
        args.out, len(pictures) / fps, found.group(3), at / fps, pace))
    if args.stills:
        os.makedirs(args.stills, exist_ok=True)
        for name, frame in (("a_early", at - 45), ("b_last", at - 2), ("c_first", at + 2),
                            ("d_later", at + 45)):
            if 0 <= frame < len(pictures):
                with open(os.path.join(args.stills, name + ".jpg"), "wb") as still:
                    still.write(pictures[frame])


if __name__ == "__main__":
    main()
