---
paths:
  - "tests/**"
  - "run_tests.sh"
  - ".github/workflows/tests.yml"
---

# Running the tests: details

The basics (where tests live, `GameTestSuite`, wait on physics ticks, `./run_tests.sh`) are in CLAUDE.md. These are the details behind them.

- Run all tests from the command line (Git Bash): `./run_tests.sh`. It takes about 25 seconds. Run one folder or suite with `./run_tests.sh -a res://tests/scripts/sea`.
  - With no arguments it splits the suites across several copies of Godot at once (three for every four processor cores; set `JOBS=4 ./run_tests.sh` to choose), balanced by how long each suite took last time, and prints any failures and one combined summary. Each copy's full output is in `reports/shard_<n>.log`. Always run the whole suite this way rather than `-a res://tests`, which runs one copy and takes over two minutes.
  - Each copy gets a `TEST_SHARD` number and its own save file (`GameTestSuite.test_save`), whose path includes the shard and the process id, because `user://` is shared by every worktree and every run (shard numbers repeat across runs). Anything else tests write to `user://` must be made unique the same way, or two runs will write the same file.
  - It runs gdUnit's own command with `--fixed-fps 60`. Every frame still advances exactly 1/60 s of game time, but Godot doesn't wait for the real clock between frames, with one frame per physics tick. A higher number isn't faster: tests wait for a number of ticks, and Godot already runs them as fast as one core can. CI runs `run_tests.sh` too, one copy per core on its four-core runner, so nothing is drawn on the CPU-only runner.
  - It always passes `-c`, which turns off gdUnit's default fail-fast (otherwise each suite stops at its first failing test), and `--headless --ignoreHeadlessMode`. Input simulation works headless in this project.
  - Reports go to `reports/`, which is gitignored.
- CI (`.github/workflows/tests.yml`) runs the tests on every PR and on pushes to `main`. A PR is only ready for review when the tests pass both locally and in CI.
  - The workflow installs Godot and runs `run_tests.sh` (not gdUnit4-action), with `JOBS` set to the runner's cores and `GODOT_ARGS="--audio-driver Dummy"`. The suite times it balances by are kept in the Actions cache, so a PR's run uses the times from main's last run. Each copy's log is printed in its own group afterwards.
  - If Godot hangs, which it now and then has on the Linux runner after every test passed, it's stopped when no copy has written anything for 3 minutes, or when the run reaches 13 minutes: gdb prints every thread's stack, then SIGSEGV makes Godot's crash handler print its backtrace (if it's still on). A run that finished just as the check fired keeps its real exit code. The logs and reports are kept as the `godot-log` artifact. If CI fails with "Godot hung", read the backtrace before re-running.
  - Keep the suite fast. A slow suite is usually something rebuilt over and over. #333 found a `HomeIslandShape` (60 ms) made for every path stone, and the grass growing every frame. Tests turn off what they don't need through switches the test base sets (`CharacterModel.packs_enabled`, `IslandGrass.grows_by_itself`); `reports/suite_times.txt` lists the slowest suites.
