#!/bin/bash
# Regression coverage for the ./grail launcher -- the shell wrapper plus
# scripts/grail.tpz.  Both defects it guards are in the LAUNCHER, not in
# Smalltalk, so neither is reachable from SUnit: the only way to see them is to
# run the command and look at the bytes and the exit status it produced.
#
#   Defect 1 -- console encoding.  grail.tpz did  Transcript := GsFile stdout ,
#   and a GsFile takes BYTES: nextPutAll: wrote a Unicode16's code units
#   straight through, so print('café • 日') came out UTF-16BE (a NUL between
#   every ASCII character, U+2022 truncated to its low byte).  Pure-ASCII lines
#   were fine, which is exactly why it survived so long -- so this file checks
#   the non-ASCII bytes, not that something was printed.
#
#   Defect 2 -- exit status.  grail.tpz caught  on: Error , and Grail's Python
#   exceptions descend from BaseException, which is NOT under Error.  So every
#   sys.exit() escaped to topaz: ERROR 2702, a ~27-frame Smalltalk stack on
#   STDOUT, and exit 1 whatever the requested status.
#
# Every expectation here was measured against python3 3.14.6 first; the CPython
# reading is quoted beside each case.  Needs a running stone and an installed
# Grail (mirrors run_tests.sh); no NetLDI, since ./grail is linked topaz.
#
#  Note: this test will fail or hang if the topaz -l of grail is configured with GEM_LISTEN_FOR_DEBUG=TRUE
#
# Usage: tests/scripts/test_grail_launcher.sh

set -uo pipefail

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
cd "$ROOT" || exit 1

TMP=$(mktemp -d "${TMPDIR:-/tmp}/grail-launcher-XXXXXX")
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0

ok() { pass=$((pass + 1)); }
bad() {
    fail=$((fail + 1))
    echo "FAIL $1"
    shift
    while [ "$#" -gt 0 ]; do echo "     $1"; shift; done
}

# --- helpers ---------------------------------------------------------------

# run NAME EXPECTED_EXIT -- <grail args...>   ; leaves stdout in $OUT_FILE and
# stderr in $ERR_FILE, and reports a wrong exit status itself.
OUT_FILE="$TMP/out"
ERR_FILE="$TMP/err"
run() {
    local name="$1" want="$2"; shift 3   # shift past the literal --
    local rc
    ./grail "$@" >"$OUT_FILE" 2>"$ERR_FILE"
    rc=$?
    if [ "$rc" != "$want" ]; then
        bad "$name" "exit $rc, want $want" \
            "stdout: $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
        return 1
    fi
    return 0
}

# hexdump of a file as lowercase space-separated bytes, on one line.
hexof() { od -An -v -tx1 "$1" | tr -s ' \n' ' ' | sed 's/^ //; s/ $//'; }

# --- defect 1: the console writes UTF-8, not UTF-16 ------------------------

printf "print('cafe-ascii-ok')\nprint('caf\xc3\xa9 \xe2\x80\xa2 \xe6\x97\xa5')\n" \
    > "$TMP/utf8.py"
# python3 -c "print('café • 日')" writes exactly these bytes.
want_bytes='63 61 66 65 2d 61 73 63 69 69 2d 6f 6b 0a 63 61 66 c3 a9 20 e2 80 a2 20 e6 97 a5 0a'
if run "utf8 console runs" 0 -- "$TMP/utf8.py"; then
    got_bytes=$(hexof "$OUT_FILE")
    if [ "$got_bytes" = "$want_bytes" ]; then
        ok
    else
        bad "non-ASCII print is UTF-8 on stdout" \
            "want: $want_bytes" "got:  $got_bytes"
    fi
    # The UTF-16 signature, stated separately so a future encoding bug that is
    # not byte-identical to the old one still names itself.
    # Read off the hex dump: bash cannot carry a NUL in a string, so grepping
    # for one silently searches for the empty pattern and always matches.
    case " $got_bytes " in
        *" 00 "*) bad "no NUL bytes on stdout" \
                      "output contains NUL -- UTF-16 code units" ;;
        *)        ok ;;
    esac
fi

# The same sink is what a warning and a bare repr echo reach, and the REPL
# reads its source as bytes: a non-ASCII line has to survive the round trip.
printf "print('caf\xc3\xa9')\n" | ./grail >"$OUT_FILE" 2>"$ERR_FILE"
if [ "$(hexof "$OUT_FILE")" = "3e 3e 3e 20 63 61 66 c3 a9 0a 3e 3e 3e 20 0a" ]; then
    ok
else
    bad "REPL echoes UTF-8" "got: $(hexof "$OUT_FILE")"
fi

# --- run from another directory ----------------------------------------------

# The launcher finds its own checkout, so it runs from anywhere, with that
# checkout's settings and login even where the directory has a .setenv and a
# .topazini of its own.  The program sees the directory it was started in.  It
# used to look for scripts/grail.tpz in that directory.
mkdir -p "$TMP/elsewhere/sub"
ELSE=$(cd "$TMP/elsewhere" && pwd -P)
echo 'export GEMSTONE_NAME=no_such_stone GEMSTONE=/nonexistent' > "$ELSE/.setenv"
printf 'set user nobody pass nothing\nset gemstone no_such_stone\n' > "$ELSE/.topazini"
printf 'import os, sys\nimport beside\nprint(os.path.realpath(os.getcwd()), sys.argv, os.path.basename(sys.path[0]))\n' \
    > "$ELSE/sub/app.py"
echo 'import textwrap' > "$ELSE/sub/beside.py"
echo 'print("local module")' > "$ELSE/local_mod.py"
ln -s "$ROOT/grail" "$ELSE/linked"
elsewhere() {   # NAME WANT -- command...
    local name="$1" want="$2" got; shift 3
    got=$(cd "$ELSE" && "$@" 2>&1)
    if [ "$got" = "$want" ]; then ok; else
        bad "from another directory: $name" "want: $want" "got:  $got"
    fi
}
elsewhere "a relative script" "$ELSE ['sub/app.py', 'a b'] sub" \
    -- "$ROOT/grail" sub/app.py 'a b'
elsewhere "through a symlink" "$ELSE ['sub/app.py'] sub" -- ./linked sub/app.py
elsewhere "-m finds a module there" "local module" -- "$ROOT/grail" -m local_mod
elsewhere "-c imports a module there" "local module" -- "$ROOT/grail" -c 'import local_mod'
if [ "$(ls -A "$ELSE" | tr '\n' ' ')" = ".setenv .topazini linked local_mod.py sub " ]; then ok; else
    bad "from another directory: nothing is written there" "$(ls -A "$ELSE")"
fi

# --- -m ----------------------------------------------------------------------

# What -m runs is CPython's runpy: the packages above the module are imported
# first, a package runs its __main__.py, and the module has the package for its
# relative imports (#1237).  It ran a package's __init__.py as __main__ and
# exited 0, and no relative import worked.  Every answer is python3.14's.
mkdir -p "$ELSE/pk/sub" "$ELSE/ns"
echo 'V = 9' > "$ELSE/pk/other.py"
printf 'print("init", __name__)\nV = 3\n' > "$ELSE/pk/__init__.py"
: > "$ELSE/pk/sub/__init__.py"
echo 'x = 1' > "$ELSE/ns/m.py"
cat > "$ELSE/pk/mod.py" <<'EOF'
import sys
print(__name__, repr(__package__), __spec__.name, __spec__.origin == __file__ == sys.argv[0], sys.argv[1:])
from .other import *
W = V
from . import other, V
def f():
    from .other import V as in_def
    return in_def
print(W, V, other.V, f(), sorted(k for k in sys.modules if k.startswith('pk')))
EOF
cp "$ELSE/pk/mod.py" "$ELSE/pk/__main__.py"
elsewhere "-m runs a package's __main__" "init pk
__main__ 'pk' pk.__main__ True ['a', '-b']
9 3 9 9 ['pk', 'pk.other']" -- "$ROOT/grail" -m pk a -b
elsewhere "-m runs a module of a package" "init pk
__main__ 'pk' pk.mod True []
9 3 9 9 ['pk', 'pk.other']" -- "$ROOT/grail" -m pk.mod
m_refused() {   # NAME WANT: what -m prints on stderr, after the program's name
    local got rc
    got=$(cd "$ELSE" && "$ROOT/grail" -m "$1" 2>&1 >/dev/null); rc=$?
    if [ "${got#*/grail: }" = "$2" ] && [ $rc = 1 ]; then ok; else
        bad "-m $1 is refused" "want: $2" "got:  $got (exit $rc)"
    fi
}
m_refused ns "No module named ns.__main__; 'ns' is a package and cannot be directly executed"
m_refused pk.sub "No module named pk.sub.__main__; 'pk.sub' is a package and cannot be directly executed"
m_refused pk.none "No module named pk.none"
m_refused none "No module named none"
m_refused none.b "Error while finding module specification for 'none.b' (ModuleNotFoundError: No module named 'none')"
m_refused .pk "Relative module names not supported"
m_refused sys "No code object available for sys"
cat > "$ELSE/test_mm.py" <<'EOF'
import unittest
class T(unittest.TestCase):
    def test_a(self): pass
    def test_b(self): self.fail()
