# NVIDIA DLSS (#962)

DLSS draws the 3D world smaller and enlarges it with a trained network, or (DLAA) draws it full
size and only smooths its edges. It is a row in **Advanced graphics**, off until chosen, and only
shown where it works: Windows, Vulkan, a GeForce RTX card and NVIDIA's files beside the game.
Everyone else has the render scale and FSR as before.

- `scripts/app/dlss.gd` holds the mode and talks to the addon. Always reach the addon through
  `Engine`: a script that names it doesn't load on Linux or a Mac.
- `scripts/app/game_settings.gd` keeps the mode in `settings.cfg`. While DLSS is on it decides the
  render scale, and in fullscreen the resolution (#1010); the player's own come back when it is off. Auto leaves DLSS off below 1920x1080
  and says so. The graphics presets leave it alone.
- DLSS only works on the main 3D view. The underwater and grave sets and the view through Nell's
  windows are views of their own (#1019): they are drawn at the size the mode draws the main one, and
  the two sets are enlarged with FSR.
- `scripts/story/dlss_mark.gd` shows NVIDIA's logo as a build starts, only if the build carries it.
- `addons/latency_upscaling` (MIT, v1.0.0) does the work. It needs Vulkan, which is why Windows
  uses it. Its Reflex and Frame Generation are off.

## NVIDIA's files

They live in `addons/latency_upscaling/bin/nvidia/`, which git ignores. **Never commit them:** their
licence doesn't allow handing them out on their own, and this repo is public. Without them the
game runs as normal and the DLSS row isn't there.

To get them on a new computer: open the project, then *Project > Tools > Latency & Upscaling: Get
the NVIDIA DLSS Runtime*. It shows NVIDIA's licence for you to accept. Then restart the editor. The
editor offers this by itself the first time a checkout is opened without them: closing the offer is
safe, and an agent must never accept the licence for you. For
the logo, save *NVIDIA GeForce RTX Logo* from
[NVIDIA's newsroom](https://nvidianews.nvidia.com/multimedia/corporate/nvidia-logos) in the same
folder as `geforce_rtx_logo.png`. Don't redraw, recolour or crop it.

## Builds

- `tools/build/export.sh`, and so every published build, leaves out the addon and NVIDIA's files,
  and fails if any got in.
- `WITH_NVIDIA=1 tools/build/export.sh` puts them in, with the logo and the credit. **Keep that
  build to your own computers.**
- **Publish build** with **with DLSS** ticked (*Actions > Publish build > Run workflow*, on `main`)
  makes the Windows game with them in and puts it on the private `salt-and-ember-assets` repo's Releases
  page, for downloading to another of your computers. Nothing is published here. NVIDIA's files come
  from that repo, in `nvidia/dlss/`. That job can't write to this repo, keeps only its logs on the
  run, and stops if the repo it sends to isn't private. No other job here may carry them: anyone can
  download what it makes.
- It needs a secret here called `PRIVATE_BUILDS_TOKEN`: a fine-grained token for `salt-and-ember-assets`
  only, with *Contents: Read and write*. When it runs out, make another and replace the secret.
- **Private DLSS build**, an action in `salt-and-ember-assets`, does the same without the token, on
  GitHub's smaller machine for private repos and out of the monthly allowance.

Before a build with DLSS goes to anyone else, paid or free, our reading of NVIDIA's licence
(`nvngx_dlss.license.txt`; not legal advice) is that it needs:

1. the logo on the splash screen and in the credits (7.1b): done, in a `WITH_NVIDIA` build;
2. NVIDIA's written approval of how their marks are used, asked for with samples at least two weeks
   ahead (7.2c). No answer in ten business days means no;
3. terms for players that protect NVIDIA's files as well as their licence does (2c);
4. for a commercial release, telling NVIDIA about it (Supplement 4).
