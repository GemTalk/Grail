output pushnew runClassSchemaTest.out
! file tests/scripts/runClassSchemaTest.gs
!
! Functional test for the CLASS-level half of gemdb.schema: the three
! refuse-at-import checks and the three commands that answer them --
! rebase(), drop_class() and rename_class().
!
! This cannot be an SUnit test.  Each command enumerates the instances it
! moves, which is a repository scan, and a scan aborts the transaction
! first; each also re-executes a module body and commits its own work.  So
! it needs a clean transaction and a session that may commit, which SUnit is
! not.  runSchemaTest.gs is the sibling for the ATTRIBUTE-level surface.
!
! Session 1 deploys a fixture module with a committed instance and then, for
! each class-level edit, checks that the import refuses and that the named
! command moves the data rather than stranding it.  Session 2 does what an
! install's redeploy (scripts/redeployModules.gs) does with a class the source
! stopped defining, for a module of its own.  Session 2b does the same where
! the instances are held by the refused module's own globals.  Session 3 logs
! in fresh and leaves the repository clean.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session 1 -- deploy the fixture, then drive gemdb.schema.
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
| out evalPython failures check noteAndClean path modName f r |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures add: label. out nextPutAll: '  FAIL  ', label; cr]].
"Every scanning operation needs a clean transaction, which is what the
documented workflow does (``gemdb.commit()'', then call).  This says whether
the step before it left anything, so a surprise is reported rather than
silently committed -- and then commits, so the next step tests what it means
to."
noteAndClean := [:label |
  System needsCommit ifTrue: [
    out nextPutAll: '  NOTE  ' , label , ' left the session dirty'; cr].
  System commitTransaction ifFalse: [self error: 'the ' , label , ' commit failed']].
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].

"Per-user path and module name: several worktrees share /tmp on one machine,
and a class outlives PythonModules (the canonical registry keeps it), so a
name another run left behind would start from that run's layout."
modName := 'grail_clsschema_' , System myUserProfile userId asString.
path := '/tmp/' , modName , '.py'.
UserGlobals at: #'Grail_clsschema_snap' put: importlib ___canonicalRegistrySnapshot___.
UserGlobals at: #'Grail_clsschema_path' put: path.
UserGlobals at: #'Grail_clsschema_mod' put: modName.

"Revision 1: Base, Other, Item(Base) and Gone.  ONE committed instance, an
Item; Gone is never instantiated, which is what lets drop_class succeed
without a garbage collection first -- the instance count comes from a
repository scan, and an unlinked object is still in the repository until it
is collected.  The classes and the instance are reached from the Python
snippets and from session 2 through gemdb.root, not through sys.modules."
f := GsFile openWriteOnServer: path.
f nextPutAll: 'import gemdb


class Base:
    def kind(self):
        return "base"


class Other:
    def kind(self):
        return "other"


class Item(Base):
    def __init__(self):
        self.a = 1
        self.b = 2


class Gone:
    def __init__(self):
        self.g = 9


gemdb.root["grail_cls_item"] = Item()
'.
f close.
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
importlib loadModuleFromPath: path name: modName.
System commitTransaction ifFalse: [^ self error: 'setup: the fixture commit failed'].

