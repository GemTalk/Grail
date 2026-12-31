output pushnew runCommittedModuleInstanceTest.out
! file tests/scripts/runCommittedModuleInstanceTest.gs
!
! A method of a committed class, called from a session that holds no instance
! of the class's module, reads the module's COMMITTED instance when there is
! one, and never runs the module's body to make one (#2768, #2853, #1662).
! A FUNCTION-LOCAL class's method reads the module instance its class
! statement ran in, as a nested def of the same function does (#2586).
!
! A method reaches its module's globals through the module class
! (module class >> instance).  In a session that has not imported the module,
! that used to look only in the registries the session reads -- the shared
! base, and the app it joined -- and on a miss mint a fresh instance and run
! the whole module body in the caller's session:
!
!   #2768  a module a deploy un-registered (scripts/deployFrameworks.gs did
!          it to itertools, threading, re and dataclasses until #2938, and
!          a database it ran on keeps them so until it runs again): a committed
!          itertools.chain user rebuilt itertools' committed classes, 255
!          written objects, on the first call of every session.
!   #2853  an app's module, reached through the app's committed code from a
!          session that has not joined the app: its body ran again (and on the
!          IR arm its method install then failed), leaving the session dirty.
!
! Now every module recorded in a registry is also recorded under its CLASS, in
! its namespace, and a miss adopts that instance as it stands.  With no record,
! a committed module's body is never run from such a read: the module's own
! globals raise NameError, as #1662 settled for another session's script.  A
! script run outside an app is not recorded, so #1662's contract holds: its
! module-level classes' methods raise NameError for its globals later.
!
! Fixture, under /tmp/grail_cmi_<user>.  Every body appends its name to
! runs.log, which is how a re-run is seen:
!
!   script.py          run as __main__ outside any app.  Imports
!                      reprlib, the three modules deployFrameworks.gs used to
!                      un-register (re, dataclasses, threading; itertools, the
!                      fourth, is native now) and grail_cmi_dep, and
!                      has the shapes of #2586: a local
!                      class in a module function, a nested def, a module-level
!                      class's method, and a local class inside that method;
!                      and a local class's other code: a classmethod, a
!                      staticmethod, a property, a def under a class-body if,
!                      a lambda, its class body, a method annotation, a local class in a local
!                      class's method, a class nested in a local class's body,
!                      a method a joined class takes from a second base,
!                      one reached through super(), and defs its body binds
!                      as values.
!   grail_cmi_dep.py   a module in the default namespace with a class whose
!                      method reads a module global.
!   app/top.py         the same shapes, run as an app's __main__; imports
!   app/grail_cmi_helper.py, the app's own module.
!   other.py           another top file, run as __main__ later.
!
! Session A: run script.py, keep its functions, then un-register reprlib,
!   re, dataclasses, threading and grail_cmi_dep the way deployFrameworks.gs
!   did.  Commit.
! Session A2: run app/top.py in the app, keep its functions.  Commit.
! Session B: fresh, outside the app.  Code using the four un-registered
!   modules and grail_cmi_dep's method read their committed instances; the app's code reads the app's
!   modules; the script's module-level class raises NameError, and its local
!   classes read its globals.  Nothing re-ran, nothing written.  Then other.py
!   runs as __main__: the local classes still read the script's globals, not
!   other.py's (the text arm used to compile them against other.py).
! Session C: forget grail_cmi_dep (gemdb.modules.forget's core).  Commit.
! Session D: fresh: its committed method raises NameError for its global, and
!   its body does not run.
! Session E: joined the app: every row answers.
! Session F: cleanup (the four modules' registrations as session A found them, the app,
!   grail_cmi_dep, the UserGlobals keys, the files), then the verdict.
!
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session A -- write the fixture, run script.py, un-register two modules.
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
| out failures check user root app apps write shapes main mods hashes unregister found instances |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
"Per-user names: several worktrees share one stone and /tmp."
user := System myUserProfile userId asString.
app := 'grail_cmi_' , user.
root := '/tmp/grail_cmi_' , user.
"SELF-HEAL: a run that stopped before session F leaves its records behind."
apps := UserGlobals at: #'GrailApps' otherwise: nil.
apps ifNotNil: [apps removeKey: app ifAbsent: []].
(UserGlobals keys select: [:k | k asString beginsWith: 'Grail_cmi_']) do: [:k |
  UserGlobals removeKey: k ifAbsent: []].
importlib ___forgetCanonicalModule___: 'grail_cmi_dep'.
System commitTransaction ifFalse: [self error: 'the self-heal commit failed'].
"How session A found reprlib and the three modules deployFrameworks.gs used to un-register,
and their submodules, so session F leaves them that way."
mods := importlib ___canonicalModules___.
hashes := importlib ___canonicalModuleHashes___.
unregister := [:nm |
  (mods keys select: [:k | k asString = nm or: [k asString beginsWith: nm , '.']]) do: [:k |
    mods removeKey: k ifAbsent: [].
    hashes removeKey: k ifAbsent: []]].
found := Dictionary new.
mods keysAndValuesDo: [:k :v | | ks |
  ks := k asString.
  (#('reprlib' 're' 'dataclasses' 'threading') anySatisfy: [:nm | ks = nm or: [ks beginsWith: nm , '.']])
    ifTrue: [found at: ks put: { v . hashes at: k otherwise: nil }]].
UserGlobals at: #'Grail_cmi_registered' put: found.
[GsFile createServerDirectory: root] on: Error do: [:e | e return: nil].
[GsFile createServerDirectory: root , '/app'] on: Error do: [:e | e return: nil].
UserGlobals at: #'Grail_cmi_root' put: root.
UserGlobals at: #'Grail_cmi_app' put: app.
write := [:path :src | | f |
  f := GsFile openWriteOnServer: root , '/' , path.
  f nextPutAll: (src copyReplaceAll: 'ROOT' with: root).
  f close].
write value: 'runs.log' value: ''.
"The #2586 shapes, shared by the script and the app's top file."
shapes := '

def safe(f, *args):
    try:
        return repr(f(*args))
    except Exception as e:
        return "ERR %s: %s" % (type(e).__name__, e)


def make_local(n):
    class LocalA:
        def m(self):
            return ("a", n, TAG)
    return LocalA


def use_local(n):
    return make_local(n)().m()


def use_nested(n):
    def inner():
        return ("nested", n, TAG)
    return inner()


class Host:
    def direct(self, n):
        return ("host-direct", n, TAG)

    def local(self, n):
        class LocalH:
            def m(s):
                return ("host-local", n, TAG)
        return LocalH().m()


HOST = Host()


def use_host_direct(n):
    return HOST.direct(n)


def use_host_local(n):
    return HOST.local(n)


def use_kinds(n):
    class K:
        @classmethod
        def c(cls):
            return TAG

        @staticmethod
        def s():
            return TAG

        @property
        def p(self):
            return TAG

        if n > 0:
            def iff(self):
                return TAG

        def lam(self):
            return (lambda: TAG)()

        def ann(self) -> TAG:
            pass

        body = TAG
    k = K()
    return ("kinds", n, K.c(), K.s(), k.p, k.iff(), k.lam(), K.body,
            K.ann.__annotations__["return"])


def use_deep(n):
    class Outer:
        class Nested:
            def k(s):
                return TAG

        def m(self):
            class Inner:
                def k(s):
                    return TAG
            return Inner().k()
    return ("deep", n, Outer().m(), Outer.Nested().k())


def use_inherited(n):
    class A:
        def m(self):
            return TAG

    class B:
        def b(self):
            return 1

    class C(B, A):
        pass

    class S(A):
        def m(self):
            return super().m()
    return ("inherited", n, C().m(), S().m())


def use_valuedefs(n):
    class V:
        def m(self):
            return TAG
        locals()

    class W:
        def f(self):
            return TAG
        g = f
        del f
    return ("valuedefs", n, V().m(), W().g())
'.
write value: 'script.py' value: 'TAG = "script"
with open("ROOT/runs.log", "a") as _f:
    _f.write("script\n")
import reprlib
import re
import dataclasses
import threading
import grail_cmi_dep
DEP = grail_cmi_dep.Dep()
PAT = re.compile("a+")


@dataclasses.dataclass
class Point:
    x: int
    y: int = 0


def use_repr(n):
    return reprlib.Repr().repr([1, 2, n])


def use_modules(n):
    return (PAT.sub("-", "caab"), dataclasses.astuple(Point(n)), Point(n) == Point(n, 0),
            threading.current_thread().name, reprlib.Repr().repr([1, 2]))


def use_dep(n):
    return DEP.read(n)


def use_dep_names(n):
    return DEP.names()
' , shapes.
write value: 'grail_cmi_dep.py' value: 'DTAG = "dep"
with open("ROOT/runs.log", "a") as _f:
    _f.write("grail_cmi_dep\n")


FLAG = True


class Dep:
    def read(self, n):
        return ("dep", n, DTAG)

    if FLAG:
        def guarded(self):
            return 1

    def names(self):
        return (DTAG, type(self).guarded.__qualname__)
'.
write value: 'other.py' value: 'TAG = "other"
'.
write value: 'app/grail_cmi_helper.py' value: 'HTAG = "helper"
with open("ROOT/runs.log", "a") as _f:
    _f.write("grail_cmi_helper\n")


FLAG = True


class HelperK:
    def read(self, n):
        return ("helperk", n, HTAG)

    if FLAG:
        def guarded(self):
            return 1

    def names(self):
        return (HTAG, type(self).guarded.__qualname__)
'.
write value: 'app/top.py' value: 'TAG = "top"
with open("ROOT/runs.log", "a") as _f:
    _f.write("top\n")
import grail_cmi_helper
HK = grail_cmi_helper.HelperK()


def use_helper(n):
    return HK.read(n)


def use_helper_names(n):
    return HK.names()
' , shapes.
[
  main := importlib runPath: root , '/script.py'.
  #(#safe #use_repr #use_modules #use_dep #use_dep_names #use_local #use_nested #use_host_direct #use_host_local #use_kinds #use_deep #use_inherited #use_valuedefs) do: [:k |
    UserGlobals at: ('Grail_cmi_script_' , k) asSymbol put: (main @env1:___pyAttrLoad___: k)].
  instances := #('reprlib' 're' 'dataclasses' 'threading') collect: [:nm | mods at: nm otherwise: nil].
  check value: 'A: script.py imported reprlib, re, dataclasses and threading, registered'
    value: (instances allSatisfy: [:each | each notNil]).
  UserGlobals at: #'Grail_cmi_instances' put: instances.
  UserGlobals at: #'Grail_cmi_dep_instance' put: (mods at: 'grail_cmi_dep' otherwise: nil).
  check value: 'A: script.py imported grail_cmi_dep, registered'
    value: (UserGlobals at: #'Grail_cmi_dep_instance') notNil.
  "Un-register them as scripts/deployFrameworks.gs did: the instance and the
  hash go, the classes and the instance stay committed."
  #('reprlib' 're' 'dataclasses' 'threading' 'grail_cmi_dep') do: unregister.
] on: AbstractException do: [:e |
  failures add: 'A: raised ' , e class name , ': ' , e messageText asString.
  e return: nil].
UserGlobals at: #'Grail_cmi_failures' put: failures size.
check value: 'A: commits' value: System commitTransaction.
UserGlobals at: #'Grail_cmi_failures' put: failures size.
System commitTransaction.
%
logout

! ===========================================================================
! Session A2 -- run the app's top file in the app.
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
| out failures check root app main |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
root := UserGlobals at: #'Grail_cmi_root'.
app := UserGlobals at: #'Grail_cmi_app'.
[
  System gemEnvironmentVariable: 'GEMDB_NAMESPACE' put: app.
  main := importlib runPath: root , '/app/top.py'.
  #(#use_helper #use_helper_names #use_local #use_nested #use_host_direct #use_host_local #use_kinds) do: [:k |
    UserGlobals at: ('Grail_cmi_app_' , k) asSymbol put: (main @env1:___pyAttrLoad___: k)].
  check value: 'A2: the app''s __main__ is committed with its functions' value: System commitTransaction.
  check value: 'A2: and is' value: main isCommitted.
] ensure: [
  System gemEnvironmentVariable: 'GEMDB_NAMESPACE' put: ''.
  System abortTransaction.
  UserGlobals at: #'Grail_cmi_failures'
    put: (UserGlobals at: #'Grail_cmi_failures' otherwise: 1) + failures size.
  System commitTransaction].
%
logout

! ===========================================================================
! Session B -- fresh, outside the app.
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
| out failures check call root runs it dep sinst r written instances |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
"safe(f, n) from the script: repr of the answer, or 'ERR <type>: <message>'."
call := [:key :n |
  ((UserGlobals at: #'Grail_cmi_script_safe')
    @env1:___pyCallValue___: { UserGlobals at: key . n } kw: nil) @env1:__str__].
root := UserGlobals at: #'Grail_cmi_root'.
runs := [(GsFile openReadOnServer: root , '/runs.log') contents].
instances := UserGlobals at: #'Grail_cmi_instances'.
it := instances first.
dep := UserGlobals at: #'Grail_cmi_dep_instance'.
[
  check value: 'B: a fresh session starts with nothing to commit' value: System needsCommit not.
  "#2768: reprlib is un-registered and committed."
  r := call value: #'Grail_cmi_script_use_repr' value: 3.
  check value: 'B: reprlib.Repr().repr([1, 2, 3]) from a committed caller (#2768)' value: r asString = '''[1, 2, 3]'''.
  sinst := module ___sessionInstances___ at: it class otherwise: nil.
  check value: 'B: Repr''s module is the committed reprlib, adopted, not a new one' value: sinst == it.
  written := (System _writtenObjects ifNil: [#()]) size.
  check value: 'B: and nothing was written (255 objects before the fix)' value: written = 0.
  check value: 'B: nor left to commit' value: System needsCommit not.
  check value: 'B: the adopted reprlib does not take the name in sys.modules'
    value: ((importlib @env1:modules) includesKey: 'reprlib') not.
  "All four modules."
  r := call value: #'Grail_cmi_script_use_modules' value: 3.
  check value: 'B: re, dataclasses, threading and reprlib answer from a committed caller'
    value: r asString = '(''c-b'', (3, 0), True, ''MainThread'', ''[1, 2]'')'.
  instances with: #('reprlib' 're' 'dataclasses' 'threading') do: [:inst :nm |
    check value: 'B: ' , nm , ' is its committed instance, or untouched, never a new one'
      value: ((module ___sessionInstances___ at: inst class otherwise: inst) == inst)].
  check value: 'B: and none of them wrote anything' value: (System _writtenObjects ifNil: [#()]) size = 0.
  check value: 'B: nor left anything to commit' value: System needsCommit not.
  "The same with a module of our own, whose body leaves a trace."
  r := call value: #'Grail_cmi_script_use_dep' value: 4.
  check value: 'B: an un-registered module''s method reads its committed global' value: r asString = '(''dep'', 4, ''dep'')'.
  check value: 'B: and its body did not run' value: (module ___sessionInstances___ at: dep class otherwise: nil) == dep.
  "The function-names record (#2407) works with the class record: a def the
  body made under a class-body if keeps its def-time name, not <closure>."
  r := call value: #'Grail_cmi_script_use_dep_names' value: 4.
  check value: 'B: the adopted module''s body-made function has its def-time __qualname__'
    value: r asString = '(''dep'', ''Dep.guarded'')'.
  "#2853: the app's code, from a session not in the app."
  r := call value: #'Grail_cmi_app_use_helper' value: 7.
  check value: 'B: an app module''s method reads its committed global outside the app (#2853)'
    value: r asString = '(''helperk'', 7, ''helper'')'.
  r := call value: #'Grail_cmi_app_use_helper_names' value: 7.
  check value: 'B: and its body-made function has its def-time __qualname__ outside the app'
    value: r asString = '(''helper'', ''HelperK.guarded'')'.
  r := call value: #'Grail_cmi_app_use_host_direct' value: 7.
  check value: 'B: an app''s module-level class reads the app''s __main__ globals outside the app'
    value: r asString = '(''host-direct'', 7, ''top'')'.
  r := call value: #'Grail_cmi_app_use_nested' value: 7.
  check value: 'B: an app''s nested def answers outside the app' value: r asString = '(''nested'', 7, ''top'')'.
  r := call value: #'Grail_cmi_app_use_local' value: 7.
  check value: 'B: an app''s local class reads the app''s __main__ globals outside the app (#2586)'
    value: r asString = '(''a'', 7, ''top'')'.
  r := call value: #'Grail_cmi_app_use_host_local' value: 7.
  check value: 'B: an app''s local class in a method reads the app''s __main__ globals outside the app'
    value: r asString = '(''host-local'', 7, ''top'')'.
  r := call value: #'Grail_cmi_app_use_kinds' value: 7.
  check value: 'B: and every kind of code of an app''s local class does'
    value: r asString = '(''kinds'', 7, ''top'', ''top'', ''top'', ''top'', ''top'', ''top'', ''top'')'.
  "#1662: a script run outside an app keeps its globals to itself."
  r := call value: #'Grail_cmi_script_use_host_direct' value: 5.
  check value: 'B: a script''s module-level class raises NameError for its globals (#1662)'
    value: (r asString beginsWith: 'ERR NameError').
  r := call value: #'Grail_cmi_script_use_nested' value: 5.
  check value: 'B: a script''s nested def reads its committed globals' value: r asString = '(''nested'', 5, ''script'')'.
  "#2586: a local class's method reads the module its class statement ran in,
  as the nested def above does: the script's committed instance."
  r := call value: #'Grail_cmi_script_use_local' value: 5.
  check value: 'B: a script''s local class reads its committed globals (#2586)'
    value: r asString = '(''a'', 5, ''script'')'.
  r := call value: #'Grail_cmi_script_use_kinds' value: 5.
  check value: 'B: so do its classmethod, staticmethod, property, if-def, lambda, body and method annotation'
    value: r asString = '(''kinds'', 5, ''script'', ''script'', ''script'', ''script'', ''script'', ''script'', ''script'')'.
  r := call value: #'Grail_cmi_script_use_deep' value: 5.
  check value: 'B: and a local class in its method, and a class nested in its body'
    value: r asString = '(''deep'', 5, ''script'', ''script'')'.
  r := call value: #'Grail_cmi_script_use_inherited' value: 5.
  check value: 'B: and its method copied to a joined class, and reached through super()'
    value: r asString = '(''inherited'', 5, ''script'', ''script'')'.
  r := call value: #'Grail_cmi_script_use_valuedefs' value: 5.
  check value: 'B: and its defs bound as values: in a body that calls locals() (#2840), and one it deletes'
    value: r asString = '(''valuedefs'', 5, ''script'', ''script'')'.
  r := call value: #'Grail_cmi_script_use_host_local' value: 5.
  check value: 'B: a script''s local class inside a method does not read a global'
    value: (r asString beginsWith: 'ERR NameError').
  check value: 'B: no body ran again: not the script, not the app''s, not a module''s'
    value: runs value = 'script
grail_cmi_dep
top
grail_cmi_helper
'.
  check value: 'B: nothing written' value: (System _writtenObjects ifNil: [#()]) size = 0.
  check value: 'B: nor left to commit' value: System needsCommit not.
  "After another file ran as __main__, the script's local classes still read
  the script's globals.  On the text arm their methods, compiled at class
  build, used to name this session's __main__ -- other.py's module -- and
  read ITS globals: ('a', 6, 'other') (#2586)."
  importlib runPath: root , '/other.py'.
  r := call value: #'Grail_cmi_script_use_local' value: 6.
  check value: 'B: after other.py ran, a script''s local class still reads the script''s globals'
    value: r asString = '(''a'', 6, ''script'')'.
  r := call value: #'Grail_cmi_script_use_kinds' value: 6.
  check value: 'B: and so does the rest of its code'
    value: r asString = '(''kinds'', 6, ''script'', ''script'', ''script'', ''script'', ''script'', ''script'', ''script'')'.
  r := call value: #'Grail_cmi_script_use_deep' value: 6.
  check value: 'B: and its nested local classes'
    value: r asString = '(''deep'', 6, ''script'', ''script'')'.
  r := call value: #'Grail_cmi_script_use_valuedefs' value: 6.
  check value: 'B: and its defs bound as values'
    value: r asString = '(''valuedefs'', 6, ''script'', ''script'')'.
  r := call value: #'Grail_cmi_script_use_host_local' value: 6.
  check value: 'B: after other.py ran, a local class in a script''s method raises NameError, never reads other.py''s global'
    value: (r asString beginsWith: 'ERR NameError').
  r := call value: #'Grail_cmi_script_use_host_direct' value: 6.
  check value: 'B: after other.py ran, the script''s module-level class still raises NameError'
    value: (r asString beginsWith: 'ERR NameError').
] on: AbstractException do: [:e |
  failures add: 'B: raised ' , e class name , ': ' , e messageText asString.
  e return: nil].
System abortTransaction.
UserGlobals at: #'Grail_cmi_failures'
  put: (UserGlobals at: #'Grail_cmi_failures' otherwise: 1) + failures size.
System commitTransaction.
%
logout

! ===========================================================================
! Session C -- forget grail_cmi_dep while a committed instance uses its class.
! ===========================================================================
login
run
importlib ___forgetCanonicalModule___: 'grail_cmi_dep'.
System commitTransaction
%
logout

! ===========================================================================
! Session D -- the forgotten module's committed method: NameError, no re-run.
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
| out failures check root before r |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
root := UserGlobals at: #'Grail_cmi_root'.
before := (GsFile openReadOnServer: root , '/runs.log') contents.
[
  r := ((UserGlobals at: #'Grail_cmi_script_safe')
    @env1:___pyCallValue___: { UserGlobals at: #'Grail_cmi_script_use_dep' . 8 } kw: nil) @env1:__str__.
  check value: 'D: a forgotten module''s committed method raises NameError for its global'
    value: (r asString beginsWith: 'ERR NameError') & (r asString includesString: 'DTAG').
  check value: 'D: and its body did not run'
    value: (GsFile openReadOnServer: root , '/runs.log') contents = before.
  check value: 'D: nothing left to commit' value: System needsCommit not.
] on: AbstractException do: [:e |
  failures add: 'D: raised ' , e class name , ': ' , e messageText asString.
  e return: nil].
System abortTransaction.
UserGlobals at: #'Grail_cmi_failures'
  put: (UserGlobals at: #'Grail_cmi_failures' otherwise: 1) + failures size.
System commitTransaction.
%
logout

! ===========================================================================
! Session E -- joined the app: every row answers.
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
| out failures check root before call |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
root := UserGlobals at: #'Grail_cmi_root'.
call := [:key :n |
  ((UserGlobals at: #'Grail_cmi_script_safe')
    @env1:___pyCallValue___: { UserGlobals at: key . n } kw: nil) @env1:__str__].
before := (GsFile openReadOnServer: root , '/runs.log') contents.
[
  importlib ___grailSetApp___: (UserGlobals at: #'Grail_cmi_app').
  check value: 'E: in the app, an app module''s method answers'
    value: (call value: #'Grail_cmi_app_use_helper' value: 8) asString = '(''helperk'', 8, ''helper'')'.
  check value: 'E: and its body-made function has its def-time __qualname__'
    value: (call value: #'Grail_cmi_app_use_helper_names' value: 8) asString = '(''helper'', ''HelperK.guarded'')'.
  check value: 'E: a local class answers'
    value: (call value: #'Grail_cmi_app_use_local' value: 8) asString = '(''a'', 8, ''top'')'.
  check value: 'E: a nested def answers'
    value: (call value: #'Grail_cmi_app_use_nested' value: 8) asString = '(''nested'', 8, ''top'')'.
  check value: 'E: a module-level class answers'
    value: (call value: #'Grail_cmi_app_use_host_direct' value: 8) asString = '(''host-direct'', 8, ''top'')'.
  check value: 'E: a local class in a method answers'
    value: (call value: #'Grail_cmi_app_use_host_local' value: 8) asString = '(''host-local'', 8, ''top'')'.
  check value: 'E: every kind of code of a local class answers'
    value: (call value: #'Grail_cmi_app_use_kinds' value: 8) asString
      = '(''kinds'', 8, ''top'', ''top'', ''top'', ''top'', ''top'', ''top'', ''top'')'.
  check value: 'E: no body ran' value: (GsFile openReadOnServer: root , '/runs.log') contents = before.
  check value: 'E: nothing left to commit' value: System needsCommit not.
] on: AbstractException do: [:e |
  failures add: 'E: raised ' , e class name , ': ' , e messageText asString.
  e return: nil].
System abortTransaction.
importlib ___grailUseApp___: nil.
UserGlobals at: #'Grail_cmi_failures'
  put: (UserGlobals at: #'Grail_cmi_failures' otherwise: 1) + failures size.
System commitTransaction.
%
logout

! ===========================================================================
! Session F -- cleanup (always), then the verdict.
! ===========================================================================
login
run
| out root app apps found mods hashes failures |
out := GsFile stdout.
root := UserGlobals at: #'Grail_cmi_root' otherwise: nil.
app := UserGlobals at: #'Grail_cmi_app' otherwise: nil.
failures := UserGlobals at: #'Grail_cmi_failures' otherwise: 1.
"The four modules as session A found them: each name registered with that
instance and hash, or not registered."
found := UserGlobals at: #'Grail_cmi_registered' otherwise: nil.
mods := importlib ___canonicalModules___.
hashes := importlib ___canonicalModuleHashes___.
found ifNotNil: [
  (mods keys select: [:k | #('reprlib' 're' 'dataclasses' 'threading')
      anySatisfy: [:nm | k asString = nm or: [k asString beginsWith: nm , '.']]]) do: [:k |
    mods removeKey: k ifAbsent: [].
    hashes removeKey: k ifAbsent: []].
  found keysAndValuesDo: [:k :pair |
    mods at: k put: (pair at: 1).
    (pair at: 2) ifNotNil: [:h | hashes at: k put: h]]].
importlib ___forgetCanonicalModule___: 'grail_cmi_dep'.
apps := UserGlobals at: #'GrailApps' otherwise: nil.
(apps notNil and: [app notNil]) ifTrue: [apps removeKey: app ifAbsent: []].
(UserGlobals keys select: [:k | k asString beginsWith: 'Grail_cmi_']) do: [:k |
  UserGlobals removeKey: k ifAbsent: []].
root ifNotNil: [
  #('/runs.log' '/script.py' '/grail_cmi_dep.py' '/other.py' '/app/top.py' '/app/grail_cmi_helper.py') do: [:f |
    [GsFile removeServerFile: root , f] on: Error do: [:e | e return: nil]].
  [GsFile removeServerDirectory: root , '/app'] on: Error do: [:e | e return: nil].
  [GsFile removeServerDirectory: root] on: Error do: [:e | e return: nil]].
System commitTransaction ifFalse: [failures := failures + 1. out nextPutAll: '  FAIL  F: the cleanup commits'; cr].
failures = 0
  ifTrue: [
    out nextPutAll: 'Committed module instances: all checks passed.'; cr.
    ExitClientError signal: 'committed module instance test passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'Committed module instances FAILED: '; print: failures;
      nextPutAll: ' check(s) (see FAIL above).'; cr.
    ExitClientError signal: 'committed module instance test failed!' status: 1]
%
logout
! Reachable only when the run aborted before its ExitClientError status
! report -- fail loudly instead of exit 0.
exit 1
