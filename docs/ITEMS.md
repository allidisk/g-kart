# G-Kart items

Decided with you on 2026-12-05. At least two items from every game. Where an
item from another game did practically the same job as a Bingit Hockey item,
the Bingit one was dropped (Speed Burst, Freeze Ray, Homing Spikeball, Oil
Spill, Temporary Wall, Puck Magnet). Pocket Sand and Genie's Wish were cut.

| Game | Item | What it does |
|---|---|---|
| Bingit Hockey | Spikeball | Fired forward; ricochets off the boards up to 3 times; spins out whoever it hits. |
| Bingit Hockey | Shockwave | Shoves every kart near you away and knocks their speed down. |
| Bingit Hockey | Homing Bomb | Rare. Flies over everything at the race leader and blows up, catching anyone near them. |
| Project Echo | Aero Bubble | Glossy glass bubble round your kart that absorbs one hit. |
| Project Echo | Sonar Pulse | Everyone ahead of you briefly sees the world like Echo's blind players: faint outlines and fading sonar lines. |
| Project Hop | Beat Boost | A metronome ticks three beats; press use item on each beat for a bigger boost each time. |
| Project Hop | Paper Plane | Flutters forward and homes in on the kart one place ahead. |
| Project Seedling | Sprout Swarm | Sprouts run up the track and cling to a kart, slowing it until they fall off. |
| Project Seedling | Captain's Whistle | Hold to grow a ring round you; let go to pull every rival inside it toward you and slow them. |
| Project Seedling | Plant Bait | Dropped behind you; a snapping plant chomps the first kart over it and holds it for a moment. |
| Share Simulator | Bag of Chips | A trail of chips behind you that makes karts skid and wobble. |
| Share Simulator | Emergency Beverage | A drink: a big, long speed boost. |
| Tingot Clicker | Double or Nothing | A coin flip: a huge boost, or a spin-out. |
| Tingot Clicker | Slow-Mo Replay | Everyone but you runs in slow motion for a few seconds. Back of the pack only (the last third or so), and never again within 20 s of the last one. |

Plant Bait stands in for an earlier Seed Bomb idea, because it is one of
Seedling's real tools; it is the easiest one to drop if Seedling should have
just two.

## Rules

- Item boxes sit in rows across the track and come back a few seconds after
  someone drives through one. Our own design (not a rainbow "?" cube).
- You hold one item at a time. Driving into a box while holding one does nothing.
- A short roulette spins before you can use it.
- Odds depend on your place: the front gets mostly attacks and defence, the
  back gets the boosts and the rare Homing Bomb.
- Every icon is in its own game's art style, not one uniform look:
  Bingit's own pixel icons (copied in); Echo's glossy Aero orbs; Hop paper
  cut-outs; Seedling stickers (Plant Bait and Captain's Whistle copied from
  Seedling's art/icons, which are its placeholders); Share Simulator pixel
  art in its UI palette; Tingot Clicker tiny pixel art. Made by
  tools/gen_item_icons.gd. Portraits follow the same rule
  (tools/style_portraits.gd).
- That style is for the icons only. Out on the track every item is a 3D
  toon model like the karts (scripts/items/item_models.gd), coloured after
  its icon.
