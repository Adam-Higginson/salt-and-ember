#!/usr/bin/env bash
# Exports a release build of the game for Windows and macOS into builds/:
#   builds/windows/  SaltAndEmber.exe, SaltAndEmber.pck, CREDITS.txt, licences/
#   builds/macos/    SaltAndEmber.zip (the app, ad-hoc signed)
#   builds/extras/   CREDITS.txt and licences/, for the workflow to add to the
#                    Mac zip
#   builds/build.env every name the build goes by (see BuildInfo.env_for)
# then checks the exported game starts without errors.
#
# The publish workflow (.github/workflows/publish.yml) runs this, zips the
# builds and makes the GitHub Release. It also works by hand in Git Bash, to
# try a build before publishing:
#   tools/build/export.sh
#
# NVIDIA's DLSS files are never in a build made that way, even when this
# computer has them: their licence asks for NVIDIA's approval before the game is
# given to anyone with them in (docs/dlss.md). For a build that stays on your own
# computers:
#   WITH_NVIDIA=1 tools/build/export.sh
# In this repo's Actions that also needs PRIVATE_BUILD=1, which only the job that
# sends its build to the private repo may set.
#
# WINDOWS_ONLY=1 leaves the Mac build out, which saves time and disk space. In CI
# it also skips the ETC2 and ASTC textures, which only the Mac build uses.
#
# It needs the art in assets/third_party/ (see CLAUDE.md) and the Godot
# export templates. Set GODOT to use another Godot binary.
set -euo pipefail

GODOT="${GODOT:-/c/Godot/godot_console.exe}"
cd "$(dirname "$0")/../.."

# Without the art the build would quietly be greybox: refuse instead.
for needed in assets/third_party/kaykit_restaurant \
		assets/third_party/quaternius_base_characters assets/third_party/meshy; do
	if [ ! -d "$needed" ]; then
		echo "error: $needed is missing. Clone the art first (see CLAUDE.md)." >&2
		exit 1
	fi
done

nvidia=addons/latency_upscaling/bin/nvidia
if [ "${WITH_NVIDIA:-}" = 1 ]; then
	# Anyone can download what this public repo's Actions keep or publish. Only a
	# build that goes to the private art repo may carry them.
	if [ -n "${CI:-}" ] && [ "${PRIVATE_BUILD:-}" != 1 ] &&
			[ "${GITHUB_REPOSITORY:-}" != "Adam-Higginson/salt-and-ember-assets" ]; then
		echo "error: this build could be downloaded by anyone, so it can't carry NVIDIA's files." >&2
		exit 1
	fi
	for needed in nvngx_dlss.dll nvngx_dlss.license.txt geforce_rtx_logo.png; do
		if [ ! -s "$nvidia/$needed" ]; then
			echo "error: $nvidia/$needed is missing (see docs/dlss.md)." >&2
			exit 1
		fi
	done
fi

mac=1
if [ "${WINDOWS_ONLY:-}" = 1 ]; then
	mac=
fi

commit="$(git rev-parse --short=7 HEAD)"
rm -rf builds
mkdir -p builds/windows builds/macos
# Godot mustn't import what it exports.
touch builds/.gdignore

# The stamp and the file list change these two files: put them back after.
cp project.godot builds/project.godot.bak
cp export_presets.cfg builds/export_presets.cfg.bak
restore() {
	cp builds/project.godot.bak project.godot
	cp builds/export_presets.cfg.bak export_presets.cfg
	rm -f builds/project.godot.bak builds/export_presets.cfg.bak
}
trap restore EXIT

# The Terrain3D editor UI expects a selected terrain even in headless exports.
# Leave its native runtime enabled. The EXIT trap restores the editor setup.
sed -E 's@"res://addons/terrain_3d/plugin\.cfg", ?@@g' builds/project.godot.bak > project.godot
# The addon's editor plugin is what copies NVIDIA's files beside the game, so
# without it they stay out. The addon can do nothing without them, so it is left
# out as well (the macOS preset always leaves it out).
if [ "${WITH_NVIDIA:-}" != 1 ]; then
	sed -i -E 's@, ?"res://addons/latency_upscaling/plugin\.cfg"@@g' project.godot
	sed -i -E '/^exclude_filter=/{/latency_upscaling/!s@"$@,addons/latency_upscaling/*"@}' \
		export_presets.cfg
fi

# Compressing every 3D texture twice is a big part of a fresh import (#1199).
# Only in CI: on your own computer the editor would have to import them again.
if [ -z "$mac" ] && [ -n "${CI:-}" ]; then
	sed -i 's@^textures/vram_compression/import_etc2_astc=true@textures/vram_compression/import_etc2_astc=false@' \
		project.godot
fi

echo "== Importing"
GODOT="$GODOT" tools/build/import.sh
echo "== Stamping the build and listing its files"
"$GODOT" --headless --path . -s res://tools/build/prepare_export.gd -- "$commit"
# shellcheck source=/dev/null
source builds/build.env

