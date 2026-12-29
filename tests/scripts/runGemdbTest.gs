output pushnew runGemdbTest.out
! file tests/scripts/runGemdbTest.gs
!
! Functional test for the gemdb module (src/python/stdlib/gemdb/ and the
! needs_commit / transaction_conflicts accessors in gemstone.gs) -- the
! public Python persistence API: gemdb.root, gemdb.transaction(),
! gemdb.commit()/abort()/refresh(), and their guard rails.
!
! This cannot be an SUnit test: SUnit runs in a single session and must not
! commit or abort.  Session 1 deploys gemdb (cold import + commit, matching
! how an image ships it), exercises the whole single-session surface, and
! leaves one committed value; session 2 verifies the headline properties a
! FRESH session must have -- import leaves nothing to commit, the committed
! value is there, abort discards an overwrite -- then removes the key and
! commits to leave the repository clean.
!
! The commit-conflict path needs a second concurrent session and lives in
! tests/scripts/run_gemdb_conflict_test.sh (RPC, like the concurrent-import
! test).
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session 1 -- deploy gemdb, exercise the single-session surface.
! ===========================================================================
login
run
| dir |
"Ask importlib for the checkout root instead of guessing one: grailDir honours
an explicit ``grailDir:'' and otherwise resolves lazily, preferring a candidate
that really holds src/python/stdlib.  Export the resolved value to GRAIL_DIR --
the Python half reads os.environ there -- only when it is unset or disagrees."
dir := importlib grailDir.
dir ifNotNil: [
  (System gemEnvironmentVariable: 'GRAIL_DIR') = dir ifFalse: [
    System gemEnvironmentVariable: 'GRAIL_DIR' put: dir]]
%
level 0
run
| out evalPython failures check r passed |
out := GsFile stdout.
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].

"THE INSTALL CONTRACT, and it has to be checked FIRST.  ./install.sh deploys
gemdb (scripts/deployGemdb.gs) as its last step, so a fresh session's very
first ``import gemdb'' must be a warm bind that leaves NOTHING to commit --
that is what lets ``with gemdb.transaction():'' be a program's first
statement.  Measured: 14 committed objects modified when gemdb is undeployed,
0 when it is deployed.

This must precede the deploy below, which commits gemdb itself: with the
deploy first, the check asks whether THIS SCRIPT deployed gemdb and always
passes.  It did exactly that until 2026-09, which is why removing gemdb from
deployFrameworks.gs did not, on its own, make the suite notice a broken
install -- verified by undeploying gemdb and watching this script still pass.

Note the self-heal: if this check fails, the deploy below still commits gemdb,
so the REST of the script tests what it is meant to and a later run passes.
The signal is this one check on a freshly installed image -- which is what CI
runs -- not the run after it."
System abortTransaction.
evalPython value: 'import gemdb'.
check value: 'install.sh deployed gemdb (a fresh import leaves the session clean)'
  value: System needsCommit not.

"Deploy: cold import + commit, the way an image ships gemdb.  On a rerun
this warm-binds and the commit is a no-op."
evalPython value: 'import gemdb'.
(System commitTransaction) ifFalse: [^ self error: 'gemdb deploy commit failed'].
check value: 'deployed import leaves session clean' value: System needsCommit not.

"root reads are empty-safe and leave nothing to commit."
r := evalPython value: '
import gemdb
str("gemdb_test_nope" in gemdb.root) + ":" + str(gemdb.root.get("gemdb_test_nope", 42))'.
check value: 'root reads are empty-safe' value: r = 'False:42'.
check value: 'root reads do not dirty the session' value: System needsCommit not.

"transaction block: write through root, committed on exit."
evalPython value: '
import gemdb
with gemdb.transaction():
    gemdb.root["gemdb_test"] = {"n": 1}
