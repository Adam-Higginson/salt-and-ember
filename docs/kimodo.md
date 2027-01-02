# Kimodo: body movement from words

NVIDIA's [Kimodo](https://github.com/nv-tlabs/kimodo) makes a person's movement from a sentence. It runs on our own machine and costs nothing per clip. **New body movement is made with Kimodo, or by hand in Blender** (Adam, 2 January 2027). We don't buy motion clips any more, from Meshy or anywhere else.

It is one way to get a clip, not a way round judging one. Everything in the `animation-artist` skill still applies: measured, looked at, seen in the game, approved by Adam.

| Good for | Not for |
|---|---|
| Whole-body movement: walks, recoils, stumbles, lifting, getting up, acting with the body | **Fingers and faces.** It has neither. Hands, grips and faces are ours to add in Blender |
| A believable base to fit to a prop by hand | Touching things. It knows nothing of the bed, the rope or the box |
| Trying ten ideas for a move in a few minutes | Animals, creatures and cartoon movement: it knows real people |

For a hand doing something exact (cooking, holding, tying), start in Blender.

## The steps
The tool is `tools/kimodo/moves.py`. Its header lists every option.

1. **Check:** `py tools/kimodo/moves.py check`. It wants 19 GB of graphics memory free, nearly the whole card. The worktree needs the art too (`py tools/art/art.py check`), imported.
2. **Write the moves** in a folder of your own under `C:/Tools/kimodo/` (never in the repo), as `moves.json`. Give each move three or more wordings: that is where the quality comes from.
   ```json
   {"startle_a": ["A frightened person recoils and stumbles backwards two steps with both hands raised defensively at shoulder height.", 3.0],
    "startle_b": ["A person suddenly jumps backwards in surprise, throwing both hands up in front of their chest with palms facing forward, head up.", 3.0]}
   ```
   The number is seconds, 10 at most.
3. **Make the takes**, in the background: `py tools/kimodo/moves.py takes FOLDER`. Loading takes about a minute, then about ten seconds a move, so **put every move you want in one `moves.json`** and run it once. It waits for the graphics card's turn (`py tools/turn/turn.py status` says who has it), then for 20 GB to be free, and says what is using it. It stops with a message if that never comes.
4. **Look** at each `MOVE.png`: six takes, ten moments each, with the frame numbers. Choose by what the body seems to be saying, and note the first and last frame worth keeping.
5. **Fit it**, in the background: `py tools/kimodo/moves.py fit FOLDER/startle_a_00 Jump_Back twin_girl twin_boy --from=0 --to=60`. It cuts the take, puts it on each person, keeps their feet where they land, checks it (`motion.py`) and films it.
   - **A walk, or anything that goes round:** add `--loop`, with `--to` the frame that matches `--from`. `py tools/kimodo/moves.py rounds FOLDER/walk_04` finds the best pairs.
   - **Lying, sitting, swimming:** add `--no-pin`. Pinning is for people on their feet.
   - **BEFORE and AFTER:** `--was=React_Flinch` films it under one of their clips. A clip they already have by the same name is used anyway.
6. **Look at the film and at single frames** (`motion.py film` or `strip` on `assets/third_party/kimodo/trials/CLIP/NAME.tres`), and score it with `believable.md`. Send Adam the film.
7. **Finish it in Blender:** fingers, contacts with props, the way in and the way out. `cut_take.py` and `pin_feet.py` show how to read and write a clip.
8. **Offer it for the game** through the ordinary candidate and approval steps: `python tools/character/clip.py add NAME CLIP <the fitted .glb> --kind=motion_bvh`. Give it the `.glb` from `fit`, never the take's `.bvh`: that would play at the wrong speed and stand people on their heels.

What `fit` makes is a trial. Nothing in the game plays it, no cast file changes, and trials aren't backed up. When a clip is approved, keep its take (`.bvh` and `.npz`) in the private art beside it, so it can be built again.

## Words that work
- **Say where the hands, arms and head go.** "Jumps backwards" gave bowed heads and hands at the crotch, which read as needing the toilet. "Both hands raised defensively at shoulder height" gave fright, with the face in view.
- **Say who by what they feel, not their age.** "Old person" makes anybody look old. "Exhausted" and "frightened" act well.
- **Say the body, in order,** for a longer move: "rolls to his right side, pushes himself up with his elbow and hand on the mattress while swinging his legs down to the floor".
- **Say what the body does, not what the thing does.** The bell ringer's clips taught that before Kimodo: words about the rope gave no pull, and words about reaching up and pulling down did.
- The same words, seconds, `--takes` and `--seed` give the same takes. Change the words or the seed for more.

