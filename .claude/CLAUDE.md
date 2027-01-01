# GemStone Information

**Grail requires GemStone 4.0.0.a8** (build 2026-10-26) or later, for two reasons:

* **Rowan.** Grail is a Rowan project, loaded from the product's
  `extent0.rowan3.dbf`, whose Rowan (masterV4 7d50ec0c8+) a5 was the first to ship.
* **User actions in flight.** Every call into a C extension is a user action, and
  one in progress while C calls back into Grail, which calls C again, makes two.
  Up to a5 the VM allowed two (`INT_MAX_USER_ACTION`), so a third (numpy's
  printing, `numpy.random`, anything numpy calls back that reaches C again) failed
  with error 2138, which shows up as 2758 inside a shim callback. a8 allows **64**
  (Kermit 52150). `CPythonShimTestCase>>testUserActionsNestSixtyFourDeep` checks
  that limit and runs in CI.

Support for 3.7.x was removed; `install.sh` refuses a product built before
2026-10-26 up front, and `install_base.sh` refuses a 3.x one.

**That floor is not sufficient for the IR path, which is ON by default since PR
#1087.** Measured on 4.0.0 build 2026-08-05 — i.e. NEWER than the floor above —
an `./install.sh` with IR enabled exits 1 at the gemdb deploy step with

```
ERROR 2010, a MessageNotUnderstood occurred, a GsComMethNode does not understand #'envId'
  GsComMethNode >> selector:
  PyMethodIRBuilder >> initClass:selector:env:
  FunctionDefAst >> ___irMethodBodyCoreOn___:install:
```

The defect is in the PRODUCT, not in Grail: the kernel's own
`GsComMethNode >> selector:` sends `self envId`, and nothing in that hierarchy
implements it (`GsComMethNode canUnderstand: #envId` is false,
`whichClassIncludesSelector: #envId` is nil) — its comment reads "different
implementation(s) in .mcz", so the shipped fallback is incomplete. Every IR
method build therefore raises, and `importlib` hits it on the first module.

Which builds DO carry a working `envId` is not established here: what is measured
is that 2026-08-05 does not, and that GemTalk's container does. The comment in
`tests/scripts/run_unittest_main_exit_test.sh` reads it as the builder needing a
server newer than the product, which fits but is not proven by the above.

**`install.sh` now finds this up front**: `scripts/check_ir_codegen.gs` builds
and runs one throwaway env-1 method through `generateFromIR:` and the install
refuses, naming the error, unless `GRAIL_IR_CODEGEN` turns IR off. Do not
replace that build with a `canUnderstand: #envId` check: on 4.0.0.a8 it answers
false and `selector:` works anyway. 4.0.0.a8 passes the probe and runs the IR arm
locally.

Consequences on such a machine: Grail installs only with `GRAIL_IR_CODEGEN=0
./install.sh`, **every local run has to spell `GRAIL_IR_CODEGEN=0`**, and the
`...UnderIR` SUnit tests then fail as a block — a full local suite reads
`3 failed, 146 errors` with the same numbers on a clean checkout, so compare
against a measured baseline rather than expecting green. CI is unaffected: it
runs GemTalk's container, and the `test-main ir` shards pass there, which makes
CI the first real exercise of the IR arm for any local change.

The manuals below are the 3.7 ones because GemTalk has published no 4.0 manual
set yet (the 4.0.x doc URLs 404). They remain the reference for everything that
did not change; where 4.0 differs, the kernel itself is the authority — probe it
in topaz rather than trusting the 3.7 text.

