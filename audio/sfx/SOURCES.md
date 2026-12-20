# Sound effects: where they came from

General game sounds (karts, items, UI). All five packs are by Kenney
(www.kenney.nl) and released under **CC0 1.0** (public domain): free for any
use, commercial included, no credit required. Each folder keeps the pack's own
`License.txt`. Only the `Audio/` sounds were unzipped; the original zips sit
beside the folders and can be deleted.

Music is not from here: the game's music is original.

| Folder | Pack | Page | Sounds | Good for |
|---|---|---|---|---|
| `kenney_impact/` | Impact Sounds 1.0 (2019) | https://kenney.nl/assets/impact-sounds | 130 | Wall hits, kart bumps, spin-outs, landings, item hits |
| `kenney_interface/` | Interface Sounds (2020) | https://kenney.nl/assets/interface-sounds | 100 | Menu move/confirm/back, item roulette ticks |
| `kenney_scifi/` | Sci-fi Sounds (2020) | https://kenney.nl/assets/sci-fi-sounds | 73 | Engine hums, thrusters (boost), force fields (bubble), explosions |
| `kenney_digital/` | Digital Audio (2012) | https://kenney.nl/assets/digital-audio | 62 | Countdown tones, power-ups, lap and finish blips |
| `kenney_ui/` | UI Audio (2012) | https://kenney.nl/assets/ui-audio | 51 | Spare clicks and switches |

Downloaded 2026-12-06.

Character voices are separate: see `audio/voices/SOURCES.md` (each driver's
sounds come from their own game).

## Baked loops

`baked/engine_loop.wav` (kart engine), `baked/skid_loop.wav` (drift squeal)
and `baked/lightning.wav` (the Chain Lightning item)
are made in code by `tools/bake_sfx.gd` (none of the packs had a kart engine).
Which sound plays for what is listed in `scripts/audio/sfx.gd`; kart loops
are run by `scripts/audio/kart_audio.gd`.

## Piano notes

`piano/` (c4 to c5, a C major scale) for the mansion's piano-key ramp: from
FreePats' **Upright Piano KW** (small, 2019-07-03), a Kawai upright recorded by
Gonzalo and Roberto of the FreePats project, released under **CC0 1.0**:
http://freepats.zenvoid.org/Piano/acoustic-grand-piano.html#UprightKW
The bank samples every third semitone; the missing notes were pitched a
semitone or two from the nearest sample, trimmed to 2.6 s with a fade.
Downloaded 2026-12-18.
