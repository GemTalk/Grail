#!/bin/bash

# This script assumes a stone is already running per the stone name defined in .topazini

# Wall-clock timing (portable bash SECONDS builtin).  An EXIT trap prints on
# every exit path -- success or the error branches below -- so CI logs show
# install vs. run_tests.sh split (they share one CI `run:` step).  Prefixed
# `TIMING |` to grep cleanly, matching scripts/run_tests.sh.
INSTALL_T0=$SECONDS
trap 'printf "TIMING | %-26s | %4ds\n" "TOTAL install.sh" "$((SECONDS - INSTALL_T0))"' EXIT

# Always source .setenv when it exists.  Lets ``./install.sh`` succeed from a
# fresh shell without remembering to ``source .setenv`` first — a missing
# $SHIM_LIB_PATH at topaz time silently skips _sre / _statistics / _bisect /
# _crc32c / _shimtest registration, producing a half-installed Grail whose
# test suite then breaks in obscure ways downstream.
#
# Unconditional on purpose: .setenv is this checkout's source of truth for
# which product + stone to use, so it must win over whatever the launching
# shell exported.  Sourcing only when $GEMSTONE was unset let an inherited
# GEMSTONE silently take over — installing into the wrong product/stone pair
# is exactly the cross-checkout clobber the per-worktree layout prevents.
# CI has no .setenv and exports its env inline, so the -f guard leaves that
# path alone.
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
if [ -f "$SCRIPT_DIR/.setenv" ]; then
    # shellcheck disable=SC1091
    source "$SCRIPT_DIR/.setenv"
fi

if [ -z "$GEMSTONE" ]; then
    echo "Error: \$GEMSTONE is not set. Set it to your GemStone installation directory (e.g., /path/to/GemStone64Bit4.0.0-arch.Darwin)."
    echo "  Tip: 'source .setenv' (if present at the project root) configures \$GEMSTONE + \$PATH."
    exit 1
fi
if [ -d /opt/gemstone/locks ]; then
  if [ -z "$GEMSTONE_GLOBAL_DIR" ]; then
    echo "using /opt/gemstone/locks"
  else
    echo "using GEMSTONE_GLOBAL_DIR = $GEMSTONE_GLOBAL_DIR"
  fi
else
  echo "directory /opt/gemstone/locks does not exist"
  if [ -z "$GEMSTONE_GLOBAL_DIR" ]; then
    echo "Error: \$GEMSTONE_GLOBAL_DIR is not set. Set it to the directory containing your GemStone locks and logs."
    exit 1
  else
    echo "using GEMSTONE_GLOBAL_DIR = $GEMSTONE_GLOBAL_DIR"
  fi
fi

if ! command -v topaz &>/dev/null; then
    echo "Error: 'topaz' is not on your \$PATH. Add \$GEMSTONE/bin to your PATH (e.g., export PATH=\$GEMSTONE/bin:\$PATH)."
    exit 1
fi
# Absolute path to the Grail project directory (this script's directory)
export GRAIL_DIR=$(cd "$(dirname "$0")" && pwd)
echo "Grail directory: $GRAIL_DIR"

# ---------------------------------------------------------------------------
# Guard: 4.0+ only.
# ---------------------------------------------------------------------------
# Support for 3.7.x was removed.  Refuse it HERE rather than several minutes
# later, mid-install, where it surfaces as a compile failure filing the
# kernel-class extensions that a 3.7 kernel will not accept as env-1 session
# methods.  Read from $GEMSTONE/version.txt, never the $GEMSTONE PATH -- CI
# installs to an unversioned /opt/gemstone/product, where a
# `case "$GEMSTONE" in *3.7*` test would silently pass.
GS_VERSION=$(grep -oE '[0-9]+\.[0-9]+\.[0-9]+' "$GEMSTONE/version.txt" 2>/dev/null | head -1)
case "$GS_VERSION" in
    3.*)
        echo ""
        echo "Error: GemStone $GS_VERSION is not supported."
        echo "  Grail requires GemStone 4.0.0.a8 (build 2026-10-26) or later."
        echo "  Support for 3.7.x was removed; point \$GEMSTONE (in ./.setenv) at a 4.0 product."
        exit 1
        ;;