'.
check value: 'block exit committed' value: System needsCommit not.
check value: 'block write visible'
  value: (evalPython value: '
import gemdb
gemdb.root["gemdb_test"]["n"]
') = 1.

"an exception inside the block aborts and propagates."
r := evalPython value: '
import gemdb
try:
    with gemdb.transaction():
        gemdb.root["gemdb_test"]["n"] = 99
        raise RuntimeError("boom")
except RuntimeError:
    pass
gemdb.root["gemdb_test"]["n"]
'.
check value: 'exception aborted the block' value: r = 1.

"a dirty session refuses the block and keeps the pending change."
r := evalPython value: '
import gemdb
gemdb.root["gemdb_test"]["n"] = 7
try:
    with gemdb.transaction():
        pass
    r = "no error"
except gemdb.PendingChangesError:
    r = "raised"
r + ":" + str(gemdb.root["gemdb_test"]["n"])
'.
check value: 'dirty entry refused, pending change kept' value: r = 'raised:7'.

"refresh() refuses while dirty; abort() discards; refresh() then works."
r := evalPython value: '
import gemdb
try:
    gemdb.refresh()
    r = "no error"
except gemdb.PendingChangesError:
    r = "refused"
gemdb.abort()
gemdb.refresh()
r + ":" + str(gemdb.root["gemdb_test"]["n"])
'.
check value: 'refresh refuses dirt; abort restores committed state' value: r = 'refused:1'.

"blocks do not nest."
r := evalPython value: '
import gemdb
try:
    with gemdb.transaction():
        with gemdb.transaction():
            pass
    r = "no error"
except gemdb.GemDBError:
    r = "refused"
r'.
check value: 'nested block refused' value: r = 'refused'.

"explicit commit()/abort() inside a block are refused; the failed block
aborts and leaves the session clean."
r := evalPython value: '
import gemdb
try:
    with gemdb.transaction():
        gemdb.commit()
    r = "no error"
except gemdb.GemDBError:
    r = "refused"
r'.
check value: 'explicit commit inside block refused' value: r = 'refused'.
check value: 'refused block left session clean' value: System needsCommit not.

"decorator form: the function is one committed transaction."
r := evalPython value: '
import gemdb
@gemdb.transaction
def bump():
    gemdb.root["gemdb_test"]["n"] += 1
    return gemdb.root["gemdb_test"]["n"]
bump()'.
check value: 'decorator ran and committed' value: (r = 2 and: [System needsCommit not]).

"retries= is decorator-only."
r := evalPython value: '
import gemdb
try:
    with gemdb.transaction(retries=3):
        pass
    r = "no error"
except TypeError:
    r = "refused"
r'.
check value: 'with-form retries refused' value: r = 'refused'.

"the admin and sessions submodules: real answers, and READS that leave
nothing to commit (the same hygiene contract as root reads).  The
destructive admin operations are not run here -- backup and
mark-for-collection on the suite's stone would take minutes -- but
their guard rails are cheap to assert."
r := evalPython value: '
import gemdb
s = gemdb.sessions.current()
str(s["user"]) + ":" + str(s["current"]) + ":" + str(len(gemdb.sessions.all()) >= 1)'.
"Compare against the session's ACTUAL user rather than the literal
'DataCurator'.  What this asserts is that sessions.current() reports the user
we are logged in as -- and hardcoding one name asserted something else: that
the suite is being run as DataCurator.  That holds in the main checkout and in
CI, and fails in every parallel worktree, which log in as Claude0..Claude3 (see
CLAUDE.md -- one worktree = one GemStone user, so several agents can share a
stone).  So `run_tests.sh` exited 1 in any worktree, with a message naming
sessions.current() rather than the login, which points at gemdb rather than at
the test's own assumption.

Reading the expectation from System keeps the check meaningful -- a
sessions.current() that reported the WRONG user still fails -- while making it
true of whoever runs it."
check value: 'sessions.current()/all() answer'
	value: r = (System myUserProfile userId , ':True:True').
"A session that logs out between all()'s listing and its description
(#3184).  The kernel describes a serial nobody is logged in as with a nil
UserProfile rather than raising, and serial 0 never is one, so it stands
in for the session that left: describe_session refuses it with KeyError,
and the listing leaves it out and keeps the rest."
r := evalPython value: '
import gemdb, gemstone
try:
    gemstone.describe_session(0)
    r = "described"
except KeyError:
    r = "KeyError"
me = gemstone.session_serial
found = gemdb.sessions._describe([0, me])
r + ":" + str([s["session_id"] for s in found] == [me])'.
check value: 'a logged-out session is a KeyError, and all() leaves it out'
	value: r = 'KeyError:True'.
r := evalPython value: '
import gemdb.sessions
z = gemdb.admin.size()
str(z["bytes"] > 0) + ":" + str(0 <= z["free_bytes"] < z["bytes"])'.
check value: 'admin.size() answers (and dotted import works)' value: r = 'True:True'.
check value: 'admin/sessions reads do not dirty the session' value: System needsCommit not.
r := evalPython value: '
import gemdb
try:
    gemdb.admin.backup("/nonexistent-gemdb-test-dir/b.gz")
    r = "no error"
except OSError:
    r = "oserror"
r'.
check value: 'backup kernel failure raises OSError' value: r = 'oserror'.
r := evalPython value: '
import gemdb
gemdb.root["gemdb_test"]["n"] = 8
try:
    gemdb.admin.backup("/tmp/never-written-by-gemdb-test.gz")
    r = "no error"
except gemdb.PendingChangesError:
    r = "refused"
gemdb.abort()
r'.
check value: 'backup refuses a dirty session' value: r = 'refused'.

"explicit commit() persists; leave n = 5 for session 2."
evalPython value: '
import gemdb
gemdb.root["gemdb_test"]["n"] = 5
gemdb.commit()
'.
check value: 'explicit commit persisted'
  value: (evalPython value: '
import gemdb
gemdb.root["gemdb_test"]["n"]
') = 5.

"A COMMIT GEMSTONE REFUSES IS A PYTHON EXCEPTION (docs/App_Namespaces_Design.md
§6.2).  A generator reaches a Semaphore, which is instancesNonPersistent, so the
kernel refuses the commit with TransactionError 2407 -- and that Smalltalk error
used to tear through gemdb.commit() uncaught, ending this statement.  Now it is
gemdb.SessionStateError (a TypeError too).

Taking the generator out does not make the transaction committable; only an
abort restores commits.  HOW the second commit fails depends on the kernel:
* up to the 4.0.0.a10 built 2026-12-11 (so a8, the floor), the refusal came
  partway through the flush, and any commit before an abort is a GemDBError
  (2403/2424);
* the a10 built 2026-12-14 refuses before it flushes (GemStone bug 52136), and a
  session may fix the reference and retry.  That works when the reference to the
  non-persistable object itself is cleared, but not when the new object HOLDING
  it is dropped, as a generator holds its Semaphore: the dropped object is still
  in the commit, which is refused again with 2407, a SessionStateError.
A kernel that finishes 52136 would commit the retry, so that answer is accepted
too.  Both a10 builds have one version string, so the test cannot pick the answer
by kernel; it holds each to its consequence instead: ``kept'', stored beside the
generator, is in the repository exactly when the retry committed."
r := evalPython value: '
import gemdb
gemdb.root["gemdb_test"]["kept"] = 1
gemdb.root["gemdb_test"]["gen"] = (x for x in ())
try:
    gemdb.commit()
    r = "committed"
except gemdb.SessionStateError as e:
    r = "refused:" + str(isinstance(e, TypeError)) + ":" + str(e.aborted)
    p = e.path
    m = str(e)
del gemdb.root["gemdb_test"]["gen"]
try:
    gemdb.commit()
    r2 = "committed"
except gemdb.SessionStateError:
    r2 = "sessionstate"
except gemdb.GemDBError:
    r2 = "needs-abort"
gemdb.abort()
kept = "kept" in gemdb.root["gemdb_test"]
if kept:
    del gemdb.root["gemdb_test"]["kept"]
gemdb.root["gemdb_test"]["n"] = 5
gemdb.commit()
r + "/" + r2 + ":" + str(kept) + "/" + str("gen" in gemdb.root["gemdb_test"]) + "/" + p + "/" + str("(a generator) holds a Semaphore" in m)
'.
"When the refusal names no path, print what the search saw: the miss has
happened only inside full run_tests.sh runs, never alone, so the log of the
run it happens in is the only evidence (importlib >> ___grailRefusalPathTo___:)."
(r includesString: 'gemdb.root') ifFalse: [
  out nextPutAll: 'REFUSAL TRACE (no path found) r=', r printString; cr.
  (SessionTemps current at: #GrailRefusalTrace otherwise: #()) do: [:l |
    out nextPutAll: 'REFUSAL TRACE ', l; cr]].
"The answer on a failure: a kernel that changes this again shows in the log."
passed := #( 'needs-abort:False' 'sessionstate:False' 'committed:True' ) anySatisfy: [:second |
  r at: 1 equals: 'refused:True:False/' , second , '/False/'].
passed ifFalse: [out nextPutAll: 'REFUSED COMMIT r=', r printString; cr].
check value: 'explicit commit of a generator: SessionStateError, then abort, then commits'
  value: passed.
check value: 'the refusal names where the generator is held, in Python terms'
  value: (r endsWith: '/gemdb.root[''gemdb_test''][''gen'']/True').

"A C EXTENSION'S OBJECT IS NEVER COMMITTED either.  Its proxy holds a pointer
into this gem's process, which a later session would read as garbage, and the
shim can release the C object only while the proxy is temporary
(docs/Shim_Memory.md), so ShimForeignObject is instancesNonPersistent.  It
used to commit silently.  _grail_demo stands in for numpy; without the built
module the check is skipped."
r := evalPython value: '
import gemdb
try:
    import _grail_demo
except ImportError:
    _grail_demo = None
if _grail_demo is None:
    r = "skipped"
else:
    gemdb.root["gemdb_test"]["px"] = _grail_demo.Buf()
    try:
        gemdb.commit()
        r = "committed"
    except gemdb.SessionStateError as e:
        r = "refused:" + e.path
    gemdb.abort()
    r = r + "/" + str("px" in gemdb.root["gemdb_test"])
r
'.
r = 'skipped' ifTrue: [out nextPutAll: 'SKIP  C extension commit check: lib/_grail_demo.so not built'; cr].
check value: 'a C extension object is refused at commit, and named; abort drops it'
  value: (r = 'skipped' or: [r = 'refused:gemdb.root[''gemdb_test''][''px'']/False']).
check value: 'refused commit recovered: session clean' value: System needsCommit not.

"The block form aborts the refused transaction itself, and the retrying
decorator does not replay a refusal (it is not a conflict)."
r := evalPython value: '
import gemdb
try:
    with gemdb.transaction():
        gemdb.root["gemdb_test"]["gen"] = (x for x in ())
    r = "committed"
except gemdb.SessionStateError as e:
    r = "refused:" + str(e.aborted)
calls = []
@gemdb.transaction(retries=2)
def store():
    calls.append(1)
    gemdb.root["gemdb_test"]["gen"] = (x for x in ())
try:
    store()
except gemdb.SessionStateError:
    pass
with gemdb.transaction():
    gemdb.root["gemdb_test"]["m"] = 1
del gemdb.root["gemdb_test"]["m"]
gemdb.commit()
r + "/" + str(len(calls)) + "/" + str("gen" in gemdb.root["gemdb_test"])
'.
check value: 'block refusal aborts; decorator does not retry it; next block commits'
  value: r = 'refused:True/1/False'.

"The path follows a list index and an instance attribute (an indexed slot,
named by the class's layout), and is found inside the block before it aborts."
r := evalPython value: '
import gemdb
class Worker:
    def __init__(self):
        self.name = "w"
        self.task = (x for x in range(3))
try:
    with gemdb.transaction():
        gemdb.root["gemdb_test"]["workers"] = [None, Worker()]
    r = "committed"
except gemdb.SessionStateError as e:
    r = str(e.path)
r
'.
check value: 'refusal path through a list index and an attribute'
  value: r = 'gemdb.root[''gemdb_test''][''workers''][1].task'.
check value: 'refusal path search left the session clean' value: System needsCommit not.

"deploy_check walks into a COMMITTED object this transaction wrote: a new
socket stored in a deployed module's already-committed dict.  The old walk
followed only uncommitted references and missed it (its documented v1
limitation).  A fixture of our own, deployed and then forgotten, as the
first-read fixture below is."
[| tmpDir path file |
  tmpDir := importlib grailTmpDir.
  path := tmpDir , '/grail_written_walk_fixture.py'.
  (GsFile existsOnServer: path) == true ifTrue: [GsFile removeServerFile: path].
  file := GsFile open: path mode: 'wb' onClient: false.
  file nextPutAll: 'conns = {}
'; close.
  "SELF-HEAL: a run that died before its cleanup left the fixture deployed."
  importlib ___forgetCanonicalModule___: 'grail_written_walk_fixture'.
  System commit.
  [evalPython value: 'import sys
if "' , tmpDir , '" not in sys.path:
    sys.path.append("' , tmpDir , '")
import grail_written_walk_fixture'.
    System commit.
    r := evalPython value: '
import gemstone, socket
import grail_written_walk_fixture as m
m.conns["primary"] = socket.socket()
" | ".join(gemstone.deploy_check("grail_written_walk_fixture"))
'.
    check value: 'deploy_check finds a new socket inside a committed, written dict'
      value: (r includesString: 'grail_written_walk_fixture.conns[''primary''] (a socket) -> GsSocket')
  ] ensure: [
    System abortTransaction.
    importlib ___forgetCanonicalModule___: 'grail_written_walk_fixture'.
    System commit.
    GsFile removeServerFile: path]] value.
check value: 'block refusal left session clean' value: System needsCommit not.

"gemstone's commit and continuation FUNCTIONS read as functions through an
alias.  An attribute read of a unary native-module method PERFORMS it unless the
method is in a function category, and only the literal gemstone.f() is a direct
send -- so ___tryCommit___ read through an alias used to COMMIT at the read
(and then call the Boolean), and ___captureContinuation___ to capture one."
r := evalPython value: '
import gemdb
import gemstone as g
gemdb.root["gemdb_test"]["pending"] = 1
reads = [g.___tryCommit___, g.___commitOrRefusal___, g.___captureContinuation___]
r = str(all(callable(f) for f in reads)) + ":" + str(gemdb.needs_commit())
gemdb.abort()
r
'.
check value: 'commit/continuation functions read through an alias: callable, nothing committed'
  value: r = 'True:True'.
check value: 'alias reads: the pending write was aborted, not committed'
  value: (evalPython value: '
import gemdb
"pending" in gemdb.root["gemdb_test"]
') = false.

"READING A FUNCTION OF A DEPLOYED MODULE IS NOT A WRITE (issue #851).  The
first attribute read of a module function used to cache its BoundMethod in the
module instance's dynamic-instVar slot -- and a deployed module instance is
COMMITTED and shared, so a pure call dirtied a clean session (a following
``with gemdb.transaction():'' refused), and two sessions making the same first
call conflicted Write-Write on the module, wedging the loser's commits.

A fixture of our own, deployed here, because gemdb's own functions cannot show
it: its module body warm-reads them during the deploy, so their slots are
already filled.  Each probe starts from a clean commit so it is attributed to
the one read that made it.  Every arity shape is its own branch of the
attribute-load chain: the defaulted def (``_name:kw:''), the 0-arg unary def,
fixed 1..6-arg, and the bare-name path (module >> ___globalAt___:otherwise:)
for a 1-arg and a >3-arg sibling read as a value.

A METHOD's read of a function of its module is compiled code of its own --
``f(x)'' inside a method reads f, then calls it -- and it minted the handle and
stored it in the slot itself, past this guard (#3538).  So a method's call, a
method's read of a function as a value, and a class built at run time (its
body's read and its method's call) are probes too."
[| tmpDir path file m slotsEmpty probe |
  tmpDir := importlib grailTmpDir.
  path := tmpDir , '/grail_first_read_fixture.py'.
  (GsFile existsOnServer: path) == true ifTrue: [GsFile removeServerFile: path].
  file := GsFile open: path mode: 'wb' onClient: false.
  file nextPutAll: 'def score(d):
    return sum(v * 2 for v in d.values())

def pair(a, b):
    return a + b

def opt(x=3):
    return x * 2

def zero():
    return 42

def helper(x):
    return x + 1

def four(a, b, c, d):
    return a + b + c + d

def uses_values():
    f = helper
    g = four
    return f(1) + g(1, 2, 3, 4)

def method_helper(x):
    return x * 3

def method_value():
    return 7

class Calls:
    def call(self, x):
        return method_helper(x)

    def value(self):
        f = method_value
        return f()

def runtime_helper(x):
    return x + 10

def runtime_value():
    return 5

def make_runtime_class():
    class R:
        v = runtime_value
        def call(self):
            return runtime_helper(1)
    return R().call() + R.v()
'; close.
  "SELF-HEAL: a run that died before its cleanup left the fixture deployed."
  importlib ___forgetCanonicalModule___: 'grail_first_read_fixture'.
  System commit.
  [evalPython value: 'import sys
sys.path.append("' , tmpDir , '")
import grail_first_read_fixture'.
    System commit.
    m := importlib @env1:lookupModule: 'grail_first_read_fixture'.
    check value: 'first-read fixture deployed (committed module instance)'
      value: (m notNil and: [m isCommitted and: [System needsCommit not]]).
    probe := [:label :src |
      System commit.
      evalPython value: 'import grail_first_read_fixture as m
' , src.
      check value: 'first read of a deployed function is not a write: ' , label
        value: System needsCommit not].
    probe value: '1-arg m.score(d)' value: 'm.score({"a": 1, "b": 2})'.
    probe value: '2-arg m.pair(a, b)' value: 'm.pair(1, 2)'.
    probe value: 'defaulted m.opt()' value: 'm.opt()'.
    probe value: '0-arg m.zero()' value: 'm.zero()'.
    probe value: 'bare-name sibling reads' value: 'm.uses_values()'.
    probe value: 'a method''s call f(x)' value: 'm.Calls().call(2)'.
    probe value: 'a method''s read of a function as a value' value: 'm.Calls().value()'.
    probe value: 'a class built at run time: its body''s read and its method''s call'
      value: 'm.make_runtime_class()'.
    check value: 'the method probes answer what they compute'
      value: (evalPython value: 'import grail_first_read_fixture as m
str([m.Calls().call(2), m.Calls().value(), m.make_runtime_class()])') = '[6, 7, 16]'.
    slotsEmpty := #(#score #pair #opt #zero #helper #four
        #method_helper #method_value #runtime_helper #runtime_value) allSatisfy: [:s |
      (m @env0:dynamicInstVarAt: s) isNil].
    check value: 'reads leave the module''s own slots empty (only assignments fill them)'
      value: slotsEmpty.
    check value: 'a module function keeps its identity (m.score is m.score)'
      value: (evalPython value: 'import grail_first_read_fixture as m
m.score is m.score and m.four is m.four') == true.
  ] ensure: [
    System abortTransaction.
    importlib ___forgetCanonicalModule___: 'grail_first_read_fixture'.
    System commit]] value.

out cr.
failures isEmpty ifFalse: [
  out nextPutAll: 'gemdb session-1 checks FAILED:'; cr.
  failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr].
  ExitClientError signal: 'gemdb test failed!' status: 1].
out nextPutAll: 'gemdb session 1: all checks passed.'; cr.
%
logout

! ===========================================================================
! Session 2 -- what a fresh session must see; clean up.
! ===========================================================================
login
run
| dir |
"Ask importlib for the checkout root instead of guessing one: grailDir honours
an explicit ``grailDir:'' and otherwise resolves lazily, preferring a candidate
that really holds src/python/stdlib.  Export the resolved value to GRAIL_DIR --
the Python half reads os.environ there -- only when it is unset or disagrees."
dir := importlib grailDir.
dir ifNotNil: [
  (System gemEnvironmentVariable: 'GRAIL_DIR') = dir ifFalse: [
    System gemEnvironmentVariable: 'GRAIL_DIR' put: dir]]
%
level 0
run
| out evalPython failures check r |
out := GsFile stdout.
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].

"Run inside ensure: so the committed key is removed in every case."
[
  "The headline property: importing gemdb in a fresh session leaves
  nothing to commit, so the first transaction block just works."
  evalPython value: 'import gemdb'.
  check value: 'fresh session: import leaves nothing to commit'
    value: System needsCommit not.

  check value: 'fresh session sees the committed value'
    value: (evalPython value: '
import gemdb
gemdb.root["gemdb_test"]["n"]
') = 5.

  "First block of the session works immediately."
  evalPython value: '
import gemdb
with gemdb.transaction():
    gemdb.root["gemdb_test"]["n"] = 6
'.
  check value: 'first block of a fresh session commits'
    value: (System needsCommit not and:
      [(evalPython value: '
import gemdb
gemdb.root["gemdb_test"]["n"]
') = 6]).

  "abort() discards an uncommitted overwrite."
  evalPython value: '
import gemdb
gemdb.root["gemdb_test"]["n"] = 9
'.
  r := evalPython value: '
import gemdb
gemdb.abort()
gemdb.root["gemdb_test"]["n"]
'.
  check value: 'abort discarded the uncommitted overwrite' value: r = 6.
] ensure: [
  evalPython value: '
import gemdb
gemdb.root.pop("gemdb_test", None)
'.
  System commit
].

out cr.
failures isEmpty
  ifTrue: [
    out nextPutAll: 'gemdb test: all checks passed.'; cr.
    ExitClientError signal: 'gemdb test passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'gemdb test FAILED:'; cr.
    failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr].
    ExitClientError signal: 'gemdb test failed!' status: 1].
%
logout
! Reachable only when the run aborted before its ExitClientError status
! report -- fail loudly instead of exit 0.
exit 1
