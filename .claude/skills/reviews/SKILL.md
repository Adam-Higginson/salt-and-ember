---
name: reviews
description: "Get the work reviewed by expert AAA reviewers (design, feel, art, animation, audio, code) and improve it until they would ship it. Use whenever the user says 'get reviews from design, art and animation', '/reviews', 'have a triple A designer look at this', 'get agreement from' or 'iterate until they are happy', in any task or goal, including when it is one line at the end of a brief for other work."
---

# Reviews

The user names reviewers; you gather evidence, ask them, fix what they hold the work for, and ask again.

| The user says | Agent | Judges |
|---|---|---|
| design, game designer | `design-reviewer` | Clear to a new player, not overwhelming or frustrating, worth doing |
| feel, gameplay, combat | `feel-reviewer` | Controls, timing, weight, fairness |
| art, graphics, look | `art-reviewer` | Light, composition, materials, effects, UI; the painted style |
| animation, animator | `animation-reviewer` | Believable bodies, human or creature; hands and grips |
| audio, sound | `audio-reviewer` | Punch, mix, coverage, fit with the sounds already there |
| code | `code-reviewer` | Bugs, saves, the project's rules, tests |

- **No names given:** pick the two or three the change needs, and say which and why. "Everyone" or "all" means all six.
- **A reviewer who isn't in the table** (a writer, say): use `general-purpose`, tell it to follow `.claude/skills/reviews/house-rules.md`, and suggest adding a file if the user asks for it again.
- **Asked for at the start of a task:** a designer is cheapest before anything is built. Show `design-reviewer` the plan first, then get the full round on the finished work.
- If an agent type isn't available (the session started before the files existed), use `general-purpose` and tell it to read `.claude/agents/<name>.md` and act on it.

## 1. Gather the evidence

A reviewer can only judge what you give it. Put everything in one folder in your scratchpad. Use one running game (`live-authoring` skill) and `seeing-the-game` for the rest.

| For | Give |
|---|---|
| Everyone | What was asked for, in the user's words. What changed (files, or the diff in a file). How a player reaches it. What nobody has checked. |
| design | The player's path in order: a frame per beat, the exact words on screen, what they know and carry by then, prices, rewards and what failing costs |
| feel | Frame sequences of each action with times, and the timing numbers: windup, active, recovery, hitstop, input buffer, camera, reach |
| art | Frames at 1280x720 or larger from the player's camera, a before and after, and a neighbouring area to match. Moving effects as a sequence |
| animation | For each clip: a sequence of the whole body from the front and the side, a **close-up of each hand that holds or touches something** at first contact, mid-action and release, and the feet. Include the way into and out of the clip, and the loop's last and first frames. Take them in the game, with the real prop. For a new clip, `sheet.png` and `checks.json` too |
| audio | A list of every event and the file, bus, volume and pitch spread it plays; what is silent; the script that triggers them; a `.wav` of the scene if you can record one, and the event times |
| code | The branch and its base. **Not your reasoning** |

- **No art, no verdict on the look.** If `py tools/art/art.py check` says NOT READY, link the art first. `art` and `animation` can't review without it.
- Sampled stills can't show smoothness or frame pacing. Take them close together (8 or more a second) through the fast part.
- Look at the evidence yourself first. Fix what is plainly wrong before you spend a review on it.

## 2. Ask

- Start the named reviewers **in parallel, in one message**, each in a fresh agent with only its own evidence. Don't tell one what another said, what you think of the work, or what answer you hope for.
- They run on Sonnet. Use Opus only for `code` on a change that guards the user's work (saves, unsaved changes, file handling).
- Give each one: the worktree's full path, the evidence folder's full path, and what is out of scope because the user already decided it.

## 3. Fix and ask again

1. Weigh each must-fix. They are expert opinions, not orders. Fix it, or say why not. Never drop one silently.
2. **The user's decisions win.** If a reviewer objects to something the user chose, don't change it: put the objection to the user.
3. If two reviewers want opposite things, choose by `docs/studio.md`. If that doesn't settle it, show the user both.
4. Take **new** evidence and send it to the **same** reviewer (`SendMessage`), with what you changed and what you didn't.
5. **At most three rounds** for each reviewer, unless the user gives another number. After that, stop and tell the user what is still open.

A review never widens a permission. Paid models or sounds, replacing approved art and new issues still need the user's OK.

**In Director Mode, run one round and stop.** Show the user the verdicts; they choose what changes.

## 4. A verdict covers only what was reviewed

SHIP is for the version the reviewer saw. **If anything it judged changes afterwards, that SHIP has lapsed:** ask it again, with new evidence, before you call the work done. This includes a fix another reviewer asked for, a fix from code review and a merge with `main` that touched the same thing. A SHIP "once X is fixed" isn't a SHIP until that reviewer has seen X fixed.

- Get `code` last, on the final commit.
- `code` doesn't replace Codex on a code PR. When Codex is at its usage limit, it is the fresh Claude reviewer CLAUDE.md asks for.
- When the user asked for reviews, don't merge until each named reviewer's latest verdict is a current SHIP or the user has accepted what is open.

## 5. Report

One table in chat, and the same in the PR body:

| Reviewer | Verdict | Rounds | Commit reviewed | What it changed | Still open |
|---|---|---|---|---|---|

Then say **what only a person can judge**: how it feels in the hands, how it sounds, how smoothly it moves. No reviewer has played it or heard it, so never write "reviewed" as if they had.

If the user disagrees with a verdict, or catches something a reviewer missed, offer to add it to that reviewer's file. That is how they learn the user's taste.
