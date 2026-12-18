"""Frames, contact sheets and sound out of recorded footage, for reviewing a sequence.

    py tools/director/footage.py about   <avi>
    py tools/director/footage.py frames  <avi> --from 3 --to 5 --rate 4 --out <folder>
    py tools/director/footage.py sheet   <avi> --from 3 --to 5 --rate 2 --out <png>
    py tools/director/footage.py sound   <avi> --out <wav>
    py tools/director/footage.py keep    <avi> --work chapter-one --scene 1 --shot rise

Godot's movie writer records MJPEG, so every frame in the .avi already *is* a JPEG: a frame
comes out by copying those bytes, with no re-encoding and nothing lost. Frame n is second
n/fps exactly, which is truer than any timestamp recovered from a compressed video.

Two warnings this tool repeats wherever it can, because they are easy to forget once you are
looking at a tidy sheet of pictures:

  * Sampled stills cannot establish smooth motion, frame pacing or audio synchronisation.
    They show what is on screen and when, and nothing about how it felt to watch.
  * The movie writer renders at a FIXED step, however fast the machine really ran. Even the
    original recording is therefore no evidence of frame pacing.
"""

import argparse
import io
import json
import os
import re
import struct
import sys
import wave

PROJECT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REPORTS = os.path.join(PROJECT, "reports", "director", "footage")

# Sampled stills say nothing about motion. Every brief carries this, and `sheet` burns the
# first line into the picture, so a sheet that outlives its brief still says what it is.
CAVEAT = ("These are sampled still frames, not video. They establish what is on screen and "
          "when. They CANNOT establish smooth motion, frame pacing or audio synchronisation, "
          "and the recorder renders at a fixed step, so neither can the original footage. Do "
          "not comment on frame rate or smoothness; say so instead if a judgement would need "
          "them.")

OK, NO_FOOTAGE, EMPTY_RANGE = 0, 3, 4


class Unreadable(Exception):
    """The footage is not an AVI we can read."""


def chunks(data, start, end):
    """(tag, payload start, payload size) of each RIFF chunk from start to end."""
    at = start
    while at + 8 <= end:
        tag, size = data[at:at + 4], struct.unpack_from("<I", data, at + 4)[0]
        yield tag, at + 8, size
        at += 8 + size + (size & 1)


def _headers(data):
    """Every chunk in the header list, as (tag, start, size), nested lists flattened."""
    movi = _movi(data)
    found = []

    def walk(start, end):
        for tag, at, size in chunks(data, start, end):
            found.append((tag, at, size))
            if tag == b"LIST":
                walk(at + 4, at + size)

    walk(12, movi[0] - 8)
    return found


def _movi(data):
    for tag, at, size in chunks(data, 12, len(data)):
        if tag == b"LIST" and data[at:at + 4] == b"movi":
            return at, size
    raise Unreadable("no movi list: this is not an AVI the movie writer wrote")


