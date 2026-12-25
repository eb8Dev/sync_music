# Animations

Source for every Rive animation. `scene.rml` is the source of truth; the app and the web site use the exported `.riv`.

    rive rive              # preview, from the repo root
    rive rive --verify     # check
    rive rive --publish    # export (needs `rive login`)

| Artboard | What | Inputs |
|---|---|---|
| Duo | The two notes from the icon | `mood`: 0 waiting, 1 dancing, 2 synced, 3 asleep |
| Loop | The ring | `mood`: 0 idle, 1 busy, 2 synced; `kick`; `thickness`; `colorA`, `colorB`, `colorClosed` |
| Beat, Frog, Glitch, Tiger, Mango, Cherry, Blaze, Chill, Disco, Boo, Bolt, Slay | Avatars | `mood`: 0 idle, 1 dancing, 3 asleep; `hype` |

Everyone's avatar dances at 120 bpm. Avatars are still sent as an emoji, so older versions of the app keep working.