EOF
got=$(cd "$ELSE" && "$ROOT/grail" -m unittest test_mm 2>&1); rc=$?
if [ $rc = 1 ] && [ "$(echo "$got" | tail -1)" = "FAILED (failures=1)" ]; then ok; else
    bad "-m unittest fails with its tests" "got:  $got (exit $rc)"
fi

# The __main__ of a script has no spec and no package, so argparse names the
# program from sys.argv[0].
cat > "$ELSE/sub/prog.py" <<'EOF'
import argparse
print(__spec__, __package__, __cached__, type(__loader__).__name__)
print(argparse.ArgumentParser().format_usage(), end='')
EOF
elsewhere "a script's __main__" "None None None SourceFileLoader
usage: prog.py [-h]" -- "$ROOT/grail" sub/prog.py

# --- defect 2: sys.exit() ---------------------------------------------------

# exit_case CODE_EXPRESSION EXPECTED_EXIT EXPECTED_STDERR
# The right-hand column is what python3 3.14.6 does, measured.
exit_case() {
    local expr="$1" want="$2" want_err="$3"
    printf 'import sys\n%s\n' "$expr" > "$TMP/exit.py"
    if run "sys.exit: $expr" "$want" -- "$TMP/exit.py"; then
        local err
        err=$(cat "$ERR_FILE")
        if [ "$err" != "$want_err" ]; then
            bad "sys.exit stderr: $expr" "want: [$want_err]" "got:  [$err]"
        elif [ -s "$OUT_FILE" ]; then
            bad "sys.exit stdout: $expr" "want nothing, got: $(cat "$OUT_FILE")"
        else
            ok
        fi
    fi
}

exit_case "sys.exit(3)"                   3   ""
exit_case "sys.exit()"                    0   ""
exit_case "sys.exit(None)"                0   ""
exit_case "sys.exit(0)"                   0   ""
exit_case "sys.exit('fatal: bad input')"  1   "fatal: bad input"
exit_case "sys.exit(256)"                 0   ""     # the OS truncates: 256 % 256
exit_case "sys.exit(300)"                44   ""     # 300 % 256
exit_case "sys.exit(-1)"                255   ""     # -1 % 256
exit_case "sys.exit(True)"                1   ""     # bool is an int in CPython
exit_case "sys.exit(1.5)"                 1   "1.5"  # non-int: str() to stderr
# A lone surrogate is written escaped, as CPython's backslashreplace stderr
# writes it (#2976); the launcher's asString refused it.
exit_case "sys.exit('bad \\udc80')"      1   "bad \\udc80"
# The builtins do as sys.exit does (#4098: the status was always 0).
exit_case "exit(3)"                       3   ""
exit_case "quit('no')"                    1   "no"
exit_case "exit()"                        0   ""

# os.abort() is death by SIGABRT, which a shell reports as 128 + 6.
printf 'import os\nos.abort()\n' > "$TMP/abort.py"
( ./grail "$TMP/abort.py" ) >"$OUT_FILE" 2>/dev/null; got=$?
if [ "$got" = 134 ] && [ ! -s "$OUT_FILE" ]; then ok
else bad "os.abort()" "status: $got" "stdout: $(cat "$OUT_FILE")"; fi

# A SystemExit the script itself catches must not exit at all.
cat > "$TMP/caught.py" <<'EOF'
import sys
try:
    sys.exit(7)
except SystemExit as e:
    print("caught", e.code)
