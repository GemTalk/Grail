output pushnew runSignalHandlersSessionTest.out
! file tests/scripts/runSignalHandlersSessionTest.gs
!
! A signal handler belongs to the session that set it.
!
! _signal is deployed: its module body ran once, in the session that deployed
! it, and its handler table was a plain module-level dict, which on a deployed
! module is database state.  A handler set with signal.signal() before a
! commit was what every later session's signal.getsignal() answered, and what
! its raise_signal() ran -- a function from another session.  CPython's table
! belongs to the process; a fresh one starts with default_int_handler for
! SIGINT and SIG_DFL for everything else.
!
! Session A: deploy signal, set three handlers, and commit.
! Session B: fresh.  Every handler is the one CPython starts with, and one set
!   here reads back here.
! Session C: cleanup, report the verdict.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session A -- deploy signal, set handlers, commit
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
UserGlobals at: #'Grail_signalHandlers_snap' put: importlib ___canonicalRegistrySnapshot___.
(PythonTestCase new) eval: 'import signal, _signal'.
System commit.
(importlib ___canonicalModules___ includesKey: '_signal')
  ifFalse: [failures add: 'A: _signal is deployed'].
(((PythonTestCase new) eval: 'import signal
def committed_handler(signum, frame):
    pass
signal.signal(signal.SIGUSR2, committed_handler)
signal.signal(signal.SIGHUP, signal.SIG_IGN)
signal.signal(signal.SIGINT, signal.SIG_DFL)
(signal.getsignal(signal.SIGUSR2) is committed_handler
 and signal.getsignal(signal.SIGHUP) == signal.SIG_IGN
 and signal.getsignal(signal.SIGINT) == signal.SIG_DFL)') == true)
  ifFalse: [failures add: 'A: getsignal answers the handlers this session set'].
UserGlobals at: #'Grail_signalHandlers_failures' put: failures asArray.
System commit.
out nextPutAll: 'sessionA: deployed signal, committed three handlers'; cr.
%
logout

! ===========================================================================
! Session B -- a fresh session's handlers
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
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_signalHandlers_failures').
check := [:label :condition | condition ifFalse: [failures add: label]].
[
  check value: 'B: _signal is still deployed, so its body does not run here'
    value: (importlib ___canonicalModules___ includesKey: '_signal').
  check value: 'B: SIGUSR2 has SIG_DFL, not the function session A set'
    value: ((PythonTestCase new) eval: 'import signal
signal.getsignal(signal.SIGUSR2) == signal.SIG_DFL') == true.
  check value: 'B: SIGHUP has SIG_DFL, not the SIG_IGN session A set'
    value: ((PythonTestCase new) eval: 'import signal
signal.getsignal(signal.SIGHUP) == signal.SIG_DFL') == true.
  "_signal's own default_int_handler, which is signal's under CPython: in a
   fresh session signal's star-imported copy is a different object."
  check value: 'B: SIGINT has default_int_handler, as CPython starts'
    value: ((PythonTestCase new) eval: 'import signal, _signal
signal.getsignal(signal.SIGINT) is _signal.default_int_handler') == true.
  check value: 'B: signal() answers the startup handlers as the ones it replaces'
    value: ((PythonTestCase new) eval: 'import signal, _signal
def h(signum, frame):
    pass
olds = (signal.signal(signal.SIGINT, h), signal.signal(signal.SIGUSR2, h))
here = (signal.getsignal(signal.SIGINT) is h, signal.getsignal(signal.SIGUSR2) is h)
signal.signal(signal.SIGINT, olds[0])
signal.signal(signal.SIGUSR2, olds[1])
(olds[0] is _signal.default_int_handler and olds[1] == signal.SIG_DFL
 and here == (True, True))') == true.
  check value: 'B: raise_signal(SIGHUP) is refused, as SIG_DFL ends the process'
    value: ((PythonTestCase new) eval: 'import signal
try:
    signal.raise_signal(signal.SIGHUP)
    answer = "ran"
except NotImplementedError:
    answer = "refused"
answer == "refused"') == true.
] on: AbstractException do: [:exception |
  failures add: 'B: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 160)).
  exception return: nil].
System abort.
UserGlobals at: #'Grail_signalHandlers_failures' put: failures asArray.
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
| dir |
dir := importlib grailDir.
dir ifNotNil: [
  (System gemEnvironmentVariable: 'GRAIL_DIR') = dir ifFalse: [
    System gemEnvironmentVariable: 'GRAIL_DIR' put: dir]]
%
run
| out failures |
out := GsFile stdout.
failures := UserGlobals at: #'Grail_signalHandlers_failures' ifAbsent: [#('C: no verdict recorded')].
System abort.
"Put back the startup handlers, in case session A's were committed."
[(PythonTestCase new) eval: 'import signal, _signal
signal.signal(signal.SIGUSR2, signal.SIG_DFL)
signal.signal(signal.SIGHUP, signal.SIG_DFL)
signal.signal(signal.SIGINT, _signal.default_int_handler)
None'] on: AbstractException do: [:exception | exception return: nil].
importlib ___canonicalRegistryRestore___:
  (UserGlobals at: #'Grail_signalHandlers_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
#(#'Grail_signalHandlers_snap' #'Grail_signalHandlers_failures')
  do: [:key | UserGlobals removeKey: key ifAbsent: []].
System commit.
failures isEmpty
  ifTrue: [ExitClientError signal: 'signal handlers session: all checks passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'signal handlers session had '; print: failures size;
      nextPutAll: ' failure(s) -- see above.'; cr.
    ExitClientError signal: 'signal handlers session FAILED!' status: 1].
%
logout
