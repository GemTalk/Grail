output pushnew runSourceRegistryTest.out
! file tests/scripts/runSourceRegistryTest.gs
!
! Functional test for the source registry: every build of a module from a
! file is reported to Rowan (importlib class >> ___recordSourceOf___:ast:path:hash:,
! GrailSourceModuleReader), and gemdb.modules.deployed() reads it back.
!
! Not an SUnit test: what is recorded is what a COMMITTED import left, and
! the namespace case needs a session of its own (use_namespace refuses a
! second app in one session).
!
! Session 1 deploys a module and checks: deployed() lists it with the file's
! exact source, not dirty, in the default namespace; Rowan holds it as its
! statements, functions and classes, with a class's methods nested; an edit
! read through the same reader differs from the deployed module by exactly the
! method edited; importing the edited file records the new source; a build
! whose body raises records nothing; importlib.reload records what it rebuilt;
! and forget() takes the module out.  Session 2 joins an app and deploys a
! module there, which deployed() reports under the app.  Session 3 drops the
! app and cleans up.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session 1 -- the default namespace.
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
| out evalPython failures check root modName write load path original edited raising reloaded r registry changes |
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
"Per-user names and directory: several worktrees share /tmp on one machine."
modName := 'grail_srcreg_' , System myUserProfile userId asString.
root := '/tmp/' , modName.
#('' '/a') do: [:sub | [GsFile createServerDirectory: root , sub] on: Error do: [:e | e return: nil]].
UserGlobals at: #'Grail_srcreg_snap' put: importlib ___canonicalRegistrySnapshot___.
UserGlobals at: #'Grail_srcreg_root' put: root.
UserGlobals at: #'Grail_srcreg_mod' put: modName.
path := root , '/a/' , modName , '.py'.
write := [:src | | f | f := GsFile openWriteOnServer: path. f nextPutAll: src. f close].
load := [importlib loadModuleFromPath: path name: modName].
original := '# Policies, and what they cost
import functools

RATE = 3


# the yearly price
@functools.lru_cache
def price():
    return RATE * 12


class Policy:
    """A policy."""
    kind = "monthly"

    def renew(self):
        return price()

    @staticmethod
    def cancel():
        return None
'.
edited := original copyReplaceAll: 'return price()' with: 'return price() + 1'.
raising := edited , '
raise ValueError("this build fails")
'.
reloaded := edited copyReplaceAll: 'RATE = 3' with: 'RATE = 4'.