[
"1. A CHANGED BASE is refused at import, naming the class and the command."
f := GsFile openWriteOnServer: path.
f nextPutAll: 'import gemdb


class Base:
    def kind(self):
        return "base"


class Other:
    def kind(self):
        return "other"


class Item(Other):
    def __init__(self):
        self.a = 1
        self.b = 2


class Gone:
    def __init__(self):
        self.g = 9
'.
f close.
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
r := [importlib loadModuleFromPath: path name: modName. 'ran']
  on: ImportError do: [:ex | ex return: 'refused'].
check value: 'a changed base is refused at import' value: r = 'refused'.
System abortTransaction.

"2. rebase() performs it: the committed Item moves onto the rebuilt class,
keeps both values, and answers the NEW base's method."
r := evalPython value: '
import gemdb, gemdb.schema
gemdb.commit()
res = gemdb.schema.rebase("' , modName , '.Item")
it = gemdb.root["grail_cls_item"]
str(res["classes"]) + "," + str(res["instances"]) + "," + str(res["left_behind"]) + " " + \
    str(it.a) + "," + str(it.b) + " " + it.kind()
'.
check value: 'rebase() moves every instance onto the rebuilt class, values and new base intact'
  value: r = '1,1,0 1,2 other'.
check value: 'rebase() committed itself' value: System needsCommit not.
noteAndClean value: 'rebase()'.

"2b. The same for a base written with a SUBSCRIPT (#3858).  ``Base[int]'' is an
alias, no class, and a class it became the base of used to be replaced without
a word, with the committed Item left on the old one."
f := GsFile openWriteOnServer: path.
f nextPutAll: 'import gemdb
import types


class Base:
    __class_getitem__ = classmethod(types.GenericAlias)

    def kind(self):
        return "base"


class Other:
    def kind(self):
        return "other"


class Item(Base[int]):
    def __init__(self):
        self.a = 1
        self.b = 2


class Gone:
    def __init__(self):
        self.g = 9
'.
f close.
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
r := [importlib loadModuleFromPath: path name: modName. 'ran']
  on: ImportError do: [:ex | ex return: 'refused'].
check value: 'a base changed to a subscripted one is refused at import' value: r = 'refused'.
System abortTransaction.
r := evalPython value: '
import gemdb, gemdb.schema
gemdb.commit()
res = gemdb.schema.rebase("' , modName , '.Item")
it = gemdb.root["grail_cls_item"]
str(res["classes"]) + "," + str(res["instances"]) + "," + str(res["left_behind"]) + " " + \
    str(it.a) + "," + str(it.b) + " " + it.kind() + " " + str(type(it).__orig_bases__[0].__args__)
'.
check value: 'rebase() moves every instance onto a class with a subscripted base'
  value: r = '1,1,0 1,2 base (<class ''int''>,)'.
noteAndClean value: 'rebase() to a subscripted base'.

"2c. Another subscript is no base change: the class, and so the committed Item,
is kept, and says what the new source says."
f := GsFile openWriteOnServer: path.
f nextPutAll: 'import gemdb
import types


class Base:
    __class_getitem__ = classmethod(types.GenericAlias)

    def kind(self):
        return "base"


class Other:
    def kind(self):
        return "other"


class Item(Base[str]):
    def __init__(self):
        self.a = 1
        self.b = 2


class Gone:
    def __init__(self):
        self.g = 9
'.
f close.
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
r := [importlib loadModuleFromPath: path name: modName. 'ran']
  on: ImportError do: [:ex | ex return: 'refused'].
check value: 'a changed subscript is not refused' value: r = 'ran'.
r := evalPython value: '
import gemdb, sys
it = gemdb.root["grail_cls_item"]
str(type(it) is sys.modules["' , modName , '"].Item) + " " + str(type(it).__orig_bases__[0].__args__)
'.
check value: 'the class is kept, with the new __orig_bases__'
  value: r = 'True (<class ''str''>,)'.
noteAndClean value: 'the changed subscript'.

"2d. ...and back to a plain base, for the steps below."
f := GsFile openWriteOnServer: path.
f nextPutAll: 'import gemdb
import types


class Base:
    __class_getitem__ = classmethod(types.GenericAlias)

    def kind(self):
        return "base"


class Other:
    def kind(self):
        return "other"


class Item(Other):
    def __init__(self):
        self.a = 1
        self.b = 2


class Gone:
    def __init__(self):
        self.g = 9
'.
f close.
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
r := [importlib loadModuleFromPath: path name: modName. 'ran']
  on: ImportError do: [:ex | ex return: 'refused'].
check value: 'a subscripted base changed to another class is refused' value: r = 'refused'.
System abortTransaction.
r := evalPython value: '
import gemdb, gemdb.schema
gemdb.commit()
res = gemdb.schema.rebase("' , modName , '.Item")
it = gemdb.root["grail_cls_item"]
str(res["instances"]) + " " + it.kind() + " " + str(hasattr(type(it), "__orig_bases__"))
'.
check value: 'rebase() back to a plain base leaves no __orig_bases__' value: r = '1 other False'.
noteAndClean value: 'rebase() back'.

"3. A class REMOVED from the source is refused at import."
f := GsFile openWriteOnServer: path.
f nextPutAll: 'import gemdb


class Base:
    def kind(self):
        return "base"


class Other:
    def kind(self):
        return "other"


class Item(Other):
    def __init__(self):
        self.a = 1
        self.b = 2
'.
f close.
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
r := [importlib loadModuleFromPath: path name: modName. 'ran']
  on: ImportError do: [:ex | ex return: 'refused'].
check value: 'a class the source no longer defines is refused at import' value: r = 'refused'.
System abortTransaction.

"4. drop_class() REFUSES while an instance exists, and says so as a ValueError.
Item is the class with the committed instance."
r := evalPython value: '
import gemdb, gemdb.schema
gemdb.commit()
try:
    gemdb.schema.drop_class("' , modName , '.Item")
    verdict = "ran"
except ValueError:
    verdict = "refused"
verdict
'.
check value: 'drop_class() refuses while an instance exists, as a catchable ValueError'
  value: r = 'refused'.
noteAndClean value: 'the refused drop_class'.

"5. A class nothing was ever stored against goes straight through."
r := evalPython value: '
import gemdb, gemdb.schema
gemdb.commit()
res = gemdb.schema.drop_class("' , modName , '.Gone")
str(res["classes"]) + "," + str(res["instances"])
'.
check value: 'drop_class() forgets the class once nothing is stored against it'
  value: r = '1,0'.
check value: 'drop_class() committed itself' value: System needsCommit not.

"6. The same source now imports: the class it stopped defining is gone from
the schema too, so there is nothing left to refuse."
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
r := [importlib loadModuleFromPath: path name: modName. 'ran']
  on: ImportError do: [:ex | ex return: 'refused'].
check value: 'after drop_class the same source imports' value: r = 'ran'.
noteAndClean value: 'the import after drop_class'.

"7. RENAME a class: the source calls it Thing, and rename_class moves the
committed instance onto the new class -- a command, not a declaration,
because GemStone refuses to rename a class at all."
f := GsFile openWriteOnServer: path.
f nextPutAll: 'import gemdb


class Base:
    def kind(self):
        return "base"


class Other:
    def kind(self):
        return "other"


class Thing(Other):
    def __init__(self):
        self.a = 1
        self.b = 2
'.
f close.
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
r := [importlib loadModuleFromPath: path name: modName. 'ran']
  on: ImportError do: [:ex | ex return: 'refused'].
check value: 'the renamed-away class is refused at import too' value: r = 'refused'.
System abortTransaction.

r := evalPython value: '
import gemdb, gemdb.schema
gemdb.commit()
res = gemdb.schema.rename_class("' , modName , '.Item", "Thing")
it = gemdb.root["grail_cls_item"]
str(res["classes"]) + "," + str(res["instances"]) + "," + str(res["left_behind"]) + " " + \
    str(it.a) + "," + str(it.b) + " " + type(it).__name__
'.
check value: 'rename_class() moves the instances onto the class the new source defines'
  value: r = '1,1,0 1,2 Thing'.
check value: 'rename_class() committed itself' value: System needsCommit not.

"8. Whether the renamed source imports cleanly from here on is a question
for a FRESH session, and session 2 asks it.  Re-importing in THIS one would
only trip the unrelated deployed-module guard: rename_class re-executed the
body through reload:, which records the module's source hash, so a second
loadModuleFromPath: here is the ``removed from sys.modules in this session''
case rather than anything to do with the schema."
] ensure: [
  evalPython value: '
import gemdb
for k in ("grail_cls_item",):
    gemdb.root.pop(k, None)
gemdb.commit()
'.
  System commit
].