esac

# ---------------------------------------------------------------------------
# Guard: a 4.0 build that can load and run Grail -- 4.0.0.a8 (built 2026-10-26) or later.
# ---------------------------------------------------------------------------
# Two things set this floor, and an older build fails on each with an error
# that does not say so:
#
# * Rowan. Grail is a Rowan project, loaded from the product's
#   extent0.rowan3.dbf, and it needs Rowan masterV4 7d50ec0c8 or later
#   (shadowsGlobals, unicodeSource, gs_superclassDictionary, per-user
#   session-method extensions of kernel classes), which builds from 2026-10-15
#   (4.0.0.a5) ship. An older Rowan fails deep in the load, and Rowan cannot yet
#   check a project's required version itself
#   (https://github.com/GemTalk/Rowan/issues/977).
# * User actions in flight. Every call into a C extension is a user action, and
#   C calling back into Grail that then calls C again is a second one in flight.
#   INT_MAX_USER_ACTION was 2 up to 4.0.0.a5, so a third -- numpy's printing,
#   numpy.random, any Python numpy calls back that reaches C again -- failed
#   with error 2138, seen as 2758 inside a callback. 4.0.0.a8 allows 64
#   (Kermit 52150). CPythonShimTestCase>>testUserActionsNestSixtyFourDeep
#   measures it.
#
# The check reads the build date, not the letter: 4.0.0.a8 is the build of
# 2026-10-26, and a build of GemStone's main from that date on has both.
GS_BUILD_DATE=$(grep -oE 'Build: [0-9]{4}-[0-9]{2}-[0-9]{2}' "$GEMSTONE/version.txt" 2>/dev/null | head -1 | cut -c8-)
if [ -z "$GS_BUILD_DATE" ] || [[ "$GS_BUILD_DATE" < "2026-10-26" ]] || [ ! -f "$GEMSTONE/bin/extent0.rowan3.dbf" ]; then
    echo ""
    echo "Error: GemStone $GS_VERSION (build ${GS_BUILD_DATE:-unknown}) cannot load Grail."
    echo "  Grail requires GemStone 4.0.0.a8 (build 2026-10-26) or later: its"
    echo "  bin/extent0.rowan3.dbf carries the Rowan that Grail is loaded with, and"
    echo "  it allows the 64 nested user actions that C extensions calling back need."
    exit 1
fi

# ---------------------------------------------------------------------------
# Guard: the ./.topazini login account must exist.
# ---------------------------------------------------------------------------
# install.sh runs entirely as that user, so without it everything below fails --
# but only after the shim build, and with topaz's bare "userId/password is invalid"
# rather than anything actionable.  On a FRESH extent the per-user accounts do not
# exist yet, which makes this the normal first-run state, not an exotic one.
#
# install_base.sh deliberately does NOT check this: every step of it logs in as
# SystemUser, so it does not need the account, and ./create_claude_users.sh may
# therefore run before or after it -- just before ./install.sh.
echo "Checking the .topazini login account..."
TOPAZINI_USER=$(LC_ALL=C topaz -lq -S "$GRAIL_DIR/scripts/check_topazini_user.gs" 2>/dev/null \
    | grep -oE 'GRAIL_TOPAZINI_USER=[A-Za-z0-9_]+' | head -1)
if [ -z "$TOPAZINI_USER" ]; then
    echo ""
    echo "Error: the ./.topazini user cannot log in."
    echo "  install.sh runs entirely as that user."
    echo ""
    echo "  On a fresh extent, create the login accounts first:"
    echo ""
    echo "      ./create_claude_users.sh"
    echo ""
    echo "  If the accounts already exist, check that the stone is running"
    echo "  (gslist) and that ./.topazini has the right user/password and"
    echo "  'set gemstone'."
    exit 1
