output pushnew runSessionLocalAttrsTest.out
! file tests/scripts/runSessionLocalAttrsTest.gs
!
! Class-level __session_local__ (docs/Persistent_Modules_and_Classes.md D15):
! after a module is built, a store to a named instance attribute of a committed
! object is the session's.  It is never written to the object, it survives an
! abort, and a new session reads what the module body stored.  A plain list,
! dict or set is copied into the session before it can be mutated.  A store
! made while a module body runs goes to the object and drops the session's
! value, and a body's change to a container the session copied is made to
! the object's.  logging declares it on Filterer, Handler, Manager and
! Logger (#3495), so configuring logging dirties nothing.
!
! Three sessions, so it cannot be SUnit.  Session 1 deploys a fixture module,
! changes its committed objects and logging, and commits something else.
! Session 2 reads the objects back, then imports a module whose body changes
! containers it holds copies of, and commits.  Session 3 reads what was
! committed.  Leaves the repository clean.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session 1 -- deploy the fixture; change its objects and logging; commit.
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
| out evalPython failures check checkR r tmpDir path file |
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
checkR := [:label :got :want |
  check value: label value: got = want.
  got = want ifFalse: [out nextPutAll: '        got:  ', got printString; cr;
    nextPutAll: '        want: ', want printString; cr]].

tmpDir := importlib grailTmpDir.
path := tmpDir , '/grail_session_local_fixture.py'.
(GsFile existsOnServer: path) == true ifTrue: [GsFile removeServerFile: path].
file := GsFile open: path mode: 'wb' onClient: false.
file nextPutAll: 'class Settings:
    __session_local__ = ("level", "items", "tags")

    def __init__(self, level):
        self.level = level
        self.items = []
        self.tags = {}
        self.note = "stored"


class Child(Settings):
    __session_local__ = ["extra"]

    def __init__(self, level):
        super().__init__(level)
        self.extra = "body"


class Plain(Settings):
    pass


shared = Settings(10)
shared.items.append("body")
shared.tags["made"] = "body"
early_items = shared.items
child = Child(20)
plain = Plain(30)
'; close.
path := tmpDir , '/grail_session_local_fixture2.py'.
(GsFile existsOnServer: path) == true ifTrue: [GsFile removeServerFile: path].
file := GsFile open: path mode: 'wb' onClient: false.
file nextPutAll: 'import grail_session_local_fixture as m

m.shared.level = 99
seen = m.shared.level
'; close.
path := tmpDir , '/grail_session_local_fixture3.py'.
(GsFile existsOnServer: path) == true ifTrue: [GsFile removeServerFile: path].
file := GsFile open: path mode: 'wb' onClient: false.
file nextPutAll: 'import logging
import grail_session_local_fixture as m

m.shared.items.append("body3")
seen_items = list(m.shared.items)
lib = logging.getLogger("grail.session_local.lib")
'; close.
"SELF-HEAL: a run that died before its cleanup left these behind."
importlib ___forgetCanonicalModule___: 'grail_session_local_fixture3'.
importlib ___forgetCanonicalModule___: 'grail_session_local_fixture2'.
importlib ___forgetCanonicalModule___: 'grail_session_local_fixture'.
evalPython value: '
import gemdb
gemdb.root.pop("session_local_test", None)
'.
System commit.

evalPython value: 'import sys
if "' , tmpDir , '" not in sys.path:
    sys.path.append("' , tmpDir , '")
import grail_session_local_fixture'.
System commit.

r := evalPython value: '
import gemdb
import grail_session_local_fixture as m
s = m.shared
r = [s.level, s.items, s.tags, gemdb.needs_commit()]
repr(r)
'.
checkR value: 'the body''s stores are the object''s, and committed with it' value: r value: '[10, [''body''], {''made'': ''body''}, False]'.

r := evalPython value: '
import gemdb
import grail_session_local_fixture as m
s = m.shared
s.level = 5
s.items.append("s1")
s.tags["s1"] = 1
m.child.extra = "s1"
m.child.level = 21
m.plain.level = 31
r = [s.level, s.items, s.tags, m.child.extra, m.child.level, m.plain.level,
     gemdb.needs_commit()]
repr(r)
'.
checkR value: 'stores and in-place mutation after the build are the session''s, not writes' value: r value: '[5, [''body'', ''s1''], {''made'': ''body'', ''s1'': 1}, ''s1'', 21, 31, False]'.

r := evalPython value: '
import grail_session_local_fixture as m
s = m.shared
a = s.items
b = s.items
repr([a is b, m.early_items is a, m.early_items])
'.
checkR value: 'a session reads one copy; a reference the body took is the committed list' value: r value: '[True, False, [''body'']]'.

r := evalPython value: '
import grail_session_local_fixture as m
s = m.shared
s.note = "plain"
import gemdb
dirty = gemdb.needs_commit()
gemdb.abort()
repr([dirty, s.note])
'.
checkR value: 'an undeclared attribute is still an ordinary write' value: r value: '[True, ''stored'']'.

r := evalPython value: '
import gemdb
import grail_session_local_fixture as m
s = m.shared
del s.tags
r = [hasattr(s, "tags"), sorted(vars(s)), gemdb.needs_commit()]
gemdb.abort()
r.append(s.level)
r.append(hasattr(s, "tags"))
repr(r)
'.
checkR value: 'a delete is the session''s; vars() shows the session''s view; an abort keeps it' value: r value: '[False, [''items'', ''level'', ''note''], False, 5, False]'.

r := evalPython value: '
import gemdb
from grail_session_local_fixture import Settings
n = Settings(1)
n.level = 2
n.items.append("new")
gemdb.root["session_local_test"] = {"new": n, "emptydict": {}}
gemdb.commit()
repr([n.level, n.items, gemdb.needs_commit()])
'.
checkR value: 'an object made in the session stores into itself, and commits with what it holds' value: r value: '[2, [''new''], False]'.

"Bind logging and commit first, so the check below sees only what
configuring it does: a module an unfinished local redeploy left stale is
rebuilt by its first import, and that rebuild is a write of its own.  No
warm-up beyond that: the first runtime getLogger copies the committed
Manager's EMPTY loggerDict, and copying an empty committed dict used to
write it (PyDict >> ___order___) -- once per install, which this check
is what caught."
evalPython value: 'import logging'.
System commit.
r := evalPython value: '
import gemdb, logging
logging.warning("session-local logging check")
root = logging.getLogger()
r = [len(root.handlers), root.level]
root.setLevel(logging.DEBUG)
lg = logging.getLogger("grail.session_local.probe")
lg.setLevel(logging.ERROR)
r.append(lg.isEnabledFor(logging.WARNING))
r.append(gemdb.needs_commit())
repr(r)
'.
checkR value: 'configuring logging writes nothing: an implicit basicConfig, setLevel, getLogger' value: r value: '[1, 30, False, False]'.
(r endsWith: 'True]') ifTrue: [
  out nextPutAll: '        written:'.
  (System _writtenObjects copyFrom: 1 to: (System _writtenObjects size min: 16)) do: [:o |
    out nextPutAll: ' '; nextPutAll: o class name asString].
  out cr].
evalPython value: '
import gemdb
gemdb.root["session_local_test"]["mark"] = 1
gemdb.commit()
'.

"REFUSALS: a name both declared and slotted, or both kinds."
r := evalPython value: '
out = []
for src in ["class A:\n    __slots__ = (\"x\",)\n    __session_local__ = (\"x\",)\n",
            "class B:\n    __transient__ = (\"x\",)\n    __session_local__ = (\"x\",)\n",
            "from grail_session_local_fixture import Settings\nclass C(Settings):\n    __slots__ = (\"level\",)\n"]:
    try:
        exec(src, {})
        out.append("accepted")
    except ValueError as e:
        out.append("ValueError")
repr(out)
'.
checkR value: 'a name in __slots__ and __session_local__, or in both kinds, is refused' value: r value: '[''ValueError'', ''ValueError'', ''ValueError'']'.

out cr.
failures isEmpty ifFalse: [
  out nextPutAll: 'session-local session-1 checks FAILED:'; cr.
  failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr].
  ExitClientError signal: 'session-local test failed!' status: 1].