print("still here")
EOF
if run "caught SystemExit does not exit" 0 -- "$TMP/caught.py"; then
    if [ "$(cat "$OUT_FILE")" = "caught 7
still here" ]; then ok; else
        bad "caught SystemExit output" "got: $(cat "$OUT_FILE")"
    fi
fi

# os._exit is NOT a SystemExit: it ends the process at once, with its status,
# and neither an except nor a finally runs.  libc's _exit(2), as in CPython.
cat > "$TMP/os_exit.py" <<'EOF'
import os
try:
    print("before", flush=True)
    os._exit(7)
except BaseException:
    print("caught")
finally:
    print("finally")
EOF
if run "os._exit exits with its status" 7 -- "$TMP/os_exit.py"; then
    if [ "$(cat "$OUT_FILE")" = "before" ]; then ok; else
        bad "os._exit runs no handler" "got: $(cat "$OUT_FILE")"
    fi
fi

# --- an uncaught exception reports a traceback on stderr and exits 1 -------

printf "print('some output')\nraise ValueError('boom')\n" > "$TMP/raise.py"
if run "uncaught exception exits 1" 1 -- "$TMP/raise.py"; then
    # python3 raise.py writes, on stderr:
    #   Traceback (most recent call last):
    #     File "/.../raise.py", line 2, in <module>
    #       raise ValueError('boom')
    #   ValueError: boom
    # The frames come from BaseException>>pythonTracebackString (Grail-Embedding),
    # which grail.tpz sends to the exception it catches; before it, only the
    # last line was printed.  The header, the frame and the last line are
    # checked; the source line depends on linecache reading the file.
    if [ "$(head -1 "$ERR_FILE")" != "Traceback (most recent call last):" ]; then
        bad "uncaught exception traceback header" "got: [$(cat "$ERR_FILE")]"
    elif ! grep -q "^  File \".*raise.py\", line 2, in <module>\$" "$ERR_FILE"; then
        bad "uncaught exception traceback frame" "got: [$(cat "$ERR_FILE")]"
    elif [ "$(tail -1 "$ERR_FILE")" != "ValueError: boom" ]; then
        bad "uncaught exception last line" "got: [$(cat "$ERR_FILE")]"
    elif grep -q 'ERROR 2702\|GsNMethod\|topaz >' "$OUT_FILE"; then
        bad "uncaught exception leaks a topaz stack to stdout" \
            "stdout: $(cat "$OUT_FILE")"
    elif [ "$(cat "$OUT_FILE")" != "some output" ]; then
        bad "uncaught exception keeps prior stdout" "got: [$(cat "$OUT_FILE")]"
    else
        ok
    fi
fi

# --- a message holding a lone surrogate is written escaped (#2976) ---------

# CPython's stderr is backslashreplace, so python3 writes the message with a
# \udc80 escape.  Grail's traceback read ``ValueError: <exception str()
# failed>'': str() of the exception raised, and the traceback text, once it
# could hold the surrogate, was no GemStone string the launcher could write.
printf "print('out')\nraise ValueError('E x\\\\udc80')\n" > "$TMP/raise_surrogate.py"
if run "uncaught surrogate message exits 1" 1 -- "$TMP/raise_surrogate.py"; then
    if [ "$(head -1 "$ERR_FILE")" != "Traceback (most recent call last):" ] \
            || [ "$(tail -1 "$ERR_FILE")" != 'ValueError: E x\udc80' ]; then
        bad "uncaught surrogate message: the traceback, escaped" \
            "stderr: [$(cat "$ERR_FILE")]"
    elif [ "$(cat "$OUT_FILE")" != "out" ]; then
        bad "uncaught surrogate message keeps prior stdout" "got: [$(cat "$OUT_FILE")]"
    else
        ok
    fi
fi

# The same through sys's ``Error in sys.excepthook'' report.
cat > "$TMP/hook_raises_surrogate.py" <<'EOF2'
import sys
def hook(t, v, tb):
    raise RuntimeError("hook x\udc81")
sys.excepthook = hook
raise ValueError("boom \udc80")
EOF2
if run "excepthook: a raising hook, surrogate messages" 1 -- "$TMP/hook_raises_surrogate.py"; then
    if [ "$(head -1 "$ERR_FILE")" != "Error in sys.excepthook:" ] \
            || ! grep -q '^RuntimeError: hook x\\udc81$' "$ERR_FILE" \
            || [ "$(tail -1 "$ERR_FILE")" != 'ValueError: boom \udc80' ]; then
        bad "excepthook: both surrogate messages, escaped" \
            "stderr: [$(cat "$ERR_FILE")]"
    else
        ok
    fi
fi

# --- an uncaught exception is reported through sys.excepthook (#1954) ------

# The launcher printed the traceback itself and never asked sys.excepthook, so
# a program's own hook was ignored.  Each expectation is python3 3.14's.
cat > "$TMP/hook.py" <<'EOF'
import sys
def hook(t, v, tb):
    print("hook:", t.__name__, v, tb is v.__traceback__, tb is not None)
sys.excepthook = hook
print("out")
raise ValueError("boom")
EOF
if run "excepthook: an assigned hook reports" 1 -- "$TMP/hook.py"; then
    if [ "$(cat "$OUT_FILE")" != "out
hook: ValueError boom True True" ]; then
        bad "excepthook: the hook is called with (type, value, tb)" \
            "stdout: [$(cat "$OUT_FILE")]" "stderr: [$(cat "$ERR_FILE")]"
    elif [ -s "$ERR_FILE" ]; then
        bad "excepthook: nothing else is printed" "stderr: [$(cat "$ERR_FILE")]"
    else
        ok
    fi
fi

# A hook that raises: both tracebacks, in CPython's frame.
cat > "$TMP/hook_raises.py" <<'EOF'
import sys
def hook(t, v, tb):
    raise RuntimeError("hook broke")
sys.excepthook = hook
raise ValueError("boom")
EOF
if run "excepthook: a hook that raises" 1 -- "$TMP/hook_raises.py"; then
    if [ "$(head -1 "$ERR_FILE")" != "Error in sys.excepthook:" ] \
            || ! grep -q '^RuntimeError: hook broke$' "$ERR_FILE" \
            || ! grep -q '^Original exception was:$' "$ERR_FILE" \
            || [ "$(tail -1 "$ERR_FILE")" != "ValueError: boom" ]; then
        bad "excepthook: a raising hook reports both exceptions" \
            "stderr: [$(cat "$ERR_FILE")]"
    elif sed -n '1,/^Original exception was:$/p' "$ERR_FILE" | grep -q 'in <module>'; then
        # The hook runs once the launcher's handler has unwound; called from
        # inside it, the frames that raised were still beneath the hook and
        # its traceback claimed them.
        bad "excepthook: the hook's traceback is the hook's alone" \
            "stderr: [$(cat "$ERR_FILE")]"
    else
        ok
    fi
fi

# del sys.excepthook: said, then the traceback as usual.
printf 'import sys\ndel sys.excepthook\nraise ValueError("boom")\n' > "$TMP/hook_missing.py"
if run "excepthook: a missing hook" 1 -- "$TMP/hook_missing.py"; then
    if [ "$(head -2 "$ERR_FILE")" != "sys.excepthook is missing
Traceback (most recent call last):" ] \
            || [ "$(tail -1 "$ERR_FILE")" != "ValueError: boom" ]; then
        bad "excepthook: a missing hook is said, then the traceback" \
            "stderr: [$(cat "$ERR_FILE")]"
    else
        ok
    fi
fi

# A hook that calls sys.exit(9): the process exits 9, quietly.
printf 'import sys\ndef hook(*a):\n    sys.exit(9)\nsys.excepthook = hook\nraise ValueError\n' \
    > "$TMP/hook_exits.py"
if run "excepthook: a hook that exits" 9 -- "$TMP/hook_exits.py"; then
    if [ -s "$ERR_FILE" ]; then
        bad "excepthook: an exiting hook prints nothing" "stderr: [$(cat "$ERR_FILE")]"
    else
        ok
    fi
fi

# --- the REPL names its frames <stdin>, as CPython's REPL does -------------

# python3 fed the same three lines on stdin writes, on stderr:
#   Traceback (most recent call last):
#     File "<stdin>", line 1, in <module>
#     File "<stdin>", line 2, in f
#   ValueError: boom
# Every frame used to read  File "<grail>"  -- the placeholder codegen stamps
# when nothing named the source -- because ModuleAst's evaluate entry points
# had no filename parameter for the REPL to pass.
printf 'def f():\n    raise ValueError("boom")\n\nf()\n' \
    | ./grail >"$OUT_FILE" 2>"$ERR_FILE"
if [ "$(head -1 "$ERR_FILE")" != "Traceback (most recent call last):" ]; then
    bad "REPL traceback header" "got: [$(cat "$ERR_FILE")]"
elif ! grep -q '^  File "<stdin>", line 1, in <module>$' "$ERR_FILE"; then
    bad "REPL traceback names <stdin> for the module frame" \
        "got: [$(cat "$ERR_FILE")]"
elif ! grep -q '^  File "<stdin>", line 2, in f$' "$ERR_FILE"; then
    bad "REPL traceback names <stdin> for a def made at the prompt" \
        "got: [$(cat "$ERR_FILE")]"
elif grep -q '<grail>' "$ERR_FILE"; then
    bad "REPL traceback leaves no <grail> frame" "got: [$(cat "$ERR_FILE")]"
elif [ "$(tail -1 "$ERR_FILE")" != "ValueError: boom" ]; then
    bad "REPL traceback last line" "got: [$(cat "$ERR_FILE")]"
else
    ok
fi

# --- sys.stderr is fd 2, not fd 1 (#1972) ----------------------------------

# Grail's default sys.stderr wrote to the same sink as sys.stdout -- fd 1 -- so
# everything reporting through it landed on stdout, where `2>` and a pipeline
# saw it in the wrong stream.  Each case writes one marker to stderr between
# two stdout lines, and checks BOTH files: the marker on stderr, and stdout
# carrying exactly the two lines.  Every expectation is python3 3.14's.
#
# stderr_case NAME CODE STDERR-GREP-PATTERN [EXIT]
stderr_case() {
    local name="$1" code="$2" pattern="$3" want="${4:-0}"
    printf 'import sys\nprint("before")\n%s\nprint("after")\n' "$code" > "$TMP/stderr_case.py"
    if run "stderr: $name runs" "$want" -- "$TMP/stderr_case.py"; then
        if ! grep -q -- "$pattern" "$ERR_FILE"; then
            bad "stderr: $name reaches fd 2" \
                "want on stderr: $pattern" "stderr: [$(cat "$ERR_FILE")]" \
                "stdout: [$(cat "$OUT_FILE")]"
        elif [ "$(cat "$OUT_FILE")" != "before
after" ]; then
            bad "stderr: $name leaves fd 1 alone" \
                "stdout: [$(cat "$OUT_FILE")]" "stderr: [$(cat "$ERR_FILE")]"
        else
            ok
        fi
    fi
}
stderr_case "print(file=sys.stderr)" 'print("err-marker", file=sys.stderr)' '^err-marker$'
stderr_case "sys.stderr.write" 'sys.stderr.write("err-marker\n")' '^err-marker$'
stderr_case "sys.__stderr__.write" 'sys.__stderr__.write("err-marker\n")' '^err-marker$'
stderr_case "print(file=sys.__stderr__)" 'print("err-marker", file=sys.__stderr__)' '^err-marker$'
# python3: <path>:3: UserWarning: careful
stderr_case "warnings.warn" 'import warnings; warnings.warn("careful")' \
    'stderr_case.py:3: UserWarning: careful$'
# python3: WARNING:root:logged -- basicConfig's handler is a StreamHandler on
# sys.stderr.  (Spelled out here; the implicit one is covered under #2122.)
stderr_case "logging.basicConfig handler" \
    'import logging; logging.basicConfig(); logging.warning("logged")' \
    '^WARNING:root:logged$'
stderr_case "logging.StreamHandler()" \
    'import logging; h = logging.StreamHandler(); h.emit(logging.makeLogRecord({"msg": "handled"}))' \
    '^handled$'
stderr_case "traceback.print_exc" \
    'import traceback
try:
    1/0
except ZeroDivisionError:
    traceback.print_exc()' \
    '^ZeroDivisionError: division by zero$'
# sys.stdout rebound to the error stream sends print there, as in CPython.
stderr_case "print with sys.stdout = sys.stderr" \
    'sys.stdout = sys.stderr; print("err-marker"); sys.stdout = sys.__stdout__' \
    '^err-marker$'

# An uncaught exception reported by a hook that writes through sys.stderr --
# sys.__excepthook__ is CPython's own printer, so this is the path a program
# taking over excepthook and delegating back to it takes.
cat > "$TMP/hook_delegates.py" <<'EOF2'
import sys
def hook(t, v, tb):
    sys.stderr.write("hook-marker\n")
    sys.__excepthook__(t, v, tb)
sys.excepthook = hook
print("out")
raise ValueError("boom")
EOF2
if run "stderr: an excepthook writing to sys.stderr" 1 -- "$TMP/hook_delegates.py"; then
    if [ "$(cat "$OUT_FILE")" != "out" ]; then
        bad "stderr: an excepthook's output leaves fd 1 alone" \
            "stdout: [$(cat "$OUT_FILE")]" "stderr: [$(cat "$ERR_FILE")]"
    elif [ "$(head -1 "$ERR_FILE")" != "hook-marker" ] \
            || ! grep -q '^Traceback (most recent call last):$' "$ERR_FILE" \
            || [ "$(tail -1 "$ERR_FILE")" != "ValueError: boom" ]; then
        bad "stderr: an excepthook's output reaches fd 2" \
            "stderr: [$(cat "$ERR_FILE")]"
    else
        ok
    fi
fi

# A program that rebinds sys.stderr gets the uncaught exception's report and
# sys.exit's message there, as CPython writes both through sys.stderr.  The
# launcher used to print them on fd 2 itself, because sys.stderr was fd 1.
cat > "$TMP/stderr_rebound.py" <<'EOF2'
import sys
class Err:
    def write(self, s):
        sys.__stdout__.write("E:" + s)
        return len(s)
    def flush(self):
        pass
sys.stderr = Err()
print("out")
raise ValueError("boom")
EOF2
if run "stderr: a rebound sys.stderr" 1 -- "$TMP/stderr_rebound.py"; then
    if [ -s "$ERR_FILE" ]; then
        bad "stderr: a rebound sys.stderr leaves fd 2 alone" \
            "stderr: [$(cat "$ERR_FILE")]" "stdout: [$(cat "$OUT_FILE")]"
    elif ! grep -q '^E:Traceback (most recent call last):$' "$OUT_FILE" \
            || ! grep -q 'ValueError: boom' "$OUT_FILE"; then
        bad "stderr: the uncaught report goes to a rebound sys.stderr" \
            "stdout: [$(cat "$OUT_FILE")]"
    else
        ok
    fi
fi
printf 'import sys\nclass Err:\n    def write(self, s):\n        sys.__stdout__.write("E:" + s)\n    def flush(self):\n        pass\nsys.stderr = Err()\nsys.exit("bye")\n' \
    > "$TMP/stderr_rebound_exit.py"
if run "stderr: sys.exit(msg) with a rebound sys.stderr" 1 -- "$TMP/stderr_rebound_exit.py"; then
    if [ -s "$ERR_FILE" ] || ! grep -q '^E:bye' "$OUT_FILE"; then
        bad "stderr: sys.exit(msg) goes to a rebound sys.stderr" \
            "stdout: [$(cat "$OUT_FILE")]" "stderr: [$(cat "$ERR_FILE")]"
    else
        ok
    fi
fi
# ...and a None sys.stderr does not lose it: fd 2 is the launcher's last resort.
# (CPython prints nothing here; losing an uncaught exception's report is not a
# behaviour worth copying.)
printf 'import sys\nsys.stderr = None\nraise ValueError("boom")\n' > "$TMP/stderr_none.py"
if run "stderr: a None sys.stderr" 1 -- "$TMP/stderr_none.py"; then
    if [ "$(tail -1 "$ERR_FILE")" != "ValueError: boom" ]; then
        bad "stderr: a None sys.stderr still reports on fd 2" \
            "stderr: [$(cat "$ERR_FILE")]"
    else
        ok
    fi
fi

# The REPL: a print to sys.stderr at the prompt goes to fd 2 as well.
printf 'import sys\nprint("err-marker", file=sys.stderr)\n' \
    | ./grail >"$OUT_FILE" 2>"$ERR_FILE"
if ! grep -q '^err-marker$' "$ERR_FILE" || grep -q 'err-marker' "$OUT_FILE"; then
    bad "stderr: the REPL's sys.stderr is fd 2" \
        "stdout: [$(cat "$OUT_FILE")]" "stderr: [$(cat "$ERR_FILE")]"
else
    ok
fi

# --- logging with no configuration (#2122) ---------------------------------

# Grail's logging printed nothing for a record that found no handler: it had
# no lastResort, and its module-level functions did not call basicConfig().
# Each case runs CODE between two stdout lines and compares BOTH streams
# exactly; every expectation is python3 -I 3.14's output for the same file.
#
# log_case NAME CODE WANT-STDOUT-BETWEEN WANT-STDERR
log_case() {
    local name="$1" code="$2" want_out="$3" want_err="$4"
    printf 'import logging, sys\nprint("before")\n%s\nprint("after")\n' "$code" \
        > "$TMP/log_case.py"
    if run "logging: $name runs" 0 -- "$TMP/log_case.py"; then
        local want_stdout="before
${want_out:+$want_out
}after"
        if [ "$(cat "$OUT_FILE")" != "$want_stdout" ] \
                || [ "$(cat "$ERR_FILE")" != "$want_err" ]; then
            bad "logging: $name" \
                "want stdout: [$want_stdout]" "got stdout:  [$(cat "$OUT_FILE")]" \
                "want stderr: [$want_err]" "got stderr:  [$(cat "$ERR_FILE")]"
        else
            ok
        fi
    fi
}
# The module-level function calls basicConfig() first.
log_case "logging.warning() with no config" \
    'logging.warning("x")' '' 'WARNING:root:x'
# A named logger's record finds no handler: lastResort prints the bare message.
log_case "a named logger with no config (lastResort)" \
    'logging.getLogger("a").warning("x")' '' 'x'
log_case "lastResort formats the message" \
    'logging.getLogger("a").error("x %d", 3); logging.getLogger("a").info("y")' '' 'x 3'
# Below WARNING prints nothing -- but logging.info() still configured the root,
# so a named logger's warning afterwards goes through basicConfig's handler.
log_case "info() below the threshold" \
    'logging.info("x"); logging.getLogger("a").info("y")' '' ''
log_case "info() still calls basicConfig()" \
    'logging.info("x"); logging.getLogger("a").warning("y")' '' 'WARNING:a:y'
log_case "basicConfig(level=INFO) then info()" \
    'logging.basicConfig(level=logging.INFO); logging.info("x")' '' 'INFO:root:x'
# basicConfig() does nothing once the root has a handler -- level included.
log_case "basicConfig() after the implicit one is a no-op" \
    'logging.warning("x"); logging.basicConfig(level=logging.INFO); logging.info("y")' \
    '' 'WARNING:root:x'
# A handler added explicitly is the only one: no basicConfig, no lastResort.
log_case "a handler on the root does not double up" \
    'logging.root.addHandler(logging.StreamHandler(sys.stdout)); logging.warning("x")' \
    'x' ''
log_case "a handler on a named logger does not double up" \
    'lg = logging.getLogger("a"); lg.addHandler(logging.StreamHandler()); lg.warning("x")' \
    '' 'x'
# With lastResort gone, the one-time "No handlers" notice, as in CPython.
log_case "lastResort = None" \
    'logging.lastResort = None; logging.getLogger("a").warning("x"); logging.getLogger("b").warning("y")' \
    '' 'No handlers could be found for logger "a"'

# --- CPython-shaped launcher behaviour -------------------------------------

# python3 nosuch.py -> "<argv0>: can't open file '<abs path>': [Errno 2] No such
# file or directory", exit 2.
if run "missing script exits 2" 2 -- "$TMP/no-such-file.py"; then
    want="grail: can't open file '$TMP/no-such-file.py': [Errno 2] No such file or directory"
    if [ "$(cat "$ERR_FILE")" = "$want" ]; then ok; else
        bad "missing script message" "want: $want" "got:  $(cat "$ERR_FILE")"
    fi
fi

# python3 -c 'code' args -> sys.argv is ['-c', ...args]; the code is not in it.
if run "-c runs a string" 0 -- -c 'import sys; print(sys.argv)' a b; then
    if [ "$(cat "$OUT_FILE")" = "['-c', 'a', 'b']" ]; then ok; else
        bad "-c sys.argv" "want: ['-c', 'a', 'b']" "got:  $(cat "$OUT_FILE")"
    fi
fi

# -c has to carry an exit status out too -- it is the same path, but it is the
# spelling a shell script is most likely to use.
run "-c carries the exit status" 4 -- -c 'import sys; sys.exit(4)' && ok

run "-c with no argument exits 2" 2 -- -c && ok

# out_case NAME WANT -- grail-args...: what it prints is WANT, which is what
# python3 3.14.10 prints.
out_case() {
    local name="$1" want="$2"; shift 3
    run "$name" 0 -- "$@" || return
    if [ "$(cat "$OUT_FILE")" = "$want" ]; then ok; else
        bad "$name" "want: $want" "got:  $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
    fi
}

# The code of -c is the file <string>, in the __main__ CPython makes for it.
out_case "-c's __main__" "__main__ None None False '' <string> BuiltinImporter True" -- -c '
import sys
def f(): return sys._getframe()
print(__name__, __spec__, __package__, "__file__" in globals(), repr(sys.path[0]),
      f.__code__.co_filename, __loader__.__name__, f().f_globals is globals())'
out_case "inspect.getsource in -c" "def f(): pass" -- -c 'import inspect
def f(): pass
print(inspect.getsource(f), end="")'
out_case "-c without its common indentation" $'1\n  2' -- -c '
    x = """1
      2"""
    if x:
        print(x)
'
if run "a traceback of -c" 1 -- -c 'def f():
    return 1 / 0
f()'; then
    want='Traceback (most recent call last):
  File "<string>", line 3, in <module>
    f()
    ~^^
  File "<string>", line 2, in f
    return 1 / 0
           ~~^~~
ZeroDivisionError: division by zero'
    if [ "$(cat "$ERR_FILE")" = "$want" ]; then ok; else
        bad "a traceback of -c" "want: $want" "got:  $(cat "$ERR_FILE")"
    fi
fi

# The program is the process the caller started (#3990): the same pid, a signal
# reaches it, a descriptor it was given is its own, a standard one that was
# closed is closed, and nothing is added to what it writes.
run "no newline is added" 0 -- -c 'import sys; sys.stdout.write("a")'
if [ "$(hexof "$OUT_FILE")" = "61" ]; then ok; else
    bad "no newline is added" "got: $(hexof "$OUT_FILE")"
fi
cat > "$TMP/process.py" <<'EOF'
import os, subprocess, sys
child = subprocess.Popen(
    [sys.executable, '-c', 'import os, time; print(os.getpid(), flush=True); time.sleep(60)'],
    stdout=subprocess.PIPE, text=True)
pid = int(child.stdout.readline())
print(pid == child.pid)
child.terminate()
child.wait(20)
try:
    os.kill(pid, 0)
    print('still running')
except ProcessLookupError:
    print('gone')
EOF
out_case "the process is the program" $'True\ngone' -- "$TMP/process.py"
./grail -c 'import os; print(os.write(7, b"seven"))' >"$OUT_FILE" 2>"$ERR_FILE" 7>"$TMP/seven"
if [ "$(cat "$OUT_FILE" "$TMP/seven")" = $'5\nseven' ]; then ok; else
    bad "an inherited descriptor" "got: $(cat "$OUT_FILE" "$TMP/seven" "$ERR_FILE")"
fi
# The gem must not get the number for a file of its own, hence the program it starts.
./grail -c 'import os, subprocess, sys
print(subprocess.run(["/bin/echo", "x"], capture_output=True).stdout, sys.stdin)
for f in os.fstat, os.dup, os.close:
    try: print(f(0))
    except OSError as e: print(e)
fd = os.open("/dev/null", os.O_RDONLY)
print(os.dup2(fd, 0), os.read(0, 1))' >"$OUT_FILE" 2>"$ERR_FILE" <&-
if [ "$(cat "$OUT_FILE")" = "b'x\n' None
[Errno 9] Bad file descriptor
[Errno 9] Bad file descriptor
[Errno 9] Bad file descriptor
0 b''" ]; then ok; else
    bad "a closed standard input" "got: $(cat "$OUT_FILE" "$ERR_FILE")"
fi
./grail -c 'import sys; print("lost"); print(sys.stdout, file=sys.stderr)' >&- 2>"$ERR_FILE"
if [ "$?$(cat "$ERR_FILE")" = "0None" ]; then ok; else
    bad "a closed standard output" "got: $(cat "$ERR_FILE")"
fi

# sys.argv is decoded as os.fsdecode does (#3991).
out_case "sys.argv is decoded" "['caf\\xe9', '\\u65e5', 'a\\udcffb', ''] ['caf\\xe9', '\\u65e5', 'a\\udcffb', '']" -- \
    -c 'import sys; print(ascii(sys.argv[1:]), ascii(sys.orig_argv[-4:]))' $'caf\xc3\xa9' $'\xe6\x97\xa5' $'a\xffb' ''
# ... and a script's own path, which is its __file__ and in its tracebacks.
mkdir -p "$TMP/"$'caf\xc3\xa9'
printf 'import sys\nprint(ascii(__file__[-10:]), sys.argv[0] == __file__)\n' > "$TMP/"$'caf\xc3\xa9/\xe6\x97\xa5.py'
out_case "a script with a non-ASCII path" "'/caf\\xe9/\\u65e5.py' True" -- "$TMP/"$'caf\xc3\xa9/\xe6\x97\xa5.py'

# CPython's own options, before the script, -m or -c (#3985).  What each prints
# is python3 3.14.10's, but for sys.path's entries.
cat > "$TMP/flags.py" <<'EOF'
import os, sys
f = sys.flags
print(f.isolated, f.ignore_environment, f.no_user_site, f.no_site, f.safe_path,
      f.dont_write_bytecode, f.quiet, sys.argv[1:], '/laned' in sys.path,
      bool(sys.path) and sys.path[0] in (os.getcwd(), os.path.dirname(os.path.abspath(__file__))),
      os.environ.get('PYTHONPATH'))
EOF
mkdir -p "$TMP/laned"
LANED=$(cd "$TMP/laned" && pwd -P)
sed -i.bak "s|/laned|$LANED|" "$TMP/flags.py"
options_case() { # NAME WANT grail-args...
    local name="$1" want="$2"; shift 2
    PYTHONPATH="$LANED" run "options $name" 0 -- "$@" || return
    if [ "$(cat "$OUT_FILE")" = "$want" ]; then ok; else
        bad "options $name" "want: $want" "got:  $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
    fi
}
options_case "none" "0 0 0 0 False 0 0 ['-I'] True True $LANED" "$TMP/flags.py" -I
options_case "-I" "1 1 1 0 True 0 0 ['a'] False False $LANED" -I "$TMP/flags.py" a
options_case "-E -s" "0 1 1 0 False 0 0 [] False True $LANED" -E -s "$TMP/flags.py"
options_case "-PSB" "0 0 0 1 True 1 0 [] True False $LANED" -PSB "$TMP/flags.py"
options_case "-uq" "0 0 0 0 False 0 1 [] True True $LANED" -uq "$TMP/flags.py"
options_case "-Ic" "['-c', 'x', '-E'] True" \
    -Ic 'import sys; print(sys.argv, sys.flags.safe_path)' x -E
options_case "-sctext" "2" -s '-cprint(1 + 1)'
if run "options -Im" 0 -- -Im calendar 2024 2; then
    if [ "$(head -1 "$OUT_FILE")" = "   February 2024" ]; then ok; else
        bad "options -Im" "got:  $(cat "$OUT_FILE")"
    fi
fi

options_refused() { # NAME FIRST-LINE grail-args...
    local name="$1" want="$2"; shift 2
    run "refused $name" 2 -- "$@" || return
    if [ "$(head -1 "$ERR_FILE")" = "$want" ]; then ok; else
        bad "refused $name" "want: $want" "got:  $(head -1 "$ERR_FILE")"
    fi
}
options_refused "an unknown option" "Unknown option: -Z" -Z
options_refused "-I -m alone" "Argument expected for the -m option" -I -m
options_refused "an option Grail lacks" "grail: the option -O is not supported" -O "$TMP/flags.py"

# sys.executable starts another one, which gets nothing of the launcher's own:
# a program -c started saw '-c' as its argv[0], and the caller's directory in
# its PYTHONPATH.
printf 'import os, sys\nprint(sys.argv[1:], sys.argv[0] == __file__, os.environ.get("PYTHONPATH"))\n' > "$TMP/argv0.py"
if PYTHONPATH="$LANED" run "sys.executable starts a Python" 0 -- -c "import subprocess, sys
def out(*args):
    return subprocess.run([sys.executable, *args], capture_output=True, text=True).stdout
print(out('$TMP/argv0.py', 'a') + out('-I', '-S', '-c', 'print(6 * 7)'), end='')"; then
    want="['a'] True $LANED
42"
    if [ "$(cat "$OUT_FILE")" = "$want" ]; then ok; else
        bad "sys.executable starts a Python" "want: $want" "got:  $(cat "$OUT_FILE")"
    fi
fi

if run "-V prints a version" 0 -- -V; then
    if grep -q '^Grail ' "$OUT_FILE"; then ok; else
        bad "-V output" "want a line starting 'Grail ', got: $(cat "$OUT_FILE")"
    fi
fi

if run "-h prints usage" 0 -- -h; then
    if grep -q 'grail -m pkg.mod' "$OUT_FILE"; then ok; else
        bad "-h output" "got: $(cat "$OUT_FILE")"
    fi
fi

# A script's OWN "--" must survive into sys.argv (issue #850).  ./grail emits
# exactly one "--" of its own, so a second one belongs to the script; the scan
# used to take the LAST one, which handed the script's separator to the launcher
# and made it try to run the argument after it -- "can't open file 'x'", with
# app.py never running.  CPython: ['argv.py', '--', 'x'].
printf 'import sys\nprint(sys.argv[1:])\n' > "$TMP/argv.py"
if run "script's own -- survives" 0 -- "$TMP/argv.py" -- x; then
    if [ "$(cat "$OUT_FILE")" = "['--', 'x']" ]; then ok; else
        bad "script -- argv" "want: ['--', 'x']" "got:  $(cat "$OUT_FILE")"
    fi
fi

if run "several script -- survive" 0 -- "$TMP/argv.py" -- a -- b; then
    if [ "$(cat "$OUT_FILE")" = "['--', 'a', '--', 'b']" ]; then ok; else
        bad "script -- argv (several)" "want: ['--', 'a', '--', 'b']" \
            "got:  $(cat "$OUT_FILE")"
    fi
fi

# --- __main__ is session-local (issue #851) --------------------------------
# A script is loaded under the one fixed name __main__.  Filing it persistently
# (PythonModules + the canonical registries) put every session's script under
# the same key: the session was dirty before the script's first line, so
# ``with gemdb.transaction():`` as the first statement was refused, and two
# sessions running scripts wrote the same entries -- a commit conflict.  The
# measured writes were PythonModules plus three Rc registry buckets; now zero.

printf 'import gemstone\nprint(gemstone.needs_commit)\n' > "$TMP/first_line.py"
if run "script is clean on its first line" 0 -- "$TMP/first_line.py"; then
    if [ "$(cat "$OUT_FILE")" = "False" ]; then ok; else
        bad "first-line needs_commit" "want: False" "got:  $(cat "$OUT_FILE")"
    fi
fi

# Classes (with methods reading module globals), a decorator and a closure --
# every class-build path a script takes -- and then a transaction block.  Only
# gemdb is imported: install.sh deploys it, so no cold import can dirty the run.
cat > "$TMP/defines.py" <<'PY'
import gemdb
LIMIT = 10
def helper(x):
    return x + LIMIT
class Widget:
    def __init__(self, n):
        self.n = n
    def scaled(self):
        return helper(self.n)
class Sub(Widget):
    pass
def deco(f):
    def inner(*a):
        return f(*a) + 1
    return inner
@deco
def plus(a, b):
    return a + b
assert Sub(3).scaled() == 13 and plus(1, 2) == 4
print(gemdb.needs_commit())
with gemdb.transaction():
    gemdb.root["grail_launcher_851"] = Widget.__name__
with gemdb.transaction():
    del gemdb.root["grail_launcher_851"]
print("committed")
PY
if run "defining classes leaves a script clean" 0 -- "$TMP/defines.py"; then
    if [ "$(cat "$OUT_FILE")" = "$(printf 'False\ncommitted')" ]; then ok; else
        bad "script defining classes" "want: False / committed" \
            "got:  $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
    fi
fi

# The same script on the TEXT codegen path.  There a class-body method is
# compiled at RUNTIME against the user profile's symbol list, which holds
# PythonModules but not the session dictionary __main__ now lives in -- so a
# method reaching the script's class by name compiled to a NameError stub
# until Behavior >> ___grailRuntimeCompileDictionaries___ added it.  The IR
# path above never compiles that way, which is why it needs its own case.
if GRAIL_IR_CODEGEN=0 run "defining classes leaves a script clean (text codegen)" 0 -- "$TMP/defines.py"; then
    if [ "$(cat "$OUT_FILE")" = "$(printf 'False\ncommitted')" ]; then ok; else
        bad "script defining classes (text codegen)" "want: False / committed" \
            "got:  $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
    fi
fi

# Two sessions, each running a script that defines a class, both commit.  They
# run in parallel and meet at a barrier before committing, so both transactions
# overlap -- the case that used to conflict on __main__'s shared entries.
cat > "$TMP/race.py" <<'PY'
import sys, os, time, gemdb
role, bar = sys.argv[1], sys.argv[2]
class Local:
    pass
def touch(n):
    open(os.path.join(bar, n), "w").close()
def wait(n):
    t = time.time()
    while not os.path.exists(os.path.join(bar, n)):
        if time.time() - t > 120:
            print("timeout"); sys.exit(3)
        time.sleep(0.1)
touch("ready_" + role)
wait("ready_" + ("B" if role == "A" else "A"))
try:
    gemdb.commit()
    print("ok")
except gemdb.ConflictError as e:
    print("conflict: " + str(e))
PY
mkdir -p "$TMP/bar"
./grail "$TMP/race.py" A "$TMP/bar" >"$TMP/raceA" 2>&1 &
pa=$!
./grail "$TMP/race.py" B "$TMP/bar" >"$TMP/raceB" 2>&1 &
pb=$!
wait "$pa" "$pb"
if [ "$(cat "$TMP/raceA")" = "ok" ] && [ "$(cat "$TMP/raceB")" = "ok" ]; then ok; else
    bad "two concurrent scripts both commit" \
        "A: $(cat "$TMP/raceA")" "B: $(cat "$TMP/raceB")"
fi

# --- --namespace / GEMDB_NAMESPACE: run in a GemDB namespace ----------------
# docs/App_Namespaces_Design.md §4: the launcher chooses the namespace before
# the script's first line, so gemdb.namespace() already answers it.  The script
# never commits, so the namespace it creates is gone when it exits.
NS="grail_launcher_ns_$$"
printf 'import gemdb\nprint(gemdb.namespace())\n' > "$TMP/ns.py"
if run "--namespace NAME" 0 -- --namespace "$NS" "$TMP/ns.py"; then
    if [ "$(cat "$OUT_FILE")" = "$NS" ]; then ok; else
        bad "--namespace NAME sets the namespace" "want: $NS" "got:  $(cat "$OUT_FILE")"
    fi
fi
if run "--namespace=NAME" 0 -- "--namespace=$NS" "$TMP/ns.py"; then
    if [ "$(cat "$OUT_FILE")" = "$NS" ]; then ok; else
        bad "--namespace=NAME sets the namespace" "want: $NS" "got:  $(cat "$OUT_FILE")"
    fi
fi
GEMDB_NAMESPACE="$NS" ./grail "$TMP/ns.py" >"$OUT_FILE" 2>"$ERR_FILE"
if [ "$(cat "$OUT_FILE")" = "$NS" ]; then ok; else
    bad "GEMDB_NAMESPACE sets the namespace" "want: $NS" "got:  $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
fi
if run "no namespace" 0 -- "$TMP/ns.py"; then
    if [ "$(cat "$OUT_FILE")" = "None" ]; then ok; else
        bad "without --namespace there is none" "got: $(cat "$OUT_FILE")"
    fi
fi
if run "--namespace without a name" 2 -- --namespace; then
    if grep -q -- "--namespace requires an argument" "$ERR_FILE"; then ok; else
        bad "--namespace without a name says so" "stderr: $(cat "$ERR_FILE")"
    fi
fi

# --- a namespace's top file keeps its globals across runs --------------------
# docs/Persistent_Modules_and_Classes.md D11.  Each script counts its runs in a
# global and commits from its own body, the only place a Python program can.
# Two defects made every run print "runs 1":
#  * __main__ was recorded as the namespace's globals only AFTER its body, so
#    the program's own commit left it out -- with --namespace too;
#  * gemdb.use_namespace() as the first statement came too late: __main__ was
#    already built session-local.  Now the file restarts in the namespace.
# CPython has no counterpart; the expectations are the design's.
NSF="grail_launcher_first_$$"
NSG="grail_launcher_flag_$$"
cat > "$TMP/count_first.py" <<'PY'
"""A docstring and imports may come before the call."""
import gemdb
import sys
gemdb.use_namespace(sys.argv[1])
runs = globals().get("runs", 0) + 1
print("runs", runs, gemdb.namespace())
gemdb.commit()
PY
cat > "$TMP/count_flag.py" <<'PY'
import gemdb
runs = globals().get("runs", 0) + 1
print("runs", runs, gemdb.namespace())
gemdb.commit()
PY
for n in 1 2; do
    if run "use_namespace first, run $n" 0 -- "$TMP/count_first.py" "$NSF"; then
        if [ "$(cat "$OUT_FILE")" = "runs $n $NSF" ]; then ok; else
            bad "use_namespace() first gives persistent globals (run $n)" \
                "want: runs $n $NSF" "got:  $(cat "$OUT_FILE")"
        fi
    fi
    if run "--namespace, run $n" 0 -- --namespace "$NSG" "$TMP/count_flag.py"; then
        if [ "$(cat "$OUT_FILE")" = "runs $n $NSG" ]; then ok; else
            bad "--namespace gives persistent globals (run $n)" \
                "want: runs $n $NSG" "got:  $(cat "$OUT_FILE")"
        fi
    fi
done
# Anywhere but first, the globals could no longer be the namespace's: refused,
# not silently left per-run.  The statement before it ran once.
printf 'import gemdb\nprint("before")\ngemdb.use_namespace("%s")\nprint("after")\n' \
    "grail_launcher_late_$$" > "$TMP/late.py"
if run "use_namespace not first" 1 -- "$TMP/late.py"; then
    if [ "$(cat "$OUT_FILE")" = "before" ] \
            && grep -q "must be the top file's first statement" "$ERR_FILE"; then ok; else
        bad "use_namespace() not first is refused" \
            "stdout: $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
    fi
fi
cat > "$TMP/drop.py" <<'PY'
import sys
import gemdb.admin
for name in sys.argv[1:]:
    if name in gemdb.admin.namespaces():
        gemdb.admin.drop_namespace(name)
PY
if ! run "drop the namespaces" 0 -- "$TMP/drop.py" "$NSF" "$NSG"; then :; fi

# --- atexit callbacks run when the program ends ------------------------------

# Each expectation is python3 3.14.8's.
# atexit_case NAME EXIT STDOUT STDERR-GREP-PATTERN -- <grail args...>
# An empty pattern means that nothing is written to stderr.
atexit_case() {
    local name="$1" want="$2" out="$3" pattern="$4"; shift 5
    if run "atexit: $name" "$want" -- "$@"; then
        if [ "$(cat "$OUT_FILE")" != "$out" ]; then
            bad "atexit: $name" "want: [$out]" "got:  [$(cat "$OUT_FILE")]" \
                "stderr: [$(cat "$ERR_FILE")]"
        elif [ -z "$pattern" ] && [ -s "$ERR_FILE" ]; then
            bad "atexit: $name writes nothing to stderr" "stderr: [$(cat "$ERR_FILE")]"
        elif [ -n "$pattern" ] && ! grep -q "$pattern" "$ERR_FILE"; then
            bad "atexit: $name" "want on stderr: $pattern" "stderr: [$(cat "$ERR_FILE")]"
        else
            ok
        fi
    fi
}
ATEXIT='import atexit, os, sys
atexit.register(print, "one")
atexit.register(print, "two")'
printf '%s\nprint("end")\n' "$ATEXIT" > "$TMP/atexit_mod.py"
atexit_case "a script" 0 $'end\ntwo\none' '' -- "$TMP/atexit_mod.py"
atexit_case "-c" 0 $'end\ntwo\none' '' -- -c "$ATEXIT
print('end')"
atexit_case "sys.exit(3)" 3 $'two\none' '' -- -c "$ATEXIT
sys.exit(3)"
atexit_case "os._exit(3)" 3 '' '' -- -c "$ATEXIT
sys.stdout.flush()
os._exit(3)"
# After the program's own traceback, and the status stays 1.
atexit_case "an uncaught exception" 1 $'two\none' '^ValueError: boom$' -- -c "$ATEXIT
raise ValueError('boom')"
atexit_case "after the exception's report" 1 '' '^last$' -- -c "import atexit, sys
atexit.register(sys.stderr.write, 'last\\n')
raise ValueError('boom')"
[ "$(tail -1 "$ERR_FILE")" = last ] && ok || \
    bad "atexit: callbacks run after the traceback" "stderr: [$(cat "$ERR_FILE")]"
# A failing callback, sys.exit() too, is reported; the rest run; the status
# is the program's.
atexit_case "a failing callback" 0 $'boom reported\ntwo\none' '' -- -c "$ATEXIT
def boom(): raise ValueError('boom')
atexit.register(boom)
sys.unraisablehook = lambda u: print(u.exc_value, 'reported')"
atexit_case "a callback that calls sys.exit" 0 $'9 reported\ntwo\none' '' -- -c "$ATEXIT
atexit.register(sys.exit, 9)
sys.unraisablehook = lambda u: print(u.exc_value, 'reported')"
atexit_case "a callback that calls os._exit" 5 'two' '' -- -c "import atexit, os, sys
atexit.register(print, 'one')
atexit.register(os._exit, 5)
atexit.register(sys.stdout.flush)
atexit.register(print, 'two')"
# logging registers its shutdown() in its body, which does not run here: the
# module is deployed (#3853).
atexit_case "a deployed module's callback" 0 'kept until shutdown' '' -- -c "import logging, logging.handlers, sys
logging.getLogger().addHandler(logging.handlers.MemoryHandler(100, target=logging.StreamHandler(sys.stdout)))
logging.warning('kept until shutdown')"
# The module need not be there any more.
atexit_case "without the module" 0 $'two\none' '' -- -c "$ATEXIT
del sys.modules['atexit'], atexit"
if ( cd "$TMP" && "$ROOT/grail" -m atexit_mod ) >"$OUT_FILE" 2>"$ERR_FILE" \
        && [ "$(cat "$OUT_FILE")" = $'end\ntwo\none' ]; then ok; else
    bad "atexit: -m" "stdout: [$(cat "$OUT_FILE")]" "stderr: [$(cat "$ERR_FILE")]"
fi
# At the prompt, when the session ends.
printf 'import atexit\n_ = atexit.register(print, "\\nbye")\nraise SystemExit(4)\n' \
    | ./grail >"$OUT_FILE" 2>"$ERR_FILE"
rc=$?
if [ "$rc" = 4 ] && [ "$(tail -1 "$OUT_FILE")" = bye ]; then ok; else
    bad "atexit: the prompt" "exit $rc, want 4" \
        "stdout: [$(cat "$OUT_FILE")]" "stderr: [$(cat "$ERR_FILE")]"
fi

# --- a program waits for its threads before it ends (#3851) -----------------

# Each expectation is python3 3.14.8's.  The atexit callbacks run after the
# threads; a daemon is not waited for.
THREADS='import atexit, sys, threading, time
from concurrent.futures import ThreadPoolExecutor
def t(text="thread done", s=.3):
    time.sleep(s); print(text)
atexit.register(print, "atexit")'
atexit_case "a thread" 0 $'end\nthread done\natexit' '' -- -c "$THREADS
threading.Thread(target=t).start()
threading.Thread(target=t, args=('daemon', 30), daemon=True).start()
print('end')"
atexit_case "a thread, sys.exit(3)" 3 $'thread done\natexit' '' -- -c "$THREADS
threading.Thread(target=t).start()
sys.exit(3)"
atexit_case "a thread, an uncaught exception" 1 $'thread done\natexit' '^ValueError: boom$' -- -c "$THREADS
threading.Thread(target=t).start()
raise ValueError('boom')"
atexit_case "a thread, os._exit(3)" 3 'end' '' -- -c "$THREADS
import os
threading.Thread(target=t).start()
print('end'); sys.stdout.flush()
os._exit(3)"
atexit_case "a thread's thread" 0 $'end\nouter\ninner\natexit' '' -- -c "$THREADS
def outer():
    time.sleep(.1); threading.Thread(target=t, args=('inner',)).start(); print('outer')
threading.Thread(target=outer).start()
print('end')"
# The executor's queue is emptied, whether or not the executor is still there.
atexit_case "an executor" 0 $'end\n0\n1\n2\natexit' '' -- -c "$THREADS
ex = ThreadPoolExecutor(1)
for i in range(3): ex.submit(t, i, .1)
print('end')"
atexit_case "an executor deleted" 0 $'end\n0\n1\n2\natexit' '' -- -c "$THREADS
ex = ThreadPoolExecutor(1)
for i in range(3): ex.submit(t, i, .1)
del ex
print('end')"
atexit_case "work given to an executor after the end" 0 $'end\ncannot schedule new futures after interpreter shutdown\natexit' '' -- -c "$THREADS
ex = ThreadPoolExecutor(1)
def late():
    time.sleep(.2)
    try: ex.submit(print, 'late')
    except RuntimeError as e: print(e)
ex.submit(late)
print('end')"
# What fails there is reported, and the atexit callbacks run.
atexit_case "a failing threading callback" 0 $'end\natexit' '^Exception ignored on threading shutdown:$' -- -c "$THREADS
def boom(): raise ValueError('boom')
threading._register_atexit(boom)
print('end')"

# --- a module in the program's own directory that may shadow another (#3582) --

# CPython names the file to rename.
mkdir -p "$TMP/shadow"
SHADOW=$(cd "$TMP/shadow" && pwd -P)
echo 'from shadow_late import gone' > "$SHADOW/shadow_late.py"
echo 'import turtledemo; turtledemo.gone' > "$SHADOW/turtledemo.py"
cat > "$SHADOW/app.py" <<'PY'
for name in ("shadow_late", "turtledemo"):
    try:
        __import__(name)
    except (ImportError, AttributeError) as e:
        print(e)
PY
shadow_want="cannot import name 'gone' from 'shadow_late' (consider renaming '$SHADOW/shadow_late.py' if it has the same name as a library you intended to import)
module 'turtledemo' has no attribute 'gone' (consider renaming '$SHADOW/turtledemo.py' since it has the same name as the standard library module named 'turtledemo' and prevents importing that standard library module)"
if run "a script beside a shadowing module" 0 -- "$SHADOW/app.py"; then
    if [ "$(cat "$OUT_FILE")" = "$shadow_want" ]; then ok; else
        bad "a shadowing module beside the script is named" \
            "want: $shadow_want" "got:  $(cat "$OUT_FILE")"
    fi
fi
# For -c, that directory is the current one, wherever the program has moved to.
if run "-c beside a shadowing module" 0 -- -c \
        "import os, sys; os.chdir(sys.argv[1]); sys.path.insert(0, sys.argv[1])
$(cat "$SHADOW/app.py")" "$SHADOW"; then
    if [ "$(cat "$OUT_FILE")" = "$shadow_want" ]; then ok; else
        bad "a shadowing module in the current directory is named for -c" \
            "want: $shadow_want" "got:  $(cat "$OUT_FILE")"
    fi
fi

# --- a script that holds a null byte ----------------------------------------

# CPython refuses it, in a comment and a string too, on the line of the first
# null.  Grail ran the first of these and printed "ran".
null_case() {
    local name="$1" source="$2" line="$3" text="$4"
    printf "$source" > "$TMP/null.py"
    if run "null byte: $name" 1 -- "$TMP/null.py"; then
        if [ ! -s "$OUT_FILE" ] \
                && grep -q "null.py\", line $line\$" "$ERR_FILE" \
                && { [ -z "$text" ] || grep -qx "    $text" "$ERR_FILE"; } \
                && [ "$(tail -1 "$ERR_FILE")" = "SyntaxError: source code cannot contain null bytes" ]; then ok; else
            bad "null byte: $name" \
                "stdout: $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
        fi
    fi
}
null_case "in a comment" 'print("ran")\n# note\0 here\n' 2 '# note'
null_case "in a string" 'print("ran")\r\nx = "caf\303\251\0"\r\n' 2 $'x = "caf\303\251'
null_case "in code, after a syntax error" 'x = = 1\ny = \0\n' 2 'y = '
null_case "at the end" 'print("ran")\n\0' 2 ''

# --- the standard descriptors are the program's own -------------------------

# os refuses descriptors it did not open, because in most sessions they are the
# gem's, and it refused a script's 0, 1 and 2 with them: os.write(1, b) raised
# EBADF and sys.stdout.fileno() UnsupportedOperation.  What is flushed and what
# goes to the descriptor come out in the order they were written.
cat > "$TMP/standard.py" <<'EOF'
import io, os, sys, tempfile
sys.stderr.write(repr([sys.stdin.fileno(), sys.stdout.fileno(), sys.stderr.fileno(),
                       sys.__stdout__.buffer.fileno(), sys.stdout.isatty(), os.isatty(1)]) + '\n')
sys.stderr.write(repr(os.read(0, 5)) + '\n')
print('one')
sys.stdout.flush()
os.write(1, b'two\n')
print('three', flush=True)
os.write(1, 'fo\u00fcr\n'.encode())
with open(1, 'w', closefd=False) as f:
    f.write('five\n')
saved = os.dup(1)
with tempfile.TemporaryFile() as t:
    os.dup2(t.fileno(), 1)
    os.write(1, b'to the file\n')
    print('printed to the file', flush=True)
    os.dup2(saved, 1)
    t.seek(0)
    data = t.read()
os.close(saved)
os.write(1, repr(data).encode() + b'\n')
sys.stdout.buffer.write(b'six\n')
sys.stdout.buffer.flush()
os.write(2, b'an error\n')
os.close(0)
try:
    os.read(0, 1)
except OSError as e:
    print(e)
for fd in range(3, 60):
    try:
        os.fstat(fd)
    except OSError:
        break
try:
    os.write(fd, b'x')
except OSError as e:
    print(e)
EOF
# What python3 3.14 writes for it.
cat > "$TMP/standard.out" <<'EOF'
one
two
three
foür
five
b'to the file\nprinted to the file\n'
six
[Errno 9] Bad file descriptor
[Errno 9] Bad file descriptor
EOF
cat > "$TMP/standard.err" <<'EOF'
[0, 1, 2, 1, False, False]
b'hello'
an error
EOF
if printf 'hello there' | run "standard descriptors" 0 -- "$TMP/standard.py" \
        && diff "$TMP/standard.out" "$OUT_FILE" && diff "$TMP/standard.err" "$ERR_FILE"; then
    ok
else
    bad "standard descriptors" "stdout: $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
fi

# --- standard input that is not a terminal is read as bytes (#4078) --------
#
# It was read a line at a time by GsFile stdin nextLine: a pipe's last line was
# lost when it had no newline, a file's gained one, and sys.stdin.buffer got the
# bytes decoded and encoded again.  What is wanted here is python3 3.14's.

# stdin_case NAME INPUT PROGRAM WANTED, INPUT and WANTED as printf formats
stdin_case() {
    local want
    want=$(printf "$4")
    printf "$2" | ./grail -c "$3" >"$OUT_FILE" 2>"$ERR_FILE"
    if [ "$(cat "$OUT_FILE")" = "$want" ]; then
        ok
    else
        bad "stdin: $1" "got: [$(cat "$OUT_FILE")]" "want: [$want]" "stderr: $(cat "$ERR_FILE")"
    fi
}
stdin_case "every text read, and no newline at the end" 'one\ntwo\nthr\xc3\xa9e\nf\r\nve' \
    'import sys
print([input(), sys.stdin.read(2), sys.stdin.readline(), sys.stdin.readline(4), list(sys.stdin), sys.stdin.read()])' \
    "['one', 'tw', 'o\\\\n', 'thr\xc3\xa9', ['e\\\\n', 'f\\\\r\\\\n', 've'], '']"
stdin_case "input() of a last line, and then the end" 'ab' \
    'print(input())
try: input()
except EOFError as e: print(e)' 'ab\nEOF when reading a line'
stdin_case "every binary read" 'abcdefgh\n\xff\x00\xfe' \
    'import sys
b = sys.stdin.buffer
print(b.read(3), b.read1(2), b.readline(1), b.readline(), b.read(), b.read())' \
    "b'abc' b'de' b'f' b'gh\\\\n' b'\\\\xff\\\\x00\\\\xfe' b''"
stdin_case "bytes that are not UTF-8" 'a\xffb' \
    'import sys
try: sys.stdin.read()
except UnicodeDecodeError as e: print(e)' \
    "'utf-8' codec can't decode byte 0xff in position 1: invalid start byte"

# Binary data goes through unchanged, from a file and from a pipe.
head -c 300000 /dev/urandom > "$TMP/random"
./grail -c 'import sys; sys.stdout.buffer.write(sys.stdin.buffer.read())' < "$TMP/random" > "$OUT_FILE"
if cmp -s "$TMP/random" "$OUT_FILE"; then ok; else bad "stdin: a binary file is copied"; fi
./grail -c 'import sys
while d := sys.stdin.buffer.read(70000): sys.stdout.buffer.write(d)' < <(cat "$TMP/random") > "$OUT_FILE"
if cmp -s "$TMP/random" "$OUT_FILE"; then ok; else bad "stdin: a binary pipe is copied"; fi

# A read of a number of characters counts characters, across many reads.
yes $'\xc3\xa9\xe2\x82\xac1' | head -n 100000 > "$TMP/letters"
./grail -c 'import sys
text = [sys.stdin.read(n) for n in (0, 250001, 1, 2)]
print([len(part) for part in text], ascii(text[2:]), len(sys.stdin.read()))' < "$TMP/letters" >"$OUT_FILE" 2>"$ERR_FILE"
if [ "$(cat "$OUT_FILE")" = "[0, 250001, 1, 2] ['\\u20ac', '1\\n'] 149996" ]; then
    ok
else
    bad "stdin: read(n) of many characters" "stdout: $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
fi

# A read takes what there is: the writer goes on only once it has the answer.
mkfifo "$TMP/question" "$TMP/answer"
(
    exec 3>"$TMP/question" 4<"$TMP/answer"
    printf 'four' >&3
    read -r -t 60 reply <&4 && printf '%s' "$reply" >&3
) &
writer=$!
./grail -c 'import sys
print(sys.stdin.buffer.read(4).decode(), flush=True)
sys.stderr.write(sys.stdin.read(1) + sys.stdin.read())' <"$TMP/question" >"$TMP/answer" 2>"$ERR_FILE"
wait "$writer"
if [ "$(cat "$ERR_FILE")" = four ]; then
    ok
else
    bad "stdin: a read does not wait for more than it asked for" "stderr: $(cat "$ERR_FILE")"
fi

# The program's other threads run while a read waits.
mkfifo "$TMP/late"
( exec 3>"$TMP/late"; sleep 2; printf 'late' >&3 ) &
writer=$!
./grail -c 'import sys, threading, time
ticks = []
def tick():
    while len(ticks) < 5: ticks.append(time.sleep(0.05))
thread = threading.Thread(target=tick); thread.start()
print(sys.stdin.read(), len(ticks))' <"$TMP/late" >"$OUT_FILE" 2>"$ERR_FILE"
wait "$writer"
if [ "$(cat "$OUT_FILE")" = "late 5" ]; then
    ok
else
    bad "stdin: other threads run during a read" "stdout: $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
fi

# The prompt takes a last line without a newline as well, and input() in the
# program it reads gets the line after.  (python3 runs a piped program as a
# script instead, and its input() is at the end of the file.)
printf 'print(input())\nnext\nprint(6 * 7)' | ./grail >"$OUT_FILE" 2>"$ERR_FILE"
if grep -q 'next$' "$OUT_FILE" && grep -q '42$' "$OUT_FILE"; then
    ok
else
    bad "stdin: the prompt's last line" "stdout: $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
fi

# --- a child has the program's standard streams (#4091, #4092) --------------
#
# Each was /dev/null, so what a command printed was lost.

printf 'typed\n' | ./grail -c 'import os, subprocess, sys
print("first", flush=True)
subprocess.run(["/bin/cat"])
print(os.system("echo from system; echo its error >&2; exit 3"), flush=True)
subprocess.run("echo moved", shell=True, stdout=sys.stderr)
subprocess.run("echo merged >&2", shell=True, stderr=subprocess.STDOUT)
print(repr(sys.stdin.read()))' >"$OUT_FILE" 2>"$ERR_FILE"
if [ "$(cat "$OUT_FILE")" = "$(printf "first\ntyped\nfrom system\n768\nmerged\n''")" ] \
        && [ "$(cat "$ERR_FILE")" = "$(printf 'its error\nmoved')" ]; then
    ok
else
    bad "a child's standard streams" "stdout: $(cat "$OUT_FILE")" "stderr: $(cat "$ERR_FILE")"
fi

# A file is written where the program left off, by the child and then by it.
echo before > "$TMP/shared"
./grail -c 'import os
print("one", flush=True); os.system("echo two"); print("three")' >> "$TMP/shared" 2>"$ERR_FILE"
if [ "$(cat "$TMP/shared")" = "$(printf 'before\none\ntwo\nthree')" ]; then
    ok
else
    bad "a child writes to the program's file" "file: $(cat "$TMP/shared")" "stderr: $(cat "$ERR_FILE")"
fi

# --- report ----------------------------------------------------------------

echo "grail launcher: $pass passed, $fail failed"
[ "$fail" -eq 0 ] || exit 1
