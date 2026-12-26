---
paths:
  - "export_presets.cfg"
  - "scripts/build/**"
  - "tools/build/**"
  - ".github/workflows/publish.yml"
  - "CREDITS.txt"
---

# Builds

- Players download builds from the repo's Releases page (#143). The user publishes one by hand (*Actions > Publish build > Run workflow* on `main`); never start a publish run yourself unless asked. How it works is in `docs/gdd/publishing-builds.md` under *Publishing builds*.
- Every file the game loads by a path in a string is found by `ExportList` (`scripts/build/`) as long as the full `res://assets/third_party/...` path is written in a scene, resource, script or `.dlg` file. A path built up in code (joined from pieces) isn't seen: add it to `ExportList` or the build won't have it.
- A new kind of plain-text (non-resource) file the game reads, like `.dlg`, must be added to both presets' `include_filter` in `export_presets.cfg`.
- To try a build locally: `tools/build/export.sh` in Git Bash (needs the art and the 4.7.2 export templates). A PR that touches `export_presets.cfg`, `project.godot`, `icon.png`, `scripts/build/`, `tools/build/`, `CREDITS.txt` or the publish workflow does a dry-run build in CI, kept as a download on the run.
- **After a crash in a build**, ask for `%APPDATA%\Godot\app_userdata\Salt and Ember\`: `trail.crash.log` is the last run that didn't quit properly (the machine, then memory every ten seconds, story flags and conversations, up to where it stopped), `trail.log` is the latest run, and `logs\` holds the engine's own log. `CrashTrail` (`scripts/debug/`) writes the trail, in exported builds only (#1063).
- Add a credit to `CREDITS.txt` whenever a new pack, font or sound comes in.
