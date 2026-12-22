#!/bin/bash
# Self-test for scripts/check_tonel_order.py.  Needs no stone.
#
# The tree passes (every file in src is in Rowan's canonical order, since Rowan
# loads them); two methods swapped are refused, naming both; --fix puts them
# back byte for byte; a duplicate is refused and --fix leaves it; --rev reads a
# commit instead of the working tree.  Then the cases where an approximate
# order goes wrong, each of which Rowan's own files decide: '_' before ':'
# before letters, and the binary selectors' punctuation order.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CHECK="$ROOT/scripts/check_tonel_order.py"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
FAIL=0
expect() {   # expect <want-exit> <label> <args...>
    local want=$1 label=$2; shift 2
    python3 "$CHECK" "$@" > "$T/out.txt" 2>&1
    local got=$?
    if [ "$got" -eq "$want" ]; then echo "  ok   $label"
    else echo "  FAIL $label: exit $got, wanted $want"; sed 's/^/       /' "$T/out.txt"; FAIL=1; fi
}
says() {     # says <label> <text>: the last run's output contains text
    if grep -qF -- "$2" "$T/out.txt"; then echo "  ok   $1"
    else echo "  FAIL $1: output lacks: $2"; sed 's/^/       /' "$T/out.txt"; FAIL=1; fi
}
method() {   # method <side> <selector source>
    printf "\n{ #category : 'x' }\nFoo%s >> %s [\n\t^ 1\n]\n" "$1" "$2"
}
tonel() {    # tonel <file> <method lines...>: a class file holding them, in that order
    local f=$1; shift
    { printf "Class {\n\t#name : 'Foo',\n\t#superclass : 'Object',\n\t#category : 'x'\n}\n"
      for m in "$@"; do printf '%s' "$m"; done; } > "$f"
}

expect 0 "every Tonel file in src"

tonel "$T/ok.st" "$(method ' class' 'new')" "$(method '' 'alpha')" "$(method '' 'beta')"
expect 0 "a file in order" "$T/ok.st"

tonel "$T/swapped.st" "$(method ' class' 'new')" "$(method '' 'beta')" "$(method '' 'alpha')"
cp "$T/swapped.st" "$T/swapped.orig"
expect 1 "two methods swapped are refused" "$T/swapped.st"
says "naming the method and where it belongs" "Foo >> alpha is out of order: it belongs before Foo >> beta"
says "and how to fix it" "check_tonel_order.py --fix"
expect 0 "--fix sorts them" --fix "$T/swapped.st"
tonel "$T/want.st" "$(method ' class' 'new')" "$(method '' 'alpha')" "$(method '' 'beta')"
if cmp -s "$T/swapped.st" "$T/want.st"; then echo "  ok   into the file a person would have written"
else echo "  FAIL --fix result differs:"; diff "$T/want.st" "$T/swapped.st"; FAIL=1; fi
expect 0 "and the sorted file passes" "$T/swapped.st"

tonel "$T/side.st" "$(method '' 'alpha')" "$(method ' class' 'new')"
expect 1 "a class-side method after an instance one is refused" "$T/side.st"

tonel "$T/dup.st" "$(method '' 'alpha')" "$(method '' 'alpha')"
expect 1 "a method defined twice is refused" "$T/dup.st"
says "as a duplicate" "Foo >> alpha occurs more than once"
expect 1 "and --fix leaves it to a person" --fix "$T/dup.st"

# The order Rowan's own files decide (each pair is adjacent in src today).
tonel "$T/rowan.st" \
    "$(method ' class' '___bind: a onParent: b as: c')" \
    "$(method ' class' '___bindBodySubmodulesOf___: a')" \
    "$(method ' class' '___irCensusOn___')" \
    "$(method ' class' '___irCensusOn: a')" \
    "$(method '' '- a')" "$(method '' '* a')" "$(method '' '/ a')" "$(method '' '+ a')"
expect 0 "Rowan's order: '_' before ':' before letters; '-' '*' '/' '+'" "$T/rowan.st"
tonel "$T/approx.st" "$(method '' 'abc: a')" "$(method '' 'ab___')"
expect 1 "'ab___' belongs before 'abc:'" "$T/approx.st"

# --rev reads the committed file, not the working tree.
git -C "$T" init -q repo && mkdir -p "$T/repo/src"
cp "$T/swapped.orig" "$T/repo/src/Foo.class.st"
git -C "$T/repo" add src && git -C "$T/repo" -c user.name=t -c user.email=t@t commit -qm swapped
cp "$T/want.st" "$T/repo/src/Foo.class.st"
( cd "$T/repo" && python3 "$CHECK" --rev HEAD src > "$T/out.txt" 2>&1 ); got=$?
if [ "$got" -eq 1 ] && grep -qF 'Foo >> alpha is out of order' "$T/out.txt"; then
    echo "  ok   --rev checks the commit, whatever the working tree holds"
else echo "  FAIL --rev: exit $got"; sed 's/^/       /' "$T/out.txt"; FAIL=1; fi

[ $FAIL -eq 0 ] && echo "tonel order check self-test: PASS" || echo "tonel order check self-test: FAIL"
exit $FAIL
