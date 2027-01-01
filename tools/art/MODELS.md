# Finding a model

Run from a game checkout with Python 3.10 or newer.

```sh
py tools/art/models.py blue pitcher
py tools/art/models.py jug --json --limit 0
py tools/art/models.py knife --clips
py tools/art/models.py --refresh
py tools/art/models.py chopping board --cached
```

Each normal search rebuilds the local dictionary in `reports/model_dictionary.json`.
Use `--cached` for repeated searches when the files have stayed the same.
All query words must match. Try a single noun first, then narrow by colour,
material, purpose or pack. Names, folders, common synonyms and optional
private notes supply the keywords. Tags are search hints. Inspect the mesh
before relying on its appearance, scale, rig, licence or approval status.

- `here` means the file exists in this checkout under `assets/`.
- `main` means it exists only in the main checkout's private art. Link art
  following the art-assets skill. A worktree linked earlier may lack new files.
  A local copy takes precedence, including its own notes.
- `missing` means a literal resource path was found without a model file.
  Usage lists cover literal references in game scripts, scenes, UI, data and
  the project editor plugin. Dynamically assembled paths may be absent.
- GLB, glTF and FBX files have separate entries. JSON shows other formats
  with the same title in the same pack. Compare them before assuming they
  are interchangeable. Candidates, variants and animation folders are
  identified by naming conventions. Use `--clips` to include animation files.
- Image paths point to an adjacent picture when available. A reference
  picture shows the intended design. The actual export may differ.

## Adding better keywords

For a private model called `example.glb`, save `example.model.json` beside it.
Same-stem exports in that folder share the note. Use UTF-8 and plain words.

```json
{
  "description": "Small glazed pouring jug with a loop handle",
  "tags": ["blue", "water", "pottery", "galley"]
}
```

Leave private notes and pictures in the private art library. The search
reads only the description and tags from these notes. Never edit the generated
report by hand. Run a fresh search to verify the new terms. Run
`py tools/art/test_models.py` to test the search without private art.
