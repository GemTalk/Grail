output pushnew runExitCallbacksBindTest.out
! file tests/scripts/runExitCallbacksBindTest.gs
!
! What a deployed module's body gives to atexit.register() is registered in a
! session that BINDS the module too, where the body does not run (#3853).
!
!   grail_exitcb_dep.py   registers one callback, which reads a global that its
!                         __session_init__ makes, as logging's shutdown() does
!   grail_exitcb_mod.py   imports it, and registers four: with arguments, as a
!                         decorator, a lambda; and one it unregisters again
!
! Session A: write the modules, import them cold, commit.
! Session B: fresh.  Before the import nothing of theirs is registered.  The
!   bind registers them once, the imported module's first, though the session
!   never uses that one; they run in CPython's order; nothing is left to commit.
! Session C: fresh.  Nothing session B did changed the record.  Then cleanup
!   and the verdict.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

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
| out dir write failures |
out := GsFile stdout.
failures := OrderedCollection new.
"SELF-HEAL: a run that stopped before session C leaves its deployment behind."
#('grail_exitcb_mod' 'grail_exitcb_dep') do: [:n |
  importlib ___forgetCanonicalModule___: n.
  importlib removeModule: n].
System commit.
dir := importlib grailDir , '/out/exit_callbacks_bind'.
{ importlib grailDir , '/out' . dir } do: [:each |
  (GsFile existsOnServer: each) == true ifFalse: [GsFile createServerDirectory: each]].
write := [:name :source | | file |
  file := GsFile openWriteOnServer: dir , '/' , name , '.py'.
  file nextPutAll: source.
  file close].
write value: 'grail_exitcb_dep' value: 'import atexit
from _grail_session import SessionDict

__transient__ = ["state"]
state = []


def __session_init__():
    global state
    try:
        state
    except NameError:
        state = []


def dep():
    state.append("run")
    SessionDict("grail_exitcb").setdefault("ran", []).append("dep")


atexit.register(dep)
'.
write value: 'grail_exitcb_mod' value: 'import atexit
import grail_exitcb_dep
from _grail_session import SessionDict

log = SessionDict("grail_exitcb")


def note(name, *args, **kwargs):
    log.setdefault("ran", []).append((name, args, kwargs))


atexit.register(note, "first")


@atexit.register
def second():
    note("second")


def gone():
    note("gone")


atexit.register(gone)
atexit.register(note, "third", 1, k=2)
atexit.unregister(gone)
atexit.register(lambda: note("fourth"))


def later():
    atexit.register(note, "later")
