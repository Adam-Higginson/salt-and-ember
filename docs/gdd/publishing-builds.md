# Game Design Document: Publishing builds

Part of the GDD. Index: [README.md](README.md).

## Publishing builds (#143)
Anyone can download the latest build from the repo's **Releases** page: a Windows zip and a Mac zip (universal, for Intel and Apple Silicon Macs).
- **Publishing is by hand:** *Actions > Publish build > Run workflow*, on `main`. GitHub builds the game from `main` and the private art repo, checks the exported game starts without errors, and creates a release. Its notes say how to open the game on each system and list the PRs merged since the last build.
- **Each build is named by the day it was built and its commit**, e.g. `2026.11.23 (a1b2c3d)`: the release's title, its tag (`build-2026.11.23-a1b2c3d`) and the zips (`SaltAndEmber-2026.11.23-a1b2c3d-windows.zip`). The name shows small and faint in the corner of the title while it waits for a button, so a player can say which build they played. From the editor it says `dev`.
- These builds are for noncommercial playtesting. The release title credits elevenlabs.io for its sound effects. ElevenLabs has been on a paid plan with a commercial licence since 23 December 2026, so sounds made from then on may be sold with the game. The licence doesn't cover the ones made on the free plan before then: make those again on the paid plan before commercial use. The READMEs beside them in the private art say which they are. The opening check loads the remaining private chest creak and combat mixes from the exported pack.
- **Builds are release exports:** no debug keys, no console window.
- **Builds open fullscreen (#196):** Godot's borderless fullscreen, which covers the screen like a window and alt-tabs at once (`display/window/size/mode.release`). Alt+Enter or F11 switches between fullscreen and a window, anywhere in the game. Run from the editor, the game opens in a window.
- **Only the art the game uses goes in**, not the whole art library. The Windows game was about 1.9 GB on 26 December 2026.
- **Neither system trusts the game yet.** Windows shows "Windows protected your PC" (*More info > Run anyway*): signing costs money. The Mac build is signed ad hoc, not by Apple, so macOS stops it the first time (*System Settings > Privacy & Security > Open Anyway*). Nobody has tried the Mac build yet.
- **A pull request that changes how builds are made does a dry run:** the Windows build only, kept as a download on the workflow run (for a week) instead of published. The Mac build is only made when publishing. A new push replaces the dry run already going, and changing `CREDITS.txt` alone doesn't start one (#1199).
- Credits for every pack, font and sound go in `CREDITS.txt`, which ships in every zip with the fonts' licences.
- To try a build without publishing: `tools/build/export.sh` in Git Bash (needs the art and the Godot export templates). The builds land in `builds/`.
- NVIDIA's DLSS files are left out of every published build. `WITH_NVIDIA=1 tools/build/export.sh` makes one with them, for your own computers only, and so does ticking **with DLSS** when you run Publish build: that one goes to the private art repo's Releases page and publishes nothing here (`docs/dlss.md`).