echo "== Exporting $LABEL for Windows"
"$GODOT" --headless --path . --export-release "Windows" builds/windows/SaltAndEmber.exe
wanted=(builds/windows/SaltAndEmber.exe builds/windows/SaltAndEmber.pck)
if [ -n "$mac" ]; then
	echo "== Exporting $LABEL for macOS"
	"$GODOT" --headless --path . --export-release "macOS" builds/macos/SaltAndEmber.zip
	wanted+=(builds/macos/SaltAndEmber.zip)
fi
for made in "${wanted[@]}"; do
	if [ ! -s "$made" ]; then
		echo "error: the export didn't make $made." >&2
		exit 1
	fi
done
# What goes beside the game in every zip: the credits, and the fonts'
# licences, which the SIL Open Font Licence asks to travel with them.
mkdir -p builds/extras/licences
cp CREDITS.txt builds/extras/
cp assets/fonts/OFL-*.txt builds/extras/licences/
cp -r builds/extras/. builds/windows/

if [ "${WITH_NVIDIA:-}" = 1 ]; then
	for needed in nvidia/nvngx_dlss.dll nvidia/sl.interposer.dll nvidia/sl.common.dll \
			nvidia/sl.dlss.dll nvidia/nvngx_dlss.license.txt \
			godot_latency_upscaling.windows.template_release.x86_64.dll; do
		if [ ! -s "builds/windows/$needed" ]; then
			echo "error: the export left $needed out, so DLSS wouldn't work." >&2
			exit 1
		fi
	done
	cp addons/latency_upscaling/LICENSE builds/windows/licences/latency_upscaling-MIT.txt
	cp addons/latency_upscaling/THIRD_PARTY_NOTICES.md \
		builds/windows/licences/latency_upscaling-notices.txt
	cp "$nvidia/geforce_rtx_logo.png" builds/windows/nvidia/
	cat tools/build/dlss_credits.txt >> builds/windows/CREDITS.txt
elif find builds/windows builds/extras \( -iname "nvngx*" -o -iname "sl.*.dll" \
		-o -iname "*nvidia*" -o -iname "*rtx*" -o -iname "*latency_upscaling*" \) | grep .; then
	echo "error: this build carries DLSS, and mustn't." >&2
	exit 1
fi
if [ -n "$mac" ] && unzip -l builds/macos/SaltAndEmber.zip | grep -iE "nvngx|/sl\.|nvidia"; then
	echo "error: the Mac build carries NVIDIA's files, and mustn't." >&2
	exit 1
fi

# The smoke test supplies host libraries, so check the actual release libraries
# independently before running it.
test -s builds/windows/libterrain.windows.release.x86_64.dll || {
	echo "error: Windows build is missing Terrain3D" >&2
	exit 1
}
if [ -n "$mac" ]; then
	framework='Salt and Ember.app/Contents/Frameworks/libterrain.macos.release.framework'
	unzip -tq builds/macos/SaltAndEmber.zip "$framework/libterrain.macos.release"
fi

echo "== Starting the exported game"
scratch="$(pwd)/builds/smoke_user"
mkdir -p "$scratch"
# It runs in its own folder, not in builds/windows: a GDExtension's library is
# found beside the pck, and the Windows build only carries the Windows one, so
# a Linux Godot (CI) would find none. The smoke folder gets every plugin's bin/
# (from addons/, for all platforms) at the same path, so any host's Godot can
# load them. The zips are not touched.
smoke="$(pwd)/builds/smoke_run"
rm -rf "$smoke"
mkdir -p "$smoke"
cp builds/windows/SaltAndEmber.pck "$smoke/"
while IFS= read -r extension; do
	plugin="$(dirname "$extension")"
	if [ -d "$plugin/bin" ]; then
		mkdir -p "$smoke/$plugin"
		cp -r "$plugin/bin" "$smoke/$plugin/"
	fi
done < <(find addons -name "*.gdextension")
driver="$(pwd)/tools/build/smoke.gd"
status=0
(cd "$smoke" && APPDATA="$scratch" XDG_DATA_HOME="$scratch" "$GODOT" --headless \
	--main-pack SaltAndEmber.pck --script "$driver" --quit-after 7200 \
	> ../smoke.log 2>&1) || status=$?
rm -rf "$scratch" "$smoke"
# Require positive evidence of reaching play, including when Godot exits early
# with status zero. The usual resources-still-in-use message is shutdown noise,
# and the DLSS addon has no library for Linux, where CI runs this Windows pack.
if (( status != 0 )) || ! grep -Fxq "Reached the opening conversation" builds/smoke.log ||
	grep -E "ERROR|Parse Error" builds/smoke.log | grep -v "resources still in use at exit" |
	grep -vE "^ERROR: .*GDExtension .*latency_upscaling\.gdextension|^ERROR: Error loading extension: 'res://addons/latency_upscaling/"; then
	echo "error: exported game failed the New Game check (exit $status)." >&2
	cat builds/smoke.log >&2
	exit 1
fi

du -sh builds/windows builds/macos
echo "== Built $LABEL"
if [ "${WITH_NVIDIA:-}" = 1 ]; then
	echo "This build carries NVIDIA's files: keep it to your own computers (docs/dlss.md)."
fi
