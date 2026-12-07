# Stage 3 fisherman: repeat run (report 2)

Done from the `character-artist` skill and `docs/characters.md` only, on `main` at `dd72fd10`.
Final candidate: **002**, in
`C:\Godot\Projects\salt-and-ember\.claude\worktrees\youthful-hypatia-981ef6\assets\third_party\characters\fisherman\candidates\002\`
(evidence in its `evidence\` folder). Not approved; nothing points at it.

## Steps and why
1. Branch `stage3-fisherman-run2` from `origin/main`; `gh` login was `adam-higginson-claude`.
2. Art: `assets/third_party` already existed as a clone but was **behind** the art repo: no `characters/` folder, so no starter faces. `git fetch` and `merge --ff-only` fixed it (the clone also showed 3 modified/deleted `_kiln` files, ignored). Then `godot --import`.
3. Looked at `concept.png` (bearded, grey hair, navy cap, yellow hood) and at `bell_ringer.json` (skill: start from it for an adult). Wrote `fisherman.json` with its options whole and the `man` face. No `person` (none exists).
4. `check`: passed. `measure`: found painted pale eyes 37 mm either side, 1.491 m up. Read `measure.png`: green rings sit on the eyes, so `eyes` left out (as the skill says).
5. Build 001, read output and four sheets. Judged: right head size and height, cap and beard kept, no skull through the cap, brows well placed, no gap at the collar. Wrong: face smoother and younger than the painted original; eyes are big dark-brown anime eyes against the original's narrow pale kind eyes; blush a little strong.
6. Build 002: one change, `lines` 1 to 2 (docs table: "an old face still looks young"). Gain is small: darker eye bags only, folds on the cheeks and forehead are not visible. I stopped there: the remaining faults are the face file's (docs: "beyond that the face file is the limit: tell the user") and eye colour has no option. I did not try a third build for the eyes since no option exists.

## Check output
Build 001 (lines 1): ok on every line: 57 blend shapes; head scaled 1.05 sized by eyes' spacing; eyes found 37 mm / 1.492 m; hair kept 2003 tris; old face removed 519 tris; neck 132 mm below head bone; head sits 30 mm back to meet the hat's edge; a beard kept, new mouth hidden; lower face stretched 1.00; **keeps 92%** of hair, hat and clothes round the face; 57 blend shapes in game; moves photographed 4 of 4. "All checks pass."

Build 002 (lines 2): identical, except **keeps 87%**. All checks pass.

## Judgement of 002
- `look.png`: same person in outline: cap, hair tufts, moustache and beard as the original, head same size and height, brows at the right height and weight. But he reads as a smooth, younger, wide-eyed cartoon man; the weathered, kind squint is gone, and the cheeks look rosy. Likeness: recognisably the same costume, not the same face. A user would probably call it "close but not him".
- `join.png`: good. No gap at the collar, no skull through the cap in profile, behind or turned; nothing pale behind the ear. Beard is rigid, as the docs say.
- `faces.png`: joy and blink close fully; sorrow, angry and surprised read through eyes and brows; mouth shapes do not show (bearded, as documented). Nothing pokes through.
- `motion.png`: idle and walk hold together; the eyes move left, right, up and down.

## Gaps in the skill and docs
1. **Setup**: the skill never says what to do if `assets/third_party` exists but is stale. The `characters/faces/` folder was missing until I fast-forwarded the art clone. The skill/art-assets steps should say "git pull the art repo, and check `characters/faces/` exists".
2. **No fix for a young-looking or wrong-eyed old face.** The docs admit `lines` is the limit, and it is: `lines` 2 barely changed the face, and dropped the likeness score 92 to 87 for little gain. The skill should say when to stop on age (after one `lines` build) and that eye colour/shape can't be changed, so the user decides whether a new old-face VRM is needed. This is the real blocker to a good fisherman.
3. **Brows**: the `brows` paint came out fine here, but nothing says its colour follows the body's hair; worth a line, since the original's brows are grey.
4. **Sheet labelling**: `join.png` has eight cells in a muddled order (original/fisherman profile, original/fisherman chin, then fisherman behind with no original beside it, then turn front, turn angle, original turn angle). The skill's description of what to compare doesn't match it.
5. The skill's step 7 asks for SendUserFile of the sheets, but this run reports to a coordinator; fine, only noting.
6. The likeness check passed at 87% and 92% on a face whose eyes are plainly different: the score doesn't see eye shape or age, so passing really did not mean "looks like him".