out cr.
failures isEmpty
  ifTrue: [
    out nextPutAll: 'gemdb.schema class-level test: all checks passed.'; cr]
  ifFalse: [
    out nextPutAll: 'gemdb.schema class-level test FAILED:'; cr.
    failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
UserGlobals at: #'Grail_clsschema_failures' put: failures size.
System commit
%
logout

! ===========================================================================
! Session 2 -- an install drops a vanished class nothing is stored against.
! ===========================================================================
! scripts/redeployModules.gs, after a refused rebuild, aborts and asks importlib
! ___grailDropUninhabitedVanishedClasses___, then rebuilds; this is that
! sequence.  A fresh login, because the refusal records its keys in
! SessionTemps, and a module of its own, so session 1's fixture and session 3's
! fresh import are untouched.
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
| out failures check evalPython path modName f r reg dropped load |
out := GsFile stdout.
failures := 0.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures := failures + 1. out nextPutAll: '  FAIL  ', label; cr]].
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
modName := 'grail_clsvanish_' , System myUserProfile userId asString.
path := '/tmp/' , modName , '.py'.
load := [:source |
  f := GsFile openWriteOnServer: path.
  f nextPutAll: source.
  f close.
  (importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
  [importlib loadModuleFromPath: path name: modName. 'ran']
    on: ImportError do: [:ex | ex return: 'refused']].
"Revision 1: Keep, Spare and Held, and one committed instance, a Held."
load value: 'import gemdb


class Keep:
    pass


class Spare:
    pass


class Held:
    pass


gemdb.root["grail_clsvanish_held"] = Held()
'.
System commitTransaction ifFalse: [^ self error: 'vanish setup: the fixture commit failed'].
[
"9. Spare and Held both vanish, and Held has an instance: nothing is dropped,
for the module is refused whatever else goes."
r := load value: 'class Keep:
    pass
'.
check value: 'two vanished classes are refused at import' value: r = 'refused'.
System abortTransaction.
dropped := importlib ___grailDropUninhabitedVanishedClasses___.
reg := importlib ___canonicalClassRegistry___.
check value: 'an install drops nothing while one vanished class holds an instance'
  value: (dropped isEmpty
    and: [(reg at: modName , '.Spare' otherwise: nil) notNil
    and: [(reg at: modName , '.Held' otherwise: nil) notNil]]).
check value: 'and writes nothing' value: System needsCommit not.

"10. Only Spare vanishes, and nothing is stored against it: it is dropped,
the module rebuilds, and the one commit carries both."
r := load value: 'class Keep:
    pass


class Held:
    pass
'.
check value: 'the uninhabited vanished class is refused at import too' value: r = 'refused'.
System abortTransaction.
dropped := importlib ___grailDropUninhabitedVanishedClasses___.
check value: 'an install drops the vanished class nothing is stored against'
  value: dropped asArray = (Array with: modName , '.Spare').
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
r := [importlib loadModuleFromPath: path name: modName. 'ran']
  on: ImportError do: [:ex | ex return: 'refused: ' , (ex messageText ifNil: [''])].
check value: 'and the module then rebuilds' value: r = 'ran'.
check value: 'and the rebuild commits the drop with it' value: System commitTransaction.
reg := importlib ___canonicalClassRegistry___.
check value: 'Spare has left the schema and Held has not'
  value: ((reg at: modName , '.Spare' otherwise: nil) isNil
    and: [(reg at: modName , '.Held' otherwise: nil) notNil]).
r := evalPython value: '
import gemdb, sys
str(type(gemdb.root["grail_clsvanish_held"]) is sys.modules["' , modName , '"].Held)
'.
check value: 'the stored Held is still an instance of the class the module defines'
  value: r = 'True'.
] ensure: [
  evalPython value: '
import gemdb
gemdb.root.pop("grail_clsvanish_held", None)
gemdb.commit()
'.
  [GsFile removeServerFile: path] on: Error do: [:e | ].
  (importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
  System commit
].
UserGlobals at: #'Grail_clsschema_failures'
  put: (UserGlobals at: #'Grail_clsschema_failures' otherwise: 1) + failures.
System commit
%
logout

! ===========================================================================
! Session 2b -- an install releases what only the refused module's globals
! held.
! ===========================================================================
! A vanished class's instances, held by the module's own globals, read as
! reachable after the abort that undoes the refused rebuild, though the
! rebuild drops or re-binds every one of those globals.  The install does what
! the rebuild would to them, commits that, scans again, and drops the class
! (importlib ___grailReleaseInstances___:heldBy:vanishing:).  Where an instance is also
! held somewhere else, the globals are put back and the refusal stands.
! Measured case: zipimport's _bootstrap = _FrozenNames(...).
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
| out failures check evalPython path modName f r reg dropped load inst names sameNames report |
out := GsFile stdout.
failures := 0.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures := failures + 1. out nextPutAll: '  FAIL  ', label; cr]].
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
modName := 'grail_clsreach_' , System myUserProfile userId asString.
path := '/tmp/' , modName , '.py'.
load := [:source |
  f := GsFile openWriteOnServer: path.
  f nextPutAll: source.
  f close.
  (importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
  [importlib loadModuleFromPath: path name: modName. 'ran']
    on: ImportError do: [:ex | ex return: 'refused']].
names := [:m | | pairs out2 |
  "Its globals' names, dunders aside, as a Set: compared as a set, because
  Unicode comparison mode orders Strings by ICU collation."
  out2 := Set new.
  pairs := m ___storedGlobalPairs___.
  1 to: pairs size by: 2 do: [:i |
    ((pairs at: i) asString beginsWith: '__') ifFalse: [out2 add: (pairs at: i) asString]].
  out2].
sameNames := [:set :expected | set size = expected size and: [expected allSatisfy: [:n | set includes: n]]].
report := OrderedCollection new.
"SELF-HEAL: a run that stopped part-way leaves its deployment behind."
importlib ___forgetCanonicalModule___: modName.
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
evalPython value: '
import gemdb
gemdb.root.pop("grail_clsreach_pin", None)
gemdb.root.pop("grail_clsreach_ghost", None)
gemdb.commit()
'.
System commit.
SessionTemps current at: #'GrailInstanceScanReport' put: [:msg | report add: msg].
"Revision 1: three instances of Gone, held by _only, by a list LIST holds, and
by held, which a dict that by_name names holds too; and a Pinned that
gemdb.root holds as well."
load value: 'import gemdb


class Keep:
    pass


class Gone:
    pass


class Pinned:
    pass


_only = Gone()
LIST = [Gone()]
held = Gone()
by_name = {"held": held}
_pin = Pinned()
gemdb.root["grail_clsreach_pin"] = _pin
'.
System commitTransaction ifFalse: [^ self error: 'reach setup: the fixture commit failed'].
inst := importlib ___canonicalModules___ at: modName otherwise: nil.
check value: 'the fixture is deployed' value: inst notNil.
[
"11. Gone and Pinned both vanish.  Gone's instances hang only from the
module, but Pinned's is in gemdb.root too: the globals go, the scan finds it
still reachable, and they are put back."
r := load value: 'import gemdb


class Keep:
    pass


held = None
'.
check value: 'two vanished classes are refused at import' value: r = 'refused'.
System abortTransaction.
dropped := importlib ___grailDropUninhabitedVanishedClasses___.
reg := importlib ___canonicalClassRegistry___.
check value: 'an install drops nothing while an instance is held elsewhere'
  value: (dropped isEmpty
    and: [(reg at: modName , '.Gone' otherwise: nil) notNil
    and: [(reg at: modName , '.Pinned' otherwise: nil) notNil]]).
check value: 'and the module keeps every global it had: got ' , (names value: inst) asArray printString
  value: (sameNames value: (names value: inst) value: #('Gone' 'Keep' 'LIST' 'Pinned' '_only' '_pin' 'by_name' 'gemdb' 'held')).
check value: 'held is still the Gone it was'
  value: (inst dynamicInstVarAt: #held) class == (reg at: modName , '.Gone').
check value: 'and nothing is left to commit' value: System needsCommit not.

"12. Only Gone vanishes, and held and by_name are re-bound: every instance is
released, Gone is dropped, the module rebuilds, and Pinned's instance is
untouched.  The scan finds one path for each object, so the instance held and
by_name both hold takes a second round."
report removeAll: report copy.
r := load value: 'import gemdb


class Keep:
    pass


class Pinned:
    pass


_pin = gemdb.root["grail_clsreach_pin"]
held = None
by_name = {}
'.
check value: 'the vanished class is refused at import' value: r = 'refused'.
System abortTransaction.
dropped := importlib ___grailDropUninhabitedVanishedClasses___.
check value: 'an install drops the vanished class only its module''s globals held: got '
    , dropped printString , ' ' , report asArray printString
  value: dropped asArray = (Array with: modName , '.Gone').
check value: 'and says what it scanned for'
  value: (report detect: [:m | (m indexOfSubCollection: modName , '.Gone: 3 instance(s) on disk' startingAt: 1) > 0]
    ifNone: [nil]) notNil.
check value: 'and releases the globals of the second path as well'
  value: (report select: [:m | m beginsWith: 'released']) size = 2.
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
r := [importlib loadModuleFromPath: path name: modName. 'ran']
  on: ImportError do: [:ex | ex return: 'refused: ' , (ex messageText ifNil: [''])].
check value: 'the module then rebuilds: ' , r printString value: r = 'ran'.
check value: 'and the rebuild commits' value: System commitTransaction.
reg := importlib ___canonicalClassRegistry___.
check value: 'Gone has left the schema and Pinned has not'
  value: ((reg at: modName , '.Gone' otherwise: nil) isNil
    and: [(reg at: modName , '.Pinned' otherwise: nil) notNil]).
check value: 'the module holds what its source binds: got ' , (names value: inst) asArray printString
  value: (sameNames value: (names value: inst) value: #('Keep' 'Pinned' '_pin' 'by_name' 'gemdb' 'held')).
r := evalPython value: '
import gemdb, sys
m = sys.modules["' , modName , '"]
str((m.held is None, m._pin is gemdb.root["grail_clsreach_pin"], type(m._pin) is m.Pinned))
'.
check value: 'held is None, and _pin is the stored Pinned: got ' , r printString
  value: r = '(True, True, True)'.

"13. A vanished class whose one instance was stored and then removed: it is
dead, but countInstances: still counts it until a garbage collection, which
read as inhabited.  The scan finds it dead and the class is dropped, with
nothing released."
r := load value: 'import gemdb


class Keep:
    pass


class Pinned:
    pass


class Ghost:
    pass


_pin = gemdb.root["grail_clsreach_pin"]
held = None
gemdb.root["grail_clsreach_ghost"] = Ghost()
'.
check value: 'a new class Ghost builds' value: r = 'ran'.
System commitTransaction ifFalse: [^ self error: 'reach setup: the Ghost commit failed'].
evalPython value: '
import gemdb
gemdb.root.pop("grail_clsreach_ghost")
gemdb.commit()
'.
report removeAll: report copy.
r := load value: 'import gemdb


class Keep:
    pass


class Pinned:
    pass


_pin = gemdb.root["grail_clsreach_pin"]
held = None
'.
check value: 'Ghost, vanished, is refused at import' value: r = 'refused'.
System abortTransaction.
dropped := importlib ___grailDropUninhabitedVanishedClasses___.
check value: 'an install drops the vanished class whose instance is dead: got '
    , dropped printString , ' ' , report asArray printString
  value: dropped asArray = (Array with: modName , '.Ghost').
check value: 'after the scan found it dead, with nothing released'
  value: ((report detect: [:m | (m indexOfSubCollection: 'Ghost: 1 dead, 0 reachable' startingAt: 1) > 0]
      ifNone: [nil]) notNil
    and: [(report detect: [:m | m beginsWith: 'released'] ifNone: [nil]) isNil]).
System abortTransaction.
] ensure: [
  SessionTemps current removeKey: #'GrailInstanceScanReport' ifAbsent: [].
  System abortTransaction.
  evalPython value: '
import gemdb
gemdb.root.pop("grail_clsreach_pin", None)
gemdb.root.pop("grail_clsreach_ghost", None)
gemdb.commit()
'.
  importlib ___forgetCanonicalModule___: modName.
  [GsFile removeServerFile: path] on: Error do: [:e | ].
  (importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
  System commit
].
UserGlobals at: #'Grail_clsschema_failures'
  put: (UserGlobals at: #'Grail_clsschema_failures' otherwise: 1) + failures.
System commit
%
logout

! ===========================================================================
! Session 2c -- an instance only another vanished class holds.
! ===========================================================================
! Two logins, because the class set is an RcIdentityBag: what one session adds
! and another removes stays in it until the removal is applied
! (importlib ___grailForgetVanishedClasses___:).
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
| out failures check evalPython path modName f r reg dropped load inst names report |
out := GsFile stdout.
failures := 0.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures := failures + 1. out nextPutAll: '  FAIL  ', label; cr]].
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
modName := 'grail_clsheld_' , System myUserProfile userId asString.
path := '/tmp/' , modName , '.py'.
load := [:source |
  f := GsFile openWriteOnServer: path.
  f nextPutAll: source.
  f close.
  (importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
  [importlib loadModuleFromPath: path name: modName. 'ran']
    on: ImportError do: [:ex | ex return: 'refused']].
names := [:m | | pairs out2 |
  "Its globals' names, dunders aside, as a Set: compared as a set, because
  Unicode comparison mode orders Strings by ICU collation."
  out2 := Set new.
  pairs := m ___storedGlobalPairs___.
  1 to: pairs size by: 2 do: [:i |
    ((pairs at: i) asString beginsWith: '__') ifFalse: [out2 add: (pairs at: i) asString]].
  out2].
"SELF-HEAL: a run that stopped part-way leaves its deployment behind."
importlib ___forgetCanonicalModule___: modName.
(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
evalPython value: '
import gemdb
gemdb.root.pop("grail_clsheld", None)
gemdb.commit()
'.
"14. Inner's one instance is an attribute of Outer, and both classes vanish.
While gemdb.root holds Outer itself nothing is dropped and both are put back;
after that, both go.  (Measured case: importlib._bootstrap_external's _Posix and
_PosixEnviron.)"
r := load value: 'import gemdb


class Keep:
    pass


class Inner:
    pass


class Outer:
    environ = Inner()


held = Outer()
gemdb.root["grail_clsheld"] = Outer
'.
check value: 'the new classes Inner and Outer build' value: r = 'ran'.
System commitTransaction ifFalse: [^ self error: 'held setup: the Outer commit failed'].
UserGlobals at: #'Grail_clsschema_failures'
  put: (UserGlobals at: #'Grail_clsschema_failures' otherwise: 1) + failures.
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
| out failures check evalPython path modName f r reg dropped load inst names report |
out := GsFile stdout.
failures := 0.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures := failures + 1. out nextPutAll: '  FAIL  ', label; cr]].
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
modName := 'grail_clsheld_' , System myUserProfile userId asString.
path := '/tmp/' , modName , '.py'.
load := [:source |
  f := GsFile openWriteOnServer: path.
  f nextPutAll: source.
  f close.
  (importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
  [importlib loadModuleFromPath: path name: modName. 'ran']
    on: ImportError do: [:ex | ex return: 'refused']].
names := [:m | | pairs out2 |
  "Its globals' names, dunders aside, as a Set: compared as a set, because
  Unicode comparison mode orders Strings by ICU collation."
  out2 := Set new.
  pairs := m ___storedGlobalPairs___.
  1 to: pairs size by: 2 do: [:i |
    ((pairs at: i) asString beginsWith: '__') ifFalse: [out2 add: (pairs at: i) asString]].
  out2].
inst := importlib ___canonicalModules___ at: modName otherwise: nil.
report := OrderedCollection new.
SessionTemps current at: #'GrailInstanceScanReport' put: [:msg | report add: msg].
[
#( false true ) do: [:released |
  released ifTrue: [evalPython value: '
import gemdb
gemdb.root.pop("grail_clsheld")
gemdb.commit()
'].
  report removeAll: report copy.
  r := load value: 'import gemdb


class Keep:
    pass


held = None
'.
  check value: 'Inner and Outer, vanished, are refused at import' value: r = 'refused'.
  System abortTransaction.
  dropped := importlib ___grailDropUninhabitedVanishedClasses___.
  reg := importlib ___canonicalClassRegistry___.
  released
    ifFalse: [
      check value: 'an install drops neither while the class is stored: got '
          , dropped printString , ' ' , report asArray printString
        value: dropped isEmpty.
      check value: 'and puts both classes and the globals back'
        value: ((reg at: modName , '.Inner' otherwise: nil) notNil
          and: [(reg at: modName , '.Outer' otherwise: nil) notNil
          and: [(names value: inst) includes: 'Outer']]).
      check value: 'with nothing left to commit' value: System needsCommit not]
    ifTrue: [
      check value: 'an install drops an instance''s class with the vanished class that held it: got '
          , dropped printString , ' ' , report asArray printString
        value: dropped size = 2.
      check value: 'and neither class is registered'
        value: ((reg at: modName , '.Inner' otherwise: nil) isNil
          and: [(reg at: modName , '.Outer' otherwise: nil) isNil])].
  System abortTransaction].
] ensure: [
  SessionTemps current removeKey: #'GrailInstanceScanReport' ifAbsent: [].
  System abortTransaction.
evalPython value: '
import gemdb
gemdb.root.pop("grail_clsheld", None)
gemdb.commit()
'.
  importlib ___forgetCanonicalModule___: modName.
  [GsFile removeServerFile: path] on: Error do: [:e | ].
  (importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
  System commit
].
UserGlobals at: #'Grail_clsschema_failures'
  put: (UserGlobals at: #'Grail_clsschema_failures' otherwise: 1) + failures.
System commit
%
logout

! ===========================================================================
! Session 2d -- a dropped class whose source comes back (#1230).
! ===========================================================================
! Remove a class, run drop_class, then check out the revision that still has it,
! as a bisect or a revert does.  The module's committed source hash was that
! revision's, so the import bound the committed instance without running the
! body: the class was there, but nothing registered it, and removing it again was
! not refused though an instance was stored.  Two logins: only a fresh session
! binds a committed instance.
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
| out failures check evalPython path modName f r reg load rev1 rev2 cls |
out := GsFile stdout.
failures := 0.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures := failures + 1. out nextPutAll: '  FAIL  ', label; cr]].
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
modName := 'grail_clsrevert_' , System myUserProfile userId asString.
path := '/tmp/' , modName , '.py'.
load := [:source |
  f := GsFile openWriteOnServer: path.
  f nextPutAll: source.
  f close.
  (importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
  [importlib loadModuleFromPath: path name: modName. 'ran']
    on: ImportError do: [:ex | ex return: 'refused: ' , (ex messageText ifNil: [''])]].
rev2 := 'class Keep:
    pass
'.
rev1 := rev2 , '

class Photo:
    pass
'.
load value: rev1.
System commitTransaction ifFalse: [^ self error: 'revert setup: the fixture commit failed'].
r := load value: rev2.
check value: 'the refusal says what drop_class will do: got ' , r
  value: (r includesString: 'may hold instances').
System abortTransaction.
r := [evalPython value: '
import gemdb, gemdb.schema
gemdb.commit()
str(gemdb.schema.drop_class("' , modName , '.Photo"))
'] on: ValueError do: [:ex | ex return: 'ValueError'].
check value: 'drop_class() drops a class with no instances: got ' , r asString
  value: (r asString includesString: '1').
check value: 'the class has left the schema'
  value: (importlib ___canonicalClassRegistry___ at: modName , '.Photo' otherwise: nil) isNil.
UserGlobals at: #'Grail_clsschema_failures'
  put: (UserGlobals at: #'Grail_clsschema_failures' otherwise: 1) + failures.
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
| out failures check evalPython path modName f r reg load rev1 rev2 cls |
out := GsFile stdout.
failures := 0.
check := [:label :ok |
  ok
    ifTrue: [out nextPutAll: '  PASS  ', label; cr]
    ifFalse: [failures := failures + 1. out nextPutAll: '  FAIL  ', label; cr]].
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
modName := 'grail_clsrevert_' , System myUserProfile userId asString.
path := '/tmp/' , modName , '.py'.
load := [:source |
  f := GsFile openWriteOnServer: path.
  f nextPutAll: source.
  f close.
  (importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
  [importlib loadModuleFromPath: path name: modName. 'ran']
    on: ImportError do: [:ex | ex return: 'refused: ' , (ex messageText ifNil: [''])]].
rev2 := 'class Keep:
    pass
'.
rev1 := rev2 , '

class Photo:
    pass
'.
[
r := load value: rev1.
cls := importlib ___canonicalClassRegistry___ at: modName , '.Photo' otherwise: nil.
check value: 'the source that defines it again imports: got ' , r value: r = 'ran'.
check value: 'and its class is in the schema again' value: cls notNil.
r := evalPython value: '
import gemdb, sys
Photo = sys.modules["' , modName , '"].Photo
gemdb.root["grail_clsrevert"] = Photo()
gemdb.commit()
type(gemdb.root["grail_clsrevert"]) is Photo
'.
check value: 'an instance of it can be stored' value: r == true.
r := load value: rev2.
check value: 'and removing the class again is refused: got ' , r
  value: (r includesString: modName , '.Photo').
System abortTransaction.
r := [evalPython value: '
import gemdb, gemdb.schema
gemdb.commit()
str(gemdb.schema.drop_class("' , modName , '.Photo"))
'] on: ValueError do: [:ex | ex return: 'ValueError'].
check value: 'as is dropping it: got ' , r asString value: r asString = 'ValueError'.
] ensure: [
  System abortTransaction.
  evalPython value: '
import gemdb
gemdb.root.pop("grail_clsrevert", None)
gemdb.commit()
'.
  importlib ___forgetCanonicalModule___: modName.
  [GsFile removeServerFile: path] on: Error do: [:e | ].
  (importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
  System commit
].
UserGlobals at: #'Grail_clsschema_failures'
  put: (UserGlobals at: #'Grail_clsschema_failures' otherwise: 1) + failures.
System commit
%
logout

! ===========================================================================
! Session 3 -- a fresh login: the repository is left clean.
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
failures := UserGlobals at: #'Grail_clsschema_failures' otherwise: 1.
[
  "The renamed source imports cleanly in a session that did not do the
  renaming: nothing is refused, because the schema now matches the source."
  | r |
  r := [importlib loadModuleFromPath: (UserGlobals at: #'Grail_clsschema_path' ifAbsent: [''])
          name: (UserGlobals at: #'Grail_clsschema_mod' ifAbsent: ['x']). 'ran']
    on: ImportError do: [:ex |
      out nextPutAll: '  FAIL  a fresh session imports the renamed source: ' ,
        (ex messageText ifNil: ['']); cr.
      ex return: 'refused'].
  r = 'ran'
    ifTrue: [out nextPutAll: '  PASS  a fresh session imports the renamed source'; cr]
    ifFalse: [failures := failures + 1].
  importlib ___canonicalRegistryRestore___:
    (UserGlobals at: #'Grail_clsschema_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
  [GsFile removeServerFile: (UserGlobals at: #'Grail_clsschema_path' ifAbsent: [''])]
    on: Error do: [:e | ].
  (importlib @env1:modules)
    removeKey: (UserGlobals at: #'Grail_clsschema_mod' ifAbsent: ['x']) asSymbol ifAbsent: [].
] ensure: [
  UserGlobals removeKey: #'Grail_clsschema_snap' ifAbsent: [].
  UserGlobals removeKey: #'Grail_clsschema_path' ifAbsent: [].
  UserGlobals removeKey: #'Grail_clsschema_mod' ifAbsent: [].
  UserGlobals removeKey: #'Grail_clsschema_failures' ifAbsent: [].
  System commit
].
failures = 0
  ifTrue: [
    out nextPutAll: 'gemdb.schema class-level regressions: all checks passed.'; cr.
    ExitClientError signal: 'class-schema regressions passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'gemdb.schema class-level regressions FAILED: '; print: failures;
        nextPutAll: ' check(s) -- see sessions 1 and 2 above.'; cr.
    ExitClientError signal: 'class-schema regressions failed!' status: 1]
%
