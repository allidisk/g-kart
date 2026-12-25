# Character sounds: where they came from

Every driver's sounds come from their own game. They are copied here (the
source folders are never changed). Which sound plays for which event is set
in `scripts/audio/voice_bank.gd`; `scripts/audio/character_voice.gd` plays them.

| Folder | Driver(s) | From | Notes |
|---|---|---|---|
| `bingit/` | Orange Guy, Blue Guy, Gobby, Drakos | bingit-hockey `assets/SFX/` | checkHit, checkPush, stickSwing, puckShoot, coinGrab, achievementUnlocked, bombExplode (Drakos). `goalCheer.ogg` = the first 2.6 s of `goalCrowd.ogg`, faded out. Each skater is pitched slightly differently. |
| `aero_guard/` | Aero Guard | project-echo `scripts/sound_bank.gd` | That game makes its sounds in code, so they're baked to .wav by `tools/bake_voices.gd`: whistle (guard trill), alarm, good/bell (duty chimes), bad, robot, clunk. |
| `hop/` | Hop | project-hop `assets/sfx/dialogue/hop/` | Hop's recorded dialogue vowels (`u.ogg` is the source's `oo.ogg`). Hop talks in babble phrases. |
| `binn/` | Binn | project-hop `scripts/audio/voice.gd` + `levels/overnight/level.json` | Binn's dialogue voice is synthesized in that game (formant vowels, 290 Hz, 0.07 s). Baked by `tools/bake_voices.gd`. |
| `captain/` | Captain | project-seedling `audio/sfx/` | captain_hurt 1-5, captain_down 1-3, whistle, whistle_hold = his voice. sprout_join 1-3 are only for the Sprout Swarm item, never his voice; stray_found is unused. |
| `share_dude/` | Share Dude | share-simulator `tools/sounds_preview/` | The goofy ones only: squeak, slip, thump, sad (trombone), jingle, hmm, alert. Nothing from the game's grown-up side. |
| `tingot/` | Tingot | tingot-clicker `assets/characters/tingot/voice/`, `assets/world1/audio/win.wav` | Tingot's dialogue vowels (he talks in babble), plus the win sting. |
| `helbob/` | Helbob | tingot-clicker `assets/characters/helbob/voice/` | Helbob's dialogue vowels, at his voice's 0.85 pitch. |
| `contestant/` | Contestant | tingot-clicker `assets/world1/audio/`, `assets/ui/audio/` | Game-show stings: buy, pickup, hurt, win, flawless, fail; and the big button's `click` (his buzzer-slam trick). |
| `kip/` | Kip | small-round-world `assets/sounds/` | Silent by design: spin, charged, coin, heart, out_of_lives, launch, star_hit, star_land, star_piece 1-3, throw, gust, enemy_pop (made for that game; star_hit to throw are for the Star Pieces and Leap Star items, gust and enemy_pop for Windmill Pasture), plus three Kenney Impact Sounds (CC0) it uses. No voice. |
| `robin/` | Robin | small-round-world `assets/sounds/made/` | herder (the chime under their words), lantern, star_hit, star_land, star_piece 1-2, shooting_star, heart, out_of_lives. |
| `arena/` | Swat, Construction | shooter-game `audio/` | Kenney sounds (CC0) as named there: hurt, hit, impact, land, grapple, kill, pick, round_start/win/lose. No gunshots. |
| `devs/` | Jojo, Nai, Twan, Hendrix, Elec | audio/sfx (Kenney Impact, Interface and Digital packs) | CC0. Stand-ins until they record their own. |

Events: hello (highlighted in driver select), select (picked), hit (spun out),
bump (kart into kart), attack (your item got someone), boost (a big drift
turbo), win (top 3, or any Time Trial finish), lose.

## Arlo, Zip and Dr. Servo (arlo/)
Arlo the Robot plays its sound effects live on an emulated Genesis sound chip, so
there were no files to copy. The effect scripts (`../arlo-robot-3/scripts/audio/sfx_data.gd`,
PSG and noise parts only) were copied into `tools/bake_arlo_sfx.gd`, which renders them
to these WAVs. All from the user's own game.
bumper, flipper, explode, crush, eshot and snap are for the Neon Boardwalk track, copied the
same way from `../arlo-robot-2/scripts/audio/sfx_data.gd`.