## What goes wrong
| You see | It is | Do |
|---|---|---|
| A clean check and a daft pose | The numbers can't judge acting | Look from the front and the side, and say what the body seems to be doing |
| `travels` on a foot that is meant to step | Usually the step itself | Look at that moment before you change it |
| Feet sliding 2 to 10 cm | The take, before pinning | `fit` brings it to about 1 cm or less, and prints both |
| `NO FEET` | No foot is down in that part | `--no-pin` |
| `WRONG AXES` | Not a Kimodo SOMA take, or a body with other bones | Use the SOMA model and a person from `data/characters/cast` |
| Godot hangs or can't play a clip | The checkout changed under it (a pull), so its list of scripts is old | `py tools/art/art.py import`, then again |
| It won't fit a clip called `Idle` | It uses their `Idle` to see how they stand, and the game restyles some people's | Fit it as `Trial_Idle`, then `clip.py add NAME Idle` with that file |
| It waits for graphics memory, or stops for want of it | Something else has the card: often a live game or an editor | It names the program. Ask before closing anything you didn't start |
| A snap as the clip starts in the game | Takes don't start from our standing pose | Ease in from it, in Blender or with `blend_seconds` |

## Fitting a take to furniture
Kimodo's bed is not our bed. Bram getting out of his bunk (`tools/anim/watch_kimodo.py`) is the worked example: the take gives the trunk, legs and arms; the clip starts exactly as he sleeps and ends exactly as he stands; the hips are laid on the mattress, the boots kept where they come down, and each hand put flat where it pushes. Expect that to be most of the work.

Kimodo can also be told where hands, feet or the whole body should be at a given frame (constraints). We haven't tried it, and `moves.py` doesn't pass them on. Its own guide is `C:/Tools/kimodo/src/docs/source/user_guide/constraints.md`.

## The licence
Read on 2 January 2027; a plain reading, not legal advice.
- **The model** (`Kimodo-SOMA-RP-v1.2`) is under the NVIDIA Open Model License, version of 24 October 2025. Commercial use is allowed. NVIDIA claims no ownership of what it makes (2.4), and its notice is asked for only when you hand on the model itself (3.1). We are responsible for the clips, and would cover NVIDIA against claims over them (8).
- **Use only the SOMA models.** `Kimodo-SMPLX-RP-v1` is under a different NVIDIA licence, for research and development, which we haven't read.
- **The words are read by Llama 3**, under Meta's licence. "Built with Meta Llama 3" is asked of anyone handing on Llama or a product that uses it. The game ships clips and not Llama, so it doesn't seem to apply, but the text doesn't settle it.
- The movement it learned from is a private set, and we found no terms for it. NVIDIA's linked Trustworthy AI terms and Meta's use policy weren't read. Look at all of this again before a commercial release.
- `CREDITS.txt` says what was made with it. Add to that when a clip goes in the game.

## Installing it
It is on Adam's PC, in `C:\Tools\kimodo` (another place: set `KIMODO`). Nothing of it goes in the repo. On a new PC with an NVIDIA card of 24 GB, in `C:\Tools\kimodo`:

1. `git clone https://github.com/nv-tlabs/kimodo.git src`, then in `src`, `git checkout e1c219c99b4b94ba48be1fb6a1cbc64ecee4c954`, the version we use.
2. Make a Python 3.11 environment in `venv`. Install PyTorch for the card's CUDA version from pytorch.org (ours is 2.11.0 for CUDA 12.8), then `src` itself, `psutil` and `Pillow`.
3. Ask for access to [Meta-Llama-3-8B-Instruct](https://huggingface.co/meta-llama/Meta-Llama-3-8B-Instruct) on Hugging Face: that one, not 3.1. Adam signs in himself with `venv\Scripts\hf auth login`. Never ask for the token in chat, or write it in a file here.
4. `venv\Scripts\python.exe <the repo>\tools\kimodo\fetch_models.py` fetches the models, about 25 GB.