out nextPutAll: 'session-local session 1: all checks passed.'; cr.
%
logout

! ===========================================================================
! Session 2 -- a fresh session sees what the bodies stored, not session 1.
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
| out evalPython failures check checkR r tmpDir |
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
checkR := [:label :got :want |
  check value: label value: got = want.
  got = want ifFalse: [out nextPutAll: '        got:  ', got printString; cr;
    nextPutAll: '        want: ', want printString; cr]].
tmpDir := importlib grailTmpDir.

[ evalPython value: 'import sys
if "' , tmpDir , '" not in sys.path:
    sys.path.append("' , tmpDir , '")
import grail_session_local_fixture'.

  r := evalPython value: '
import gemdb
import grail_session_local_fixture as m
s = m.shared
new = gemdb.root["session_local_test"]["new"]
r = [s.level, s.items, s.tags, m.child.extra, m.child.level, m.plain.level,
     new.level, new.items]
repr(r)
'.
  checkR value: 'a new session reads what the body stored, none of session 1''s changes' value: r value: '[10, [''body''], {''made'': ''body''}, ''body'', 20, 30, 2, [''new'']]'.

  r := evalPython value: '
import gemdb, logging
root = logging.getLogger()
r = [len(root.handlers), root.level, logging.getLogger("grail.session_local.probe").level]
logging.basicConfig(level=logging.INFO)
r += [len(root.handlers), root.level, gemdb.needs_commit()]
repr(r)
'.
  checkR value: 'logging: session 1''s configuration is not here, and basicConfig works' value: r value: '[0, 30, 0, 1, 20, False]'.

  r := evalPython value: '
import gemdb
gemdb.abort()
d = gemdb.root["session_local_test"]["emptydict"]
r = [list(d), d.copy(), len(d), gemdb.needs_commit()]
repr(r)
'.
  checkR value: 'reading or copying a committed empty dict writes nothing' value: r value: '[[], {}, 0, False]'.

  "A BODY'S store goes to the object and drops this session's value:
  fixture2's body sets shared.level after this session did."
  r := evalPython value: '
import gemdb
import grail_session_local_fixture as m
m.shared.level = 50
before = [m.shared.level, gemdb.needs_commit()]
import grail_session_local_fixture2 as m2
repr(before + [m2.seen, m.shared.level])
'.
  checkR value: 'a module body''s store is the object''s and replaces the session''s value' value: r value: '[50, False, 99, 99]'.
] ensure: [System abortTransaction].

