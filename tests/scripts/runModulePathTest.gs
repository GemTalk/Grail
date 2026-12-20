output pushnew runModulePathTest.out
! file tests/scripts/runModulePathTest.gs
!
! Functional test for the deployed-module source-path rule
! (docs/Persistent_Modules_and_Classes.md D10; importlib class >>
! ___refuseForeignSourcePath___:for:) and its two commands,
! gemdb.modules.relocate and gemdb.modules.forget.
!
! Not an SUnit test: the rule is about a COMMITTED module, so the fixture has
! to be deployed, and forget() scans the repository and commits itself.
!
! Session 1 deploys a module from directory a/, stores an instance of its class
! in gemdb.root, and checks: a different file with different source under the
! same name (b/) is refused and leaves the session clean; an identical copy
! at another path (c/) is accepted; forget() refuses while the instance exists;
! and forget() of a second module that has no instances succeeds, after which
! the name builds from another file.  Session 2 logs in fresh: an edited copy
! in moved/ is refused, relocate() lets it rebuild in place under the stored
! instance, and the OLD path is then the foreign one.  Session 2 cleans up.
!
! A third module is deployed from a/ in session 1, copied UNCHANGED to copy/,
! and its a/ file deleted.  Session 2 relocates it and imports it from copy/:
! the import must record copy/ even though the source did not change (issue
! #1734), so that reload and an edit at the new location both work.
!
! Before session 2, session 1 also checks what install's redeploy rebuilds a
! module from (importlib ___redeployPlanFor___:grailDir:): that third module's
! unchanged copy, found on sys.path once its a/ file is gone -- but not a
! fourth module's EDITED copy, which only relocate may accept.  A fifth and
! sixth are deployed from old/src/python/stdlib/, a stand-in for another Grail
! checkout, and judged against gd/, a stand-in for this one: Grail's own
! module is moved there with the same source and relocated there with a
! changed one.  The fifth also shows what the redeploy does with that plan --
! refused without the relocate allowance, recording the refusal it reports,
! and rebuilt from gd/ with it.  A seventh, deployed from old/src/python/stdlib/
! and gone from there and from gd/, is a stdlib module this Grail no longer
! has, which the redeploy forgets (#2820); an eighth, gone from
! old/src/python/ but not from a stdlib/, is not one.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session 1 -- deploy, refuse, accept a copy, forget.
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
| out evalPython failures check root modName mod2 mod3 mod4 mod5 mod6 mod7 mod8 write load refusal r userClass plan gd old5 new5 old7 old8 |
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
"Per-user names and directory: several worktrees share /tmp on one machine,
and a deployed module outlives this run unless the cleanup below removes it."
modName := 'grail_modpath_' , System myUserProfile userId asString.
mod2 := 'grail_modpath2_' , System myUserProfile userId asString.
mod3 := 'grail_modpath3_' , System myUserProfile userId asString.
mod4 := 'grail_modpath4_' , System myUserProfile userId asString.
mod5 := 'grail_modpath5_' , System myUserProfile userId asString.
mod6 := 'grail_modpath6_' , System myUserProfile userId asString.
mod7 := 'grail_modpath7_' , System myUserProfile userId asString.
mod8 := 'grail_modpath8_' , System myUserProfile userId asString.
root := '/tmp/' , modName.
#('' '/a' '/b' '/c' '/moved' '/copy' '/old' '/old/src' '/old/src/python' '/old/src/python/stdlib'
   '/gd' '/gd/src' '/gd/src/python' '/gd/src/python/stdlib') do: [:sub |
  [GsFile createServerDirectory: root , sub] on: Error do: [:e | e return: nil]].
UserGlobals at: #'Grail_modpath_snap' put: importlib ___canonicalRegistrySnapshot___.
UserGlobals at: #'Grail_modpath_root' put: root.
UserGlobals at: #'Grail_modpath_mod' put: modName.
UserGlobals at: #'Grail_modpath_mod2' put: mod2.
UserGlobals at: #'Grail_modpath_mod3' put: mod3.
UserGlobals at: #'Grail_modpath_mod4' put: mod4.
UserGlobals at: #'Grail_modpath_mod5' put: mod5.
UserGlobals at: #'Grail_modpath_mod6' put: mod6.
UserGlobals at: #'Grail_modpath_mod7' put: mod7.
UserGlobals at: #'Grail_modpath_mod8' put: mod8.
write := [:path :src | | f | f := GsFile openWriteOnServer: path. f nextPutAll: src. f close].
load := [:sub :name | importlib loadModuleFromPath: root , sub , '/' , name , '.py' name: name].
"What the import raised, or nil."
refusal := [:sub :name | [load value: sub value: name. nil] on: ImportError do: [:e | e return: e messageText asString]].
write value: root , '/a/' , modName , '.py' value: 'class User:
    def __init__(self, name):
        self.name = name

    def hello(self):
        return "A " + self.name
'.
write value: root , '/b/' , modName , '.py' value: 'class User:
    def __init__(self, name):
        self.name = name
        self.email = None

    def hello(self):
        return "B " + self.name
'.
write value: root , '/c/' , modName , '.py' value: ((GsFile openReadOnServer: root , '/a/' , modName , '.py') contents).
write value: root , '/moved/' , modName , '.py' value: 'class User:
    def __init__(self, name):
        self.name = name

    def hello(self):
        return "moved " + self.name
'.
write value: root , '/a/' , mod2 , '.py' value: 'class Thing:
    pass
'.
write value: root , '/b/' , mod2 , '.py' value: 'class Thing:
    def other(self):
        return 2
'.

"Deploy from a/, with one stored instance."
load value: '/a' value: modName.
load value: '/a' value: mod2.
System commitTransaction ifFalse: [self error: 'the deploy commit failed'].
userClass := (importlib @env1:lookupModule: modName) @env1:User.
evalPython value: 'import gemdb, ' , modName , ' as m
gemdb.root["' , modName , '"] = m.User("ann")
gemdb.commit()'.
check value: 'the deployed source path is the file it was built from'
  value: ((importlib ___deployedSourcePathOf___: modName) includesString: '/a/').

"A different file with different source under the deployed name."
r := refusal value: '/b' value: modName.
check value: 'a different file with different source is refused (ImportError)'
  value: (r notNil and: [(r includesString: 'gemdb.modules.relocate') and: [r includesString: 'gemdb.modules.forget']]).
check value: 'the refusal leaves nothing to commit' value: System needsCommit not.
check value: 'the deployed class was not touched'
  value: (((importlib @env1:lookupModule: modName) @env1:User) == userClass
    and: [(userClass includesSelector: #'___pyattr_email___' environmentId: 1) not]).

"The same source at another path is the same module."
r := refusal value: '/c' value: modName.
check value: 'an identical copy at another path is accepted' value: r isNil.
System abortTransaction.

"forget() refuses while an instance of the module's classes exists."
r := evalPython value: 'import gemdb.modules
try:
    gemdb.modules.forget("' , modName , '")
    __r = "not refused"
except ValueError as e:
    __r = str(e)
__r'.
check value: 'forget refuses while an instance exists, as a catchable ValueError'
  value: ((r isKindOf: CharacterCollection) and: [r includesString: 'still has 1 instance']).

"forget() of a module with no instances succeeds, and the name then builds
from another file -- a new class, not the old one rebuilt."
r := evalPython value: 'import gemdb.modules
__r = gemdb.modules.forget("' , mod2 , '")
__r["modules"] * 10 + __r["classes"]'.
check value: 'forget of a module with no instances answers 1 module, 1 class' value: r = 11.
check value: 'forget committed (nothing left to commit)' value: System needsCommit not.
check value: 'after forget the name is no longer deployed'
  value: (importlib ___deployedSourcePathOf___: mod2) isNil.
r := refusal value: '/b' value: mod2.
check value: 'after forget another file builds under the name' value: r isNil.
check value: 'and it is the new source'
  value: (((importlib @env1:lookupModule: mod2) @env1:Thing) includesSelector: #'other' environmentId: 1).
System commitTransaction ifFalse: [self error: 'the mod2 commit failed'].

"A module whose checkout moves UNCHANGED (issue #1734): deployed from a/,
copied byte for byte to copy/, and the a/ file deleted.  Session 2, a fresh
login, relocates it."
write value: root , '/a/' , mod3 , '.py' value: 'class Widget:
    def hello(self):
        return "widget"

def where():
    return __file__
'.
load value: '/a' value: mod3.
System commitTransaction ifFalse: [self error: 'the mod3 commit failed'].
write value: root , '/copy/' , mod3 , '.py' value: ((GsFile openReadOnServer: root , '/a/' , mod3 , '.py') contents).
GsFile removeServerFile: root , '/a/' , mod3 , '.py'.

"What install's redeploy (scripts/redeployModules.gs) rebuilds a stale module
from: importlib ___redeployPlanFor___:grailDir:.  The recorded file while it
exists; when it is gone, the file found under the module's name, but only
if that file holds the same source.  mod4 is mod3's case with an EDITED copy:
deployed from a/, changed in copy/, a/ deleted."
write value: root , '/a/' , mod4 , '.py' value: 'def answer():
    return 1
'.
load value: '/a' value: mod4.
System commitTransaction ifFalse: [self error: 'the mod4 commit failed'].
write value: root , '/copy/' , mod4 , '.py' value: 'def answer():
    return 2
'.
GsFile removeServerFile: root , '/a/' , mod4 , '.py'.
gd := root , '/gd'.
plan := importlib ___redeployPlanFor___: modName grailDir: gd.
check value: 'redeploy plan: the recorded file, while it exists'
  value: plan = (Array with: #recorded with: (importlib ___deployedSourcePathOf___: modName)).
check value: 'redeploy plan: nil when the recorded file is gone and nothing is found under the name'
  value: (importlib ___redeployPlanFor___: mod3 grailDir: gd) isNil.
evalPython value: 'import sys
sys.path.insert(0, "' , root , '/copy")'.
[plan := importlib ___redeployPlanFor___: mod3 grailDir: gd.
 check value: 'redeploy plan: moved to the file found under the name, when it holds the same source'
   value: plan = (Array with: #moved with: root , '/copy/' , mod3 , '.py').
 check value: 'redeploy plan: nil when the file found under the name holds changed source (not Grail''s own)'
   value: (importlib ___redeployPlanFor___: mod4 grailDir: gd) isNil.
 check value: 'redeploy plan: answering writes nothing' value: System needsCommit not]
  ensure: [evalPython value: 'import sys
sys.path.remove("' , root , '/copy")'].

"Grail's own modules (shared base): deployed from old/src/python/stdlib/, a
stand-in for another checkout, judged against gd/ as this checkout.  mod5's
copy in gd/ is EDITED, mod6's is not; both old/ files still exist."
old5 := root , '/old/src/python/stdlib/' , mod5 , '.py'.
new5 := gd , '/src/python/stdlib/' , mod5 , '.py'.
write value: old5 value: 'def version():
    return "old"
'.
write value: new5 value: 'def version():
    return "new"
'.
write value: root , '/old/src/python/stdlib/' , mod6 , '.py' value: 'def version():
    return "same"
'.
write value: gd , '/src/python/stdlib/' , mod6 , '.py' value: 'def version():
    return "same"
'.
importlib loadModuleFromPath: old5 name: mod5.
importlib loadModuleFromPath: root , '/old/src/python/stdlib/' , mod6 , '.py' name: mod6.
System commitTransaction ifFalse: [self error: 'the mod5/mod6 commit failed'].
check value: 'grail source: this checkout''s copy of another checkout''s src/python file'
  value: (importlib ___grailOwnedSourceFor___: old5 in: gd) = new5.
check value: 'grail source: nil for a file not under src/python/'
  value: (importlib ___grailOwnedSourceFor___: root , '/a/' , modName , '.py' in: gd) isNil.
check value: 'grail source: nil when this checkout has no such file'
  value: (importlib ___grailOwnedSourceFor___: root , '/old/src/python/stdlib/nope.py' in: gd) isNil.
check value: 'grail source: nil for this checkout''s own file'
  value: (importlib ___grailOwnedSourceFor___: new5 in: gd) isNil.
check value: 'redeploy plan: Grail''s own module with changed source is relocated to this checkout'
  value: (importlib ___redeployPlanFor___: mod5 grailDir: gd) = (Array with: #relocated with: new5).
check value: 'redeploy plan: Grail''s own module with the same source is moved to this checkout'
  value: (importlib ___redeployPlanFor___: mod6 grailDir: gd)
    = (Array with: #moved with: gd , '/src/python/stdlib/' , mod6 , '.py').
"What the redeploy does with #relocated: without the allowance the load is
refused, and the refusal is recorded for its report; with it (as
gemdb.modules.relocate grants) the module is rebuilt from this checkout."
SessionTemps current removeKey: #'GrailForeignSourceRefusal' ifAbsent: [].
r := [importlib loadModuleFromPath: new5 name: mod5. nil]
  on: ImportError do: [:e | e return: e messageText asString].
check value: 'relocated: without the allowance the load is refused (D10 unchanged)' value: r notNil.
check value: 'relocated: the refusal is recorded as {module. deployed. found}'
  value: (SessionTemps current at: #'GrailForeignSourceRefusal' otherwise: nil)
    = (Array with: mod5 with: old5 with: new5).
System abortTransaction.
importlib ___grailRelocateModule___: mod5.
r := [importlib loadModuleFromPath: new5 name: mod5. nil]
  on: ImportError do: [:e | e return: e messageText asString].
check value: 'relocated: with the allowance it is rebuilt from this checkout' value: r isNil.
check value: 'relocated: and runs the new source'
  value: (evalPython value: 'import ' , mod5 , ' as m
m.version()') = 'new'.
check value: 'relocated: and records the new file once committed'
  value: (System commitTransaction and: [(importlib ___deployedSourcePathOf___: mod5) = new5]).
check value: 'relocated: then nothing is left to do'
  value: (importlib ___redeployPlanFor___: mod5 grailDir: gd) = (Array with: #recorded with: new5).

"A stdlib module this Grail no longer has (#2820): mod7 deployed from
old/src/python/stdlib/, whose file is then gone, with no copy in gd/.  The
redeploy forgets it (#removed) rather than skipping it, so what imports it
rebuilds against its replacement.  mod8 is the same, from old/src/python/:
only the stdlib counts, since an app may keep its modules under a
src/python/ of its own."
old7 := root , '/old/src/python/stdlib/' , mod7 , '.py'.
old8 := root , '/old/src/python/' , mod8 , '.py'.
write value: old7 value: 'def version():
    return "gone"
'.
write value: old8 value: 'def version():
    return "gone"
'.
importlib loadModuleFromPath: old7 name: mod7.
importlib loadModuleFromPath: old8 name: mod8.
System commitTransaction ifFalse: [self error: 'the mod7/mod8 commit failed'].
GsFile removeServerFile: old7.
GsFile removeServerFile: old8.
check value: 'removed stdlib: a gone stdlib file this checkout lacks is removed'
  value: (importlib ___grailRemovedStdlibSource___: old7 in: gd).
check value: 'removed stdlib: not when this checkout has the file'
  value: (importlib ___grailRemovedStdlibSource___: root , '/old/src/python/stdlib/' , mod6 , '.py' in: gd) not.
check value: 'removed stdlib: not for a file outside src/python/stdlib/'
  value: (importlib ___grailRemovedStdlibSource___: old8 in: gd) not.
check value: 'removed stdlib: not for a nil path'
  value: (importlib ___grailRemovedStdlibSource___: nil in: gd) not.
check value: 'redeploy plan: Grail''s own stdlib module this checkout lacks is removed'
  value: (importlib ___redeployPlanFor___: mod7 grailDir: gd) = (Array with: #removed with: old7).
check value: 'redeploy plan: a gone module outside the stdlib is skipped, not removed'
  value: (importlib ___redeployPlanFor___: mod8 grailDir: gd) isNil.

failures isEmpty ifFalse: [
  out nextPutAll: 'Session 1 failures:'; cr.
  failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
UserGlobals at: #'Grail_modpath_failures' put: failures size.
System commit
%
logout

! ===========================================================================
! Session 2 -- a fresh login: relocate, and the old path becomes foreign.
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
| out evalPython failures check root modName mod3 load refusal r stored |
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
root := UserGlobals at: #'Grail_modpath_root'.
modName := UserGlobals at: #'Grail_modpath_mod'.
mod3 := UserGlobals at: #'Grail_modpath_mod3'.
load := [:sub :name | importlib loadModuleFromPath: root , sub , '/' , name , '.py' name: name].
refusal := [:sub :name | [load value: sub value: name. nil] on: ImportError do: [:e | e return: e messageText asString]].
[
  "An UNCHANGED module whose old file is gone (issue #1734)."
  r := evalPython value: 'import gemdb.modules, importlib, sys
gemdb.modules.relocate("' , mod3 , '")
sys.path.insert(0, "' , root , '/copy")
try:
    __r = importlib.import_module("' , mod3 , '").__file__
finally:
    sys.path.remove("' , root , '/copy")
__r'.
  check value: 'relocate of unchanged source: the import answers the new __file__'
    value: ((r isKindOf: CharacterCollection) and: [r includesString: '/copy/']).
  check value: 'relocate of unchanged source: the allowance is used up by that import'
    value: ((SessionTemps current at: #'GrailModulePathChangeAllowed' otherwise: #())
      includes: mod3) not.
  check value: 'relocate of unchanged source: the deployed path is the new file once committed'
    value: (System commitTransaction and: [
      ((importlib ___deployedSourcePathOf___: mod3) ifNil: ['']) includesString: '/copy/']).
  r := [evalPython value: 'import importlib, ' , mod3 , ' as m
m = importlib.reload(m)
(m.where(), m.Widget().hello())'] on: Error do: [:e | e return: e messageText asString].
  check value: 'relocate of unchanged source: reload rebuilds from the new file'
    value: ((r isKindOf: CharacterCollection) not and: [
      ((r @env1:__getitem__: 0) includesString: '/copy/') and: [(r @env1:__getitem__: 1) = 'widget']]).
  System abortTransaction.
  (GsFile openWriteOnServer: root , '/copy/' , mod3 , '.py')
    nextPutAll: 'class Widget:
    def hello(self):
        return "edited"

def where():
    return __file__
';
    close.
  r := refusal value: '/copy' value: mod3.
  check value: 'relocate of unchanged source: an edit at the new location imports' value: r isNil.
  System abortTransaction.

  r := refusal value: '/moved' value: modName.
  check value: 'a fresh session is refused the moved, edited file too' value: r notNil.
  r := evalPython value: 'import gemdb.modules
gemdb.modules.relocate("' , modName , '")
1'.
  check value: 'relocate answers and writes nothing' value: (r = 1 and: [System needsCommit not]).
  r := refusal value: '/moved' value: modName.
  check value: 'after relocate the moved file imports' value: r isNil.
  r := evalPython value: 'import gemdb, ' , modName , ' as m
__u = gemdb.root["' , modName , '"]
(type(__u) is m.User, __u.hello())'.
  check value: 'the stored instance keeps its class and runs the moved code'
    value: ((r @env1:__getitem__: 0) == true and: [(r @env1:__getitem__: 1) = 'moved ann']).
  check value: 'the deployed path is now the moved file once committed'
    value: (System commitTransaction and: [(importlib ___deployedSourcePathOf___: modName) includesString: '/moved/']).
  r := refusal value: '/a' value: modName.
  check value: 'the OLD path is now the foreign one' value: r notNil.
  System abortTransaction.
  r := evalPython value: 'import gemdb.modules
try:
    gemdb.modules.relocate("grail_modpath_no_such_module")
    __r = "accepted"
except ValueError:
    __r = "refused"
__r'.
  check value: 'relocate refuses a name with nothing deployed' value: r = 'refused'.
] ensure: [
  System abortTransaction.
  evalPython value: 'import gemdb
gemdb.root.pop("' , modName , '", None)
gemdb.commit()'.
  importlib ___canonicalRegistryRestore___:
    (UserGlobals at: #'Grail_modpath_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
  {modName. UserGlobals at: #'Grail_modpath_mod2' ifAbsent: ['x']. mod3. UserGlobals at: #'Grail_modpath_mod4' ifAbsent: ['x'].
   UserGlobals at: #'Grail_modpath_mod5' ifAbsent: ['x']. UserGlobals at: #'Grail_modpath_mod6' ifAbsent: ['x'].
   UserGlobals at: #'Grail_modpath_mod7' ifAbsent: ['x']. UserGlobals at: #'Grail_modpath_mod8' ifAbsent: ['x']} do: [:n |
    (importlib @env1:modules) removeKey: n asSymbol ifAbsent: [].
    #('/a/' '/b/' '/c/' '/moved/' '/copy/' '/old/src/python/stdlib/' '/old/src/python/' '/gd/src/python/stdlib/') do: [:sub |
      [GsFile removeServerFile: root , sub , n , '.py'] on: Error do: [:e | e return: nil]]].
  #('/a' '/b' '/c' '/moved' '/copy' '/old/src/python/stdlib' '/old/src/python' '/old/src' '/old'
     '/gd/src/python/stdlib' '/gd/src/python' '/gd/src' '/gd' '') do: [:sub |
    [GsFile removeServerDirectory: root , sub] on: Error do: [:e | e return: nil]].
  failures addAll: ((1 to: (UserGlobals at: #'Grail_modpath_failures' otherwise: 1)) collect: [:i | 'session 1 check']).
  #(#'Grail_modpath_snap' #'Grail_modpath_root' #'Grail_modpath_mod' #'Grail_modpath_mod2' #'Grail_modpath_mod3' #'Grail_modpath_mod4' #'Grail_modpath_mod5' #'Grail_modpath_mod6' #'Grail_modpath_mod7' #'Grail_modpath_mod8' #'Grail_modpath_failures')
    do: [:k | UserGlobals removeKey: k ifAbsent: []].
  System commit].
failures isEmpty
  ifTrue: [
    out nextPutAll: 'Module source-path regressions: all checks passed.'; cr.
    ExitClientError signal: 'module source-path regressions passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'Module source-path regressions FAILED: '; print: failures size;
        nextPutAll: ' check(s):'; cr.
    failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr].
    ExitClientError signal: 'module source-path regressions failed!' status: 1]
%
logout
! Reachable only when the run aborted before its ExitClientError status
! report -- fail loudly instead of exit 0.
exit 1
