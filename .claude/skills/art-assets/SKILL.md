---
name: art-assets
description: "Third-party art and audio, the private art backup repo (salt-and-ember-assets), cloning the art into a new worktree, and generating 3D models with Meshy (costs real credits). Use when adding or changing anything in assets/third_party/, making a Meshy model, or setting up a new PC or worktree that needs the real art."
---

The rules in CLAUDE.md still hold: `assets/third_party/` is gitignored and never committed, and Meshy credits are real money (say what a step costs and wait for the go-ahead).

## Art backup and third-party assets
- **The art is backed up in a private repo (#142).** `assets/third_party/` is its own git repo, a clone of the private `Adam-Higginson/salt-and-ember-assets` (the packs, Meshy models and ambient sounds, `.import` files included). Its `.gitattributes` turns off line-ending conversion so it's a byte-for-byte copy.
  - **Back up** after adding a pack or making a Meshy model: in `assets/third_party/`, `git add -A`, commit with the issue in the message (`Adam-Higginson/salt-and-ember#<n>`), and push. Say when a task changed the art, so the user knows to back it up.
  - **A worktree that needs the real art:** `py tools/art/art.py link`, then `py tools/art/art.py import`. `link` hardlinks the art and Godot's import cache from the main checkout and costs almost no disk, so the import converts only what differs from main. Run `link` before Godot first opens the worktree: a worktree that already has a `.godot` keeps it, and the cache is not taken while Godot has the main checkout open (it says so). Every new worktree starts from the main checkout's cache, so `py tools/art/art.py import --main` runs after each merge (the `pr-flow` skill). A worktree imported without that start can run `py tools/art/art.py share-cache`, with Godot closed, to swap identical cache files for links and save up to 4 GB (#1159). A reimport makes new files, so the cache needs no `unshare`. Don't clone per worktree: 36 of them had done that by 17 December 2026, 125 GB of the same art. Don't use a junction either — a worktree delete follows one and empties the original, which is how the art was lost before. `py tools/art/art.py check` says whether a session can judge a look at all.
  - **Changing a linked file changes the original.** The link is one piece of data under two names, so an
    in-place write in a worktree reaches the main checkout and the private art repo with it. Measured: a
    plain `open(path, "wb")`, an `r+b` seek-and-write, an append and `shutil.copy2` over an existing file
    all change the original; only an atomic rename over it (`os.replace`) and delete-then-create do not,
    because they make a new file. So **run `py tools/art/art.py unshare <path>` before changing anything**
    under the art -- a file or a whole folder -- and it hands this worktree its own copy. Creating a new
    file is always safe; nothing is sharing it yet. `unshare` refuses the main checkout's own art, because
    unsharing there would give the original a new copy and leave every worktree on the old one. A task that
    will rewrite a lot of art (regenerating a Meshy model over itself) is better off with a real clone.
  - **New PC, or a task that will generate or back up art:** `git clone https://github.com/Adam-Higginson/salt-and-ember-assets.git assets/third_party`, then import. Clone, don't copy, so the copy is a working backup too — a linked worktree has the files but no history to commit to.
  - It stays private: it holds the raw packs, which we ship inside builds but don't re-host.

- Our own placeholder art (generated, not third-party) lives in `assets/placeholder/` and is committed. Its cloth, paper and painted textures are painted soft by `tools/textures/paint_placeholders.sh` from the pixel-art originals in `tools/textures/originals/` (#135): change an original or a recipe and run it again; don't hand-edit the painted PNGs.
- Two exceptions are committed because the game needs them to look and sound the same for everyone, each with its licence file beside it: fonts under the SIL Open Font Licence in `assets/fonts/`, and CC0 sounds in `assets/audio/`. Anything else third-party still needs asking first.

## Meshy (3D models)
- We have a paid Meshy subscription (about 1,100 credits a month, reset monthly) for generating crew and creature models. The Meshy CLI (`meshy`, npm `meshy-cli` 0.8) is installed and signed in, and the `meshy-3d-generation` skill drives it.
- Credits are real money: before any paid step, say what it is and what it costs (a picture 9, an edit 12, a model 15, a rig 5, an animation 3), and wait for the user's go-ahead. Show the concept picture and get it approved before making the model.
- Generated files go in `assets/third_party/meshy/<name>/`, gitignored: never commit them. The greybox stays as the fallback.
- `ThirdPartyModel` loads models directly from their imported files. Rigged characters can use a stylised material.
- The recipe, the prompts that worked and the gotchas (scale the node, never `fit_size`; turn it 180 degrees) are in `docs/meshy.md`.

