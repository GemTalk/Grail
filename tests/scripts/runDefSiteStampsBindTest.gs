output pushnew runDefSiteStampsBindTest.out
! file tests/scripts/runDefSiteStampsBindTest.gs
!
! A def built while a deployed module's body ran keeps what its def stamped
! -- __name__, __qualname__, __doc__, __module__, its signature and its code
! -- in a session that BINDS the module (#2900).
!
! A def under an ``if'', ``for'', ``try'' or ``with'' in a class body or at
! module level is built at run time, as is any def a function the body calls
! makes.  Those stamps were kept only in the session that ran the body, so in
! every later session such a function was ``<closure>'', with no docstring and
! the signature ``()'': pathlib.Path.symlink_to, socket.socketpair,
! locale.getencoding, posixpath.splitroot, ...
!
!   grail_defsite_mod.py
!     C.m    a def in a class-body ``if'', with a docstring and defaults
!     C.n    a def in a class-body ``for''
!     g      a def in a module-level ``if'', with a keyword-only default
!     made   a def made by a function the body calls
!
! Session A: write the module, import it cold, commit.
! Session B: fresh.  The warm bind answers CPython's values for every stamp,
!   the functions still run, and nothing is left to commit.
! Session C: cleanup (registry snapshot restore, files), report the verdict.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session A -- write the module, import it cold, commit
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
| out dir file mod failures |
out := GsFile stdout.
failures := OrderedCollection new.
"SELF-HEAL: a run that stopped before session C leaves its deployment behind."
importlib ___forgetCanonicalModule___: 'grail_defsite_mod'.
importlib removeModule: 'grail_defsite_mod'.
System commit.
UserGlobals at: #'Grail_defsite_snap' put: importlib ___canonicalRegistrySnapshot___.
dir := importlib grailDir , '/out/def_site_stamps_bind'.
{ importlib grailDir , '/out' . dir } do: [:each |
  (GsFile existsOnServer: each) == true ifFalse: [GsFile createServerDirectory: each]].
UserGlobals at: #'Grail_defsite_dir' put: dir.
file := GsFile openWriteOnServer: dir , '/grail_defsite_mod.py'.
file nextPutAll: 'import os


class C:
    if hasattr(os, "getcwd"):
        def m(self, x, y=2):
            """doc of m"""
            return x + y
    else:
        def m(self):
            """other doc"""

    for _i in range(1):
        def n(self):
            """doc of n"""
            return "n"
    del _i


if hasattr(os, "getcwd"):
    def g(a, *, k=3):
        """doc of g"""
        return a + k


def make():
    def inner(p, q=1):
        """doc of inner"""
        return p + q
    return inner


made = make()
'.
file close.
importlib @env1:addSearchRoot: dir.
mod := importlib loadModuleFromPath: dir , '/grail_defsite_mod.py' name: 'grail_defsite_mod'.
(((PythonTestCase new) eval: 'import grail_defsite_mod as m
repr((m.C.m.__doc__, m.C.n.__doc__, m.g.__doc__, m.made.__doc__))')
  = '(''doc of m'', ''doc of n'', ''doc of g'', ''doc of inner'')')
  ifFalse: [failures add: 'A: the cold import stamps every docstring'].
UserGlobals at: #'Grail_defsite_mod' put: mod.
UserGlobals at: #'Grail_defsite_failures' put: failures asArray.
System commit.
out nextPutAll: 'sessionA: deployed grail_defsite_mod'; cr.
%
logout

! ===========================================================================
! Session B -- the warm bind keeps every def-site stamp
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
| out failures check answers dir mod |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_defsite_failures').
answers := [:label :source :expected | | actual |
  actual := [(PythonTestCase new) eval: 'import grail_defsite_mod as m
import inspect
' , source]
    on: AbstractException do: [:exception | exception return: 'raised ' , exception messageText asString].
  actual = expected ifFalse: [
    failures add: label , ': expected ' , expected , ', got ' , actual printString]].
check := [:label :condition | condition ifFalse: [failures add: label]].
[
  dir := UserGlobals at: #'Grail_defsite_dir'.
  importlib @env1:addSearchRoot: dir.
  check value: 'B: a fresh session starts with nothing to commit' value: System needsCommit not.
  mod := importlib loadModuleFromPath: dir , '/grail_defsite_mod.py' name: 'grail_defsite_mod'.
  check value: 'B: the module bound warm' value: mod == (UserGlobals at: #'Grail_defsite_mod').
  answers value: 'B: a def in a class-body if: its names, docstring and module'
    value: 'repr((m.C.m.__name__, m.C.m.__qualname__, m.C.m.__doc__, m.C.m.__module__))'
    value: '(''m'', ''C.m'', ''doc of m'', ''grail_defsite_mod'')'.
  answers value: 'B: a def in a class-body if: its signature and defaults'
    value: 'repr((str(inspect.signature(m.C.m)), m.C.m.__defaults__))'
    value: '(''(self, x, y=2)'', (2,))'.
  answers value: 'B: a def in a class-body if: its code'
    value: 'c = m.C.m.__code__
repr((c.co_name, c.co_qualname, c.co_argcount, c.co_firstlineno, c is m.C.m.__code__))'
    value: '(''m'', ''C.m'', 3, 6, True)'.
  answers value: 'B: a def in a class-body if: still runs'
    value: 'repr(m.C().m(1))'
    value: '3'.
  answers value: 'B: a def in a class-body for'
    value: 'repr((m.C.n.__qualname__, m.C.n.__doc__, m.C().n()))'
    value: '(''C.n'', ''doc of n'', ''n'')'.
  answers value: 'B: a def in a module-level if'
    value: 'repr((m.g.__qualname__, m.g.__doc__, str(inspect.signature(m.g)), m.g.__kwdefaults__, m.g(1), m.g.__globals__ is vars(m)))'
    value: '(''g'', ''doc of g'', ''(a, *, k=3)'', {''k'': 3}, 4, True)'.
  answers value: 'B: a def made by a function the body called'
    value: 'repr((m.made.__qualname__, m.made.__doc__, str(inspect.signature(m.made)), m.made(1)))'
    value: '(''make.<locals>.inner'', ''doc of inner'', ''(p, q=1)'', 2)'.
  check value: 'B: binding the module and reading its stamps left nothing to commit'
    value: System needsCommit not.
] on: AbstractException do: [:exception |
  failures add: 'B: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
System abort.
UserGlobals at: #'Grail_defsite_failures' put: failures asArray.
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
| out failures dir |
out := GsFile stdout.
failures := UserGlobals at: #'Grail_defsite_failures' ifAbsent: [#('C: no verdict recorded')].
System abort.
importlib ___forgetCanonicalModule___: 'grail_defsite_mod'.
importlib removeModule: 'grail_defsite_mod'.
importlib ___canonicalRegistryRestore___:
  (UserGlobals at: #'Grail_defsite_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
dir := UserGlobals at: #'Grail_defsite_dir' ifAbsent: [nil].
dir ifNotNil: [
  (GsFile existsOnServer: dir , '/grail_defsite_mod.py') == true
    ifTrue: [GsFile removeServerFile: dir , '/grail_defsite_mod.py']].
#(#'Grail_defsite_snap' #'Grail_defsite_dir' #'Grail_defsite_mod'
  #'Grail_defsite_failures' #'GrailPersistentModuleState') do: [:key |
    UserGlobals removeKey: key ifAbsent: []].
System commit.
failures isEmpty
  ifTrue: [ExitClientError signal: 'def-site stamps bind: all checks passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'def-site stamps bind had '; print: failures size;
      nextPutAll: ' failure(s) -- see above.'; cr.
    ExitClientError signal: 'def-site stamps bind FAILED!' status: 1].
%
logout
