# Cast

The **Cast** page is the fourth page of **World** (**Alt+Shift+5**, then **Cast**). It is where you look at the characters Claude has made, decide which version the game uses, and tell Claude what to change. Claude still makes the characters; nothing here builds one.

## What's on it

| Part | What it does |
|---|---|
| **Pictures along the top** | One per character, with its reference artwork. Click to look at it |
| **Where it stands** | Three separate things, below |
| **Compare** | The reference artwork, the approved character and a candidate side by side. **Likeness / Join / Faces / Motion** change which sheet the two characters show |
| **Watch them move** | Opens the rehearsal room with the approved model and the candidate next to the artwork. Drag to turn them, scroll to come closer, right-drag to raise or lower the view. Buttons make everyone smile, look left, blink, idle or walk, and play any clip made for the character (a `Move` button per clip from `clips/`, see "Animating a character" in `docs/characters.md`) |
| **Candidates** | Every candidate, newest first. Click one to look at it |
| **Checks** | Under the chosen candidate: folded away. The warnings say what to fix, for Claude |
| **Notes** | Type what to change ("the beard is too white") and press **Save notes**. Claude reads it before making the next candidate |
| **History** | Every approval. Click one to look at that version again |

## Three different things

1. **Approved**: your decision on the look. **Approve this candidate** makes it the character.
2. **Backed up**: whether the art is in the private art repository. This page never pushes: if it says *not yet*, ask Claude to back it up.
3. **In the game**: the game always loads the approved model, through the character's cast file, so approving over an existing character *is* what changes the game. **Replace what the game uses…** asks you first, in a dialog. Scenes keep working: the character keeps its name and its file.

Approval is of exactly the model you were looking at. If Claude builds again while you're looking, approving is refused and you're asked to look again. A candidate that failed its checks can be looked at but not approved, and if approving fails for any reason the old character is put back as it was.

## Try it (about ten minutes)

Needs the characters' art on this PC. Don't press **Replace what the game uses…** on a real character unless you mean it.

1. Click **World**, then **Cast**. The characters are listed along the top. If it says *art not here*, the art isn't on this PC.
2. Click **Fisherman**. Read the three lines under **Where it stands**.
3. Under **Compare**, click **Faces**, then **Motion**: the artwork stays, the two characters change.
4. Press **Watch them move**. A game window opens: drag to turn them, click **Smile**, **Sad**, **Blink**, **Walk**, **Face**. Press **Close**.
5. Click a candidate, type a note, click another candidate, and click back: the note is kept.
6. Open the checks line to see what the build measured.
7. Press **Replace what the game uses…** on a candidate and read the question. Press **Not now**.

## If something is wrong

- **"art not here."** The art isn't cloned on this PC (see the `art-assets` skill: ask Claude).
- **"The character tool couldn't be run."** Python isn't installed or isn't on the PATH.
- **Approve is greyed out.** The line under it says why, in the tool's words.
- **Watch them move is greyed out.** The candidate or the approved character has no model file here.
