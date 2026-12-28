"""Make old recordings small, and clear away old test frames (#1159).

    py tools/live/tidy.py            # say what it would do, and change nothing
    py tools/live/tidy.py --apply    # do it

Godot's movie writer keeps every frame as a JPEG, so a recording is several times
the size it needs to be. An `.avi` nobody has touched for 3 days becomes an `.mp4`
beside it, and the original goes only once the copy has been read back and has the
same number of pictures and the same length of sound. It waits because the review
tools (`footage.py`, `visual_review.py`) read `.avi` only. To review an old one:

    ffmpeg -i old.mp4 -c:v mjpeg -q:v 3 -c:a pcm_s16le old.avi

Test frames (`.png`, `.jpg`) are deleted, not converted, and only from Claude's own
temp folder, from a session where nothing at all has changed for 3 days.

Nothing inside a git repo, behind a link, or in the notes folder is touched.
Converting needs imageio_ffmpeg (`py -m pip install imageio-ffmpeg`).
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time


NOTES = "salt-and-ember-notes"
FRAMES = (".png", ".jpg")
SOUND_SLACK = 0.1  # seconds: AAC rounds the length up to a whole block


def sessions_folder():
    return os.path.join(tempfile.gettempdir(), "claude", "s")


def recordings_folders():
    return [sessions_folder(), os.path.join(os.path.expanduser("~"), ".codex", "visualizations")]


def _is_link(path):
    """A symlink, or a Windows junction, which is not one but leads away all the same."""
    try:
        told = os.lstat(path)
    except OSError:
        return True
    return os.path.islink(path) or bool(getattr(told, "st_file_attributes", 0) & 0x400)


def _through_a_link(path):
    """True if [path] or any folder above it is a link, so its files are elsewhere."""
    at = os.path.abspath(path)
    while True:
        if _is_link(at):
            return True
        up = os.path.dirname(at)
        if up == at:
            return False
        at = up


def _in_a_repo(path):
    """True if [path] or any folder above it is a git checkout."""
    at = os.path.abspath(path)
    while True:
        if os.path.exists(os.path.join(at, ".git")):
            return True
        up = os.path.dirname(at)
        if up == at:
            return False
        at = up


def files_under(folder):
    """Every file under [folder] as (path, stat, whether it may be touched).

    Raises OSError if any of it can't be read, so a caller never takes a folder it
    only half saw for one where nothing has changed.
    """
    if not os.path.isdir(folder) or _through_a_link(folder):
        return
    waiting = [(folder, _in_a_repo(folder) or NOTES in os.path.abspath(folder).split(os.sep))]
    while waiting:
        at, kept = waiting.pop()
        entries = list(os.scandir(at))
        kept = kept or any(entry.name == ".git" for entry in entries)
        for entry in entries:
            if _is_link(entry.path):
                continue
            if entry.is_dir(follow_symlinks=False):
                waiting.append((entry.path, kept or entry.name == NOTES))
            else:
                yield entry.path, os.stat(entry.path), not kept


def old_frames(sessions, before):
    """Test frames in the sessions where every file was last changed before [before]."""
    found = []
    if not os.path.isdir(sessions) or _through_a_link(sessions):
        return found
    for name in sorted(os.listdir(sessions)):
        try:
            held = list(files_under(os.path.join(sessions, name)))
        except OSError as trouble:
            print("left alone, couldn't read all of it: %s (%s)" % (name, trouble))
            continue
        if any(told.st_mtime >= before for _, told, _ in held):
            continue
        found += [(path, told) for path, told, free in held
                  if free and path.lower().endswith(FRAMES)]
    return found


def old_recordings(folders, before):
    found = []
    for folder in folders:
        try:
            for path, told, free in files_under(folder):
                if free and path.lower().endswith(".avi") and told.st_mtime < before:
                    found.append((path, told))
        except OSError as trouble:
            print("stopped looking in %s: %s" % (folder, trouble))
    return found


def find_ffmpeg():
    try:
        import imageio_ffmpeg
        return imageio_ffmpeg.get_ffmpeg_exe()
    except (ImportError, RuntimeError):
        return shutil.which("ffmpeg") or ""


def _ffmpeg(ffmpeg, *words):
    quiet = {"creationflags": subprocess.BELOW_NORMAL_PRIORITY_CLASS} if os.name == "nt" else {}
    return subprocess.run([ffmpeg, "-nostdin", "-hide_banner", *words], capture_output=True,
                          text=True, errors="replace", **quiet)


def measure(ffmpeg, path):
    """The pictures in a recording and the seconds of sound (None: no sound).

    Reads it from end to end, so a damaged file raises ValueError.
    """
    def read(stream):
        ran = _ffmpeg(ffmpeg, "-v", "error", "-xerror", "-threads", "4", "-i", path,
                      "-map", stream, "-fps_mode", "passthrough", "-f", "null",
                      "-progress", "pipe:1", "-")
        if ran.returncode != 0 or ran.stderr.strip():
            raise ValueError(ran.stderr.strip().splitlines()[0] if ran.stderr.strip()
                             else "it could not be read")
        return ran.stdout

    streams = _ffmpeg(ffmpeg, "-i", path).stderr
    pictures = re.findall(r"^frame=\s*(\d+)", read("0:v:0"), re.M)
    if not pictures or int(pictures[-1]) == 0:
        raise ValueError("it has no pictures")
    if not re.search(r"Stream #0:\d+.*: Audio:", streams):
        return int(pictures[-1]), None
    lengths = re.findall(r"^out_time_us=(\d+)", read("0:a:0"), re.M)
    if not lengths:
        raise ValueError("its sound has no length")
    return int(pictures[-1]), int(lengths[-1]) / 1e6


def same_length(first, second):
    if first[0] != second[0] or (first[1] is None) != (second[1] is None):
        return False
    return first[1] is None or abs(first[1] - second[1]) <= SOUND_SLACK


def convert(ffmpeg, path, told):
    """Turn one recording into an .mp4 beside it. Gives back (bytes freed, why not)."""
    target = os.path.splitext(path)[0] + ".mp4"
    if os.path.exists(target):
        return 0, "there is already a %s" % os.path.basename(target)
    handle, spare = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".tidy-", suffix=".mp4")
    os.close(handle)
    try:
        ran = _ffmpeg(ffmpeg, "-y", "-v", "error", "-i", path, "-map", "0:v:0", "-map", "0:a:0?",
                      "-fps_mode", "passthrough", "-vf",
                      "pad=ceil(iw/2)*2:ceil(ih/2)*2,format=yuv420p",
                      "-c:v", "libx264", "-crf", "23", "-preset", "fast", "-threads", "4",
                      "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", spare)
        if ran.returncode != 0:
            return 0, "ffmpeg: %s" % (ran.stderr.strip().splitlines() or ["failed"])[-1]
        if not same_length(measure(ffmpeg, path), measure(ffmpeg, spare)):
            return 0, "the copy is not the same length"
        size = os.path.getsize(spare)
        if size >= told.st_size:
            return 0, "the copy is no smaller"
        now = os.stat(path)
        if (now.st_size, now.st_mtime_ns) != (told.st_size, told.st_mtime_ns):
            return 0, "it changed while it was being copied"
        shutil.copystat(path, spare)
        os.rename(spare, target)
        os.remove(path)
        return told.st_size - size, ""
    except (OSError, ValueError) as trouble:
        return 0, str(trouble)
    finally:
        if os.path.exists(spare):
            os.remove(spare)


def _gb(size):
    return "%.2f GB" % (size / 1e9)


def main(words=None):
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--apply", action="store_true", help="do it, instead of only saying")
    parser.add_argument("--days", type=float, default=3.0,
                        help="how long something must have been left alone (at least 1)")
    args = parser.parse_args(words)
    if not args.days >= 1:
        parser.error("--days must be at least 1: a session may still be using its files")
    before = time.time() - args.days * 86400
    # Both lists are made before anything changes.
    frames = old_frames(sessions_folder(), before)
    recordings = old_recordings(recordings_folders(), before)
    print("%d old test frames, %s" % (len(frames), _gb(sum(t.st_size for _, t in frames))))
    print("%d old recordings to make smaller, %s"
          % (len(recordings), _gb(sum(t.st_size for _, t in recordings))))
    if not args.apply:
        for path, told in sorted(recordings, key=lambda one: -one[1].st_size)[:10]:
            print("  %s  %s" % (_gb(told.st_size), path))
        print("Nothing changed. Run it again with --apply to do it; deleted frames can't "
              "be brought back.")
        return 0
    freed = failed = 0
    for path, told in frames:
        try:
            os.remove(path)
            freed += told.st_size
        except OSError:
            failed += 1
    print("frames: %s freed%s" % (_gb(freed), ", %d couldn't be deleted" % failed
                                  if failed else ""))
    ffmpeg = find_ffmpeg() if recordings else ""
    if recordings and not ffmpeg:
        print("recordings: none converted. Needs: py -m pip install imageio-ffmpeg")
        return 1
    saved = done = 0
    for path, told in recordings:
        gained, why = convert(ffmpeg, path, told)
        saved += gained
        done += not why
        if why:
            print("kept as it was: %s (%s)" % (path, why))
    print("recordings: %d converted, %s freed" % (done, _gb(saved)))
    return 1 if failed or done < len(recordings) else 0


if __name__ == "__main__":
    sys.exit(main())
