ulimit -c 0
for i in 1 2 3 4 5 6 7 8; do echo "TRIAL == sg"; timeout -s KILL 900 ./grail trial_sg.py ./grail 80 5 2>&1 | tail -600 | sed 's/\\n/\n/g;s/^/TRIAL /'; done
exit 0
