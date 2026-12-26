# Characters

Sixteen avatars and the two notes from the app icon, drawn and animated in `build.py`.

    python3 characters/build.py ../sync-music-web/src/lib/characters.json

writes three files. Edit `build.py`, never these:

- `assets/characters.json`, played by the app (`lib/brand/character.dart`)
- the web repository's `src/lib/characters.json`, wherever you say it is, played by `src/ui/Character.jsx`
- `characters/scene.rml`, the same scene for the Rive CLI: `rive characters` previews it

| Character | Moods |
|---|---|
| Beat, Frog, Glitch, Tiger, Mango, Cherry, Blaze, Chill, Disco, Boo, Bolt, Slay | idle, dancing (120 bpm), asleep, and a jump on `hype` |
| Axo, Comet, Luna, Uni | the same. They're earned: `EARNED` says how |
| Duo | waiting, dancing, synced, asleep |

Every character has its own dance (`DANCES`), and most have their own jump (`JUMPS`). They all keep to the same beat.

`STICKERS` are the reactions. They are sent as the plain emoji, which older versions show as is.

The app doesn't use Rive's runtime: free Rive exports start with a splash screen, on every avatar.

People are sent between phones as an emoji, so older versions of the app keep working. Any other
emoji always maps to the same one of the first twelve, in the app and on the web. Add new characters after them.