* [Programmer's Guide](https://downloads.gemtalksystems.com/docs/GemStone64/3.7.x/GS64-ProgGuide-3.7/MAIN.htm)
* [GemBuilder for C](https://downloads.gemtalksystems.com/docs/GemStone64/3.7.x/GS64-GemBuilderC-3.7/MAIN.htm)
* [Smalltalk Source](./gemstone)
* [include](~/Documents/GemStone/GemStone64Bit4.0.0-arm64.Darwin/include)

# Install Changes and Run Tests

The install is split into an extent-global base (once per extent, as SystemUser)
plus a per-user layer. This is the standard workflow on `main`: several users can
each install their own Grail (per-user session methods + `Python*` dictionaries)
on one shared stone.

* `./install.sh` # the one command you need. Per-user install (runs as the `.topazini` user): env-1 kernel-extension session methods + the `Python`/`PythonTests` dictionaries. Re-run after every Smalltalk edit. It probes for the extent-global base and, when absent, runs `./install_base.sh` for you — so on a fresh stone this alone is enough.
* `./install_base.sh` # the extent-global base, as SystemUser. Idempotent, entirely SystemUser, so it does NOT need the per-user login accounts to exist. **Run it directly only when you want the base on its own** (provisioning a stone before the accounts exist); otherwise `install.sh` invokes it. It installs **no Grail code at all** — MR #6 permits env-1 session methods on the restricted classes (`GsNMethod`/`System`/`SymbolDictionary`) and the 2/3/4-arg `with:…performMethod:` variants are kernel-native, so every kernel extension is a per-user session method loaded by `install.sh` (the `Grail-Kernel` and `Grail-Kernel-PyEnv` packages). What is left is the irreducibly SystemUser part: Unicode comparison mode and the `#GrailBaseInstalled` marker. **That split is about PRIVILEGE, not idempotency** — measured on 4.0 as an ordinary user, `CharacterCollection enableUnicodeComparisonMode` answers *"Only SystemUser should execute this method"* and a `Globals at:put:` answers SecurityError 2116. It cannot be folded into `install.sh`'s own login; it needs a separate SystemUser one.
* `./scripts/run_tests.sh` # run all Python-related tests (fresh worker sessions; picks up the install automatically)
* `source .setenv` # needed for stand-alone Topaz scripts

On a brand-new extent (new image): `./create_claude_users.sh` then `./install.sh`
— the second runs the base itself. On a stone whose extent already has the
accounts and the base: just `./install.sh`.

**A fresh extent has no per-user login accounts**, so `create_claude_users.sh` is
easy to miss: `.topazini` names a user (e.g. `Claude1`) that does not exist yet.
`install.sh` now checks for it up front (`scripts/check_topazini_user.gs`) and
fails with that instruction, instead of building the C shim and then dying on
topaz's bare "userId/password is invalid". CI is unaffected — it logs in as
`DataCurator`, which every extent has.

## Grail's Smalltalk source is Tonel, loaded by Rowan

Grail is a Rowan project. `install.sh` loads `rowan/specs/Grail.ston` with
`scripts/install_rowan.gs`; the source is Tonel, one package directory per
symbol dictionary and method environment:

| package | symbol dictionary | environment | what |
| --- | --- | --- | --- |
| `src/Grail-Python`, `-PyEnv` | `Python` | 0, 1 | runtime classes |
| `src/Grail-Python-Modules`, `-PyEnv` | `Python` | 0, 1 | module classes (`enum`, `sys`, ...) |
| `src/Grail-PythonAst` | `PythonAst` | 0 | parser and codegen |
| `src/Grail-PythonTests`, `-PyEnv` | `PythonTests` | 0, 1 | SUnit tests |
| `src/Grail-EmbeddedPython`, `-PyEnv`, `src/Grail-EmbeddedPythonTests` | `EmbeddedPython`, `EmbeddedPythonTests` | 0, 1 | CPython embedding |
| `src/Grail-Kernel`, `-PyEnv` | `GrailSessionMethods` | 0, 1 | extensions of kernel classes, as per-user session methods |

* **A class's env-1 (Python-visible) methods live in its `-PyEnv` twin**, as
  `<Class>.extension.st`. A package's environment is set once, in
  `rowan/components/Grail.ston` (`methodEnv`), not per method.
* **Module classes have their own packages** because `enum` (module) and
  `Enum` (class) are both in `Python`, and `Enum.class.st` / `enum.class.st`
  are one file on a case-insensitive filesystem.
* **`#category` is the class category, not the package** -- the package is the
  directory. `shadowsGlobals` (in the component) makes Grail's `Exception`,
  `Warning`, ... new classes that shadow the kernel's, and
  `#gs_superclassDictionary : 'Globals'` names the kernel superclass where the
  bare name would be ambiguous (`BaseException`).
* **Methods are in canonical order** -- class side first, then Rowan's unicode
  order (case-insensitive, `_` before `:` before letters). Rowan's strict reader
  rejects a file out of order, naming the method. `scripts/check_tonel_order.py`
  checks every file in half a second and `--fix` re-sorts one; CI runs it on
  every PR and merge group. A merge of main can break the order without a
  conflict, so turn on its pre-push hook once per clone:
  `git config core.hooksPath scripts/hooks`.
* **No load order to maintain.** Rowan creates every class before compiling any
  method, so there is no file order and no forward references. Install steps
  that are not class or method definitions are the component's pre-/post-load
  doits, `rowan/components/doits/{preload,postload}.st`: each step is its own
  string, evaluated in turn.
* **Generated methods** (identifier, Unicode and HTML tables, builtin
  docstrings) are written by their generators through `scripts/tonel_methods.py`;
  re-run the generator rather than editing them.
* **Do not remove a method from a `-PyEnv` package** while
  `rowan/needs-newer-rowan.txt` lists `env1_removal`: the Rowan in users' databases
  cannot apply it as an upgrade, and CI refuses it (`scripts/check_rowan_floor.py`).
  Remove the class, or leave the method. docs/Releases_and_Rowan.md says why and when
  that changes.
* **Needs Rowan `masterV4` 7d50ec0c8 or later** -- GemStone 4.0.0.a5 and later
  ship it in `extent0.rowan3.dbf`, which is the extent CI and a fresh stone use
  (`shadowsGlobals`, `unicodeSource`, `gs_superclassDictionary`, and session-method
  extensions of kernel classes by an ordinary user).

## How much CPython suite to run before a PR

**Do not run the full CPython suite on a branch, locally or in CI, by default.**
CI runs it on `main` every six hours if anything has merged since the last run
(`cpython-conformance.yml`). Before a PR:

1. **The CPython modules the change can affect**, locally:
   `./scripts/run_cpython_suite.sh test.test_iter test.test_list`. For shared
   machinery (`Object`, `Grail-PythonAst`, `importlib`, builtins, the attribute
   path) name the modules that exercise what changed, not only one.
2. **Full SUnit**: `./scripts/run_tests.sh`.
3. **CI's text arm only for a change that can differ there**: an edit to the
   text codegen, or to what both paths share. PR checks and the merge queue run
   the IR arm alone; the text arm runs on `main` every six hours (`ci.yml`), and a
   new test class does not need a run of its own first. A local
   `GRAIL_IR_CODEGEN=0` run over an IR install does not cover it: the deployed
   stdlib is still IR-compiled, and the Mac has no native code. To ask for it,
   about 10 minutes on one runner:
   `gh workflow run isolated-classes.yml --ref <branch> -f arm=text -f classes="FooTestCase"`.
   Name only `PythonTestCase` subclasses, or the run reads INCOMPLETE.

**Put small related fixes in one PR.** A merged PR cost about 10 runner-hours
with the text arm in the queue, and costs about 7 without it. Fixes from one area,
each with its own test, go together, one commit each; three or four is a good
size. A risky change goes alone, so that its failure holds up nothing else.

**A full run on a branch is for an unusually risky change**: a new GemStone
version, or a redesign of how calls or classes compile. Use CI
(`gh workflow run cpython-conformance.yml --ref <branch>`), since the baseline
is measured there, and say in the PR body why the change needed it.

**When a run on `main` goes red**, find the merge with targeted runs, about 4
minutes each: `-f modules="test.test_x"` on throwaway branches at chosen
commits. A regression is about a dozen merges wide at 50 merges a day. Fix it or
revert it before other work, so the next run can report something new. The same
goes for a red text run of `ci.yml`: find the merge with `isolated-classes.yml`,
`-f arm=text -f classes="FooTestCase"`.

* **`gemdb.modules` reads Rowan's source registry, which is newer than that floor.** Grail installs and runs on an older Rowan, but a build records nothing and `deployed()` raises `NotImplementedError` until Rowan has `Rowan sourceUnits` (masterV4 `e567b0139`, GemStone 4.0.0.a9). Per-definition `edits` need masterV4 `c11ed55ea` (4.0.0.a10); before that a module edited in the database is only marked dirty. `runSourceRegistryTest.gs` checks whichever the stone's Rowan has, and skips without a registry.
Why not a full run per PR, measured on 2026-12-30: from 12-25 there were 54 full
CI runs, 209 runner-hours at a median of 74 minutes each, and the PRs that waited
opened a median of 81 minutes after their run started. Of about 50 on branches, 11
were red: ten for one `test_socket` row on unrelated branches, one for a real
defect of the branch. The rule before this one (a full run for any change to
shared machinery) dates from a suite that took 6 minutes. One catch is a small
sample, so watch the runs on `main`: if they find more than a regression every few
days, tighten this rule.

### The baseline has been re-measured on 4.0 — one row moved

Dropping 3.7.x moved the conformance nightly from the public `ci-base` image
(which baked a 3.7.5 product) to GemTalk's 4.0 container, the same one `ci.yml`
uses, so every row in `docs/CPython_Suite_Scoreboard.md` had been measured on a
kernel the nightly no longer runs. **That is done.** #945 merged at 02:32 UTC on
2026-09-12, the manual `refresh_baseline=true` run (34670704039) followed at
03:33, and #948 merged its board at 13:05. The committed board is a 4.0
measurement, the gate's verdicts mean something again, and a full run can quote
a number the gate can interpret.

**What it found is the part worth keeping.** This section used to say "expect
real movement in that PR — it is a kernel change, not noise." That prediction
was wrong. The whole 4.0 re-measurement moved **one row**, and it was an
improvement:

```
- | test.test_codecs | ERROR | 287 | 21 | 44 | 22 |
+ | test.test_codecs | ERROR | 287 | 18 | 22 | 22 |
```

25 fewer failures in one module, nothing else in the corpus. So the 3.7.5 board
had been a near-perfect predictor of 4.0 behaviour, and the months of nightlies
gated against it were not the noise this section feared. Treat a kernel change
as a reason to re-measure — not as a reason to expect the numbers to move.

The general rule still stands, and is the reason the refresh was needed at all:
a board measured on one kernel cannot gate a run on another. It just turned out
to cost one row rather than a page.

### The committed baseline is CI-measured; do not commit a local one

`check_cpython_regressions.sh` gates against `git show HEAD:docs/CPython_Suite_Scoreboard.md`,
and what runs that gate is the scheduled job, on **Linux x86_64**.
A local full-suite run is measured on whatever this machine is, and the two need
not agree. So committing a locally-regenerated board can make the nightly report
a REGRESSION on a row nobody touched — it did, for 11 nightlies running — and a
local run reporting a row as IMPROVED may be reporting the machine, not a win.

**The long-standing example of that is now FIXED, and how it ended is the more
useful lesson.** `test.test_traceback` read 14 fail+err on Darwin arm64 and 16 in
CI, deterministically in both, and was treated for months as an inherent platform
delta to be absorbed into the baseline. It was not: `GEM_NATIVE_CODE_ENABLED` is
on by default on Linux x86_64 and unavailable on Darwin arm64, and a `_gsStack`
capture holds a NATIVE ip that Grail was feeding to lookups wanting a PORTABLE
one (PR #710). That closed the delta at 14 apiece; the work since has closed the
rest, and as of 2026-09-12 the row is **`OK | 370 | 0 | 0 | 225`** on the
CI-measured board and identical when measured on Darwin arm64. Nothing is left
of the discrepancy that was nearly baselined away.

So treat a stable platform-only delta as an **unexplained defect**, not as noise
to baseline away — the fix is usually reachable, and baselining hides it. Note
too that a Mac tests a different execution mode from CI, so anything derived from
an ip is untested locally. To reproduce it, run GemTalk's
`container.gemtalksystems.com/gemstone/gemstone/main:grail` image under x86_64
emulation (`--platform linux/amd64`) — `docker pull` first, it is a moving tag
rebuilt daily. `tests/github/Dockerfile` used to serve this purpose by baking the
public 3.7.5 download; it went with 3.7.x support, and there is no public 4.0
download to replace it with.

**If you do run the full suite locally, do not commit the board it rewrites.**
`git checkout -- docs/CPython_Suite_Scoreboard.md` before committing. To move the
baseline:

* it moves **on its own** after a 07:17 UTC run that finds improvements and no
  regressions — `.github/workflows/cpython-conformance.yml` opens a PR with the
  CI-measured board;
* for anything else (a platform-only delta, a deliberate acceptance), run that
  workflow manually with `refresh_baseline=true` and merge the PR it opens.

### The conformance gate is not in the pre-merge pipeline

`ci.yml` (pull_request / merge_group) runs `check_python_fixtures.sh` and the
SUnit shards. It contains no reference to `run_cpython_suite.sh` or
`check_cpython_regressions.sh`. A green PR therefore says nothing about the
CPython scoreboard, and a scoreboard regression is first seen in the next run on
`main`, up to six hours of merges wide. That is the trade the rule above makes.

Two traps in this harness, both of which look like a passing run:

* **The module name is `test.test_enum`, not `test_enum`.** A bare name scores
  `IMPORTERROR` ("no file on search path") and writes `out/cpython/test_enum.out`
  — leaving the previous `out/cpython/test.test_enum.out` in place, so the
  obvious next command reads a STALE result that looks fine.
* **`check_cpython_regressions.sh` does NOT run the suite, and it does NOT read
  `out/cpython/scoreboard.json`.** Both sides of its diff are the scoreboard
  MARKDOWN: `CURRENT` defaults to the WORKING-TREE
  `docs/CPython_Suite_Scoreboard.md` and `BASELINE` is
  `git show HEAD:docs/CPython_Suite_Scoreboard.md`. The JSON is written by the
  suite and read by nothing in the gate.

  That makes the ORDER OF OPERATIONS load-bearing, and getting it wrong passes
  vacuously. The rule against committing a local board (above) says to
  `git checkout -- docs/CPython_Suite_Scoreboard.md`, so the obvious sequence —
  revert the board, then gate — compares HEAD against HEAD, reports
  `0 regression(s), 0 improvement(s)` and tells you nothing. Measured: that
  verdict was quoted in a PR body before anyone noticed it contradicted its own
  inputs. Always **run the suite, then gate, THEN revert the board**.

  It still happily passes against whatever the last run left behind, so run the
  suite first.

## No Grail code goes in the shared base
`install_base.sh` files nothing of Grail's: MR #6 permits env-1 session methods
on `GsNMethod`/`System`/`SymbolDictionary`, and the 2/3/4-arg
`with:…performMethod:` variants are kernel-native. Every kernel extension is a
per-user session method (the `Grail-Kernel` and `Grail-Kernel-PyEnv` packages,
loaded as session methods into the user's `GrailSessionMethods`), verified isolated: an installed user sees its env-1 methods
entirely in the *transient session* dictionary, and a second user who has not run
`install.sh` sees none of them and has no `Python` dictionary. So several users
can work on one stone without overwriting each other.

**That is what dropping 3.7.x bought.** 3.7 is published and could never be
fixed, so it needed both an env-1 session-method policy patch and a SHARED
SystemUser filing of every kernel extension — and shared filing is exactly what
made two users on one stone overwrite each other's install, in both directions.
Carrying it meant every kernel-extension file had to work both ways.

## Selecting the stone + NetLDI (two files, per checkout)
Both are gitignored (per-machine); when switching GemStone versions edit BOTH so
they agree:
* `.setenv` — `GEMSTONE` (product dir) + `GEMSTONE_NAME` (stone) + `GRAIL_NETLDI`
  (netldi). Sourced by install/test scripts; the RPC concurrency test
  (`tests/scripts/run_concurrent_import_test.sh`) reads `GEMSTONE_NAME`/`GRAIL_NETLDI`
  and fails fast if unset — there is no hardcoded stone/netldi default.
* `./.topazini` — credentials (`set user … pass …`) + `set gemstone <stone>`.
  Linked topaz (install.sh, install_base.sh, run_tests.sh, …) reads this to log
  in. Keep its `set gemstone` in step with `GEMSTONE_NAME` in `.setenv`.

CI does not use these local files: `tests/github/setup-testing-env.sh` writes its
own `~/.topazini`, and the workflows export `GEMSTONE_NAME`/`GRAIL_NETLDI` inline.

## After `install.sh`, refresh a long-lived MCP/topaz session
A session that stays logged in across an `install.sh` will NOT see rebuilt
built-in/canonical Python modules just from an `abort`. `install.sh` bumps
`GrailRuntimeGeneration`, but the per-session generation check is memoized in
`SessionTemps` (`#GrailCanonicalGenChecked`), and already-imported module
instances stay cached in `sys.modules` (also session-local). `abort` refreshes
the DB view (so recompiled *Smalltalk methods* — AST codegen, `Object`, … — ARE
picked up) but touches neither cache, so `import operator` etc. keep serving the
old code. After each `install.sh`, run this in the MCP session:

```smalltalk
importlib resetSessionForReinstall
```

It aborts, un-memoizes + re-runs the generation guard (drops stale canonical
registries), and evicts every non-bootstrap module from `sys.modules` so the
next import rebuilds from disk. (Fresh `run_tests.sh` workers don't need it —
they log in with empty `SessionTemps`.)

# Parallel agents: one worktree = one GemStone user

Several Claude agents can work at once on different branches, each in its own
git worktree under `.claude/worktrees/<name>` (gitignored). Create them with:

```bash
./scripts/new_worktree.sh <name> [--user ClaudeN] [--stone <name>] [--product <dir>] [--netldi <name>]
```

`<name>` is both the worktree's directory and the branch it starts on: a new
branch from `origin/main` (`--base` picks another), or the existing branch of
that name.

The stone, product and NetLDI default to the main checkout's `.setenv`, which
already names this machine's; each option overrides one. It can be run from the
main checkout or from any worktree.

**The rule that matters: a worktree must never share a (stone, user) pair with
another checkout.** `install.sh` installs a PER-USER Grail — env-1 session
methods plus the `Python*` dictionaries — into a shared stone, so two checkouts
logging in as the same user overwrite each other's install, in both directions.
That is exactly what the `Claude0..Claude3` users from `create_claude_users.sh`
are for. `new_worktree.sh` enforces this: it scans every existing `.topazini`
(including the main checkout's) and hands out the first unclaimed user, refusing
`--user` for one already taken unless you pass `--force-user`.

`git worktree add` on its own is NOT sufficient. A bare worktree has no
`.setenv` / `.topazini` (both gitignored, per-checkout) and no built C shim.
`new_worktree.sh` writes both config files for the chosen stone and copies
`.claude/settings.local.json` across; it deliberately does not run `install.sh`,
which each agent should run itself inside its worktree.

Current layout on this machine:

| worktree | stone | netldi | user |
| --- | --- | --- | --- |
| (main checkout, on `main`) | `gs40` | `ldi40` | `DataCurator` |
| `.claude/worktrees/wt/a` | `gs40` | `ldi40` | `Claude0` |
| `.claude/worktrees/wt/b` | `gs40` | `ldi40` | `Claude1` |
| `.claude/worktrees/wt/c` | `gs40` | `ldi40` | `Claude2` |
| `.claude/worktrees/wt/d` | `gs40` | `ldi40` | `Claude3` |

**A worktree's name is not its branch.** The main checkout stays on `main`, but
a worktree's session works on one branch per PR and moves between them, so the
branch `new_worktree.sh` started it on is left behind as soon as the first PR
branch is made. Delete it then (`git branch -d <name>`). Left alone, the `wt/a`
to `wt/d` branches fell 853 to 2,400 commits behind main and were deleted on
2026-12-20. A stale branch named like a worktree also invites `git checkout
wt/a` in the wrong checkout: that moves the checkout onto it, and git then
refuses the branch to its own worktree. `git worktree list` shows which
checkout is on which branch.

`gs40` is the only stone now — `gs375` went with 3.7.x support. Per-extent
prerequisite: `./create_claude_users.sh` (and the base, which `./install.sh`
installs by itself).

**"Already done" is a property of the EXTENT, not of the stone name.** Rebuild
the extent and the accounts go with it, however long `gs40` has been working.
The symptom is `install.sh` refusing with "the ./.topazini user cannot log in"
in every worktree at once, while `gslist` shows a perfectly healthy stone —
check its *Started* time, and check `AllUsers` for `Claude0`, before
diagnosing anything else. Measured on 2026-09-17: the extent had been rebuilt
and `install_base.sh` re-run, so `GrailBaseInstalled` answered true and only
the accounts were missing. Each worktree still needs its own `install.sh`
afterwards — the per-user Grail layer went with the old extent too.

Build artifacts (`lib/`, `src/c/shim/*.o`, `libcpython_ua.dylib`) are per-worktree,
so the worktrees do not contend over them. Remove a finished worktree with
`git worktree remove .claude/worktrees/<name>`, which frees its Claude user
for the next one.

## Two worktrees on ONE stone: the session budget

`run_tests.sh` opens `GRAIL_TEST_WORKERS` sessions — **eight** since PR #876 —
and a stone has a max-sessions limit. When that limit is tight the failure mode
is the dangerous kind: the losing shards die with `Login failed: the maximum
number of users are already logged in` and contribute nothing, while the runner
still prints a well-formed, GREEN suite line. It read `4288 run, 4288 passed, 0
failed` where a full run is 6535. A vacuous pass that looks like a pass is worse
than a crash.

**How tight the limit is depends on the LICENSE KEY, so measure it rather than
assuming.** A Community key caps `StnMaxSessions` at 10, which left exactly
eight after the stone's own gems — the same eight a full run wants, with zero
headroom, so a single stray session cost a shard its login. An internal key
lifts the cap and GemStone's default of **40** applies instead, which is room
for four concurrent suites and retires that failure entirely. `run_tests.sh`
prints what it found before it launches (`stone sessions: max=… in-use=…
free-for-shards=… (need …)`), so the number is in every run's output.

**Do not use `scripts/with_stone_lock.sh` on this machine.** With 40 sessions
there is room for several suites at once, and queueing behind another
worktree's run only costs wall-clock. Run installs and suites directly, and
run SUnit and the CPython suite concurrently (they write different `out/`
files):

```bash
./scripts/run_tests.sh
GRAIL_TEST_COLD=1 ./scripts/run_tests.sh
./scripts/run_cpython_suite.sh
```

The lock remains for a stone whose key caps it near eight usable sessions,
where a stray login can cost a shard its login.

**`GRAIL_IR_CODEGEN` is ON by default since PR #1087, and the variable now
DISABLES the IR path.** The text path is `GRAIL_IR_CODEGEN=0`; setting it to
`1` is a no-op that still reads as "the IR arm". So a two-arm comparison has
to spell the OFF arm explicitly, and one that forgets measures IR twice and
reports two arms that agree.

**`GRAIL_DIRECT_CALLS` is ON by default too (#1408), with the same rule**: unset
or empty is on, and only `0`/`false`/`no`/`off` turn it off. Its flag-off arm is
`GRAIL_DIRECT_CALLS=0`; `=1` is a no-op. It chooses only how a call
compiles: the runtime that makes a direct send correct (the miss recovery, the
setter divert, the dispatchers) runs whatever the flag says. So a flag-off
session over a default install still runs the deployed stdlib's direct sends
correctly (`tests/python/direct_calls_mixed.py`), and a full flag-off arm, where
the stdlib is compiled without them, is `GRAIL_DIRECT_CALLS=0 ./install.sh` then
every run with it.

On a tight budget the lock has to wrap the CPython suite too, not just
`run_tests.sh`: it opens `GRAIL_CPYTHON_WORKERS` sessions of its own (four by
default). The lock is keyed on `GEMSTONE_NAME`; it is opt-in and CI never calls
it. Whether or not a lock is in use,
**a suite line is only a gate result once the run accounts for every shard**:

```bash
grep -h GRAIL_SHARD_RESULT out/shard_*.out | wc -l   # must equal the worker count
grep -l 'Login failed' out/shard_*.out               # must be empty
```

### The CPU is the shared resource now: the launch gate

Sessions stopped being scarce; the CPU did not. This machine has 18 cores of
which 6 are performance cores, one suite already saturates those, and four
worktrees each starting a suite drove the load high enough for tests to fail
on TIMEOUT. Neither runner could see it, because each counts only its own
sessions.

So both runners pass a machine-wide **launch gate** (`scripts/launch_gate.sh`)
before each SUnit shard and each CPython-suite module. A launch is held while
the 1-minute load average is over `GRAIL_MAX_LOAD` (default: two thirds of the
CPUs, **12** here) **or** the Grail test gems running on the machine, from
every worktree, number `GRAIL_MAX_TEST_GEMS` or more (default CPUs − 2,
**16** here). Both signals, because the load average lags by a minute (four
suites started together all read a quiet machine) while the gem count is
instant but blind to everything that is not Grail. A hold lasts at most
`GRAIL_LAUNCH_WAIT_MAX` (600s), then launches anyway; a run alone on the
machine is never held back by its own limits.

**A suite printing `load gate: … waiting` lines is waiting for CPU, not hung.**
Each hold is one line naming the load, the gem count, the limits and the off
switch, and the run ends with `load gate: held N launch(es) for Ns in total`,
so a slow run is attributable to the machine rather than to the change.
`GRAIL_MAX_LOAD=0` turns the gate off; under CI (`CI=true`) it is off unless
`GRAIL_MAX_LOAD` is set, because CI runners are not shared.
`tests/scripts/run_launch_gate_test.sh` guards its rules and needs no stone.

The gate holds LAUNCHES, not running gems: a module or shard already running
when another worktree starts a suite still shares the CPU with it. So a
TIMEOUT in the gate on a module the change cannot reach is still usually
contention: re-run just that module on its own rather than reading it as a
regression. Running SUnit and the CPython suite concurrently in one worktree
is still fine; under load the gate simply serializes part of it.

### Which classes a shard runs: measured time, refreshed by one command

Shards get whole test classes, longest first, from the per-class times in
`tests/scripts/shard_timings.txt` (`GrailShardPlan`, #1911); a class the file
does not name is costed by its test count, so a new class always runs. Every
shard prints `GRAIL_CLASS_TIME` lines, and CI uploads them, so refreshing the
file is

```bash
scripts/refresh_shard_timings.py            # latest green merge-queue run
scripts/refresh_shard_timings.py <run-id>   # or a given CI run
```

Use CI's numbers, not a local run's (`--local` exists, but the gate's
wall-clock is CI's). The script divides each sample by its runner's speed
and prints the speeds: on 2026-12-18 CI's runners ran from 0.58 to 1.31 of
the typical job, more than any plan's imbalance, so a slow job is usually a
slow runner. Its preview of the new plan is nearly always an even split and
cannot show that a refresh beats the current file: scored on later runs,
refreshes moved the slowest shard a few percent either way. Each shard also prints a
`GRAIL_SHARD_PLAN` line; `run_tests.sh` fails if shards ran different
partitions, or if all of them ran here and did not run the whole suite.

**Some classes run beside the shards, each in a session of its own**
(`PythonTestCase class >> runsInAFreshSession`). Every `CPythonFixtureTestCase`
does: those fixtures build thousands of classes, the VM never reclaims them,
and in a shard each one slowed everything after it. `ValueOrDefByMroTestCase`
took 714s in a CI shard and 20s alone, and in four days (2026-12-15 to 18) 23
such classes took CI's median job from 30 minutes to 45 and its slowest to the
60-minute limit. A
new fixture compared with CPython subclasses `CPythonFixtureTestCase` (three
methods: `fixturePath`, `fixtureModuleName`, `fixtureCheckCount`), and its one
test runs on the session's arm, so CI's text job covers the text arm.
`run_tests.sh` prints their results under `fresh-session classes:` and counts
them in the suite line.

**The plan balances MEMORY too.** A shard is one session with a capped
temporary object memory, and the gem's `AlmostOutOfMemory` notification (at
85% after a mark sweep) fails whichever test is running — a different,
innocent one each time. A time-only plan always gave shard 6 `DjangoTestCase`,
and once #2270/#2271 changed which other classes it got, it ended at 91–94%
and failed six merge-queue runs in two days. So `shard_timings.txt` has an
optional third column: the KB a class adds to what its shard holds live after
a mark sweep. Every shard prints it beside the class's time
(`GRAIL_CLASS_MEM`), and the refresh script averages it over runs. It is
measured in the shard, not with each class run alone, because a class alone
pays in full for imports it shares with its shard: summed, those figures came
to about twice what shards held. Watch the `MEMORY | temp objects, by shard` line against
`MEMORY | planned (shard_timings)`. A shard far above its plan means a class's
figure went stale, and the fix is a refresh, not a bigger cache.

### The limit counts the stone's OWN gems

Whatever the key allows, `reclaimgcgem` and `symbolgem` hold two slots from the
moment the stone starts, so the usable figure is always two below the maximum.
That is what made a Community key so tight: 10 − 2 = **8**, exactly what a full
run wants, so an editor's Jasper/MCP session, an `install.sh`, a stray `topaz`
probe or another worktree's framework deploy each cost a SHARD its login. On a
40-session stone the same arithmetic leaves 38 and the problem does not arise.

On a tight budget the lock is necessary and not sufficient. `run_tests.sh` asks the stone for
its free-slot count immediately before launching shards
(`tests/scripts/checkSessionBudget.gs`) and refuses rather than launching a run
it cannot finish; `GRAIL_ALLOW_TIGHT_SESSIONS=1` overrides, and a run made that
way is explicitly not a gate result. The check costs one session and about a
second, and it is cheap insurance on a generous stone rather than dead weight —
it is what tells you the budget changed.

**The shared page cache is capped by the OS, not by the key.** GemStone
allocates it as a SysV segment, macOS defaults `kern.sysv.shmmax` to 1 GB, and
the segment carries roughly 7% overhead on top of `SHR_PAGE_CACHE_SIZE_KB`. So a
cache at or above 1 GiB makes the stone **fail to start** until that limit is
raised — on this machine by the `shared-memory` LaunchDaemons in
`/Library/LaunchDaemons`, which re-apply at boot. Note also that a bigger cache
is not free speed: raising it from 98 MB to 4 GiB moved the suite 373s → 403s,
because the suite is CPU-bound (8 shards draw 620–760% CPU on 6 performance
cores), not page-cache-bound.

Read the suite line for what it now says. It reports the shards that ANSWERED,
not the ones requested, and an incomplete run says `main suite INCOMPLETE` in
the same breath as its total — because the old line read `sharded: 8 of x8`
whatever happened, and on 2026-09-20 printed `8 of x8: 3408 run, 3408 passed, 0
failed, 0 errors` directly below four `NO RESULT` lines.

### The lock's liveness is the holder's PID

It used to be a pgrep over `topaz.*(runTestsShard|run_one_cpython_module)` plus
a 45-minute age threshold. That is wrong in both directions and the permissive
direction corrupts a run silently:

* `run_tests.sh` matches that pattern only during its SHARD phase. It opens a
  `deployFrameworks` session before the shards and ~14 more sequential topaz
  sessions after them (`cpython-embedded`, `gemdb`, `slot-compaction`,
  `flask-deploy`, …), none of which name `runTestsShard`. Observed live on
  2026-09-20: lock held, `run_tests.sh` alive, pattern matching **zero**
  processes. Full runs have been measured at 4531s, well past the threshold.
* the pattern was GLOBAL, not per-lock, so an unrelated worktree's shards
  vouched for a lock they had nothing to do with.
* conversely, a holder killed one second ago kept its lock for 45 minutes.

`with_stone_lock.sh` now asks whether the PID it already records in
`$LOCK/owner` is alive (confirming the command line, against PID reuse). That
covers every phase, needs no pattern maintenance as phases are added, and
reclaims a dead holder's lock in seconds. `tests/scripts/run_stone_lock_test.sh`
guards it and needs no stone.
