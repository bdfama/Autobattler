# The final fight of every prepared team against each final boss and the old act 3 bosses (see README).
# final_boss.sh snap <dir> [seed]: whole runs, saving each team that reaches the last boss.
# final_boss.sh play <dir>: those teams against every boss (VS=a,b for some, REPS=n battle seeds).
cd "$(dirname "$0")/../.."
export ORDER=${ORDER:-0.5} TALK=${TALK:-70}
jobs=$(nproc)
if [ "$1" = snap ]; then
	mkdir -p "$2/warrior" "$2/mage" "$2/solo"
	for set in "warrior 0 warrior ${N:-80}" "mage 0 mage ${N:-80}" "warrior 1 solo ${NSOLO:-48}" "mage 1 solo ${NSOLO:-48}"; do
		read cls solo out n <<<"$set"
		for p in $(seq 0 $((jobs - 1))); do
			SNAP="$(realpath "$2")/$out" CLS=$cls SOLO=$solo REF=1 SEED=${3:-0} N=$n PART_N=$p PARTS_N=$jobs \
				godot --headless --path . -s tests/balance/runs.gd 2>&1 | grep "SCRIPT ERROR" &
		done
		wait
		echo "$cls solo=$solo: played $n runs, $(ls "$2/$out" | grep -c "^$cls") saved teams of this class in $out"
	done
else
	for set in warrior mage solo; do
		for p in $(seq 0 $((jobs - 1))); do
			[ $set = solo ] && solo=1 || solo=0
			REPLAY="$(realpath "$2")/$set" SOLO=$solo REF=1 PART_N=$p PARTS_N=$jobs \
				godot --headless --path . -s tests/balance/runs.gd 2>&1 | grep "^F \|SCRIPT ERROR" > "$2/$set.$p.out" &
		done
		wait
	done
	python3 -I tests/balance/final_boss.py "$2"
fi
