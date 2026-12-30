#!/bin/bash

# Self-test for scripts/cancel_stale_merge_group.sh, which cancels a
# merge-queue build whose group is gone.  Needs no network: a fake curl on PATH
# answers each request with a status the case chooses.
#
# The direction that matters is the FALSE cancel: cancelling a live group
# ejects its PRs from the queue.  So every answer except a 404 for a
# gh-readonly-queue ref must leave the run alone, and only that 404 may
# reach the cancel endpoint.  --others, which cancels OTHER runs, is held to the
# same rule for each run it looks at.
#
# Usage: tests/scripts/test_cancel_stale_merge_group.sh

set -uo pipefail

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SCRIPT="$ROOT/scripts/cancel_stale_merge_group.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0
ok()  { pass=$((pass + 1)); }
bad() { echo "FAIL $*"; fail=$((fail + 1)); }

# The fake curl logs "METHOD URL" for each call and prints the status the case
# set for that endpoint: FAKE_REF for the ref lookup, FAKE_CANCEL for the
# cancel.  The status "fail" makes it exit 7 printing 000, as curl does when
# it cannot connect.  FAKE_GONE is a pattern of refs that answer 404 whatever
# FAKE_REF says, and FAKE_RUNS a file with the run list (none = the list fails).
mkdir -p "$TMP/bin"
cat > "$TMP/bin/curl" <<'EOF'
#!/bin/bash
method=GET url=
while [ $# -gt 0 ]; do
    case "$1" in
        -X) method=$2; shift 2 ;;
        -o|-w|-H) shift 2 ;;
        -*) shift ;;
        *) url=$1; shift ;;
    esac
done
echo "$method $url" >> "$FAKE_LOG"
case "$url" in
    */runs\?*) [ -n "${FAKE_RUNS:-}" ] || exit 22; cat "$FAKE_RUNS"; exit 0 ;;
    */cancel) code=$FAKE_CANCEL ;;
    *)        code=$FAKE_REF
              [[ -n "${FAKE_GONE:-}" && "$url" =~ $FAKE_GONE ]] && code=${FAKE_GONE_CODE:-404} ;;
esac
if [ "$code" = fail ]; then printf 000; exit 7; fi
printf '%s' "$code"
EOF
chmod +x "$TMP/bin/curl"

QREF=refs/heads/gh-readonly-queue/main/pr-2202-0123abcd
API=https://api.example/repos/GemTalk/Grail

# run CASE REF FAKE_REF FAKE_CANCEL -- sets OUTPUT, RC and CALLS (the log)
run() {
    : > "$TMP/$1.calls"
    OUTPUT=$(PATH="$TMP/bin:$PATH" FAKE_LOG="$TMP/$1.calls" \
        FAKE_REF="$3" FAKE_CANCEL="$4" GRAIL_STALE_CANCEL_WAIT=0 \
        GITHUB_REF="$2" GITHUB_REPOSITORY=GemTalk/Grail GITHUB_RUN_ID=42 \
        GITHUB_API_URL=https://api.example GH_TOKEN=t \
        "$SCRIPT" 2>&1)
    RC=$?
    CALLS=$(cat "$TMP/$1.calls")
}

# --- a live group runs on, and is never cancelled ----------------------------
run live "$QREF" 200 202
[ "$RC" -eq 0 ] && ok || bad "a live group exits $RC: $OUTPUT"
[ "$CALLS" = "GET $API/git/ref/heads/gh-readonly-queue/main/pr-2202-0123abcd" ] \
    && ok || bad "a live group made the wrong calls: $CALLS"

# --- a gone group is cancelled, and the job fails ----------------------------
run gone "$QREF" 404 202
[ "$RC" -eq 1 ] && ok || bad "a gone group exits $RC: $OUTPUT"
printf '%s\n' "$CALLS" | grep -qx "POST $API/actions/runs/42/cancel" \
    && ok || bad "a gone group was not cancelled: $CALLS"

# --- a refused cancel still fails the job, so nothing after it starts --------
run refused "$QREF" 404 403
[ "$RC" -eq 1 ] && ok || bad "a refused cancel exits $RC: $OUTPUT"
printf '%s\n' "$OUTPUT" | grep -q 'refused (HTTP 403)' \
    && ok || bad "a refused cancel does not say so: $OUTPUT"

# --- every other answer runs on, without touching the cancel endpoint --------
for code in 401 403 422 500 502 fail; do
    run "other-$code" "$QREF" "$code" 202
    [ "$RC" -eq 0 ] && ok || bad "a ref lookup answering $code exits $RC: $OUTPUT"
    case "$CALLS" in
        *cancel*) bad "a ref lookup answering $code cancelled the run: $CALLS" ;;
        *) ok ;;
    esac
done

