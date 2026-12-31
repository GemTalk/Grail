output pushnew runFunctionDefaultsBindTest.out
! file tests/scripts/runFunctionDefaultsBindTest.gs
!
! A deployed module's functions keep their defaults in a session that BINDS it
! (#1717).
!
! The module body registers each function's defaults block, and replays a
! ``__defaults__'' / ``__kwdefaults__'' assignment, in session-local tables.
! A warm bind does not run the body, so in every later session the reads
! answered None and an assignment the body made was lost: a same-shape one
! bound the def-time value, a shape-changing one left the call short an
! argument.
!
!   grail_fndefaults_mod.py
!     h(a, b=3, *, k=4)                     plain defaults
!     g(a, b=1);  g.__defaults__ = (5,)     same-shape assignment
!     f(a, b);    f.__defaults__ = (2,)     shape-changing assignment (#1714)
!     k(a, *, c=1);  k.__kwdefaults__ = {"c": 7}
!     lam, lamk, lamg, lamgen, Lam.m        a lambda / genexpr default (#2930)
!     own*                                  a default naming a builtin class,
!                                           or a global, the def also binds
!     late, twice, tolist, gone              a default naming a global the module
!                                           binds again, or deletes, later
!     lost(x=BOX, y=2);  del BOX            one default no later session can
!                                           compute
!
! The own* defaults: the text path wrote ``str=str'' inside the function's own
! method, where it read the parameter it was about to fill, and the first call
! in this session bound nil.  They are called before anything reads
! __defaults__, which would compute the values first.
!
! A default the bind session builds afresh is named from the scope around the
! def, as in the session that ran the body: ``<lambda>'', ``Lam.<lambda>'',
! never ``lam.<locals>.<lambda>'' (#2930, the IR arm).
!
!     Own                                   a class body's methods (#3701)
!
! The class body does not run in a bind either, so a method's defaults were
! evaluated again on every call, at module scope: a name of the class body
! raised NameError, a mutable default was a new list per call, a name the body
! bound again later gave the later value, and __defaults__ read None.
!
! Session A: write the module, import it cold, commit.
! Session B: fresh.  The warm bind answers CPython's values for every call and
!   every read, a same-shape write in this session takes effect, and nothing
!   is left to commit.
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
importlib ___forgetCanonicalModule___: 'grail_fndefaults_mod'.
importlib removeModule: 'grail_fndefaults_mod'.
System commit.
UserGlobals at: #'Grail_fndefaults_snap' put: importlib ___canonicalRegistrySnapshot___.
dir := importlib grailDir , '/out/function_defaults_bind'.
{ importlib grailDir , '/out' . dir } do: [:each |
  (GsFile existsOnServer: each) == true ifFalse: [GsFile createServerDirectory: each]].
UserGlobals at: #'Grail_fndefaults_dir' put: dir.
file := GsFile openWriteOnServer: dir , '/grail_fndefaults_mod.py'.
file nextPutAll: 'def h(a, b=3, *, k=4):
    return (a, b, k)


def g(a, b=1):
    return (a, b)


g.__defaults__ = (5,)


def f(a, b):
    return (a, b)


f.__defaults__ = (2,)


def k(a, *, c=1):
    return (a, c)


k.__kwdefaults__ = {"c": 7}


def lam(x=lambda: 0):
    return x


def lamk(*, x=lambda: 0):
    return x


def lamg(x=lambda: 0):
    yield x


def lamgen(x=(i for i in ())):
    return x


class Lam:
    def m(self, x=lambda: 0):
        return x


LIMIT = 3


def own(x, str=str, ValueError=ValueError, LIMIT=LIMIT):
    return (str(x), ValueError.__name__, LIMIT)


def ownkw(*, int=int):
    return int("7")


def ownexpr(x=int("3"), y=[int, str], z=dict(a=1), int=int, str=str, dict=dict):
    return (x, y == [int, str], z)


def ownlocal(x=str):
    str = 5
    return (x.__name__, str)


def shared(item, bucket=[], list=list):
    bucket.append(item)
    return list(bucket)


TEMP = 1
LATE = 1


def gone(x=TEMP, y=2):
    return (x, y)


def late(x=LATE, *, t=(LATE, "a")):
    return (x, t)


def twice(x=LATE):
    return x


LATE = 9


def twice(x=LATE):
    return x


def tolist(x=1):
    return x


def tolist(x=[]):
    x.append(0)
    return len(x)


BOX = [1]


def lost(x=BOX, y=2):
    return y


del TEMP, BOX


class Own:
    STEP = 7
    LATE = 1
    GONE = 2

    def step(self, n=STEP, *, k=STEP + 1):
        return (n, k)

    def late(self, n=LATE, t=(LATE, "a")):
        return (n, t)

    def gone(self, n=GONE):
        return n

    LATE = 9
    del GONE

    def shared(self, item, bucket=[]):
        bucket.append(item)
        return list(bucket)

    def own(self, x, str=str, LIMIT=LIMIT):
        return (str(x), LIMIT)

    def fn(self, f=lambda: 5, g=own, m=len):
        return (f(), g.__qualname__, m([1]))

    def none(self, x=None, y=False):
        return (x, y)

    @staticmethod
    def st(x, n=STEP, len=len):
        return (n, len(x))

    @classmethod
    def cl(cls, x=STEP, b=[]):
        b.append(x)
        return len(b)

    class Inner:
        K = 4

        def m(self, k=K):
            return k


class OwnSub(Own):
    def step(self, n=0):
        return (n,) + super().step()


def make(limit):
    class Local:
        PLUS = 1

        def m(self, a=PLUS, b=limit, c=[]):
            c.append(a + b)
            return list(c)
    return Local


Local = make(10)
'.
file close.
importlib @env1:addSearchRoot: dir.
mod := importlib loadModuleFromPath: dir , '/grail_fndefaults_mod.py' name: 'grail_fndefaults_mod'.
(((PythonTestCase new) eval: 'import grail_fndefaults_mod as m
repr((m.h(1), m.g(1), m.f(1), m.k(1)))') = '((1, 3, 4), (1, 5), (1, 2), (1, 7))')
  ifFalse: [failures add: 'A: the cold import answers CPython''s calls'].
(((PythonTestCase new) eval: 'import grail_fndefaults_mod as m
repr((m.lam().__qualname__, m.lamk().__qualname__, next(m.lamg()).__qualname__, m.lamgen().__qualname__, m.Lam().m().__qualname__))')
  = '(''<lambda>'', ''<lambda>'', ''<lambda>'', ''<genexpr>'', ''Lam.<lambda>'')')
  ifFalse: [failures add: 'A: a lambda or genexpr default is named from the scope around the def'].
UserGlobals at: #'Grail_fndefaults_mod' put: mod.
UserGlobals at: #'Grail_fndefaults_failures' put: failures asArray.
System commit.
out nextPutAll: 'sessionA: deployed grail_fndefaults_mod'; cr.
%
logout

! ===========================================================================
! Session B -- the warm bind keeps every default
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
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_fndefaults_failures').
answers := [:label :source :expected | | actual |
  actual := [(PythonTestCase new) eval: 'import grail_fndefaults_mod as m
' , source]
    on: AbstractException do: [:exception | exception return: 'raised ' , exception messageText asString].
  actual = expected ifFalse: [
    failures add: label , ': expected ' , expected , ', got ' , actual printString]].
check := [:label :condition | condition ifFalse: [failures add: label]].
[
  dir := UserGlobals at: #'Grail_fndefaults_dir'.
  importlib @env1:addSearchRoot: dir.
  check value: 'B: a fresh session starts with nothing to commit' value: System needsCommit not.
  mod := importlib loadModuleFromPath: dir , '/grail_fndefaults_mod.py' name: 'grail_fndefaults_mod'.
  check value: 'B: the module bound warm' value: mod == (UserGlobals at: #'Grail_fndefaults_mod').
  answers value: 'B: plain defaults: the call, __defaults__, __kwdefaults__'
    value: 'repr((m.h(1), m.h.__defaults__, m.h.__kwdefaults__))'
    value: '((1, 3, 4), (3,), {''k'': 4})'.
  answers value: 'B: a same-shape __defaults__ assignment in the body'
    value: 'repr((m.g(1), m.g.__defaults__))'
    value: '((1, 5), (5,))'.
  answers value: 'B: a shape-changing __defaults__ assignment in the body (#1714)'
    value: 'repr((m.f(1), m.f.__defaults__))'
    value: '((1, 2), (2,))'.
  answers value: 'B: a __kwdefaults__ assignment in the body'
    value: 'repr((m.k(1), m.k.__kwdefaults__))'
    value: '((1, 7), {''c'': 7})'.
  answers value: 'B: a lambda or genexpr default is named from the scope around the def (#2930)'
    value: 'repr((m.lam().__qualname__, m.lamk().__qualname__, next(m.lamg()).__qualname__, m.lamgen().__qualname__, m.Lam().m().__qualname__))'
    value: '(''<lambda>'', ''<lambda>'', ''<lambda>'', ''<genexpr>'', ''Lam.<lambda>'')'.
  answers value: 'B: a default naming a builtin class the def also binds'
    value: 'repr(m.own(1))'
    value: '(''1'', ''ValueError'', 3)'.
  answers value: 'B: ...a keyword-only one'
    value: 'repr(m.ownkw())'
    value: '7'.
  answers value: 'B: ...inside a larger expression'
    value: 'repr(m.ownexpr())'
    value: '(3, True, {''a'': 1})'.
  answers value: 'B: ...a local of the body, not a parameter'
    value: 'repr(m.ownlocal())'
    value: '(''str'', 5)'.
  answers value: 'B: a mutable default is one object'
    value: 'repr((m.shared(1), m.shared(2), m.shared.__defaults__[0]))'
    value: '([1], [1, 2], [1, 2])'.
  answers value: 'B: a default naming a global the module binds again later'
    value: 'repr((m.late(), m.late.__defaults__, m.late.__kwdefaults__))'
    value: '((1, (1, ''a'')), (1,), {''t'': (1, ''a'')})'.
  answers value: 'B: ...a def that runs twice'
    value: 'repr((m.twice(), m.twice.__defaults__, m.tolist(), m.tolist()))'
    value: '(9, (9,), 1, 2)'.
  answers value: 'B: ...a global the module deletes'
    value: 'repr((m.gone(), m.gone.__defaults__))'
    value: '((1, 2), (1, 2))'.
  answers value: 'B: a default that cannot be computed again leaves the others'
    value: 'repr(m.lost(0))'
    value: '2'.
  answers value: 'B: a class-body name as a default'
    value: 'repr((m.Own().step(), m.Own().step(1, k=2)))'
    value: '((7, 8), (1, 2))'.
  answers value: 'B: ...a name the body binds again later'
    value: 'repr(m.Own().late())'
    value: '(1, (1, ''a''))'.
  answers value: 'B: ...a name the body deletes'
    value: 'repr(m.Own().gone())'
    value: '2'.
  answers value: 'B: a method''s mutable default is one object'
    value: 'repr((m.Own().shared(1), m.Own().shared(2), m.Own.shared.__defaults__))'
    value: '([1], [1, 2], ([1, 2],))'.
  answers value: 'B: a method''s default naming a builtin class it also binds'
    value: 'repr(m.Own().own(1))'
    value: '(''1'', 3)'.
  answers value: 'B: a function as a method''s default'
    value: 'repr(m.Own().fn())'
    value: '(5, ''Own.own'', 1)'.
  answers value: 'B: None and False as defaults'
    value: 'repr((m.Own().none(), m.Own.none.__defaults__))'
    value: '((None, False), (None, False))'.
  answers value: 'B: a staticmethod''s and a classmethod''s defaults'
    value: 'repr((m.Own.st([1]), m.Own.cl(), m.OwnSub.cl()))'
    value: '((7, 1), 1, 2)'.
  answers value: 'B: a nested class''s'
    value: 'repr((m.Own.Inner().m(), m.Own.Inner.m.__defaults__))'
    value: '(4, (4,))'.
  answers value: 'B: a subclass''s own and its base''s'
    value: 'repr((m.OwnSub().step(), m.OwnSub.step.__defaults__))'
    value: '((0, 7, 8), (0,))'.
  answers value: 'B: a class made in a function'
    value: 'repr((m.Local().m(), m.Local().m()))'
    value: '([11], [11, 11])'.
  answers value: 'B: a method''s __defaults__ and __kwdefaults__'
    value: 'repr((m.Own.step.__defaults__, m.Own.step.__kwdefaults__))'
    value: '((7,), {''k'': 8})'.
  check value: 'B: binding the module and reading its defaults left nothing to commit'
    value: System needsCommit not.
  answers value: 'B: a same-shape write in this session takes effect'
    value: 'm.h.__defaults__ = (9,)
repr((m.h(1), m.h.__defaults__))'
    value: '((1, 9, 4), (9,))'.
  answers value: 'B: ...and to a method'
    value: 'm.Own.step.__defaults__ = (70,)
repr((m.Own().step(), m.Own.step.__defaults__))'
    value: '((70, 8), (70,))'.
  check value: 'B: and leaves nothing to commit' value: System needsCommit not.
  "Last: on a fresh install, before the frameworks are deployed, this row
  leaves the session with something to commit.  Later it does not."
  answers value: 'B: nothing of it shows on the class'
    value: 'repr([n for n in list(vars(m.Own)) + dir(m.Own) if n.startswith(''___'')])'
    value: '[]'.
] on: AbstractException do: [:exception |
  failures add: 'B: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
System abort.
UserGlobals at: #'Grail_fndefaults_failures' put: failures asArray.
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
failures := UserGlobals at: #'Grail_fndefaults_failures' ifAbsent: [#('C: no verdict recorded')].
System abort.
importlib ___forgetCanonicalModule___: 'grail_fndefaults_mod'.
importlib removeModule: 'grail_fndefaults_mod'.
importlib ___canonicalRegistryRestore___:
  (UserGlobals at: #'Grail_fndefaults_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
dir := UserGlobals at: #'Grail_fndefaults_dir' ifAbsent: [nil].
dir ifNotNil: [
  (GsFile existsOnServer: dir , '/grail_fndefaults_mod.py') == true
    ifTrue: [GsFile removeServerFile: dir , '/grail_fndefaults_mod.py']].
#(#'Grail_fndefaults_snap' #'Grail_fndefaults_dir' #'Grail_fndefaults_mod'
  #'Grail_fndefaults_failures' #'GrailPersistentModuleState') do: [:key |
    UserGlobals removeKey: key ifAbsent: []].
System commit.
failures isEmpty
  ifTrue: [ExitClientError signal: 'function defaults bind: all checks passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'function defaults bind had '; print: failures size;
      nextPutAll: ' failure(s) -- see above.'; cr.
    ExitClientError signal: 'function defaults bind FAILED!' status: 1].
%
logout