fi
echo "Installing as: ${TOPAZINI_USER#GRAIL_TOPAZINI_USER=}"

# ---------------------------------------------------------------------------
# Guard: the product can build methods through IR.
# ---------------------------------------------------------------------------
# The IR codegen path is on by default, and the version guards above cannot see
# whether a 4.0 build carries the builder API it needs: 4.0.0 build 2026-08-05
# passes them, then fails every IR method build, which surfaces minutes later
# as a MessageNotUnderstood (#envId) at the gemdb deploy.  So build and run one
# throwaway method now.  GRAIL_IR_CODEGEN=0 (or false/no/off, as importlib reads
# it) turns the IR path off, so such a product can still install on the text path.
echo "Checking IR codegen..."
IR_PROBE_OUT=$(LC_ALL=C topaz -lq -S "$GRAIL_DIR/scripts/check_ir_codegen.gs" 2>&1)
IR_PROBE=$(printf '%s\n' "$IR_PROBE_OUT" | grep -E '^GRAIL_IR=' | head -1)
case "$(printf '%s' "${GRAIL_IR_CODEGEN-}" | tr '[:upper:]' '[:lower:]')" in
    0|false|no|off) IR_OFF=1 ;;
    *)              IR_OFF= ;;
esac
case "$IR_PROBE" in
    GRAIL_IR=ok)
        echo "IR codegen: ok" ;;
    *)
        REASON=${IR_PROBE#GRAIL_IR=fail: }
        if [ -n "$IR_OFF" ]; then
            echo "Warning: this product cannot build methods through IR (${REASON:-no answer from the probe})."
            echo "  Continuing because GRAIL_IR_CODEGEN=$GRAIL_IR_CODEGEN turns the IR path off."
        else
            echo ""
            echo "Error: GemStone $GS_VERSION (build ${GS_BUILD_DATE:-unknown}) cannot build methods through IR."
            echo "  ${REASON:-scripts/check_ir_codegen.gs gave no answer}"
            if [ -z "$IR_PROBE" ]; then
                # No answer means topaz itself failed (a compile error, a lost
                # login): its own output is the only diagnosis there is.  A
                # compile error names the culprit by a caret near the TOP and
                # lists the errors at the end, so show it whole (it is short).
                echo "  Its topaz output:"
                printf '%s\n' "$IR_PROBE_OUT" | head -60 | sed 's/^/    /'
            fi
            echo ""
            echo "  Grail's codegen uses IR by default.  Use a newer product, or install"
            echo "  and run with the text path:  GRAIL_IR_CODEGEN=0 ./install.sh"
            exit 1
        fi ;;
esac

# ---------------------------------------------------------------------------
# The shared base must exist on this extent -- install it if it does not.
# ---------------------------------------------------------------------------
# install.sh is the PER-USER layer: it logs in as an ordinary (non-SystemUser)
# .topazini user, so it cannot create the SystemUser-owned base within its OWN
# session.  If the base is missing, the install would otherwise die deep in module
# init with a cryptic SecurityError (a per-user session cannot modify the
# policy-1 kernel method dictionaries).  So probe for the base marker here --
# before the shim build -- and shell out to ./install_base.sh when it is absent.
# Only a POSITIVE "absent" triggers that; an inconclusive probe (login/stone
# failure, etc.) steps aside and lets the install surface that error itself.
echo "Checking for the shared Grail base..."
BASE_PROBE=$(LC_ALL=C topaz -lq -S "$GRAIL_DIR/scripts/check_base_installed.gs" 2>/dev/null)
if printf '%s\n' "$BASE_PROBE" | grep -q 'GRAIL_BASE=absent'; then
    # No base on this extent -- run it now, rather than making the user discover
    # ./install_base.sh from an error message.  On a fresh stone `./install.sh`
    # is then the only command needed.
    #
    # It stays a SEPARATE script, invoked here, for one reason: PRIVILEGE, not
    # idempotency.  install.sh runs entirely as the ordinary ./.topazini user,
    # and both remaining base steps are refused to such a session -- measured on
    # 4.0 as a per-user account:
    #
    #     CharacterCollection enableUnicodeComparisonMode
    #         -> 'Only SystemUser should execute this method'
    #     Globals at: #GrailBaseInstalled put: 1
    #         -> SecurityError 2116, objectSecurityPolicyId 1
    #
    # So the base needs its own SystemUser topaz login, which install_base.sh is.
    # Keeping it out of the normal path matters too: on an already-based stone
    # the branch below never runs, and installing Grail never touches SystemUser
    # at all -- which is what lets several users share one stone.
    echo "No Grail base on this extent -- running ./install_base.sh (SystemUser) first..."
    "$GRAIL_DIR/install_base.sh" || {
        echo ""
        echo "Error: ./install_base.sh failed; cannot continue."
        echo "  It runs as SystemUser and sets Unicode comparison mode plus the"
        echo "  base marker, neither of which a per-user session may do."
        exit 1; }

    # Re-probe rather than assume.  install_base.sh writes its marker LAST, so a
    # base that is still absent here means a step failed without a non-zero exit
    # -- better caught now than as a SecurityError deep inside the install.
    BASE_PROBE=$(LC_ALL=C topaz -lq -S "$GRAIL_DIR/scripts/check_base_installed.gs" 2>/dev/null)
    if printf '%s\n' "$BASE_PROBE" | grep -q 'GRAIL_BASE=absent'; then
        echo ""
        echo "Error: ./install_base.sh reported success but the base marker is still absent."
        exit 1
    fi
    echo "Grail base installed."
fi

# Cleanup prior installs
rm -f *.out *.log

# Build the CPython shim User Action library (requires GEMSTONE)
export SHIM_LIB_PATH=""
if [ -n "$GEMSTONE" ]; then
    echo "Building CPython shim library..."
    case "$(uname -s)" in  # not $OSTYPE: an inherited one wins in bash, and can read "Linux"
      Linux)   export SHIM_LIB_PATH="$GRAIL_DIR/src/c/shim/libcpython_ua.so" ;;
      *)       export SHIM_LIB_PATH="$GRAIL_DIR/src/c/shim/libcpython_ua.dylib" ;;  # assume Darwin
    esac
    # uncomment to avoid rebuild of libraries if they already exist
    # if [ -f "$SHIM_LIB_PATH" ]; then
    #     echo "Warning: CPython shim library already exists"
    #     # export SHIM_LIB_PATH=""
    # else
        echo "Building shim and dynamic extension modules..."
        make -C "$GRAIL_DIR/src/c/shim" clean all GEMSTONE="$GEMSTONE"
        if [ $? -ne 0 ]; then
          echo "ERROR:  make shim failed"
          exit 1
        fi
        mkdir -p "$GRAIL_DIR/lib"
        if [ $? -ne 0 ]; then
          echo "ERROR:  mkdir failed"
          exit 1
        fi
        make -C "$GRAIL_DIR/src/c/shim" dynmods
        if [ $? -ne 0 ]; then
          echo "ERROR:  make shim dynmods failed"
          exit 1
        fi
    # fi