[
  write value: original.
  load value.
  System commitTransaction ifFalse: [self error: 'the deploy commit failed'].

  "deployed() lists the module, with the file's exact source."
  r := evalPython value: 'import gemdb.modules
__rows = [d for d in gemdb.modules.deployed() if d["name"] == "' , modName , '"]
__r = "%d %s %s %s %s" % (len(__rows), __rows[0]["app"], __rows[0]["dirty"], __rows[0]["builtin"], __rows[0]["source"] == open(__rows[0]["path"]).read())
__r'.
  check value: 'deployed() lists a deployed module once, in the default namespace, clean, with its file''s source'
    value: r asString = '1 None False False True'.

  "Rowan holds it as segments, a class's methods nested in it."
  registry := UserGlobals at: #'GrailSourceRegistry'.
  r := WriteStream on: String new.
  (registry loadedModuleNamed: modName ifAbsent: [nil]) module segments do: [:s |
    r nextPutAll: s kind; nextPut: $:; nextPutAll: (s name ifNil: ['']).
    s children isEmpty ifFalse: [
      r nextPut: $(.
      s children do: [:c | r nextPutAll: c name] separatedBy: [r nextPut: $,].
      r nextPut: $)].
    r space].
  check value: 'the module is its statements, functions and classes, with comments and decorators in the def they precede'
    value: r contents = 'statement: statement: function:price class:Policy(renew,cancel) '.

  "An edit, read through the same reader, is exactly the method edited."
  changes := registry changesToLoad:
    (GrailSourceModuleReader
      moduleFrom: (ModuleAst parseSource: edited asUnicodeString)
      name: modName path: path fingerprint: '').
  check value: 'an edited file differs from the deployed module by the method edited'
    value: (changes collect: [:c | c kind , ' ' , c qualifiedName]) asArray = #('changed Policy.renew').

  "Importing the edited file records the new source."
  write value: edited.
  load value.
  System commitTransaction ifFalse: [self error: 'the edit commit failed'].
  check value: 'importing an edited file records the source it was rebuilt from'
    value: (registry loadedModuleNamed: modName ifAbsent: [nil]) module fullText asString = edited.

  "A build whose body raises records nothing."
  write value: raising.
  [load value] on: Error, BaseException do: [:e | e return: nil].
  System abortTransaction.
  check value: 'a build whose body raises records nothing'
    value: (registry loadedModuleNamed: modName ifAbsent: [nil]) module fullText asString = edited.

  "importlib.reload records what it rebuilt.  The failed build above took the
  module out of sys.modules; the committed edit binds it back."
  write value: edited.
  load value.
  write value: reloaded.
  evalPython value: 'import importlib, sys
importlib.reload(sys.modules["' , modName , '"])'.
  System commitTransaction ifFalse: [self error: 'the reload commit failed'].
  check value: 'importlib.reload records the source it rebuilt from'
    value: (registry loadedModuleNamed: modName ifAbsent: [nil]) module fullText asString = reloaded.

  "forget() takes it out."
  evalPython value: 'import gemdb.modules
gemdb.modules.forget("' , modName , '")'.
  check value: 'forget() takes the module out of deployed()'
    value: (registry loadedModuleNamed: modName ifAbsent: [nil]) isNil.
] ensure: [
  System abortTransaction.
  importlib ___canonicalRegistryRestore___:
    (UserGlobals at: #'Grail_srcreg_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
  (UserGlobals at: #'GrailSourceRegistry' otherwise: nil) ifNotNil: [:reg | reg forget: modName].
  (importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
  [GsFile removeServerFile: path] on: Error do: [:e | e return: nil].
  UserGlobals at: #'Grail_srcreg_failures' put: failures size.
  System commit].
%
logout

! ===========================================================================
! Session 2 -- an app's module is reported under the app.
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
| out evalPython root modName app path r f failures |
out := GsFile stdout.
failures := UserGlobals at: #'Grail_srcreg_failures' otherwise: 0.
evalPython := [:src |
  | moduleScope scope module |
  moduleScope := SymbolDictionary new.
  scope := System myUserProfile symbolList copy.
  scope insertObject: moduleScope at: 1.
  module := ModuleAst parseSource: src.
  module useTempsForBlock: false.
  module ensureModuleScope: moduleScope.
  module evaluateWithScope: scope].
root := UserGlobals at: #'Grail_srcreg_root'.
modName := (UserGlobals at: #'Grail_srcreg_mod') , '_app'.
app := 'grail_srcreg_app_' , System myUserProfile userId asString.
[GsFile createServerDirectory: root , '/b'] on: Error do: [:e | e return: nil].
path := root , '/b/' , modName , '.py'.
f := GsFile openWriteOnServer: path. f nextPutAll: 'X = 1
'. f close.
r := evalPython value: 'import sys, gemdb, gemdb.modules
gemdb.use_namespace("' , app , '")
sys.path.insert(0, "' , root , '/b")
import ' , modName , '
gemdb.commit()
__rows = [d for d in gemdb.modules.deployed() if d["name"] == "' , modName , '"]
__r = "%d %s" % (len(__rows), __rows[0]["app"])
__r'.
r asString = ('1 ' , app)
  ifTrue: [out nextPutAll: '  PASS  an app''s module is reported under the app'; cr]
  ifFalse: [failures := failures + 1. out nextPutAll: '  FAIL  an app''s module is reported under the app: '; nextPutAll: r asString; cr].
UserGlobals at: #'Grail_srcreg_failures' put: failures.
UserGlobals at: #'Grail_srcreg_app' put: app.
UserGlobals at: #'Grail_srcreg_app_path' put: path.
System commit
%
logout

! ===========================================================================
! Session 3 -- drop the app, clean up, report.
! ===========================================================================
login
run
| out evalPython failures root |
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
failures := UserGlobals at: #'Grail_srcreg_failures' otherwise: 1.
root := UserGlobals at: #'Grail_srcreg_root' otherwise: nil.
(UserGlobals at: #'Grail_srcreg_app' otherwise: nil) ifNotNil: [:app |
  [evalPython value: 'import gemdb.admin
gemdb.admin.drop_namespace("' , app , '")'] on: Error do: [:e |
    failures := failures + 1.
    out nextPutAll: '  FAIL  dropping the test app: '; nextPutAll: e messageText asString; cr.
    e return: nil]].
(UserGlobals at: #'Grail_srcreg_app_path' otherwise: nil) ifNotNil: [:p |
  [GsFile removeServerFile: p] on: Error do: [:e | e return: nil]].
root ifNotNil: [
  #('/a' '/b' '') do: [:sub | [GsFile removeServerDirectory: root , sub] on: Error do: [:e | e return: nil]]].
#(#'Grail_srcreg_snap' #'Grail_srcreg_root' #'Grail_srcreg_mod' #'Grail_srcreg_failures' #'Grail_srcreg_app' #'Grail_srcreg_app_path')
  do: [:k | UserGlobals removeKey: k ifAbsent: []].
System commit.
failures = 0
  ifTrue: [
    out nextPutAll: 'Source registry: all checks passed.'; cr.
    ExitClientError signal: 'source registry passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'Source registry FAILED: '; print: failures; nextPutAll: ' check(s)'; cr.
    ExitClientError signal: 'source registry failed!' status: 1]
%
logout
! Reachable only when the run aborted before its ExitClientError status
! report -- fail loudly instead of exit 0.
exit 1
