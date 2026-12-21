output pushnew runDirectInstallTest.out
! file tests/scripts/runDirectInstallTest.gs
!
! The exit-gate test of plan step P4.6 (IR-only codegen): class methods install
! DIRECTLY, by def id, with no source literal in the committed class build.
!
! A module-scope class's build runs one statement per IR def,
! ``importlib ___irInstallDef: #'<id>' on: <cls> check: <n> category: ...''
! (P4.6b).  In the session that compiled it, the id is this session's deferred
! registration.  In a LATER session a committed class statement that runs --
! an app ``__main__'' re-run whose class probe misses, because the class sits
! in a module-level ``if'' that only now takes its branch -- has nothing
! registered, and the def is rebuilt from the module's source by id
! (``ii:rebuilt'').  Before P4.6b the statement carried the method's text and
! compiled it.
!
! Not an SUnit test: every property here is about what a COMMIT keeps and what
! a FRESH session finds.
!
! Session 1 runs the top file in the app ``grail_directinstall_<user>'' and
! commits: its module-scope classes, and its helper module's, install directly
! and their class helpers carry no method source.  Session 2 re-runs it
! unchanged (nothing compiled, installed or written), then sets the committed
! global the late class's ``if'' reads and re-runs it again (that class is
! rebuilt by id), reloads the helper module (cold: direct installs from this
! session's registrations), and imports a module, aborts and imports it again
! (cold both times).  Session 3 is P4.6c's: it calls committed functions that
! define a method-local class and a PEP 695 class, with no memo of their
! builds -- the enclosing def is rebuilt from its source, then the memo serves
! -- and edits the helper module's file; session 4 calls the edited module's
! committed code and gets the D4 ImportError.  (The module-level PEP 695 class
! is in the helper module: a re-run of a top file holding one rebuilds and
! rewrites it every time.)  Sessions 5 to 7 edit only the body of a method-
! local class, in an untracked module, so that a name its method annotation
! reads is no longer bound in the class: a function kept from before the edit
! is refused rather than handed the edited body's annotations table, and the
! edited module's table is built and later rebuilt by id.  The last session
! cleans up and reports.
!
! The IR checks apply on the IR arm; with GRAIL_IR_CODEGEN=0 a module-scope
! class keeps its text path, and only the values are checked.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session 1 -- the first run of the top file in the app.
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
| out failures check user root app write main apps ns helper ir installs idsOf literalFree values irBody anns |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
"Per-user names: several worktrees share one stone and /tmp."
user := System myUserProfile userId asString.
app := 'grail_directinstall_' , user.
root := '/tmp/' , app.
"Self-heal: dropping the app drops everything a killed run left in it."
apps := UserGlobals at: #'GrailApps' otherwise: nil.
apps ifNotNil: [apps removeKey: app ifAbsent: []].
System commitTransaction ifFalse: [self error: 'the self-heal commit failed'].
[GsFile createServerDirectory: root] on: Error do: [:e | e return: nil].
UserGlobals at: #'Grail_directinstall_root' put: root.
UserGlobals at: #'Grail_directinstall_app' put: app.
write := [:path :src | | f | f := GsFile openWriteOnServer: path. f nextPutAll: src. f close].
write value: root , '/helper.py' value: 'x: int = 1


class Helped:
    def twice(self, x: int) -> int:
        return 2 * x

    @classmethod
    def label(cls):
        return cls.__name__


def helped_value():
    return (Helped().twice(4), Helped.label())


class Box[T]:
    def get(self):
        return "box"


def make_generic(n):
    class G[T]:
        def get(self):
            return ("g", n)
    return G


def use_generic(n):
    return make_generic(n)().get()
'.
write value: root , '/helper2.py' value: 'class Again:
    def three(self):
        return 3


def again_value():
    return Again().three()
'.
"The values below are CPython 3.14's for this file."
write value: root , '/main.py' value: 'import helper


class Plain:
    def hello(self, x):
        return ("hello", x)


class Sides:
    @classmethod
    def make(cls, a):
        return ("make", cls.__name__, a)

    @staticmethod
    def add(a, b):
        return a + b

    @property
    def p(self):
        return getattr(self, "_p", None)

    @p.setter
    def p(self, v):
        self._p = ("p", v)


class Redefined:
    def f(self):
        return 1

    def f(self):
        return 2


if globals().get("take_late"):
    class Late:
        def v(self) -> str:
            return "late"
    late_value = Late().v()
    late_annotations = Late.v.__annotations__

if "made" not in globals():
    made = []
    for i in range(2):
        class Looped:
            def v(self):
                return ("v", len(made))
        made.append(Looped)


def make_local(n):
    class Local:
        def m(self):
            return ("local", n)
    return Local


def use_local(n):
    return make_local(n)().m()


def values():
    s = Sides()
    s.p = 3
    return (Plain().hello(1), Sides.make(1), Sides.add(2, 3), s.p, Redefined().f(),
            [c().v() for c in made], make_local(5)().m(), helper.Box().get(),
            helper.helped_value())
'.

"Whether the helpers of the named module-scope classes on a module's class
are free of method sources: no String literal of one or its blocks is the
source of one of its class's IR defs, and none sends the literal install
statement while each sends the direct one.  Kept as source and evaluated in
each session that asks (a block with outer temps does not commit)."
UserGlobals at: #'Grail_directinstall_literalFree' put: '[:mod :names | | walk sourcesIn sends idsOf hs ok |
  walk := nil.
  walk := [:m :acc |
    acc add: m.
    m literals do: [:lit | | b |
      b := (lit isKindOf: ExecBlock) ifTrue: [lit method] ifFalse: [lit].
      ((b isKindOf: GsNMethod) and: [(acc includesIdentical: b) not]) ifTrue: [walk value: b value: acc]].
    acc].
  sourcesIn := [:h | | sels |
    sels := Set new.
    (walk value: h value: IdentitySet new) do: [:m |
      m literals do: [:lit |
        ((lit isKindOf: String) and: [(lit isKindOf: Symbol) not
          and: [lit includesString: ''<grailPython>'']]) ifTrue: [ | toks ws |
            toks := ((lit subStrings: (String with: Character lf)) first)
              subStrings: (String with: Character space with: Character tab).
            toks isEmpty ifFalse: [
              ws := WriteStream on: String new.
              (toks first last == $:)
                ifTrue: [1 to: toks size by: 2 do: [:i | ws nextPutAll: (toks at: i)]]
                ifFalse: [ws nextPutAll: toks first].
              sels add: ws contents asSymbol]]]].
    sels].
  sends := [:h :sel | (walk value: h value: IdentitySet new) anySatisfy: [:m | m _selectorPool includes: sel]].
  idsOf := [:cls | | sels |
    sels := Set new.
    { cls. cls class } do: [:c |
      (c methodDictForEnv: 1) keysAndValuesDo: [:sel :meth |
        ((importlib ___irDefIdOf___: meth) notNil
          and: [(BaseException ___classBodyHelperClassNameFor___: sel) isNil]) ifTrue: [sels add: sel]]].
    sels].
  hs := OrderedCollection new.
  { mod class. mod class class } do: [:c |
    (c methodDictForEnv: 1) keysAndValuesDo: [:sel :meth |
      ((BaseException ___classBodyHelperClassNameFor___: sel)
        ifNil: [false] ifNotNil: [:n | names includes: n asString]) ifTrue: [hs add: meth]]].
  ok := hs size = names size.
  hs do: [:h | | cls irs |
    cls := mod @env1:___pyAttrLoad___: (BaseException ___classBodyHelperClassNameFor___: h selector) asSymbol.
    irs := idsOf value: cls.
    ok := ok and: [irs notEmpty
      and: [((sourcesIn value: h) select: [:x | irs includes: x]) isEmpty
      and: [(sends value: h value: #''___irInstallDef:on:or:category:'') not
      and: [sends value: h value: #''___irInstallDef:on:check:category:'']]]]].
  ok]'.
literalFree := (UserGlobals at: #'Grail_directinstall_literalFree') evaluate.
"Whether a module's body and its classes' annotations tables were built
through IR: every method in category 'Grail-Module Body' of the module class
(``initialize'' and each statement helper, the annotate store's
``___irModStmt_0___'' among them), and each named class's class-side
``___methodAnnotationsTable___''.  Kept as source like literalFree."
UserGlobals at: #'Grail_directinstall_irBody' put: '[:mod :classNames | | c body ok |
  c := mod class.
  body := OrderedCollection new.
  (c methodDictForEnv: 1) keysAndValuesDo: [:sel :m |
    ((c categoryOfSelector: sel environmentId: 1) asString = ''Grail-Module Body'')
      ifTrue: [body add: m]].
  ok := body notEmpty and: [body allSatisfy: [:m | BaseException ___isIRPythonMethod___: m]].
  classNames do: [:n | | cls m |
    cls := mod @env1:___pyAttrLoad___: n asSymbol.
    m := cls class compiledMethodAt: #''___methodAnnotationsTable___'' environmentId: 1 otherwise: nil.
    ok := ok and: [m notNil and: [BaseException ___isIRPythonMethod___: m]]].
  ok]'.
irBody := (UserGlobals at: #'Grail_directinstall_irBody') evaluate.
idsOf := [:cls | | sels |
  sels := Set new.
  { cls. cls class } do: [:c |
    (c methodDictForEnv: 1) keysAndValuesDo: [:sel :meth |
      ((importlib ___irDefIdOf___: meth) notNil
        and: [(BaseException ___classBodyHelperClassNameFor___: sel) isNil]) ifTrue: [sels add: sel]]].
  sels].

ir := importlib ___irCodegenEnabled___.
System gemEnvironmentVariable: 'GEMDB_NAMESPACE' put: app.
importlib ___irStatsReset___.
main := importlib runPath: root , '/main.py'.
ns := importlib ___grailNamespace___.
check value: 'the top file runs as the app''s canonical __main__'
  value: (((ns at: #'GrailCanonicalModules') at: '__main__' otherwise: nil) == main).
helper := (ns at: #'GrailCanonicalModules') at: 'helper' otherwise: nil.
check value: 'its helper module is the app''s' value: helper notNil.
values := ((main @env1:___pyAttrLoad___: #'values') @env1:__call__) @env1:__repr__.
check value: 'the values are CPython''s'
  value: values asString = '((''hello'', 1), (''make'', ''Sides'', 1), 5, (''p'', 3), 2, [(''v'', 2), (''v'', 2)], (''local'', 5), ''box'', (8, ''Helped''))'.
"The helper module's own annotations and a method's, as CPython 3.14 reports
them."
anns := { (helper @env1:___pyAttrLoad___: #'__annotations__') @env1:__repr__.
  (((helper @env1:___pyAttrLoad___: #'Helped') @env1:___pyAttrLoad___: #'twice')
    @env1:___pyAttrLoad___: #'__annotations__') @env1:__repr__ }.
check value: 'the annotations are CPython''s'
  value: (anns collect: [:a | a asString]) = #('{''x'': <class ''int''>}' '{''x'': <class ''int''>, ''return'': <class ''int''>}').
ir ifTrue: [
  "The module bodies, the annotate store included, and the annotations
  table of each class with annotated methods, are IR methods: nothing in a
  module body or a class build was compiled from text (the plan's D1)."
  check value: 'the top file''s module body is all IR'
    value: (irBody value: main value: #()).
  check value: 'the helper module''s body, its annotate store and its class''s annotations table are IR'
    value: ((irBody value: helper value: #('Helped'))
      and: [helper class includesSelector: #'___irModStmt_0___' environmentId: 1]).
  installs := importlib ___irStats___ at: #installs.
  out nextPutAll: '  installs: ' , installs printString; cr.
  check value: 'every install resolved from this session''s builds (deferred, id cache, memo)'
    value: (installs keys allSatisfy: [:k | #('deferred' 'id-cache' 'memo') includes: k]).
  check value: 'the class in the loop ran again from the id cache'
    value: (installs at: 'id-cache' otherwise: 0) = 1.
  check value: 'the top file''s module-scope class helpers carry no method source'
    value: (literalFree value: main value: #('Plain' 'Sides' 'Redefined' 'Looped')).
  check value: 'nor does its helper module''s'
    value: (literalFree value: helper value: #('Helped')).
  check value: 'the redefined def installed is the last one, through IR'
    value: ((idsOf value: (main @env1:___pyAttrLoad___: #'Redefined')) includes: #'f').
  "P4.6c: method-local and PEP 695 classes install directly too, so no
  method of either module, nor any block or class helper below one, sends
  the literal statement."
  check value: 'no method of either module sends the literal install statement'
    value: ({ main. helper } allSatisfy: [:mod | | walk seen |
      seen := IdentitySet new.
      walk := nil.
      walk := [:m |
        (seen includesIdentical: m) ifFalse: [
          seen add: m.
          m literals do: [:lit | | x |
            x := (lit isKindOf: ExecBlock) ifTrue: [lit method] ifFalse: [lit].
            (x isKindOf: GsNMethod) ifTrue: [walk value: x]]]].
      { mod class. mod class class } do: [:c | (c methodDictForEnv: 1) do: [:m | walk value: m]].
      (seen anySatisfy: [:m | m _selectorPool includes: #'___irInstallDef:on:or:category:']) not
        and: [seen anySatisfy: [:m | m _selectorPool includes: #'___irInstallDef:on:check:category:']]])].
check value: 'the first run commits' value: System commitTransaction.

failures isEmpty ifFalse: [
  out nextPutAll: 'Session 1 failures:'; cr.
  failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
System abortTransaction.
UserGlobals at: #'Grail_directinstall_failures' put: failures size.
System commit
%
logout

! ===========================================================================
! Session 2 -- re-runs: unchanged, then with the late class's branch taken;
! a reload; an abort and a re-import.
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
| out evalPython failures check root app ns committed main ir installs late literalFree r helper2 oldClass irBody reloaded |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
root := UserGlobals at: #'Grail_directinstall_root'.
app := UserGlobals at: #'Grail_directinstall_app'.
literalFree := (UserGlobals at: #'Grail_directinstall_literalFree') evaluate.
irBody := (UserGlobals at: #'Grail_directinstall_irBody') evaluate.
ir := importlib ___irCodegenEnabled___.
ns := importlib ___grailAppNamed___: app create: false.
committed := (ns at: #'GrailCanonicalModules') at: '__main__'.
System gemEnvironmentVariable: 'GEMDB_NAMESPACE' put: app.
"Session setup, as runAppMainTest.gs does it: the reinstall of committed
dispatchers is not the re-run."
object ___grailInstallRecordedSelfSendOverrides___.
importlib ___irStatsReset___.
importlib ___irBuilderCacheReset___.

"1. Unchanged: every class probe hits."
main := importlib runPath: root , '/main.py'.
check value: 'a re-run runs over the committed globals' value: main == committed.
check value: 'an unchanged re-run writes nothing' value: System needsCommit not.
check value: 'it compiles nothing'
  value: ((importlib ___irStats___ at: #compiled) = 0
    and: [(importlib ___irStats___ at: #fallbacks) = 0]).
check value: 'and runs no install statement' value: (importlib ___irStats___ at: #installs) isEmpty.

"2. The late class's branch now taken: its statement probe-misses, and with
nothing registered in this session its def is rebuilt from the source by id."
evalPython value: 'import gemdb
gemdb.root["take_late"] = True'.
check value: 'the flag commits' value: System commitTransaction.
importlib ___irStatsReset___.
main := importlib runPath: root , '/main.py'.
check value: 'the re-run with the branch taken is the same __main__' value: main == committed.
check value: 'the late class works' value: (main dynamicInstVarAt: #'late_value') = 'late'.
check value: 'and its annotations are CPython''s'
  value: ((main dynamicInstVarAt: #'late_annotations') @env1:__repr__) asString = '{''return'': <class ''str''>}'.
check value: 'and nothing was compiled for it' value: (importlib ___irStats___ at: #compiled) = 0.
ir ifTrue: [
  installs := importlib ___irStats___ at: #installs.
  out nextPutAll: '  installs: ' , installs printString; cr.
  "Its def and its annotations table."
  check value: 'its def and its annotations table were rebuilt by id, and nothing else was installed'
    value: (installs size = 1 and: [(installs at: 'rebuilt' otherwise: 0) = 2]).
  late := main @env1:___pyAttrLoad___: #'Late'.
  check value: 'the rebuilt method carries its def id'
    value: (importlib ___irDefIdOf___: (late compiledMethodAt: #'v' environmentId: 1)) notNil.
  check value: 'and the rebuilt annotations table is IR'
    value: (BaseException ___isIRPythonMethod___:
      (late class compiledMethodAt: #'___methodAnnotationsTable___' environmentId: 1))].
check value: 'the late run commits' value: System commitTransaction.

"3. importlib.reload of the helper module: a cold build, direct installs
from this session's own registrations."
importlib ___irStatsReset___.
r := evalPython value: 'import importlib, helper
importlib.reload(helper)
helper.helped_value()'.
check value: 'the reloaded helper works' value: (r @env1:__repr__) asString = '(8, ''Helped'')'.
reloaded := (importlib ___grailNamespace___ at: #'GrailCanonicalModules') at: 'helper'.
check value: 'and its annotations are CPython''s'
  value: ((reloaded @env1:___pyAttrLoad___: #'__annotations__') @env1:__repr__) asString
    = '{''x'': <class ''int''>}'.
ir ifTrue: [
  installs := importlib ___irStats___ at: #installs.
  out nextPutAll: '  installs: ' , installs printString; cr.
  "Helped's two defs and its annotations table; the memo install is the PEP
  695 class's (P4.6c)."
  check value: 'the reload installed from its own registrations'
    value: ((installs at: 'deferred' otherwise: 0) = 3
      and: [installs keys allSatisfy: [:k | #('deferred' 'memo') includes: k]]).
  check value: 'and its class helper carries no method source'
    value: (literalFree value: reloaded value: #('Helped')).
  check value: 'the reloaded body, its annotate store and the annotations table are IR'
    value: ((irBody value: reloaded value: #('Helped'))
      and: [reloaded class includesSelector: #'___irModStmt_0___' environmentId: 1])].
System abortTransaction.

"4. A module imported, the import aborted, the module imported again: both
imports cold, both installing from their own registrations."
importlib ___irStatsReset___.
r := evalPython value: 'import helper2
helper2.again_value()'.
check value: 'a new module imports' value: r = 3.
oldClass := (importlib @env1:lookupModule: 'helper2') class.
evalPython value: 'import gemdb
gemdb.abort()'.
r := evalPython value: 'import helper2
helper2.again_value()'.
check value: 'and imports again after an abort' value: r = 3.
check value: 'as a fresh module class'
  value: (importlib @env1:lookupModule: 'helper2') class ~~ oldClass.
ir ifTrue: [
  installs := importlib ___irStats___ at: #installs.
  out nextPutAll: '  installs: ' , installs printString; cr.
  check value: 'both imports installed from their own registrations'
    value: (installs size = 1 and: [(installs at: 'deferred' otherwise: 0) = 2])].
System abortTransaction.

failures isEmpty ifFalse: [
  out nextPutAll: 'Session 2 failures:'; cr.
  failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
UserGlobals at: #'Grail_directinstall_failures'
  put: (UserGlobals at: #'Grail_directinstall_failures' otherwise: 1) + failures size.
System commit
%
logout

! ===========================================================================
! Session 3 -- P4.6c: method-local and PEP 695 classes from committed code,
! in a session that has no memo of their builds.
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
| out failures check root app ns main helper ir installs idsOf local generic r stats write src |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
idsOf := [:cls | | sels |
  sels := Set new.
  { cls. cls class } do: [:c |
    (c methodDictForEnv: 1) keysAndValuesDo: [:sel :meth |
      ((importlib ___irDefIdOf___: meth) notNil
        and: [(BaseException ___classBodyHelperClassNameFor___: sel) isNil]) ifTrue: [sels add: sel]]].
  sels].
root := UserGlobals at: #'Grail_directinstall_root'.
app := UserGlobals at: #'Grail_directinstall_app'.
ir := importlib ___irCodegenEnabled___.
ns := importlib ___grailAppNamed___: app create: false.
main := (ns at: #'GrailCanonicalModules') at: '__main__'.
helper := (ns at: #'GrailCanonicalModules') at: 'helper'.
System gemEnvironmentVariable: 'GEMDB_NAMESPACE' put: app.
"A session that joins the app without running its top file, as a worker does."
importlib ___grailSetApp___: app.
"Session setup, as session 2's: the reinstall of committed dispatchers is not
the call."
object ___grailInstallRecordedSelfSendOverrides___.
importlib ___irStatsReset___.
importlib ___irBuilderCacheReset___.
check value: 'the session starts with no memo'
  value: ((SessionTemps current at: #'___grailIRSharedMethods___' otherwise: nil)
    ifNil: [true] ifNotNil: [:t | t isEmpty]).

"1. A committed function's local class: the first call rebuilds the function
from its source, which makes the memo; the next ones find the memo."
r := (main @env1:___pyAttrLoad___: #'use_local') @env1:__call__: 5.
check value: 'the local class is CPython''s' value: (r @env1:__repr__) asString = '(''local'', 5)'.
ir ifTrue: [
  installs := (importlib ___irStats___ at: #installs) copy.
  out nextPutAll: '  installs: ' , installs printString; cr.
  check value: 'the first call rebuilt the enclosing def, once'
    value: (installs size = 1 and: [(installs at: 'rebuilt' otherwise: 0) = 1])].
local := (main @env1:___pyAttrLoad___: #'make_local') @env1:__call__: 6.
r := (main @env1:___pyAttrLoad___: #'use_local') @env1:__call__: 6.
check value: 'and again' value: (r @env1:__repr__) asString = '(''local'', 6)'.
ir ifTrue: [
  installs := importlib ___irStats___ at: #installs.
  out nextPutAll: '  installs: ' , installs printString; cr.
  check value: 'the later calls found the memo'
    value: (installs size = 2 and: [(installs at: 'rebuilt' otherwise: 0) = 1
      and: [(installs at: 'memo' otherwise: 0) = 2]]).
  check value: 'its method is IR, with its def id' value: ((idsOf value: local) includes: #'m')].

"2. A committed function's PEP 695 class, in the helper module: the same."
importlib ___irStatsReset___.
r := (helper @env1:___pyAttrLoad___: #'use_generic') @env1:__call__: 7.
check value: 'the PEP 695 class is CPython''s' value: (r @env1:__repr__) asString = '(''g'', 7)'.
generic := (helper @env1:___pyAttrLoad___: #'make_generic') @env1:__call__: 8.
ir ifTrue: [
  installs := importlib ___irStats___ at: #installs.
  out nextPutAll: '  installs: ' , installs printString; cr.
  check value: 'rebuilt once, then the memo'
    value: (installs size = 2 and: [(installs at: 'rebuilt' otherwise: 0) = 1
      and: [(installs at: 'memo' otherwise: 0) = 1]]).
  check value: 'its method is IR, with its def id' value: ((idsOf value: generic) includes: #'get')].
stats := importlib ___irStats___.
check value: 'nothing was compiled or fell back'
  value: ((stats at: #compiled) = 0 and: [(stats at: #fallbacks) = 0]).
check value: 'and nothing persistent was written' value: System needsCommit not.

"3. The helper module's file changes -- the PEP 695 class's method, to a
text of the same length, so every offset stays -- and session 4 runs its
committed code."
src := (GsFile openReadOnServer: root , '/helper.py') contents.
write := [:path :text | | f | f := GsFile openWriteOnServer: path. f nextPutAll: text. f close].
write value: root , '/helper.py' value: (src copyReplaceAll: 'return ("g", n)' with: 'return ("G", n)').
System abortTransaction.

failures isEmpty ifFalse: [
  out nextPutAll: 'Session 3 failures:'; cr.
  failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
UserGlobals at: #'Grail_directinstall_failures'
  put: (UserGlobals at: #'Grail_directinstall_failures' otherwise: 1) + failures size.
System commit
%
logout

! ===========================================================================
! Session 4 -- the edited module's committed code builds its class (P4.6 D4,
! the behaviour change D5 accepts): with no memo, the class cannot be rebuilt
! from a source that is no longer the one compiled, and the install raises.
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
| out failures check app ns helper ir raised r installs |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
app := UserGlobals at: #'Grail_directinstall_app'.
ir := importlib ___irCodegenEnabled___.
ns := importlib ___grailAppNamed___: app create: false.
helper := (ns at: #'GrailCanonicalModules') at: 'helper'.
System gemEnvironmentVariable: 'GEMDB_NAMESPACE' put: app.
"A session that joins the app without running its top file, as a worker does."
importlib ___grailSetApp___: app.
object ___grailInstallRecordedSelfSendOverrides___.
importlib ___irStatsReset___.
raised := nil.
r := [(helper @env1:___pyAttrLoad___: #'use_generic') @env1:__call__: 9]
  on: BaseException do: [:ex | raised := ex. ex return: nil].
ir
  ifTrue: [
    installs := importlib ___irStats___ at: #installs.
    out nextPutAll: '  installs: ' , installs printString; cr.
    raised ifNotNil: [out nextPutAll: '  raised: ' , raised messageText asString; cr].
    check value: 'the install raises ImportError'
      value: (raised notNil and: [raised class == ImportError]).
    check value: 'naming the method, the module, why, and the remedy'
      value: (raised notNil and: [
        #('''get''' '''helper''' 'hash-mismatch' 'importlib.reload')
          allSatisfy: [:s | raised messageText asString includesString: s]]).
    check value: 'counted as a refusal'
      value: (installs at: 'rebuild-refused:hash-mismatch' otherwise: 0) = 1]
  ifFalse: [
    "The text arm compiled the class's text into the def: it runs the old code."
    check value: 'the text arm runs the committed code' value: (raised isNil and: [r notNil])].
System abortTransaction.

failures isEmpty ifFalse: [
  out nextPutAll: 'Session 4 failures:'; cr.
  failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
UserGlobals at: #'Grail_directinstall_failures'
  put: (UserGlobals at: #'Grail_directinstall_failures' otherwise: 1) + failures size.
System commit
%
logout

! ===========================================================================
! Sessions 5 to 7 -- a method-local class's annotations table when only the
! class BODY changed.  A method annotation that reads a name the class body
! binds reads the class (CPython's annotation scope); one it does not bind
! reads the module.  So which table a class statement needs depends on its
! body as well as on its annotations, and the table's check value covers
! both.
!
! The check is what vouches for a rebuild by id when the module is
! UNTRACKED -- un-registered, as deployFrameworks.gs un-registers re,
! threading, dataclasses and itertools -- since its file then has no recorded
! hash to judge it by.  annot.py's ``K.f'' is annotated ``-> N''; the module
! binds N = str and, before the edit, K's body binds N = int.  The edit
! renames that binding to M (same length, so every offset stays).  CPython
! 3.14: a ``make'' kept from before the edit still answers int, and the
! edited module answers str.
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
| out failures check evalPython root app write r |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
root := UserGlobals at: #'Grail_directinstall_root'.
app := UserGlobals at: #'Grail_directinstall_app'.
System gemEnvironmentVariable: 'GEMDB_NAMESPACE' put: app.
importlib ___grailSetApp___: app.
object ___grailInstallRecordedSelfSendOverrides___.
write := [:path :text | | f | f := GsFile openWriteOnServer: path. f nextPutAll: text. f close].
write value: root , '/annot.py' value: 'N = str


def make():
    class K:
        N = int

        def f(self) -> N:
            return 1
    return K
'.
r := evalPython value: 'import sys
sys.path.insert(0, "' , root , '")
import annot, gemdb
gemdb.root["old_make"] = annot.make
annot.make().f.__annotations__'.
check value: 'the class binds the name its method annotation reads'
  value: (r @env1:__repr__) asString = '{''return'': <class ''int''>}'.
importlib ___forgetCanonicalModule___: 'annot'.
check value: 'the module, un-registered, is untracked'
  value: (importlib ___isTrackedModule___: 'annot') not.
check value: 'and the function kept from it commits' value: System commitTransaction.

failures isEmpty ifFalse: [
  out nextPutAll: 'Session 5 failures:'; cr.
  failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
UserGlobals at: #'Grail_directinstall_failures'
  put: (UserGlobals at: #'Grail_directinstall_failures' otherwise: 1) + failures size.
System commit
%
logout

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
| out failures check evalPython root app src write r raised installs ir k |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
evalPython := [:s |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: s.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
root := UserGlobals at: #'Grail_directinstall_root'.
app := UserGlobals at: #'Grail_directinstall_app'.
ir := importlib ___irCodegenEnabled___.
System gemEnvironmentVariable: 'GEMDB_NAMESPACE' put: app.
importlib ___grailSetApp___: app.
object ___grailInstallRecordedSelfSendOverrides___.
"1. The edit, in a fresh session: K's body no longer binds N."
src := (GsFile openReadOnServer: root , '/annot.py') contents.
write := [:path :text | | f | f := GsFile openWriteOnServer: path. f nextPutAll: text. f close].
write value: root , '/annot.py' value: (src copyReplaceAll: '        N = int' with: '        M = int').
"2. The committed make from before the edit: no memo, an untracked module,
so its class statement is rebuilt by id from the edited file, which only the
check can judge.  The edited file's f is the one compiled; its table is not."
importlib ___irStatsReset___.
raised := nil.
r := [evalPython value: 'import gemdb
gemdb.root["old_make"]().f.__annotations__']
  on: BaseException do: [:ex | raised := ex. ex return: nil].
raised ifNotNil: [out nextPutAll: '  raised: ' , raised messageText asString; cr].
r ifNotNil: [out nextPutAll: '  answered: ' , (r @env1:__repr__) asString; cr].
ir
  ifTrue: [
    installs := importlib ___irStats___ at: #installs.
    out nextPutAll: '  installs: ' , installs printString; cr.
    check value: 'the old class''s annotations table is refused, not built from the edited body'
      value: (raised notNil and: [raised class == ImportError
        and: [#('___methodAnnotationsTable___' '''annot''' 'check-mismatch')
          allSatisfy: [:s | raised messageText asString includesString: s]]]).
    check value: 'counted as a refusal, after its unchanged def was rebuilt'
      value: ((installs at: 'rebuild-refused:check-mismatch' otherwise: 0) = 1
        and: [(installs at: 'rebuilt' otherwise: 0) = 1])]
  ifFalse: [
    "The text arm compiled the class's text into the def, so the old class
    would read its own N, as CPython's does -- but not here: it compiles the
    table at run time against the module's class by name, which does not
    resolve for an un-registered module, and the table becomes a stub (the
    annotations read {}).  That is #2586's text-arm gap, with or without the
    edit, and the IR arm does not have it; only that the old code runs is
    checked."
    check value: 'the text arm runs the old code' value: raised isNil].
System abortTransaction.
"3. The edited module, imported again: its own build, and CPython's answer."
importlib ___irStatsReset___.
r := evalPython value: 'import sys
sys.path.insert(0, "' , root , '")
import annot
annot.make().f.__annotations__'.
check value: 'the edited module''s annotation reads the module''s N, as CPython''s does'
  value: (r @env1:__repr__) asString = '{''return'': <class ''str''>}'.
ir ifTrue: [
  installs := importlib ___irStats___ at: #installs.
  out nextPutAll: '  installs: ' , installs printString; cr.
  check value: 'its class came from the import''s own build'
    value: (installs keys allSatisfy: [:x | x = 'memo']).
  k := (((importlib ___grailNamespace___ at: #'GrailCanonicalModules') at: 'annot')
    @env1:___pyAttrLoad___: #'make') @env1:__call__.
  check value: 'and its annotations table is IR'
    value: (BaseException ___isIRPythonMethod___:
      (k class compiledMethodAt: #'___methodAnnotationsTable___' environmentId: 1))].
check value: 'the import commits' value: System commitTransaction.

failures isEmpty ifFalse: [
  out nextPutAll: 'Session 6 failures:'; cr.
  failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
UserGlobals at: #'Grail_directinstall_failures'
  put: (UserGlobals at: #'Grail_directinstall_failures' otherwise: 1) + failures size.
System commit
%
logout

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
| out failures check app ns annot r installs ir k |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
app := UserGlobals at: #'Grail_directinstall_app'.
ir := importlib ___irCodegenEnabled___.
ns := importlib ___grailAppNamed___: app create: false.
annot := (ns at: #'GrailCanonicalModules') at: 'annot'.
System gemEnvironmentVariable: 'GEMDB_NAMESPACE' put: app.
importlib ___grailSetApp___: app.
object ___grailInstallRecordedSelfSendOverrides___.
importlib ___irStatsReset___.
importlib ___irBuilderCacheReset___.
"The committed edited module's make, in a session with no memo: its class
statement is rebuilt by id from the file, the annotations table with it."
k := (annot @env1:___pyAttrLoad___: #'make') @env1:__call__.
r := (k @env1:___pyAttrLoad___: #'f') @env1:___pyAttrLoad___: #'__annotations__'.
check value: 'in a later session the annotation is still CPython''s'
  value: (r @env1:__repr__) asString = '{''return'': <class ''str''>}'.
ir ifTrue: [
  installs := importlib ___irStats___ at: #installs.
  out nextPutAll: '  installs: ' , installs printString; cr.
  "The first install rebuilds the enclosing def, which makes the memo; the
  other finds it."
  check value: 'its class statement was rebuilt by id, then the memo served'
    value: ((installs at: 'rebuilt' otherwise: 0) = 1
      and: [(installs at: 'memo' otherwise: 0) = 1 and: [installs size = 2]]).
  check value: 'and the rebuilt annotations table is IR'
    value: (BaseException ___isIRPythonMethod___:
      (k class compiledMethodAt: #'___methodAnnotationsTable___' environmentId: 1))].
System abortTransaction.

failures isEmpty ifFalse: [
  out nextPutAll: 'Session 7 failures:'; cr.
  failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
UserGlobals at: #'Grail_directinstall_failures'
  put: (UserGlobals at: #'Grail_directinstall_failures' otherwise: 1) + failures size.
System commit
%
logout

! ===========================================================================
! Cleanup and report.
! ===========================================================================
login
run
| out root app apps failures |
out := GsFile stdout.
root := UserGlobals at: #'Grail_directinstall_root'.
app := UserGlobals at: #'Grail_directinstall_app'.
failures := UserGlobals at: #'Grail_directinstall_failures' otherwise: 1.
System gemEnvironmentVariable: 'GEMDB_NAMESPACE' put: ''.
System abortTransaction.
importlib ___grailUseApp___: nil.
apps := UserGlobals at: #'GrailApps' otherwise: nil.
apps ifNotNil: [apps removeKey: app ifAbsent: []].
#('/main.py' '/helper.py' '/helper2.py' '/annot.py') do: [:f |
  [GsFile removeServerFile: root , f] on: Error do: [:e | e return: nil]].
[GsFile removeServerDirectory: root] on: Error do: [:e | e return: nil].
#(#'Grail_directinstall_root' #'Grail_directinstall_app' #'Grail_directinstall_failures'
  #'Grail_directinstall_literalFree' #'Grail_directinstall_irBody')
  do: [:k | UserGlobals removeKey: k ifAbsent: []].
System commit.
failures = 0
  ifTrue: [
    out nextPutAll: 'Direct class-method install: all checks passed.'; cr.
    ExitClientError signal: 'direct install passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'Direct class-method install FAILED: '; print: failures;
        nextPutAll: ' check(s).'; cr.
    ExitClientError signal: 'direct install failed!' status: 1]
%
logout
! Reachable only when the run aborted before its ExitClientError status
! report -- fail loudly instead of exit 0.
exit 1
