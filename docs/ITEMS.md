# G-Kart items

Decided with you on 2026-12-05. At least two items from every game. Where an
item from another game did practically the same job as a Bingit Hockey item,
the Bingit one was dropped (Speed Burst, Freeze Ray, Homing Spikeball, Oil
Spill, Temporary Wall, Puck Magnet). Pocket Sand and Genie's Wish were cut.

| Game | Item | What it does |
|---|---|---|
| Bingit Hockey | Spikeball | Fired forward (or backward); ricochets off the boards up to 3 times; spins out whoever it hits. |
| Bingit Hockey | Shockwave | Shoves every kart near you away and knocks their speed down. |
| Bingit Hockey | Homing Bomb | Rare. Flies over everything at the race leader and blows up, catching anyone near them. |
| Project Echo | Aero Bubble | Glossy glass bubble round your kart that absorbs one hit. |
| Project Echo | Sonar Pulse | Everyone ahead of you briefly sees the world like Echo's blind players: faint outlines and fading sonar lines. |
| Project Hop | Beat Boost | A metronome ticks three beats; press use item on each beat for a bigger boost each time. |
| Project Hop | Paper Plane | Flutters forward and homes in on the kart one place ahead (thrown back: the kart one place behind). |
| Project Seedling | Sprout Swarm | Sprouts run up the track and cling to a kart, slowing it until they fall off (thrown back: they run back to the kart behind). |
| Project Seedling | Captain's Whistle | Hold to grow a ring round you; let go to pull every rival inside it toward you and slow them. |
| Project Seedling | Plant Bait | Dropped behind you; a snapping plant chomps the first kart over it and holds it for a moment. |
| Share Simulator | Bag of Chips | A trail of chips behind you that makes karts skid and wobble. |
| Share Simulator | Emergency Beverage | A drink: a big, long speed boost. |
| Tingot Clicker | Double or Nothing | A coin flip: a huge boost, or a spin-out. |
| Tingot Clicker | Slow-Mo Replay | Everyone but you runs in slow motion for a few seconds. Back of the pack only (the last third or so), and never again within 20 s of the last one. |
| Arena Cards | Grappling Hook | Hooks the kart ahead: you're reeled in along the road while they're held back, then slung on past. Nobody in reach: it bites the road ahead and pulls you along. |
| Arena Cards | Chain Lightning | Zaps the nearest kart, then jumps on to two more; each one slows for a moment. |
| Small Round World | Star Pieces | Five crystals circle you; tap to throw them one at a time. Each hit slows a kart a little, and the third on the same one spins it out. |
| Small Round World | Leap Star | Back of the pack only. Ride a star in an arc over everything toward the leader. Not in battle mode. |

Plant Bait stands in for an earlier Seed Bomb idea, because it is one of
Seedling's real tools; it is the easiest one to drop if Seedling should have
just two.

## Rules

- Item boxes sit in rows across the track and come back a few seconds after
  someone drives through one. Our own design (not a rainbow "?" cube).
- You can hold two items. Drive through a box while holding one (once its
  roulette has stopped) and the new one goes in a smaller reserve slot; it
  moves up when you use the first. With both slots full, boxes do nothing.
  CPUs hang on to an item through a box just ahead to grab a second.
- A short roulette spins before you can use it.
- Hold the item button with a Spikeball or Plant Bait and it's held out
  behind your kart; let go to throw / drop it. While it's out it blocks one
  Spikeball, Paper Plane or Sprout coming from behind, and is used up doing
  it (as it is if you spin out). The Homing Bomb, Shockwave and the rest
  aren't blocked. CPUs hold them out too, until they've a target.
- Incoming warning: something homing on you (Paper Plane, Sprouts, Homing
  Bomb) or a Spikeball rolling your way shows under your item slot, and
  pulses and beeps faster as it closes in.
- Spikeball, Paper Plane and Sprout Swarm can be thrown backwards: use them
  while holding Look Behind, the brake, or the stick pulled down. CPUs throw
  back when someone's on their tail and nobody's in reach ahead.
- The Leap Star stays under ceilings using measured heights
  (scripts/track/headroom.gd). Changed a track's shape, roof or scenery? Run
  tools/bake_headroom.tscn again. (A track whose length no longer matches its
  measurement falls back to a low, safe hop.)
- Odds depend on your place: the front gets mostly attacks and defence, the
  back gets the boosts and the rare Homing Bomb.
- Every icon is in its own game's art style, not one uniform look:
  Bingit's own pixel icons (copied in); Echo's glossy Aero orbs; Hop paper
  cut-outs; Seedling stickers (Plant Bait and Captain's Whistle copied from
  Seedling's art/icons, which are its placeholders); Share Simulator pixel
  art in its UI palette; Tingot Clicker tiny pixel art; Arena Cards neon
  cards; Small Round World's star and crystal counters. Made by
  tools/gen_item_icons.gd. Portraits follow the same rule
  (tools/style_portraits.gd).
- That style is for the icons only. Out on the track every item is a 3D
  toon model like the karts (scripts/items/item_models.gd), coloured after
  its icon.
