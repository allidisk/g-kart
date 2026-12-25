#!/bin/sh
# Records the menu videos: renders a race with the TV camera and no HUD
# (race --clip), then encodes part of it to ui/clips/<name>.ogv with ffmpeg.
#   sh tools/make_clips.sh [name ...]    (run from the g-kart folder; no names = all)
#
# Videos: attract    - the title screen's attract reel (cuts between all racers,
#                      from the grid through the first lap), full size.
#         vs_race    - mode menu: VS Race (one kart in the thick of the pack).
#         time_trial - mode menu: Time Trial (a lone kart against the clock).
#         grand_prix - mode menu: Grand Prix (cuts round the pack at the finish;
#                      shown under "coming soon" until the mode exists).
#         track_<id> - track menu: a kart racing round that track.
#         battle     - mode menu: Battle (Kart Hockey, cutting round the teams).
#         game_<id>  - game menu (Battle): that game being played.
#         arena_<id> - arena menu (Battle): a kart playing in that arena.
# Renders come out at 1600x900; mode previews play in a ~920x510 frame, so
# they're scaled to 960x540 (sharp there, and much smaller files).
G="${GODOT:-/c/Users/Jojo/Documents/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
TMP="${TMPDIR:-/tmp}/gkart_clips"
WANT=" $* "

# name | first frame kept (FINISH = end 3 s after the first kart finishes,
# worked out from the race log) | frames kept | quality | size (full or WxH) | race options
CLIPS="attract|45|750|9|full|--clip=attract --autopilot --laps=3 --driver=hop
vs_race|150|300|8|960x540|--clip --autopilot --laps=3 --driver=gobby
time_trial|120|300|8|960x540|--clip --mode=time_trial --autopilot --laps=3 --driver=drakos
grand_prix|FINISH|300|8|960x540|--clip=attract --autopilot --laps=1 --driver=captain
track_rink|240|300|8|960x540|--clip --autopilot --laps=3 --driver=blue_guy
track_station|990|270|8|960x540|--clip --autopilot --laps=3 --driver=tingot --track=station
track_seedling|780|330|8|960x540|--clip --autopilot --laps=3 --driver=captain --track=seedling
track_heist|1110|330|8|960x540|--clip --autopilot --laps=2 --driver=captain --track=heist
track_cook|470|330|8|960x540|--clip --autopilot --laps=3 --driver=contestant --track=cook
track_pasture|605|330|8|960x540|--clip --autopilot --laps=3 --driver=robin --track=pasture
track_street|700|330|8|960x540|--clip --autopilot --laps=3 --driver=blue_guy --track=street
track_bowl|760|330|8|960x540|--clip --autopilot --laps=3 --driver=share_dude --track=bowl
track_carpet|560|330|8|960x540|--clip --autopilot --laps=3 --driver=tingot --track=carpet
track_mountain|690|330|8|960x540|--clip --autopilot --laps=3 --driver=orange_guy --track=mountain
track_house|180|330|8|960x540|--clip --autopilot --laps=3 --driver=hop --track=house
track_cave|300|330|8|960x540|--clip --autopilot --laps=3 --driver=captain --track=cave
track_dungeon|600|330|8|960x540|--clip --autopilot --laps=3 --driver=captain --track=dungeon
track_galaxy|1380|330|8|960x540|--clip --autopilot --laps=2 --driver=captain --track=galaxy
track_downhill|150|330|8|960x540|--clip --autopilot --driver=hop --track=downhill --start=2420
track_gkc|150|330|8|960x540|--clip --autopilot --driver=gobby --track=gkc --start=2700
track_apartment|1500|330|8|960x540|--clip --autopilot --laps=3 --driver=share_dude --track=apartment
track_mansion|1980|330|8|960x540|--clip --autopilot --laps=3 --driver=aero_guard --track=mansion
track_pier|600|330|8|960x540|--clip --autopilot --laps=3 --driver=arlo --track=pier
track_library|800|360|8|960x540|--clip --autopilot --laps=3 --driver=hop --track=library
battle|240|300|8|960x540|--clip=attract --mode=battle --track=rink_battle --rules=hockey --autopilot --driver=gobby
arena_rink|300|330|8|960x540|--clip --mode=battle --autopilot --driver=blue_guy --track=rink_battle --rules=hockey
arena_basement|300|330|8|960x540|--clip --mode=battle --track=basement --rules=knockout --teams=4 --autopilot --driver=share_dude
arena_museum|520|330|8|960x540|--clip --mode=battle --track=museum --rules=loot --teams=0 --autopilot --driver=aero_guard
arena_skatepark|300|330|8|960x540|--clip --mode=battle --track=skatepark --rules=loot --teams=0 --autopilot --driver=tingot
arena_mosh|300|330|8|960x540|--clip --mode=battle --track=mosh --rules=knockout --teams=0 --autopilot --driver=hop
arena_landing|300|330|8|960x540|--clip --mode=battle --track=landing --rules=loot --teams=0 --autopilot --driver=captain
game_loot|330|300|8|960x540|--clip --mode=battle --track=basement --rules=loot --teams=0 --autopilot --driver=captain
game_knockout|360|300|8|960x540|--clip --mode=battle --track=rink_battle --rules=knockout --teams=2 --autopilot --driver=tingot"

echo "$CLIPS" | while IFS='|' read -r name start len q size opts; do
	[ -z "$name" ] && continue
	if [ "$WANT" != "  " ] && ! echo "$WANT" | grep -q " $name "; then continue; fi
	rm -rf "$TMP"; mkdir -p "$TMP"
	if [ "$start" = "FINISH" ]; then frames=2400; else frames=$((start + len)); fi
	# shellcheck disable=SC2086
	"$G" --path . res://scenes/race.tscn --write-movie "$TMP/f.png" --fixed-fps 30 --quit-after $frames \
		-- $opts --racelog > "$TMP/log.txt" 2>&1 < /dev/null
	if [ "$start" = "FINISH" ]; then
		# First finisher's race time (m:ss.cc) -> movie frame; the race clock starts ~2.98 s in.
		grep -m1 "^FINISH 1 " "$TMP/log.txt" | sed -E 's/.* ([0-9]+):([0-9]+)\.([0-9]+) .*/\1 \2 \3/' > "$TMP/t.txt"
		read -r m s c < "$TMP/t.txt"
		end=$(( ( (m * 60 + ${s#0}) * 100 + ${c#0} + 298 + 300 ) * 30 / 100 ))
		start=$((end - len))
	fi
	vf=""
	[ "$size" != "full" ] && vf="-vf scale=$(echo "$size" | tr x :):flags=lanczos"
	# shellcheck disable=SC2086
	ffmpeg -y -loglevel error -framerate 30 -start_number "$start" -i "$TMP/f%08d.png" -frames:v "$len" \
		$vf -c:v libtheora -q:v "$q" -an "ui/clips/$name.ogv" < /dev/null   # (ffmpeg would eat the clip list on stdin)
	echo "clip $name: frames $start+$len, $(du -h "ui/clips/$name.ogv" | cut -f1)"
done
rm -rf "$TMP"
