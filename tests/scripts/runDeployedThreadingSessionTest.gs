output pushnew runDeployedThreadingSessionTest.out
! file tests/scripts/runDeployedThreadingSessionTest.gs
!
! A deployed threading knows each session's main thread, and keeps each
! session's threads to itself.
!
! threading's module body ran once, in the session that deployed it, and kept
! that session's main-thread identifier: in every later session
! threading.main_thread().ident matched no get_ident(), so signal.raise_signal
! refused to run a handler, saying the caller was not the main thread.  Its
! thread registries were plain module-level dicts, which on a deployed module
! are database state: a commit made while a thread ran stored that Thread, and
! every later session listed it as alive.  run_tests.sh's own deployment left
! threading out (scripts/deployFrameworks.gs, until #2938), so the suite never
! saw either.
!
! Session A: deploy threading, keep this session's identifier, and commit
!   while a thread is running.  Abort after the thread ends, as a session that
!   does not commit again would leave it.
! Session B: fresh.  The main thread is this session's, raise_signal delivers,
!   a thread sees the main thread's identifier, and A's thread is not listed.
! Session C: cleanup, report the verdict.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session A -- deploy threading, commit while a thread runs
! ===========================================================================
login
run
| dir |
dir := importlib grailDir.
dir ifNotNil: [
  (System gemEnvironmentVariable: 'GRAIL_DIR') = dir ifFalse: [
    System gemEnvironmentVariable: 'GRAIL_DIR' put: dir]]
%
level 0
run
| out failures |
out := GsFile stdout.
failures := OrderedCollection new.
UserGlobals at: #'Grail_deployedThreading_snap' put: importlib ___canonicalRegistrySnapshot___.
(PythonTestCase new) eval: 'import threading, signal, gemdb'.
System commit.
(importlib ___canonicalModules___ includesKey: 'threading')
  ifFalse: [failures add: 'A: threading is deployed'].
UserGlobals at: #'Grail_deployedThreading_identA'
  put: ((PythonTestCase new) eval: 'import threading
threading.get_ident()').
UserGlobals at: #'Grail_deployedThreading_failures' put: failures asArray.
System commit.
(((PythonTestCase new) eval: 'import threading, gemdb
ev = threading.Event()
t = threading.Thread(target=ev.wait, name="committed-while-running")
t.start()
gemdb.commit()
ev.set()
t.join()
True') == true)
  ifFalse: [out nextPutAll: 'FAIL A: a thread runs across a commit'; cr.
    failures add: 'A: a thread runs across a commit'.
    UserGlobals at: #'Grail_deployedThreading_failures' put: failures asArray.
    System commit].
System abort.
out nextPutAll: 'sessionA: deployed threading, committed while a thread ran'; cr.
%
logout

! ===========================================================================
! Session B -- a fresh session's threading
! ===========================================================================
login
run
| dir |
dir := importlib grailDir.
dir ifNotNil: [
  (System gemEnvironmentVariable: 'GRAIL_DIR') = dir ifFalse: [
    System gemEnvironmentVariable: 'GRAIL_DIR' put: dir]]
%
level 0
run
| out failures check |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_deployedThreading_failures').
check := [:label :condition | condition ifFalse: [failures add: label]].
[
  check value: 'B: threading is still deployed, so its body does not run here'
    value: (importlib ___canonicalModules___ includesKey: 'threading').
  check value: 'B: this session''s main thread is not session A''s'
    value: ((PythonTestCase new) eval: 'import threading
threading.get_ident()') ~= (UserGlobals at: #'Grail_deployedThreading_identA').
  check value: 'B: main_thread().ident is get_ident() on the main thread'
    value: ((PythonTestCase new) eval: 'import threading
threading.main_thread().ident == threading.get_ident()') == true.
  check value: 'B: current_thread() is the main thread'
    value: ((PythonTestCase new) eval: 'import threading
threading.current_thread() is threading.main_thread()') == true.
  check value: 'B: only the main thread is alive, not the thread A committed'
    value: ((PythonTestCase new) eval: 'import threading
threading.active_count() == 1 and threading.enumerate() == [threading.main_thread()]') == true.
  check value: 'B: a thread sees the main thread''s identifier, and is not it'
    value: ((PythonTestCase new) eval: 'import threading
main = threading.get_ident()
seen = []
def worker():
    seen.append((threading.main_thread().ident == main,
                 threading.get_ident() != main,
                 threading.current_thread() is not threading.main_thread(),
                 threading.active_count()))
t = threading.Thread(target=worker)
t.start()
t.join()
seen == [(True, True, True, 2)]') == true.
  check value: 'B: raise_signal runs the handler on the main thread'
    value: ((PythonTestCase new) eval: 'import signal
got = []
old = signal.signal(signal.SIGUSR1, lambda n, f: got.append(n))
try:
    signal.raise_signal(signal.SIGUSR1)
finally:
    signal.signal(signal.SIGUSR1, old)
got == [signal.SIGUSR1]') == true.
] on: AbstractException do: [:exception |
  failures add: 'B: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 160)).
  exception return: nil].
System abort.
UserGlobals at: #'Grail_deployedThreading_failures' put: failures asArray.
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
out nextPutAll: 'sessionB: '; print: failures size; nextPutAll: ' failure(s)'; cr.
%
logout

! ===========================================================================
! Session C -- cleanup (always), then the verdict
! ===========================================================================
login
run
| out failures |
out := GsFile stdout.
failures := UserGlobals at: #'Grail_deployedThreading_failures' ifAbsent: [#('C: no verdict recorded')].
System abort.
importlib ___canonicalRegistryRestore___:
  (UserGlobals at: #'Grail_deployedThreading_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
#(#'Grail_deployedThreading_snap' #'Grail_deployedThreading_identA' #'Grail_deployedThreading_failures')
  do: [:key | UserGlobals removeKey: key ifAbsent: []].
System commit.
failures isEmpty
  ifTrue: [ExitClientError signal: 'deployed threading session: all checks passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'deployed threading session had '; print: failures size;
      nextPutAll: ' failure(s) -- see above.'; cr.
    ExitClientError signal: 'deployed threading session FAILED!' status: 1].
%
logout