else
    echo "Warning: GEMSTONE not set. Skipping shim library build."
fi

echo "SHIM_LIB_PATH = $SHIM_LIB_PATH"

# Build the OpenSSL callback library for _ssl (src/c/ssl), a plain C library
# _ssl.py reaches through CCallout.  Optional: without it _ssl works, and only
# the callbacks (server-side ALPN, msg_callback, keylog, PSK) raise
# NotImplementedError.
export GRAIL_SSL_LIB_PATH=""
echo "Building the OpenSSL callback library..."
if make -C "$GRAIL_DIR/src/c/ssl" clean all; then
    case "$(uname -s)" in  # not $OSTYPE: an inherited one wins in bash, and can read "Linux"
      Linux)   export GRAIL_SSL_LIB_PATH="$GRAIL_DIR/src/c/ssl/libgrail_ssl.so" ;;
      *)       export GRAIL_SSL_LIB_PATH="$GRAIL_DIR/src/c/ssl/libgrail_ssl.dylib" ;;
    esac
else
    echo "Warning: the OpenSSL callback library did not build; ssl callbacks are unavailable."
fi
echo "GRAIL_SSL_LIB_PATH = $GRAIL_SSL_LIB_PATH"

# Build the library that brings a signal to a Python program (src/c/signal), a
# plain C library too.  Optional: without it ./grail works, and a signal does
# what it does to any gem.
export GRAIL_SIGNAL_LIB_PATH=""
echo "Building the signal library..."
if make -C "$GRAIL_DIR/src/c/signal" clean all; then
    case "$(uname -s)" in
      Linux)   export GRAIL_SIGNAL_LIB_PATH="$GRAIL_DIR/src/c/signal/libgrail_signal.so" ;;
      *)       export GRAIL_SIGNAL_LIB_PATH="$GRAIL_DIR/src/c/signal/libgrail_signal.dylib" ;;
    esac
