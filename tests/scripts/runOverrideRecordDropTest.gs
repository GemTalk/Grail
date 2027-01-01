output pushnew runOverrideRecordDropTest.out
! file tests/scripts/runOverrideRecordDropTest.gs
!
! A class that leaves the schema leaves the committed self-send override record
! too (#2454; importlib class >> ___grailForgetSelfSendOverridesOf___:).
!
! UserGlobals at: #GrailCommittedSelfSendOverrides names each deployed class
! whose body stores a value over one of its defs, and every session installs
! dispatchers for all of them at its first Python execution.  Nothing took a
! class out, so each one dropped still cost every later session its dispatchers.
!
! Not an SUnit test: the record is about COMMITTED classes, and drop_class() and
! forget() scan the repository and commit themselves.
!
! Session 1 deploys five modules and checks that gemdb.schema.drop_class, an
! install's drop of a vanished class (also one whose instance another vanished
! class holds), and gemdb.modules.forget each take their class out -- except a class that one in ANOTHER module inherits from, which
! still reaches the dispatchers through it.  Session 2 logs in fresh, where the
! record is the only source of dispatchers, checks that the subclass still runs
! the override, and cleans up.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session 1 -- deploy, then drop.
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
| out failures check evalPython root base sub solo gone held recorded write load classIn body baseClass subClass alone soloClass goneClass innerClass r |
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
root := '/tmp/grail_ovdrop_' , System myUserProfile userId asString.
base := 'grail_ovdrop_base'.
sub := 'grail_ovdrop_sub'.
solo := 'grail_ovdrop_solo'.
gone := 'grail_ovdrop_gone'.
held := 'grail_ovdrop_held'.
recorded := [:cls |
  ((UserGlobals at: #'GrailCommittedSelfSendOverrides' otherwise: nil)
    ifNil: [nil] ifNotNil: [:reg | reg at: cls otherwise: nil]) notNil].
GsFile createServerDirectory: root.
write := [:name :source | | f |
  f := GsFile openWriteOnServer: root , '/' , name , '.py'.
  f nextPutAll: source.
  f close].
load := [:name |
  (importlib @env1:modules) removeKey: name asSymbol ifAbsent: [].
  importlib loadModuleFromPath: root , '/' , name , '.py' name: name].
classIn := [:mod :name | mod @env1:___pyAttrLoad___: name].
"lookup is stored over the def of that name, so call()'s ``self.lookup()'' needs
a dispatcher to reach it: what the record is for."
body := ':
    def lookup(self):
        return "def"

    lookup = lambda self: "override"

    def call(self):
        return self.lookup()


'.
{base. sub. solo. gone. held} do: [:n | importlib ___forgetCanonicalModule___: n].
System commitTransaction ifFalse: [self error: 'the starting commit failed'].
write value: base value: 'class Base' , body , 'class Alone' , body.
write value: solo value: 'class Solo' , body.
write value: gone value: 'class Gone' , body , 'class Kept' , body.
write value: held value: 'class Inner' , body , 'class Outer:
    environ = Inner()


class Kept' , body.
r := load value: base.
baseClass := classIn value: r value: #Base.
alone := classIn value: r value: #Alone.
write value: sub value: 'import ' , base , '

class Sub(' , base , '.Base):
    pass
'.
subClass := classIn value: (load value: sub) value: #Sub.
soloClass := classIn value: (load value: solo) value: #Solo.
r := load value: gone.
goneClass := classIn value: r value: #Gone.
innerClass := classIn value: (load value: held) value: #Inner.
"Through GrailCommitCoordinator, which writes the pairs this session noted."
System commitTransaction ifFalse: [self error: 'the deploying commit failed'].
check value: 'each class whose body stores over a def is recorded'
  value: ({baseClass. alone. soloClass. goneClass. innerClass} allSatisfy: recorded).

r := evalPython value: 'import gemdb.schema
gemdb.schema.drop_class("' , base , '.Alone")["classes"]'.
check value: 'drop_class() drops the class' value: r = 1.
check value: 'and its entry' value: (recorded value: alone) not.
check value: 'and no other' value: ({baseClass. soloClass. goneClass. innerClass} allSatisfy: recorded).
check value: 'and leaves nothing to commit' value: System needsCommit not.

r := evalPython value: 'import gemdb.modules
gemdb.modules.forget("' , solo , '")["classes"]'.
check value: 'forget() forgets the module' value: r = 1.
check value: 'and the entry of its class' value: (recorded value: soloClass) not.
check value: 'and leaves nothing to commit' value: System needsCommit not.

"What scripts/redeployModules.gs does with a class the source stopped defining."
write value: gone value: 'class Kept' , body.
r := [load value: gone. 'ran'] on: ImportError do: [:ex | ex return: 'refused'].
check value: 'a class the source stopped defining is refused' value: r = 'refused'.
System abortTransaction.
r := importlib ___grailDropUninhabitedVanishedClasses___.
check value: 'an install drops it' value: r asArray = (Array with: gone , '.Gone').
check value: 'and its entry' value: (recorded value: goneClass) not.
System commitTransaction ifFalse: [self error: 'the commit of the drop failed'].

"Inner's one instance is an attribute of Outer, which goes too.  Both leave the
registry before the scan that finds the instance dead
(importlib ___grailReleaseInstances___:heldBy:vanishing:)."
write value: held value: 'class Kept' , body.
r := [load value: held. 'ran'] on: ImportError do: [:ex | ex return: 'refused'].
check value: 'two classes, one holding the other''s instance, are refused' value: r = 'refused'.
System abortTransaction.
r := importlib ___grailDropUninhabitedVanishedClasses___.
check value: 'an install drops both' value: r size = 2.
check value: 'and the entry of the one that had one' value: (recorded value: innerClass) not.
System commitTransaction ifFalse: [self error: 'the commit of the second drop failed'].

r := evalPython value: 'import gemdb.modules
gemdb.modules.forget("' , base , '")["classes"]'.
check value: 'forget() forgets a module whose class another module subclasses' value: r = 1.
check value: 'and keeps the entry of that class, which the subclass needs' value: (recorded value: baseClass).
UserGlobals at: #'Grail_ovdrop_state' put: { failures asArray. baseClass. subClass }.
System commitTransaction ifFalse: [self error: 'the last commit failed'].
%
logout

! ===========================================================================
! Session 2 -- a new session, whose dispatchers come from the record alone.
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
| out failures check evalPython root base sub solo gone held recorded state r |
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
root := '/tmp/grail_ovdrop_' , System myUserProfile userId asString.
base := 'grail_ovdrop_base'.
sub := 'grail_ovdrop_sub'.
solo := 'grail_ovdrop_solo'.
gone := 'grail_ovdrop_gone'.
held := 'grail_ovdrop_held'.
recorded := [:cls |
  ((UserGlobals at: #'GrailCommittedSelfSendOverrides' otherwise: nil)
    ifNil: [nil] ifNotNil: [:reg | reg at: cls otherwise: nil]) notNil].
state := UserGlobals at: #'Grail_ovdrop_state' otherwise: { #('session 1 did not finish'). nil. nil }.
failures addAll: (state at: 1).
"The class itself, not an import of its module, which would build the
forgotten base again.  Some Python that uses a builtin first: that is where a
session installs the dispatchers, before Python can reach a committed object."
evalPython value: 'len("")'.
r := [((state at: 3) @env1:___pyCallValue___: #() kw: nil) @env1:call]
  on: Error, BaseException do: [:ex |
    ex return: 'raised ' , ex class name , ' ' , ex messageText asString].
check value: 'the subclass still runs the override in a new session: ' , r printString
  value: r asString = 'override'.
(state at: 2) isNil ifFalse: [
  (UserGlobals at: #'GrailCommittedSelfSendOverrides') removeKey: (state at: 2) ifAbsent: []].
{base. sub. solo. gone. held} do: [:n |
  importlib ___forgetCanonicalModule___: n.
  GsFile removeServerFile: root , '/' , n , '.py'].
GsFile removeServerDirectory: root.
UserGlobals removeKey: #'Grail_ovdrop_state' ifAbsent: [].
System commitTransaction ifFalse: [self error: 'the cleanup commit failed'].
out cr.
failures isEmpty
  ifTrue: [
    out nextPutAll: 'Override record drop: all checks passed.'; cr.
    ExitClientError signal: 'Override record drop passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'Override record drop FAILED:'; cr.
    failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr].
    ExitClientError signal: 'Override record drop failed!' status: 1].
%
logout
! Reachable only when the run aborted before its ExitClientError status
! report -- fail loudly instead of exit 0.
exit 1
