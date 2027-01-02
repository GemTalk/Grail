t() { echo "TRIAL == $1"; shift; timeout -s KILL "$@" 2>&1 | tail -40 | cut -c1-600 | sed 's/^/TRIAL /'; }
t cases 400 ./grail tests/scripts/program_signals.py
t gens 600 ./grail trial_dbl.py ./grail 16 4 generator,genfinally 01
t others1 600 ./grail trial_dbl.py ./grail 6 4 cm,coro,deep,sortkey 01
t others2 600 ./grail trial_dbl.py ./grail 6 4 del,blind,pbkdf2,with,finally 01
t cases 400 ./grail tests/scripts/program_signals.py
exit 0