else
    echo "Warning: the signal library did not build; a Python program does not see signals."
fi
echo "GRAIL_SIGNAL_LIB_PATH = $GRAIL_SIGNAL_LIB_PATH"

# Detect CPython shared library for embedded FFI integration
PYTHON_LIB_PATH=""
PYTHON_PREFIX=""
if command -v python3 &>/dev/null; then
    echo "Detecting CPython shared library..."
    eval "$("$GRAIL_DIR/scripts/detect-python.sh" "$GRAIL_DIR/lib")"
    if [ -n "$PYTHON_LIB_PATH" ]; then
        echo "Found CPython: $PYTHON_LIB_PATH"
        export PYTHON_LIB_PATH=$PYTHON_LIB_PATH
        export PYTHON_PREFIX=$PYTHON_PREFIX
    fi
fi
echo "PYTHON_LIB_PATH = $PYTHON_LIB_PATH"
echo "PYTHON_PREFIX = $PYTHON_PREFIX"

export PYTHON_PACKAGE_PATH="$GRAIL_DIR/src/python"
echo "PYTHON_PACKAGE_PATH = $PYTHON_PACKAGE_PATH"

# ---------------------------------------------------------------------------
# Kernel-class extensions.
# ---------------------------------------------------------------------------
# Grail's extensions to the shared kernel classes (GsNMethod / System /
# SymbolDictionary / ExecBlock + Object's ___new___ bridge allocators) are filed
# PER-USER as session methods (the Grail-Kernel and Grail-Kernel-PyEnv packages,
# which Rowan loads as session methods into the user's GrailSessionMethods
# dictionary), so several users can each install their own Grail on one stone
# without overwriting each other.  MR #6 permits env-1 session methods on the
# restricted classes and the 2/3/4-arg with:...performMethod: variants are
# kernel-native, so no SystemUser step files any of it.
#
# Report the product anyway: the three-part version no longer branches, but the
# rest of version.txt identifies the BINARY, which the version alone cannot.  CI
# runs `container.gemtalksystems.com/gemstone/gemstone/main:grail`, a MOVING tag,
# so every run logs "4.0.0" no matter which build it actually ran.  When a crash
# reproduces only in CI, the first question is which binary crashed, and without
# this the answer has to be reconstructed from image timestamps.  The Build: line
# carries the commit SHA, and the third line the branch.
echo "GemStone version: ${GS_VERSION:-unknown} (from $GEMSTONE/version.txt)"
sed 's/^/GemStone version.txt | /' "$GEMSTONE/version.txt" 2>/dev/null || true
echo "Kernel-class extensions: PER-USER session methods"