class Footage:
    """One recording: its frames as JPEGs, its sound, and how long it runs."""

    def __init__(self, path):
        if not os.path.exists(path):
            raise Unreadable(f"no footage at {path}")
        self.path = path
        with open(path, "rb") as handle:
            self.data = handle.read()
        if self.data[:4] != b"RIFF" or self.data[8:12] != b"AVI ":
            raise Unreadable(f"{os.path.basename(path)} is not a RIFF AVI")
        self.fps = self._fps()
        self.frames, self.sound = self._contents()
        if not self.frames:
            raise Unreadable(f"{os.path.basename(path)} holds no pictures")

    def _fps(self):
        """The rate the video stream states, exactly.

        The video stream carries it as a fraction -- 30/1 for these recordings -- while
        avih carries whole microseconds per frame, which for 30 fps rounds to 33333 and
        reads back as 30.0003. That is not a rounding error anyone would see on screen, but
        it is enough to put frame 135 at 4.499955s instead of 4.5, and a frame on the edge
        of a reviewed stretch then falls outside it. Take the fraction; keep avih as a
        fallback for a file that somehow lacks the header.
        """
        for tag, at, _ in _headers(self.data):
            if tag == b"strh" and self.data[at:at + 4] == b"vids":
                scale, rate = struct.unpack_from("<II", self.data, at + 20)
                if scale and rate:
                    return rate / scale
        for tag, at, _ in _headers(self.data):
            if tag == b"avih":
                each = struct.unpack_from("<I", self.data, at)[0]
                if each:
                    return 1000000.0 / each
        raise Unreadable("no frame rate in the headers")

    def _contents(self):
        at, size = _movi(self.data)
        pictures, sound = [], []
        for tag, start, length in chunks(self.data, at + 4, at + size):
            if tag[2:] in (b"dc", b"db"):
                pictures.append((start, length))
            elif tag[2:] == b"wb":
                sound.append((start, length))
        return pictures, sound

    @property
    def seconds(self):
        return len(self.frames) / self.fps

    def frame_at(self, when):
        """(index, seconds, JPEG bytes) of the frame on screen at `when` seconds."""
        index = min(max(int(round(when * self.fps)), 0), len(self.frames) - 1)
        start, length = self.frames[index]
        return index, index / self.fps, self.data[start:start + length]

    def sample(self, start, end, rate):
        """Frames from `start` to `end` seconds, `rate` a second, in order.

        Rounded to real frames and de-duplicated, so asking for more than the recording holds
        gives you every frame once rather than the same one repeatedly.
        """
        start = max(start if start is not None else 0.0, 0.0)
        end = min(end if end is not None else self.seconds, self.seconds)
        if end <= start:
            return []
        step = 1.0 / max(rate, 0.01)
        taken, out, when = set(), [], start
        while when < end - 1e-9:
            index, exact, picture = self.frame_at(when)
            if index not in taken:
                taken.add(index)
                out.append((index, exact, picture))
            when += step
        return out

    def wav(self):
        """The recording's own sound, as (channels, width, rate, frames), or None."""
        shape = None
        for tag, at, size in _headers(self.data):
            if tag == b"strh" and self.data[at:at + 4] == b"auds":
                shape = "next"
            elif tag == b"strf" and shape == "next":
                channels, rate = struct.unpack_from("<HI", self.data, at + 2)
                bits = struct.unpack_from("<H", self.data, at + 14)[0]
                shape = (channels, max(bits // 8, 1), rate)
                break
        if not isinstance(shape, tuple) or not self.sound:
            return None
        body = b"".join(self.data[at:at + size] for at, size in self.sound)
        return shape + (body,)


def write_frames(footage, taken, folder):
    """Each frame as its own full-resolution JPEG, named so it sorts in time order."""
    os.makedirs(folder, exist_ok=True)
    written = []
    for index, exact, picture in taken:
        name = f"t{exact:07.3f}s-f{index:05d}.jpg".replace(".", "_", 1)
        where = os.path.join(folder, name)
        with open(where, "wb") as handle:
            handle.write(picture)
        written.append({"frame": index, "seconds": round(exact, 3), "file": where})
    return written


def write_sheet(footage, taken, out, title="", across=0):
    """A contact sheet of `taken`, every frame labelled with its own timestamp."""
    from PIL import Image, ImageDraw, ImageFont          # noqa: PLC0415 (optional until used)

    if not taken:
        raise Unreadable("no frames to put on a sheet")
    shots = [Image.open(io.BytesIO(picture)).convert("RGB") for _, _, picture in taken]
    across = across or min(len(shots), 4 if len(shots) <= 8 else 5)
    down = (len(shots) + across - 1) // across
    wide = min(shots[0].width, 1600 // across * 2)
    scale = wide / shots[0].width
    tall = int(shots[0].height * scale)
    label, pad, top = 30, 8, 54 if title else 26
    sheet = Image.new("RGB", (across * (wide + pad) + pad,
                              top + down * (tall + label + pad) + pad), (18, 18, 20))
    draw = ImageDraw.Draw(sheet)
    font, big = _font(16), _font(19)
    if title:
        draw.text((pad, 8), title, (236, 232, 225), font=big)
        draw.text((pad, 30), CAVEAT.split(".")[0] + ".", (150, 148, 144), font=_font(13))
    else:
        draw.text((pad, 6), CAVEAT.split(".")[0] + ".", (150, 148, 144), font=_font(13))
    for spot, (shot, (index, exact, _)) in enumerate(zip(shots, taken)):
        x = pad + (spot % across) * (wide + pad)
        y = top + (spot // across) * (tall + label + pad)
        sheet.paste(shot.resize((wide, tall), Image.LANCZOS), (x, y))
        draw.text((x + 2, y + tall + 6), f"{exact:6.2f}s   frame {index}",
                  (228, 224, 216), font=font)
    os.makedirs(os.path.dirname(os.path.abspath(out)) or ".", exist_ok=True)
    sheet.save(out)
    return out, sheet.size


def _font(size):
    from PIL import ImageFont                            # noqa: PLC0415 (optional until used)

    for name in ("DejaVuSansMono.ttf", "consola.ttf", "cour.ttf", "arial.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def write_sound(footage, out):
    """The recording's own sound, untouched, as a .wav."""
    sound = footage.wav()
    if not sound:
        return None
    channels, width, rate, body = sound
    os.makedirs(os.path.dirname(os.path.abspath(out)) or ".", exist_ok=True)
    with wave.open(out, "wb") as handle:
        handle.setnchannels(channels)
        handle.setsampwidth(width)
        handle.setframerate(rate)
        handle.writeframes(body)
    return out


def notes_store():
    """The private notes folder: where footage Adam asks to keep is filed."""
    told = os.environ.get("SALT_EMBER_SCREENPLAY_DIR")
    if told:
        # .../director/screenplay -> .../director/footage, a sibling of the screenplay.
        return os.path.join(os.path.dirname(told.rstrip("/\\")), "footage")
    at = PROJECT
    while True:
        here = os.path.join(at, "salt-and-ember-notes")
        if os.path.isdir(here):
            return os.path.join(here, "director", "footage")
        up = os.path.dirname(at)
        if up == at:
            raise Unreadable("no salt-and-ember-notes folder above this checkout")
        at = up


def keep(path, work, scene, shot, note=""):
    """File a recording under the notes folder, by chapter, scene and shot."""
    safe = re.sub(r"[^a-z0-9_-]+", "-", shot.lower()).strip("-") or "shot"
    folder = os.path.join(notes_store(), work, f"scene-{int(scene):02d}", safe)
    os.makedirs(folder, exist_ok=True)
    stamp = re.sub(r"[^0-9]", "", os.path.basename(path))[:14] or "take"
    target = os.path.join(folder, f"{safe}-{stamp}.avi" if stamp != "take" else f"{safe}.avi")
    spare = 1
    while os.path.exists(target):
        spare += 1
        target = os.path.join(folder, f"{safe}-{stamp}-{spare}.avi")
    with open(path, "rb") as source, open(target, "wb") as sink:
        while True:
            lump = source.read(1 << 20)
            if not lump:
                break
            sink.write(lump)
    footage = Footage(target)
    sound = write_sound(footage, os.path.splitext(target)[0] + ".wav")
    with io.open(os.path.join(folder, "takes.jsonl"), "a", encoding="utf-8") as log:
        log.write(json.dumps({"file": target, "sound": sound, "note": note,
                              "seconds": round(footage.seconds, 3),
                              "fps": round(footage.fps, 3)}) + "\n")
    return target, sound


def _open(path):
    try:
        return Footage(path)
    except Unreadable as trouble:
        print(f"No footage to work from: {trouble}", file=sys.stderr)
        return None


def main():
    with __import__("contextlib").suppress(Exception):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    jobs = parser.add_subparsers(dest="job", required=True)

    def ranged(sub):
        sub.add_argument("avi")
        sub.add_argument("--from", dest="start", type=float, default=None)
        sub.add_argument("--to", dest="end", type=float, default=None)
        sub.add_argument("--rate", type=float, default=2.0,
                         help="frames a second to sample (default 2)")
        return sub

    jobs.add_parser("about").add_argument("avi")
    ranged(jobs.add_parser("frames")).add_argument("--out", required=True)
    sheet = ranged(jobs.add_parser("sheet"))
    sheet.add_argument("--out", required=True)
    sheet.add_argument("--title", default="")
    sheet.add_argument("--across", type=int, default=0)
    sound = jobs.add_parser("sound")
    sound.add_argument("avi")
    sound.add_argument("--out", required=True)
    filed = jobs.add_parser("keep")
    filed.add_argument("avi")
    filed.add_argument("--work", required=True)
    filed.add_argument("--scene", required=True)
    filed.add_argument("--shot", required=True)
    filed.add_argument("--note", default="")
    args = parser.parse_args()

    footage = _open(args.avi)
    if footage is None:
        return NO_FOOTAGE

    if args.job == "about":
        print(f"{os.path.basename(footage.path)}: {footage.seconds:.2f}s, "
              f"{len(footage.frames)} frames at {footage.fps:g} fps")
        sound = footage.wav()
        print(f"  sound: {sound[0]} channel(s), {sound[2]} Hz" if sound else "  sound: none")
        print(f"  {CAVEAT}")
        return OK

    if args.job == "sound":
        where = write_sound(footage, args.out)
        print(f"Sound written to {where}" if where else "This recording carries no sound.")
        return OK

    if args.job == "keep":
        target, sound = keep(args.avi, args.work, args.scene, args.shot, args.note)
        print(f"Kept {target}")
        if sound:
            print(f"Sound beside it: {sound}")
        return OK

    taken = footage.sample(args.start, args.end, args.rate)
    if not taken:
        print(f"Nothing between those times: the recording runs {footage.seconds:.2f}s.",
              file=sys.stderr)
        return EMPTY_RANGE

    if args.job == "frames":
        for written in write_frames(footage, taken, args.out):
            print(f"{written['seconds']:8.3f}s  frame {written['frame']:5d}  {written['file']}")
        print(f"{len(taken)} frames in {args.out}")
    else:
        where, size = write_sheet(footage, taken, args.out, args.title, args.across)
        print(f"{len(taken)} frames, {taken[0][1]:.2f}s to {taken[-1][1]:.2f}s, "
              f"on a {size[0]}x{size[1]} sheet: {where}")
    return OK


if __name__ == "__main__":
    sys.exit(main())
