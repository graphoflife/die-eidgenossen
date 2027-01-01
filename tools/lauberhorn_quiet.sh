#!/bin/bash
# bash tools/lauberhorn_quiet.sh <command that waits for a turn alone>   All measurements of the
# three ski courses in one go, for a quiet computer: about 6 minutes. Prints one short table at the end.
turn="$1"
out=.godot/quiet
mkdir -p "$out"
began=$(date +%s)
measure() { bash "$turn" timeout 80 godot --path . "res://tools/$1.tscn" > "$out/$2.log" 2>&1; echo "$2: load $(cut -d' ' -f1 /proc/loadavg), $(( $(date +%s) - began )) s"; }
# Another line break at the end: the stored land counts as old, as after an update of the game.
cp data/ski/lauberhorn.json "$out/course.json"
echo >> data/ski/lauberhorn.json
measure way_into_lauberhorn first_visit
measure way_into_lauberhorn second_visit
measure lauberhorn_speed speed_1
measure lauberhorn_speed speed_2
measure corviglia_speed corviglia
measure piste_nationale_speed nationale
cp "$out/course.json" data/ski/lauberhorn.json
grep -ah "WAY\|steps\|^speed" "$out"/first_visit.log "$out"/second_visit.log "$out"/speed_1.log "$out"/speed_2.log "$out"/corviglia.log "$out"/nationale.log
echo "errors: $(cat "$out"/*.log | grep -ac 'SCRIPT ERROR\|visibility parent')"
