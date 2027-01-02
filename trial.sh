t() { echo "TRIAL == $1"; shift; "$@" 2>&1 | tail -60 | sed 's/^/TRIAL /'; }
for i in 1 2; do t launcher timeout 1200 bash tests/scripts/test_grail_launcher.sh; done
exit 0
