---
paths:
  - "tests/**"
  - "run_tests.sh"
  - ".github/workflows/tests.yml"
---

# Running the tests: details

The basics (where tests live, `GameTestSuite`, wait on physics ticks, `./run_tests.sh`) are in CLAUDE.md. These are the details behind them.

- Run all tests from the command line (Git Bash): `./run_tests.sh`. It takes about three and a half minutes, and that assumes it has the machine to itself. Run one folder or suite with `./run_tests.sh -a res://tests/scripts/sea`.
  - **The figure is one run at a time.** A second run beside it, or an open Godot editor, shares out the same cores and both slow down: measured runs in a worktree have come in anywhere from 3.5 to 10.5 minutes depending on what else was going (#569).
  - With no arguments it splits the suites across several copies of Godot at once (three for every four processor cores; set `JOBS=4 ./run_tests.sh` to choose), balanced by how long each suite took last time, and prints any failures and one combined summary. Each copy's full output is in `reports/shard_<n>.log`. Always run the whole suite this way rather than `-a res://tests`, which runs one copy and takes over twenty minutes.
  - `./run_tests.sh --fast` leaves out the suites that took 10 seconds or more last time (48 of 439 as of #569) and runs the other 391: 139s against 204s, about 32% quicker, still running 3,583 of the 4,361 cases. Set `FAST_UNDER_MS` to move the line. It is for while you're working, not a substitute for the full run before pushing: the slow suites are the ones that walk the island and sail the ship, so they are exactly the ones a gameplay change is likely to break. The suites it leaves out keep their recorded times (the new times are merged over the old, not written in place of them), so a `--fast` run never unbalances the next full one.
  - That three-quarters is measured, not guessed (13 December 2026, on the 8-core/16-thread machine, from one frozen set of suite times): 8 copies took 263s, 12 took 204s and 205s, 16 took 191s and 194s. So more copies than cores really is faster here — each suite's own measured time inflates, but the whole run finishes sooner. 12 is within about 6% of the best and leaves room for an editor or a second session, which is why it's the default.
  - Each copy gets a `TEST_SHARD` number and its own save file (`GameTestSuite.test_save`), whose path includes the shard and the process id, because `user://` is shared by every worktree and every run (shard numbers repeat across runs). Anything else tests write to `user://` must be made unique the same way, or two runs will write the same file.
  - It runs gdUnit's own command with `--fixed-fps 60`. Every frame still advances exactly 1/60 s of game time, but Godot doesn't wait for the real clock between frames, with one frame per physics tick. A higher number isn't faster: tests wait for a number of ticks, and Godot already runs them as fast as one core can. CI runs `run_tests.sh` too, one copy per core on its four-core runner, so nothing is drawn on the CPU-only runner.
  - It always passes `-c`, which turns off gdUnit's default fail-fast (otherwise each suite stops at its first failing test), and `--headless --ignoreHeadlessMode`. Input simulation works headless in this project.
  - Reports go to `reports/`, which is gitignored.
- CI (`.github/workflows/tests.yml`) runs the tests on every PR and on pushes to `main`. A PR is only ready for review when the tests pass both locally and in CI.
  - The workflow installs Godot and runs `run_tests.sh` (not gdUnit4-action), with `JOBS` set to the runner's cores and `GODOT_ARGS="--audio-driver Dummy"`. The suite times it balances by are kept in the Actions cache, so a PR's run uses the times from main's last run. Each copy's log is printed in its own group afterwards.
  - If Godot hangs, which it now and then has on the Linux runner after every test passed, it's stopped when no copy has written anything for 3 minutes, or when the run reaches 13 minutes: gdb prints every thread's stack, then SIGSEGV makes Godot's crash handler print its backtrace (if it's still on). A run that finished just as the check fired keeps its real exit code. The logs and reports are kept as the `godot-log` artifact. If CI fails with "Godot hung", read the backtrace before re-running.
  - Keep the suite fast. A slow suite is usually something rebuilt over and over. #333 found a `HomeIslandShape` (60 ms) made for every path stone, and the grass growing every frame. Tests turn off what they don't need through switches the test base sets (`CharacterModel.packs_enabled`, `IslandGrass.grows_by_itself`); `reports/suite_times.txt` lists the slowest suites.