# --- a ref outside the merge queue is never looked up -------------------------
for ref in refs/heads/main refs/pull/2202/merge refs/heads/gh-readonly-queue; do
    run "not-queue" "$ref" 404 202
    [ "$RC" -eq 0 ] && ok || bad "$ref exits $RC: $OUTPUT"
    [ -z "$CALLS" ] && ok || bad "$ref made calls: $CALLS"
done

# --- --others: only older, unfinished runs whose groups are gone --------------
cat > "$TMP/runs.json" <<'EOF'
{"workflow_runs": [
 {"id": 43, "status": "in_progress", "head_branch": "gh-readonly-queue/main/pr-5-gone"},
 {"id": 42, "status": "in_progress", "head_branch": "gh-readonly-queue/main/pr-2202-0123abcd"},
 {"id": 41, "status": "in_progress", "head_branch": "gh-readonly-queue/main/pr-4-live"},
 {"id": 40, "status": "in_progress", "head_branch": "gh-readonly-queue/main/pr-3-gone"},
 {"id": 39, "status": "queued",      "head_branch": "gh-readonly-queue/main/pr-2-gone"},
 {"id": 38, "status": "completed",   "head_branch": "gh-readonly-queue/main/pr-1-gone"},
 {"id": 37, "status": "in_progress", "head_branch": "fix/not-the-queue-gone"}
]}
EOF

# others CASE REF FAKE_REF FAKE_RUNS FAKE_GONE_CODE FAKE_CANCEL -- sets
# OUTPUT, RC and CANCELLED (the ids of the runs it asked to cancel)
others() {
    : > "$TMP/$1.calls"
    OUTPUT=$(PATH="$TMP/bin:$PATH" FAKE_LOG="$TMP/$1.calls" \
        FAKE_REF="$3" FAKE_RUNS="$4" FAKE_GONE='-gone$' FAKE_GONE_CODE="$5" \
        FAKE_CANCEL="$6" GRAIL_STALE_CANCEL_WAIT=0 \
        GITHUB_REF="$2" GITHUB_REPOSITORY=GemTalk/Grail GITHUB_RUN_ID=42 \
        GITHUB_API_URL=https://api.example GH_TOKEN=t \
        "$SCRIPT" --others 2>&1)
    RC=$?
    CANCELLED=$(sed -n 's|^POST .*/runs/\([0-9]*\)/cancel$|\1|p' "$TMP/$1.calls" | xargs)
}

others sweep "$QREF" 200 "$TMP/runs.json" 404 202
[ "$RC" -eq 0 ] && ok || bad "--others exits $RC: $OUTPUT"
[ "$CANCELLED" = "40 39" ] && ok || bad "--others cancelled '$CANCELLED', not '40 39'"

# A refused cancel (409: the run has just finished) does not stop the rest.
others sweep-refused "$QREF" 200 "$TMP/runs.json" 404 409
[ "$RC" -eq 0 ] && ok || bad "--others with a refused cancel exits $RC: $OUTPUT"
[ "$CANCELLED" = "40 39" ] && ok || bad "--others stopped at a refused cancel: '$CANCELLED'"

# A run whose ref answers anything but 404 is left alone.
for code in 200 401 403 422 500 502 fail; do
    others "sweep-ref-$code" "$QREF" 200 "$TMP/runs.json" "$code" 202
    [ "$RC" -eq 0 ] && ok || bad "--others, refs answering $code, exits $RC: $OUTPUT"
    [ -z "$CANCELLED" ] && ok || bad "--others, refs answering $code, cancelled $CANCELLED"
done

# If its own ref does not answer 200, a 404 for another proves nothing.
for code in 404 401 403 500 fail; do
    others "sweep-self-$code" "$QREF" "$code" "$TMP/runs.json" 404 202
    [ "$RC" -eq 0 ] && ok || bad "--others, own ref answering $code, exits $RC: $OUTPUT"
    [ -z "$CANCELLED" ] && ok || bad "--others, own ref answering $code, cancelled $CANCELLED"
done

# No list, or one that is not JSON, cancels nothing; nor does another ref.
echo '<html>' > "$TMP/bad.json"
for runs in "" "$TMP/bad.json"; do
    others sweep-no-list "$QREF" 200 "$runs" 404 202
    [ "$RC" -eq 0 ] && ok || bad "--others with a bad run list exits $RC: $OUTPUT"
    [ -z "$CANCELLED" ] && ok || bad "--others with a bad run list cancelled $CANCELLED"
done
others sweep-not-queue refs/heads/main 200 "$TMP/runs.json" 404 202
[ "$RC" -eq 0 ] && [ -z "$CANCELLED" ] && ok || bad "--others on main: rc $RC, cancelled $CANCELLED"

echo "cancel_stale_merge_group self-test: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