'.
importlib @env1:addSearchRoot: dir.
importlib loadModuleFromPath: dir , '/grail_exitcb_mod.py' name: 'grail_exitcb_mod'.
(((PythonTestCase new) eval: 'import atexit, grail_exitcb_mod as m
m.later()
atexit._run_exitfuncs()
repr([e if e == "dep" else e[0] for e in m.log["ran"]])')
  = '[''later'', ''fourth'', ''third'', ''second'', ''first'', ''dep'']')
  ifFalse: [failures add: 'A: the session that runs the bodies has their callbacks, once'].
UserGlobals at: #'Grail_exitcb_failures' put: failures asArray.
System commitTransaction ifFalse: [self error: 'the deploying commit failed'].
out nextPutAll: 'sessionA: deployed grail_exitcb_mod'; cr.
%
logout

! ===========================================================================
! Session B -- the bind registers them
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
| out failures check answers |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_exitcb_failures').
answers := [:label :source :expected | | actual |
  actual := [(PythonTestCase new) eval: source]
    on: AbstractException do: [:exception | exception return: 'raised ' , exception messageText asString].
  actual = expected ifFalse: [
    failures add: label , ': expected ' , expected , ', got ' , actual printString]].
check := [:label :condition | condition ifFalse: [failures add: label]].
importlib @env1:addSearchRoot: importlib grailDir , '/out/exit_callbacks_bind'.
check value: 'B: a fresh session starts with nothing to commit' value: System needsCommit not.
answers value: 'B: none of the modules'' callbacks before the import'
  value: 'import atexit
repr([e for e in atexit._callbacks() if e[0].__module__.startswith("grail_exitcb")])'
  value: '[]'.
answers value: 'B: the bind registers them, and a second import does not'
  value: 'import atexit, sys, grail_exitcb_mod
import grail_exitcb_mod as m
repr([e[0].__name__ for e in atexit._callbacks() if e[0].__module__.startswith("grail_exitcb")])'
  value: '[''<lambda>'', ''note'', ''second'', ''note'', ''dep'']'.
answers value: 'B: they run in CPython''s order, with their arguments'
  value: 'import atexit, grail_exitcb_mod as m
atexit._run_exitfuncs()
repr(m.log["ran"])'
  value: '[(''fourth'', (), {}), (''third'', (1,), {''k'': 2}), (''second'', (), {}), (''first'', (), {}), ''dep'']'.
answers value: 'B: importing the other module afterwards registers nothing again'
  value: 'import atexit, grail_exitcb_dep
repr(atexit._ncallbacks())'
  value: '0'.
check value: 'B: and nothing is left to commit' value: System needsCommit not.
System abort.
UserGlobals at: #'Grail_exitcb_failures' put: failures asArray.
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
out nextPutAll: 'sessionB: '; print: failures size; nextPutAll: ' failure(s)'; cr.
%
logout

! ===========================================================================
! Session C -- the same again, then cleanup and the verdict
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
| out failures check answers dir |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_exitcb_failures').
answers := [:label :source :expected | | actual |
  actual := [(PythonTestCase new) eval: source]
    on: AbstractException do: [:exception | exception return: 'raised ' , exception messageText asString].
  actual = expected ifFalse: [
    failures add: label , ': expected ' , expected , ', got ' , actual printString]].
check := [:label :condition | condition ifFalse: [failures add: label]].
importlib @env1:addSearchRoot: importlib grailDir , '/out/exit_callbacks_bind'.
check value: 'C: a fresh session starts with nothing to commit' value: System needsCommit not.
answers value: 'C: none of the modules'' callbacks before the import'
  value: 'import atexit
repr([e for e in atexit._callbacks() if e[0].__module__.startswith("grail_exitcb")])'
  value: '[]'.
answers value: 'C: the bind registers them, and a second import does not'
  value: 'import atexit, sys, grail_exitcb_mod
import grail_exitcb_mod as m
repr([e[0].__name__ for e in atexit._callbacks() if e[0].__module__.startswith("grail_exitcb")])'
  value: '[''<lambda>'', ''note'', ''second'', ''note'', ''dep'']'.
answers value: 'C: they run in CPython''s order, with their arguments'
  value: 'import atexit, grail_exitcb_mod as m
atexit._run_exitfuncs()
repr(m.log["ran"])'
  value: '[(''fourth'', (), {}), (''third'', (1,), {''k'': 2}), (''second'', (), {}), (''first'', (), {}), ''dep'']'.
answers value: 'C: importing the other module afterwards registers nothing again'
  value: 'import atexit, grail_exitcb_dep
repr(atexit._ncallbacks())'
  value: '0'.
check value: 'C: and nothing is left to commit' value: System needsCommit not.
System abort.
#('grail_exitcb_mod' 'grail_exitcb_dep') do: [:n |
  importlib ___forgetCanonicalModule___: n.
  importlib removeModule: n].
((UserGlobals at: #'GrailCanonicalExitCallbacks' otherwise: nil)
  ifNil: [false] ifNotNil: [:reg | reg includesKey: 'grail_exitcb_mod'])
    ifTrue: [failures add: 'C: forgetting the module drops its callbacks'].
dir := importlib grailDir , '/out/exit_callbacks_bind'.
#('grail_exitcb_mod' 'grail_exitcb_dep') do: [:n |
  GsFile removeServerFile: dir , '/' , n , '.py'].
UserGlobals removeKey: #'Grail_exitcb_failures' ifAbsent: [].
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
failures isEmpty
  ifTrue: [ExitClientError signal: 'exit callbacks bind: all checks passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'exit callbacks bind had '; print: failures size;
      nextPutAll: ' failure(s) -- see above.'; cr.
    ExitClientError signal: 'exit callbacks bind FAILED!' status: 1].
%
logout
! Reachable only when the run aborted before its verdict: fail loudly.
exit 1