# This is the PER-USER install: it runs entirely as the .topazini user, with NO
# SystemUser step.  The extent-global base (Unicode comparison mode + the base
# marker) is already in place by now -- either it was there, or the guard above
# ran ./install_base.sh.
# Rowan loads the Grail project (rowan/specs/Grail.ston: the Tonel packages in
# src/Grail-*, with the pre-/post-load doits in rowan/components/doits). A Rowan load
# compiles the whole project as ONE patch set, far past the default temporary object
# space; GEM_TEMPOBJ_CACHE_SIZE is a ceiling the gem grows into, not a reservation.
LC_ALL=C topaz -lq -C "GEM_TEMPOBJ_CACHE_SIZE=1000000;" -S scripts/install_rowan.gs

if [ $? -ne 0 ]; then
    echo ""
    echo "Topaz exited with an error. Some things to check:"
    echo "  - Is the GemStone stone running? (try: gslist)"
    echo "  - Is .topazini present and configured? (topaz looks in the current directory and ~/)"
    echo "  - Check install.out for details."
    exit 1
fi

# ---------------------------------------------------------------------------
# Deploy gemdb: ONE cold import, committed, so no application session needs to.
# ---------------------------------------------------------------------------
# A cold import is a WRITE -- compiling a module creates its class in the
# committed PythonModules -- so without this step the FIRST ``import gemdb'' in
# every fresh session dirties the transaction, and gemdb's own transaction()
# entry check then refuses the block, describing changes the user did not make.
# Deploying here makes that import a warm BIND instead: measured 0 modified
# objects against 8 for the cold path.
#
# It has to run AFTER the Rowan load, not before: the load bumps
# GrailRuntimeGeneration, which makes every existing deployment stale
# (docs/Persistent_Modules_and_Classes.md §5 D7).  A deploy from before the bump
# would be rebuilt by the next session's first import, leaving exactly the dirt
# this step removes.
#
# deployGemdb.gs is idempotent -- an already-deployed gemdb whose source hash
# still matches warm-binds in milliseconds and commits nothing -- so re-running
# install.sh costs nothing here.
if [ "${GRAIL_NO_DEPLOY:-0}" = "1" ]; then
    echo "Skipping gemdb deploy (GRAIL_NO_DEPLOY=1) -- a fresh session's first"
    echo "  'import gemdb' will dirty its transaction."
else
    DEPLOY_T0=$SECONDS
    # The sizes the unicodedata deploy below runs with: after an install the
    # gemdb modules are rebuilt cold, which measured between 50 and 55 MB of
    # temporary objects -- over this machine's 50 MB default, where it failed
    # with "Error during index maintenance" (InternalError 2727).
    if LC_ALL=C topaz -lq -C "GEM_TEMPOBJ_CODE_SIZE=300000;GEM_TEMPOBJ_CACHE_SIZE=900000;" \
         -S "$GRAIL_DIR/scripts/deployGemdb.gs" < /dev/null \
         | grep -E 'deployGemdb'; then
        printf 'TIMING | %-26s | %4ds\n' "deploy-gemdb" "$((SECONDS - DEPLOY_T0))"
    else
        echo ""
        echo "Error: deploying gemdb failed."
        echo "  Grail itself is installed, but a fresh session's first 'import gemdb'"
        echo "  will dirty its transaction, so 'with gemdb.transaction():' as a first"
        echo "  statement raises PendingChangesError."
        echo "  Re-run ./scripts/deployGemdb.gs to see the error, or set"
        echo "  GRAIL_NO_DEPLOY=1 to install without this step."
        exit 1
    fi
fi

