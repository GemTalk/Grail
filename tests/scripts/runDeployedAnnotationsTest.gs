output pushnew runDeployedAnnotationsTest.out
! file tests/scripts/runDeployedAnnotationsTest.gs
!
! A deployed module's functions answer one __annotations__ dict per session,
! and reading or changing it writes nothing the session could commit (#2922).
!
! CPython computes a function's __annotations__ on the first read and keeps it
! on the function.  A function a deployed module committed must not be written
! by a read (#851), so Grail keeps the dict in the session: the same dict on
! every read there, a key added to it still there on the next read, and a
! later session starting from the compiled annotations again.  The module is
! under ``from __future__ import annotations'', so its namespace must also have
! no ``__annotate__'' key (#2923) when it is bound warm.
!
! Session A: write the module, import it cold, read and change the dicts, commit.
! Session B: fresh.  Bind warm; the same checks; nothing to commit after.
! Session C: fresh again.  B's change is not there; nothing to commit after.
! Session D: forget the module, clean up, report.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session A -- write the module, import it cold, read, commit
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
| out dir file mod failures checks answer |
out := GsFile stdout.
failures := OrderedCollection new.
"SELF-HEAL: a run that stopped before session D leaves its deployment behind."
importlib ___forgetCanonicalModule___: 'grail_annident_mod'.
importlib removeModule: 'grail_annident_mod'.
System commit.
UserGlobals at: #'Grail_annident_snap' put: importlib ___canonicalRegistrySnapshot___.
dir := importlib grailDir , '/out/deployed_annotations'.
{ importlib grailDir , '/out' . dir } do: [:each |
  (GsFile existsOnServer: each) == true ifFalse: [GsFile createServerDirectory: each]].
UserGlobals at: #'Grail_annident_dir' put: dir.
file := GsFile openWriteOnServer: dir , '/grail_annident_mod.py'.
file nextPutAll: 'from __future__ import annotations

x: int = 1


def f(a: int) -> str: ...


def g(a): ...


class C:
    def m(self, x: int) -> str: ...

    def u(self, x): ...


def outer():
    class L:
        def m(self, y: float): ...
    return L


L = outer()
'.
file close.
"The checks every session makes.  Before its own change: one dict per
function, shared by C.m and C().m, and no key a session added before.  After:
the key is there.  A method of a class built in a function (L) too.  And the
namespace has no __annotate__."
checks := 'import grail_annident_mod as m
C = m.C
r = [m.f.__annotations__ is m.f.__annotations__, C.m.__annotations__ is C.m.__annotations__,
     C().m.__annotations__ is C.m.__annotations__, m.g.__annotations__ is m.g.__annotations__,
     C.u.__annotations__ is C.u.__annotations__, m.L.m.__annotations__ is m.L().m.__annotations__,
     ''added'' in m.f.__annotations__, ''added'' in C.m.__annotations__, ''added'' in m.g.__annotations__,
     ''added'' in m.L.m.__annotations__]
m.f.__annotations__[''added''] = 1
C.m.__annotations__[''added''] = 1
m.g.__annotations__[''added''] = 1
m.L.m.__annotations__[''added''] = 1
r += [sorted(m.f.__annotations__), sorted(C().m.__annotations__), sorted(m.g.__annotations__),
      sorted(m.L().m.__annotations__),
      ''__annotate__'' in vars(m), vars(m).get(''__annotate__'', ''absent''), m.__annotations__]
repr(r)'.
UserGlobals at: #'Grail_annident_checks' put: checks.
UserGlobals at: #'Grail_annident_expected' put: '[True, True, True, True, True, True, False, False, False, False, [''a'', ''added'', ''return''], [''added'', ''return'', ''x''], [''added''], [''added'', ''y''], False, ''absent'', {''x'': ''int''}]'.
importlib @env1:addSearchRoot: dir.
mod := importlib loadModuleFromPath: dir , '/grail_annident_mod.py' name: 'grail_annident_mod'.
answer := (PythonTestCase new) eval: checks.
answer = (UserGlobals at: #'Grail_annident_expected')
  ifFalse: [failures add: 'A: the cold import answers CPython''s: got ' , answer].
UserGlobals at: #'Grail_annident_mod' put: mod.
UserGlobals at: #'Grail_annident_failures' put: failures asArray.
System commit.
out nextPutAll: 'sessionA: deployed grail_annident_mod'; cr.
%
logout

! ===========================================================================
! Session B -- the warm bind: one dict per function, nothing to commit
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
| out failures check dir mod answer |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_annident_failures').
check := [:label :condition | condition ifFalse: [failures add: label]].
[
  dir := UserGlobals at: #'Grail_annident_dir'.
  importlib @env1:addSearchRoot: dir.
  check value: 'B: a fresh session starts with nothing to commit' value: System needsCommit not.
  mod := importlib loadModuleFromPath: dir , '/grail_annident_mod.py' name: 'grail_annident_mod'.
  check value: 'B: the module bound warm' value: mod == (UserGlobals at: #'Grail_annident_mod').
  answer := (PythonTestCase new) eval: (UserGlobals at: #'Grail_annident_checks').
  answer = (UserGlobals at: #'Grail_annident_expected')
    ifFalse: [failures add: 'B: the warm bind answers CPython''s, without A''s change: got ' , answer].
  check value: 'B: reading and changing the annotations left nothing to commit'
    value: System needsCommit not.
] on: AbstractException do: [:exception |
  failures add: 'B: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
System abort.
UserGlobals at: #'Grail_annident_failures' put: failures asArray.
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
out nextPutAll: 'sessionB: '; print: failures size; nextPutAll: ' failure(s)'; cr.
%
logout

! ===========================================================================
! Session C -- B's change stayed in B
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
| out failures check dir answer |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_annident_failures').
check := [:label :condition | condition ifFalse: [failures add: label]].
[
  dir := UserGlobals at: #'Grail_annident_dir'.
  importlib @env1:addSearchRoot: dir.
  importlib loadModuleFromPath: dir , '/grail_annident_mod.py' name: 'grail_annident_mod'.
  answer := (PythonTestCase new) eval: (UserGlobals at: #'Grail_annident_checks').
  answer = (UserGlobals at: #'Grail_annident_expected')
    ifFalse: [failures add: 'C: a later session answers CPython''s, without B''s change: got ' , answer].
  check value: 'C: nothing to commit' value: System needsCommit not.
] on: AbstractException do: [:exception |
  failures add: 'C: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
System abort.
UserGlobals at: #'Grail_annident_failures' put: failures asArray.
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
out nextPutAll: 'sessionC: '; print: failures size; nextPutAll: ' failure(s)'; cr.
%
logout

! ===========================================================================
! Session D -- cleanup (always), then the verdict
! ===========================================================================
login
run
| out failures dir |
out := GsFile stdout.
failures := OrderedCollection withAll:
  (UserGlobals at: #'Grail_annident_failures' ifAbsent: [#('D: no verdict recorded')]).
System abort.
importlib ___forgetCanonicalModule___: 'grail_annident_mod'.
importlib removeModule: 'grail_annident_mod'.
importlib ___canonicalRegistryRestore___:
  (UserGlobals at: #'Grail_annident_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
dir := UserGlobals at: #'Grail_annident_dir' ifAbsent: [nil].
dir ifNotNil: [
  (GsFile existsOnServer: dir , '/grail_annident_mod.py') == true
    ifTrue: [GsFile removeServerFile: dir , '/grail_annident_mod.py']].
#(#'Grail_annident_snap' #'Grail_annident_dir' #'Grail_annident_mod' #'Grail_annident_checks'
  #'Grail_annident_expected' #'Grail_annident_failures') do: [:key |
    UserGlobals removeKey: key ifAbsent: []].
System commit.
failures isEmpty
  ifTrue: [ExitClientError signal: 'deployed annotations: all checks passed!' status: 0]
  ifFalse: [
    failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
    out nextPutAll: 'deployed annotations had '; print: failures size;
      nextPutAll: ' failure(s) -- see above.'; cr.
    ExitClientError signal: 'deployed annotations FAILED!' status: 1].
%
logout