"A BODY'S change to a container this session holds a copy of is the
object's: this session copied shared.items above and copies the
Manager's loggerDict here (a runtime getLogger), then fixture3's body
appends to the list and makes a logger.  The body sees the object's
list, the session sees its own change and the body's, and the commit
writes only the body's (session 3 reads it back).  Before, the body's
change landed in the session's copy, so the committed Manager never held
the module's logger, and a later session's getLogger made a second one."
r := evalPython value: '
import gemdb, logging
import grail_session_local_fixture as m
m.shared.items.append("s2")
rt = logging.getLogger("grail.session_local.rt")
before = gemdb.needs_commit()
import grail_session_local_fixture3 as m3
r = [before, m3.seen_items, m.shared.items,
     logging.getLogger("grail.session_local.lib") is m3.lib,
     logging.getLogger("grail.session_local.rt") is rt]
gemdb.commit()
repr(r)
'.
checkR value: 'a module body changes the object''s container; the session''s copy shows both' value: r value: '[False, [''body'', ''body3''], [''body'', ''s2'', ''body3''], True, True]'.

out cr.
failures isEmpty ifFalse: [
  out nextPutAll: 'session-local session-2 checks FAILED:'; cr.
  failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr].
  ExitClientError signal: 'session-local test failed!' status: 1].
out nextPutAll: 'session-local session 2: all checks passed.'; cr.
%
logout

! ===========================================================================
! Session 3 -- what session 2's module body did is committed; its own is not.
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
| out evalPython failures check checkR r tmpDir |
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
checkR := [:label :got :want |
  check value: label value: got = want.
  got = want ifFalse: [out nextPutAll: '        got:  ', got printString; cr;
    nextPutAll: '        want: ', want printString; cr]].
tmpDir := importlib grailTmpDir.

[ evalPython value: 'import sys
if "' , tmpDir , '" not in sys.path:
    sys.path.append("' , tmpDir , '")
import grail_session_local_fixture'.

  r := evalPython value: '
import logging
import grail_session_local_fixture as m
import grail_session_local_fixture3 as m3
repr([m.shared.items,
      logging.getLogger("grail.session_local.lib") is m3.lib,
      "grail.session_local.rt" in logging.Logger.manager.loggerDict])
'.
  checkR value: 'a new session reads the body''s change, not the session''s: the module''s logger is getLogger''s' value: r value: '[[''body'', ''body3''], True, False]'.
] ensure: [
  System abortTransaction.
  evalPython value: '
import gemdb
gemdb.root.pop("session_local_test", None)
'.
  "fixture3's logger is in the committed Manager: only a module body
  changes that, so the cleanup runs as one."
  importlib ___pushInitializingModule___: 'grail_session_local_cleanup'.
  [evalPython value: '
import logging
logging.Logger.manager.loggerDict.pop("grail.session_local.lib", None)
'] ensure: [importlib ___popInitializingModule___].
  System commit.
  importlib ___forgetCanonicalModule___: 'grail_session_local_fixture3'.
  importlib ___forgetCanonicalModule___: 'grail_session_local_fixture2'.
  importlib ___forgetCanonicalModule___: 'grail_session_local_fixture'.
  System commit.
  GsFile removeServerFile: tmpDir , '/grail_session_local_fixture.py'.
  GsFile removeServerFile: tmpDir , '/grail_session_local_fixture2.py'.
  GsFile removeServerFile: tmpDir , '/grail_session_local_fixture3.py'].

out cr.
failures isEmpty
  ifTrue: [
    out nextPutAll: 'session-local test: all checks passed.'; cr.
    ExitClientError signal: 'session-local test passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'session-local test FAILED:'; cr.
    failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr].
    ExitClientError signal: 'session-local test failed!' status: 1].
%
logout
! Reachable only when the run aborted before its ExitClientError status
! report -- fail loudly instead of exit 0.
exit 1