# ---------------------------------------------------------------------------
# Deploy unicodedata with its databases built (#1508).
# ---------------------------------------------------------------------------
# The first normalize/category/... call parses the Unicode tables into an
# _ucd.Database (~0.55s, ~0.42s more for the 3.2.0 one stringprep and IDNA
# use), cached in a module global -- so every session paid it again, and was
# left with something to commit.  Built and committed here, a fresh session's
# first call costs milliseconds and writes nothing.  After the Rowan load for the
# same reason as gemdb above; idempotent likewise.
#
# A failure here is a WARNING, not an install failure: Grail works without
# it, only slower on first use.  tests/scripts/run_unicodedata_deploy_test.sh
# runs the same script, so the defect behind a failure still fails the suite.
#
# The build imports -- compiles -- the generated table modules, ~0.5 MB of
# source each, and needs more temporary object space than a default gem
# config gives: measured on Darwin arm64 it fails at 50 MB, the default there,
# and succeeds at 55 MB.  So it gets the redeploy step's sizes below rather
# than whatever the machine's gem.conf says.
if [ "${GRAIL_NO_DEPLOY:-0}" != "1" ]; then
    DEPLOY_T0=$SECONDS
    if LC_ALL=C topaz -lq -C "GEM_TEMPOBJ_CODE_SIZE=300000;GEM_TEMPOBJ_CACHE_SIZE=900000;" \
         -S "$GRAIL_DIR/scripts/deployUnicodedata.gs" < /dev/null \
         | grep -E 'deployUnicodedata: both databases built'; then
        printf 'TIMING | %-26s | %4ds\n' "deploy-unicodedata" "$((SECONDS - DEPLOY_T0))"
    else
        echo ""
        echo "Warning: deploying unicodedata's databases failed."
        echo "  Grail is installed, but each session's first unicodedata call"
        echo "  (normalize, category, ...) rebuilds them, about 0.5s, and leaves"
        echo "  that session with something to commit."
        echo "  Re-run ./scripts/deployUnicodedata.gs to see the error."
    fi
fi

# ---------------------------------------------------------------------------
# Rebuild every other deployed module the install made stale, and commit it.
# ---------------------------------------------------------------------------
# An install makes every module deployed under the previous one stale
# (docs/Persistent_Modules_and_Classes.md D7), and its next import rebuilds it
# in place.  Left to the application, that rebuild dirties the first session to
# import it -- gemdb.transaction() then refuses to begin -- and repeats in every
# session that does not commit.  So it happens here, once, in every namespace.
# On a fresh stone there is nothing deployed and this does nothing.
#
# A WARNING when modules failed, like unicodedata's: the modules it could not
# rebuild stay stale and rebuild on their next import, as they would have
# anyway.  An ERROR when the step did not finish (scripts/redeploy_verdict.sh).
# GRAIL_NO_REDEPLOY=1 skips just this step (the upgrade test's control).
if [ "${GRAIL_NO_DEPLOY:-0}" != "1" ] && [ "${GRAIL_NO_REDEPLOY:-0}" != "1" ]; then
    DEPLOY_T0=$SECONDS
    # Every ``redeployModules:'' line is kept, in redeployModules-report.out as well as
    # here: which module failed, and why, is only knowable from THIS run -- a
    # re-run finds the failed modules rebuilt by whatever imported them since,
    # or nothing stale at all.
    # The whole topaz output is kept too: a session that dies says why only
    # there (a fatal ``VM temporary object memory is full'' is topaz's own
    # output, not the script's).
    LC_ALL=C topaz -lq -C "GEM_TEMPOBJ_CODE_SIZE=300000;GEM_TEMPOBJ_CACHE_SIZE=900000;" \
         -S "$GRAIL_DIR/scripts/redeployModules.gs" < /dev/null \
         > "$GRAIL_DIR/redeployModules-topaz.out" 2>&1
    grep -a '^redeployModules: ' "$GRAIL_DIR/redeployModules-topaz.out" > "$GRAIL_DIR/redeployModules-report.out"
    # A session that dies part-way (out of temporary object memory, a crash)
    # writes no summary line, and that FAILS the install: nothing then says
    # which modules are left stale.  A summary that counts failed modules
    # stays a warning, as above.  scripts/redeploy_verdict.sh says which.
    "$GRAIL_DIR/scripts/redeploy_verdict.sh" "$GRAIL_DIR/redeployModules-report.out" \
        "$GRAIL_DIR/redeployModules-topaz.out"
    case $? in
        0) printf 'TIMING | %-26s | %4ds\n' "redeploy-modules" "$((SECONDS - DEPLOY_T0))" ;;
        2) ;;
        *) exit 1 ;;
    esac
fi

echo ""
echo "Successful install of Grail!"
