t() { echo "TRIAL == $1"; shift; timeout -s KILL "$@" 2>&1 | tail -40 | cut -c1-600 | sed 's/^/TRIAL /'; }
for i in 1 2 3 4; do t timers 300 ./grail tests/scripts/program_timers.py; done
for i in 1 2; do t cases 300 ./grail tests/scripts/program_signals.py; done
exit 0
