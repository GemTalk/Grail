output pushnew runDeployedFunctionNamesTest.out
! file tests/scripts/runDeployedFunctionNamesTest.gs
!
! A deployed module's functions keep their def-time names in a session that
! BINDS it (#2407).
!
! A def's __name__, __qualname__, __module__, __doc__ and __code__ are stamped
! when the def runs, and functools.wraps copies the wrapped function's names
! and __wrapped__ onto the wrapper -- all into session tables.  A warm bind does
! not run the module body, so every function the BODY made read ``<closure>''
! in every later session, with no __code__ and no __wrapped__.  The four shapes
! the stdlib census found, plus the two module-level ones:
!
!   grail_defsite_mod.py
!     class Shapes:
!       if FLAG: def guarded / @property def prop     a def in a class-body if
!       __init_subclass__ = _not_a_base('Shapes')     a closure a function returned
!       @_cache def __getitem__                       a functools.wraps wrapper
!       def generic[T]                                a PEP 695 generic method
!     if FLAG: def top_guarded                        module level, under an if
!     @_cache def top_wrapped                         module level, wrapped
!     TABLE, HOOKS, PART, Shapes.handlers             held only in a dict, a list,
!                                                     a partial, a class-body dict
!
! The last four are functions the record's walk of globals and classes never
! reaches; their def sites are recorded because the body stamped them (#2936).
!
! Session A: write the module, import it cold, commit.
! Session B: fresh.  The warm bind answers CPython's names, code names and
!   __wrapped__ for every shape, and reading them leaves nothing to commit.
! Session C: change the source -- every function renamed -- and rebuild.
! Session D: fresh.  The new names, and a record that names none of the
!   functions the rebuild replaced: a stale record never names a different
!   function.  And none of the globals the new source no longer defines: a
!   rebuild in place drops them, as a fresh build never had them (#2779).
! Session E: forget the module (its record goes too), clean up, report.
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
| out dir file mod failures answer |
out := GsFile stdout.
failures := OrderedCollection new.
"SELF-HEAL: a run that stopped before session E leaves its deployment behind."
importlib ___forgetCanonicalModule___: 'grail_defsite_mod'.
importlib removeModule: 'grail_defsite_mod'.
System commit.
UserGlobals at: #'Grail_defsite_snap' put: importlib ___canonicalRegistrySnapshot___.
dir := importlib grailDir , '/out/deployed_function_names'.
{ importlib grailDir , '/out' . dir } do: [:each |
  (GsFile existsOnServer: each) == true ifFalse: [GsFile createServerDirectory: each]].
UserGlobals at: #'Grail_defsite_dir' put: dir.
file := GsFile openWriteOnServer: dir , '/grail_defsite_mod.py'.
file nextPutAll: 'import functools


def _not_a_base(name):
    def __init_subclass__(cls, *args, **kwargs):
        raise TypeError(name)
    return classmethod(__init_subclass__)


def _cache(func):
    @functools.wraps(func)
    def inner(*args, **kwds):
        return func(*args, **kwds)
    return inner


def _make():
    def made(p, q=1):
        "made doc"
        return p + q
    return made


TABLE = {''f'': _make()}
HOOKS = [lambda x: x + 1]
PART = functools.partial(_make(), 10)

FLAG = True


class Shapes:
    handlers = {''h'': _make()}

    if FLAG:
        def guarded(self):
            "guarded doc"
            return ''guarded''

        @property
        def prop(self):
            return ''prop''
    else:
        def guarded(self):
            return ''other''

    __init_subclass__ = _not_a_base(''Shapes'')

    @_cache
    def __getitem__(self, key):
        "getitem doc"
        return key

    def generic[T](self, arg: T) -> T:
        return arg


if FLAG:
    def top_guarded():
        return 1


@_cache
def top_wrapped(x):
    "top doc"
    return x
'.
file close.
importlib @env1:addSearchRoot: dir.
mod := importlib loadModuleFromPath: dir , '/grail_defsite_mod.py' name: 'grail_defsite_mod'.
answer := (PythonTestCase new) eval: 'import grail_defsite_mod as m
S = m.Shapes
fs = [S.guarded, S.prop.fget, S.__dict__[''__init_subclass__''].__func__, S.__getitem__, S.generic, m.top_guarded, m.top_wrapped]
repr([(f.__name__, f.__qualname__, f.__module__, f.__doc__, f.__code__.co_name, hasattr(f, ''__wrapped__'') and f.__wrapped__.__qualname__) for f in fs] + [S.generic.__type_params__[0].__name__, S()[3], S().guarded(), m.top_wrapped(4), S.__dict__[''__init_subclass__''].__func__.__closure__[0].cell_contents])'.
answer = '[(''guarded'', ''Shapes.guarded'', ''grail_defsite_mod'', ''guarded doc'', ''guarded'', False), (''prop'', ''Shapes.prop'', ''grail_defsite_mod'', None, ''prop'', False), (''__init_subclass__'', ''_not_a_base.<locals>.__init_subclass__'', ''grail_defsite_mod'', None, ''__init_subclass__'', False), (''__getitem__'', ''Shapes.__getitem__'', ''grail_defsite_mod'', ''getitem doc'', ''inner'', ''Shapes.__getitem__''), (''generic'', ''Shapes.generic'', ''grail_defsite_mod'', None, ''generic'', False), (''top_guarded'', ''top_guarded'', ''grail_defsite_mod'', None, ''top_guarded'', False), (''top_wrapped'', ''top_wrapped'', ''grail_defsite_mod'', ''top doc'', ''inner'', ''top_wrapped''), ''T'', 3, ''guarded'', 4, ''Shapes'']'
  ifFalse: [failures add: 'A: the cold import answers CPython''s names: got ' , answer].
answer := (PythonTestCase new) eval: 'import grail_defsite_mod as m
fs = [m.TABLE[''f''], m.HOOKS[0], m.PART.func, m.Shapes.handlers[''h'']]
repr([(f.__name__, f.__qualname__, f.__doc__, getattr(getattr(f, ''__code__'', None), ''co_name'', None), f.__defaults__) for f in fs] + [m.TABLE[''f''](1), m.HOOKS[0](1), m.PART(1)])'.
answer = '[(''made'', ''_make.<locals>.made'', ''made doc'', ''made'', (1,)), (''<lambda>'', ''<lambda>'', None, ''<lambda>'', None), (''made'', ''_make.<locals>.made'', ''made doc'', ''made'', (1,)), (''made'', ''_make.<locals>.made'', ''made doc'', ''made'', (1,)), 2, 2, 11]'
  ifFalse: [failures add: 'A: a function held only in a container has the names CPython gives it: got ' , answer].
UserGlobals at: #'Grail_defsite_mod' put: mod.
UserGlobals at: #'Grail_defsite_failures' put: failures asArray.
System commit.
out nextPutAll: 'sessionA: deployed grail_defsite_mod'; cr.
%
logout

! ===========================================================================
! Session B -- the warm bind keeps every name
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
| out failures check dir mod answer rec |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_defsite_failures').
check := [:label :condition | condition ifFalse: [failures add: label]].
[
  dir := UserGlobals at: #'Grail_defsite_dir'.
  importlib @env1:addSearchRoot: dir.
  check value: 'B: a fresh session starts with nothing to commit' value: System needsCommit not.
  mod := importlib loadModuleFromPath: dir , '/grail_defsite_mod.py' name: 'grail_defsite_mod'.
  check value: 'B: the module bound warm' value: mod == (UserGlobals at: #'Grail_defsite_mod').
  answer := (PythonTestCase new) eval: 'import grail_defsite_mod as m
S = m.Shapes
fs = [S.guarded, S.prop.fget, S.__dict__[''__init_subclass__''].__func__, S.__getitem__, S.generic, m.top_guarded, m.top_wrapped]
repr([(f.__name__, f.__qualname__, f.__module__, f.__doc__, f.__code__.co_name, hasattr(f, ''__wrapped__'') and f.__wrapped__.__qualname__) for f in fs] + [S.generic.__type_params__[0].__name__, S()[3], S().guarded(), m.top_wrapped(4), S.__dict__[''__init_subclass__''].__func__.__closure__[0].cell_contents])'.
  answer = '[(''guarded'', ''Shapes.guarded'', ''grail_defsite_mod'', ''guarded doc'', ''guarded'', False), (''prop'', ''Shapes.prop'', ''grail_defsite_mod'', None, ''prop'', False), (''__init_subclass__'', ''_not_a_base.<locals>.__init_subclass__'', ''grail_defsite_mod'', None, ''__init_subclass__'', False), (''__getitem__'', ''Shapes.__getitem__'', ''grail_defsite_mod'', ''getitem doc'', ''inner'', ''Shapes.__getitem__''), (''generic'', ''Shapes.generic'', ''grail_defsite_mod'', None, ''generic'', False), (''top_guarded'', ''top_guarded'', ''grail_defsite_mod'', None, ''top_guarded'', False), (''top_wrapped'', ''top_wrapped'', ''grail_defsite_mod'', ''top doc'', ''inner'', ''top_wrapped''), ''T'', 3, ''guarded'', 4, ''Shapes'']'
    ifFalse: [failures add: 'B: the warm bind answers CPython''s names: got ' , answer].
  check value: 'B: binding the module and reading its names left nothing to commit'
    value: System needsCommit not.
  rec := (UserGlobals at: #'GrailCanonicalFunctionSlots' otherwise: nil)
    ifNotNil: [:reg | reg at: 'grail_defsite_mod' otherwise: nil].
  check value: 'B: the module has a committed function-slot record' value: rec notNil.
  UserGlobals at: #'Grail_defsite_rec' put: rec.
  UserGlobals at: #'Grail_defsite_oldfns' put: ((PythonTestCase new) eval: 'import grail_defsite_mod as m
S = m.Shapes
[S.__dict__["guarded"], S.prop.fget, S.__dict__["__init_subclass__"].__func__, S.__dict__["generic"], S.__dict__["__getitem__"]]').
  answer := (PythonTestCase new) eval: 'import grail_defsite_mod as m
fs = [m.TABLE[''f''], m.HOOKS[0], m.PART.func, m.Shapes.handlers[''h'']]
repr([(f.__name__, f.__qualname__, f.__doc__, getattr(getattr(f, ''__code__'', None), ''co_name'', None), f.__defaults__) for f in fs] + [m.TABLE[''f''](1), m.HOOKS[0](1), m.PART(1)])'.
  answer = '[(''made'', ''_make.<locals>.made'', ''made doc'', ''made'', (1,)), (''<lambda>'', ''<lambda>'', None, ''<lambda>'', None), (''made'', ''_make.<locals>.made'', ''made doc'', ''made'', (1,)), (''made'', ''_make.<locals>.made'', ''made doc'', ''made'', (1,)), 2, 2, 11]'
    ifFalse: [failures add: 'B: a function held only in a container keeps its names: got ' , answer].
] on: AbstractException do: [:exception |
  failures add: 'B: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
rec := { UserGlobals at: #'Grail_defsite_rec' otherwise: nil.
  UserGlobals at: #'Grail_defsite_oldfns' otherwise: nil }.
System abort.
UserGlobals at: #'Grail_defsite_rec' put: (rec at: 1).
UserGlobals at: #'Grail_defsite_oldfns' put: (rec at: 2) asArray.
UserGlobals at: #'Grail_defsite_failures' put: failures asArray.
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
out nextPutAll: 'sessionB: '; print: failures size; nextPutAll: ' failure(s)'; cr.
%
logout

! ===========================================================================
! Session C -- every function renamed, rebuilt from the new source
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
| out failures dir file answer |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_defsite_failures').
[
  dir := UserGlobals at: #'Grail_defsite_dir'.
  file := GsFile openWriteOnServer: dir , '/grail_defsite_mod.py'.
  file nextPutAll: 'import functools


def _not_a_base(name):
    def refuse_subclass(cls, *args, **kwargs):
        raise TypeError(name)
    return classmethod(refuse_subclass)


def _cache(func):
    @functools.wraps(func)
    def inner(*args, **kwds):
        return func(*args, **kwds)
    return inner


FLAG = True


class Shapes:
    if FLAG:
        def renamed(self):
            "renamed doc"
            return ''renamed''
    __init_subclass__ = _not_a_base(''Shapes'')

    @_cache
    def lookup(self, key):
        return key


if FLAG:
    def top_renamed():
        return 2
'.
  file close.
  importlib @env1:addSearchRoot: dir.
  importlib loadModuleFromPath: dir , '/grail_defsite_mod.py' name: 'grail_defsite_mod'.
  answer := (PythonTestCase new) eval: 'import grail_defsite_mod as m
S = m.Shapes
fs = [S.renamed, S.__dict__[''__init_subclass__''].__func__, S.lookup, m.top_renamed]
repr([(f.__name__, f.__qualname__, f.__doc__, f.__code__.co_name, hasattr(f, ''__wrapped__'') and f.__wrapped__.__qualname__) for f in fs])'.
  answer = '[(''renamed'', ''Shapes.renamed'', ''renamed doc'', ''renamed'', False), (''refuse_subclass'', ''_not_a_base.<locals>.refuse_subclass'', None, ''refuse_subclass'', False), (''lookup'', ''Shapes.lookup'', None, ''inner'', ''Shapes.lookup''), (''top_renamed'', ''top_renamed'', None, ''top_renamed'', False)]'
    ifFalse: [failures add: 'C: the rebuild answers the new names: got ' , answer].
] on: AbstractException do: [:exception |
  failures add: 'C: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
UserGlobals at: #'Grail_defsite_failures' put: failures asArray.
System commit.
out nextPutAll: 'sessionC: rebuilt grail_defsite_mod from new source'; cr.
%
logout

! ===========================================================================
! Session D -- the new names, and no stale record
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
| out failures check dir answer old new oldFns |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_defsite_failures').
check := [:label :condition | condition ifFalse: [failures add: label]].
[
  dir := UserGlobals at: #'Grail_defsite_dir'.
  importlib @env1:addSearchRoot: dir.
  importlib loadModuleFromPath: dir , '/grail_defsite_mod.py' name: 'grail_defsite_mod'.
  answer := (PythonTestCase new) eval: 'import grail_defsite_mod as m
S = m.Shapes
fs = [S.renamed, S.__dict__[''__init_subclass__''].__func__, S.lookup, m.top_renamed]
repr([(f.__name__, f.__qualname__, f.__doc__, f.__code__.co_name, hasattr(f, ''__wrapped__'') and f.__wrapped__.__qualname__) for f in fs])'.
  answer = '[(''renamed'', ''Shapes.renamed'', ''renamed doc'', ''renamed'', False), (''refuse_subclass'', ''_not_a_base.<locals>.refuse_subclass'', None, ''refuse_subclass'', False), (''lookup'', ''Shapes.lookup'', None, ''inner'', ''Shapes.lookup''), (''top_renamed'', ''top_renamed'', None, ''top_renamed'', False)]'
    ifFalse: [failures add: 'D: the warm bind answers the new names: got ' , answer].
  check value: 'D: reading them left nothing to commit' value: System needsCommit not.
  old := UserGlobals at: #'Grail_defsite_rec' otherwise: nil.
  new := (UserGlobals at: #'GrailCanonicalFunctionSlots' otherwise: nil)
    ifNotNil: [:reg | reg at: 'grail_defsite_mod' otherwise: nil].
  check value: 'D: the rebuild replaced the record' value: (new notNil and: [new ~~ old]).
  oldFns := UserGlobals at: #'Grail_defsite_oldfns' otherwise: #().
  check value: 'D: session B saw the five class functions' value: oldFns size = 5.
  new notNil ifTrue: [
    check value: 'D: the new record names none of the class functions the rebuild replaced'
      value: (oldFns allSatisfy: [:fn | ((new at: 2) includesKey: fn) not]).
    check value: '...nor their def sites'
      value: ((oldFns copyFrom: 1 to: 4) allSatisfy: [:fn | ((new at: 1) includesKey: fn method) not])].
  "A rebuild in place drops a global the new source no longer defines, as a
  fresh build of that source never had it (#2779): a def (top_guarded, which
  was a method of the module class too), a decorated def, a helper and the
  data built from it."
  answer := (PythonTestCase new) eval: 'import grail_defsite_mod as m
repr([n for n in (''top_guarded'', ''top_wrapped'', ''_make'', ''TABLE'', ''HOOKS'', ''PART'') if hasattr(m, n)])'.
  answer = '[]'
    ifFalse: [failures add: 'D: the globals the new source no longer defines are gone: got ' , answer].
] on: AbstractException do: [:exception |
  failures add: 'D: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
System abort.
UserGlobals at: #'Grail_defsite_failures' put: failures asArray.
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
out nextPutAll: 'sessionD: '; print: failures size; nextPutAll: ' failure(s)'; cr.
%
logout

! ===========================================================================
! Session E -- cleanup (always), then the verdict
! ===========================================================================
login
run
| out failures dir reg |
out := GsFile stdout.
failures := OrderedCollection withAll:
  (UserGlobals at: #'Grail_defsite_failures' ifAbsent: [#('E: no verdict recorded')]).
System abort.
importlib ___forgetCanonicalModule___: 'grail_defsite_mod'.
reg := UserGlobals at: #'GrailCanonicalFunctionSlots' otherwise: nil.
(reg notNil and: [reg includesKey: 'grail_defsite_mod'])
  ifTrue: [failures add: 'E: forgetting the module dropped its record'].
importlib removeModule: 'grail_defsite_mod'.
importlib ___canonicalRegistryRestore___:
  (UserGlobals at: #'Grail_defsite_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
dir := UserGlobals at: #'Grail_defsite_dir' ifAbsent: [nil].
dir ifNotNil: [
  (GsFile existsOnServer: dir , '/grail_defsite_mod.py') == true
    ifTrue: [GsFile removeServerFile: dir , '/grail_defsite_mod.py']].
#(#'Grail_defsite_snap' #'Grail_defsite_dir' #'Grail_defsite_mod' #'Grail_defsite_rec'
  #'Grail_defsite_oldfns' #'Grail_defsite_failures') do: [:key |
    UserGlobals removeKey: key ifAbsent: []].
System commit.
failures isEmpty
  ifTrue: [ExitClientError signal: 'deployed function names: all checks passed!' status: 0]
  ifFalse: [
    failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
    out nextPutAll: 'deployed function names had '; print: failures size;
      nextPutAll: ' failure(s) -- see above.'; cr.
    ExitClientError signal: 'deployed function names FAILED!' status: 1].
%
logout
