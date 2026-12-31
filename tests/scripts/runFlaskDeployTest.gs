output pushnew runFlaskDeployTest.out
! file tests/scripts/runFlaskDeployTest.gs
!
! REAL-APPLICATION acceptance for canonical modules (docs/
! Persistent_Modules_and_Classes.md par.10): deploy a Flask app --
! session A cold-imports a fixture whose MODULE BODY builds the app and
! its routes (pulling in the whole flask / werkzeug / jinja2 /
! itsdangerous closure), then commits; session B warm-BINDS the
! committed module instance (no body re-run anywhere in the closure)
! and the SAME app object must serve requests through the full WSGI
! entry point: routing, request context (werkzeug context locals living
! in committed module instances), view dispatch, Response
! materialisation, jsonify.  This is the customer-shaped test that the
! par.10.6 fixture approximates with @dataclass/@global_enum.
!
! Session B2 builds a NEW app in a fresh session on the deployed framework:
! its first request binds the deployed re, reprlib, threading and
! dataclasses rather than rebuilding them (#2938), and the modules it imports
! at call time, and writes nothing at all (#2952).
!
! Session C removes everything session A's commit swept (registry keys
! + PythonModules snapshot-diff), leaving the repository clean.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session A -- flag on, cold import (builds the whole closure), commit
! ===========================================================================
login
run
| dir |
"Ask importlib for the checkout root instead of guessing one: grailDir honours
an explicit ``grailDir:'' and otherwise resolves lazily, preferring a candidate
that really holds src/python/stdlib.  Export the resolved value to GRAIL_DIR --
the Python half reads os.environ there -- only when it is unset or disagrees."
dir := importlib grailDir.
dir ifNotNil: [
  (System gemEnvironmentVariable: 'GRAIL_DIR') = dir ifFalse: [
    System gemEnvironmentVariable: 'GRAIL_DIR' put: dir]]
%
level 0
run
| out mod r |
out := GsFile stdout.
"Snapshot the canonical registries + PythonModules BEFORE any import so
session C removes exactly what this test's deploy adds -- a standing
framework deployment (from scripts/deployFrameworks.gs) survives."
UserGlobals at: #'Grail_flask_snap' put: importlib ___canonicalRegistrySnapshot___.

mod := importlib
  loadModuleFromPath: (importlib grailDir , '/tests/python/grail_flask_deploy_fixture.py')
  name: 'grail_flask_deploy_fixture'.

"Cold sanity before committing: the module-level app served during the
body run, and serves again post-import."
((mod @env1:boot_status) = '200 OK')
  ifFalse: [^ self error: 'setup: cold boot serve failed: ' , (mod @env1:boot_status) printString].
r := mod @env1:serve: '/'.
((r @env1:__getitem__: 1) = 'Hello, deployed Grail!')
  ifFalse: [^ self error: 'setup: cold serve body: ' , (r @env1:__getitem__: 1) printString].
r := mod @env1:serve: '/add/2/3'.
(((r @env1:__getitem__: 0) = '200 OK') and: [((r @env1:__getitem__: 1) includesString: '5')])
  ifFalse: [^ self error: 'setup: cold JSON route: ' , (r @env1:__getitem__: 1) printString].

UserGlobals at: #'Grail_flask_module' put: mod.
System commit.
out cr; nextPutAll: 'sessionA: Flask app + closure deployed (committed)'; cr.
%
logout

! ===========================================================================
! Session B -- fresh login, warm-BIND, the committed app must serve
! ===========================================================================
login
run
| dir |
"Ask importlib for the checkout root instead of guessing one: grailDir honours
an explicit ``grailDir:'' and otherwise resolves lazily, preferring a candidate
that really holds src/python/stdlib.  Export the resolved value to GRAIL_DIR --
the Python half reads os.environ there -- only when it is unset or disagrees."
dir := importlib grailDir.
dir ifNotNil: [
  (System gemEnvironmentVariable: 'GRAIL_DIR') = dir ifFalse: [
    System gemEnvironmentVariable: 'GRAIL_DIR' put: dir]]
%
level 0
run
| out results failures check mod committedMod r |
out := GsFile stdout.
results := OrderedCollection new.
failures := OrderedCollection new.
check := [:label :bool | bool ifTrue: [results add: label] ifFalse: [failures add: label]].

[
  committedMod := UserGlobals at: #'Grail_flask_module'.
  check value: 'a fresh session starts with nothing to commit'
    value: System needsCommit not.

  mod := importlib
    loadModuleFromPath: (importlib grailDir , '/tests/python/grail_flask_deploy_fixture.py')
    name: 'grail_flask_deploy_fixture'.
  check value: 'WARM BIND: import returned the committed fixture module (identity)'
    value: (mod == committedMod).
  check value: 'WARM BIND: binding the deployed app left nothing to commit (#1667)'
    value: System needsCommit not.

  "The committed app -- built once at deploy time -- serves a request in
  THIS session: routing, request context, view dispatch, Response."
  r := mod @env1:serve: '/'.
  check value: 'deployed app serves / (200 OK)'
    value: ((r @env1:__getitem__: 0) = '200 OK').
  check value: 'deployed app serves / body'
    value: ((r @env1:__getitem__: 1) = 'Hello, deployed Grail!').

  "Dynamic URL converter + jsonify through the committed closure."
  r := mod @env1:serve: '/add/20/22'.
  check value: 'deployed app serves /add/20/22 (200 OK)'
    value: ((r @env1:__getitem__: 0) = '200 OK').
  check value: 'deployed app jsonify total = 42'
    value: ((r @env1:__getitem__: 1) includesString: '42').

  "404 error path exercises werkzeug exception machinery post-bind."
  r := mod @env1:serve: '/no/such/route'.
  check value: 'deployed app 404s an unknown route'
    value: ((r @env1:__getitem__: 0) = '404 NOT FOUND').

  "Serve twice more: context locals push/pop stay balanced across
  requests on the committed werkzeug/flask module instances."
  r := mod @env1:serve: '/'.
  check value: 'second request on the bound app still serves'
    value: ((r @env1:__getitem__: 0) = '200 OK').
  r := mod @env1:serve: '/add/1/1'.
  check value: 'third request (JSON) still serves'
    value: ((r @env1:__getitem__: 1) includesString: '2').

  "A deployed app is committed, and so is the framework it runs on: serving
  must write neither, or two server gems serving the app conflict over
  nothing on every request (#1229).  These sessions share one process, so
  this also holds for a process that logs in more than once."
  check value: 'serving five requests on the deployed app left nothing to commit (#1229)'
    value: System needsCommit not.
  System abort.
  r := mod @env1:serve: '/'.
  check value: 'a request in a new transaction left nothing to commit either'
    value: System needsCommit not.
] on: AbstractException do: [:e |
  failures add: 'UNEXPECTED ERROR: ' , e messageText printString.
  e return: nil].

out cr; cr.
failures isEmpty
  ifTrue: [out nextPutAll: 'Flask deploy acceptance: all checks passed.'; cr]
  ifFalse: [
    out nextPutAll: 'Flask deploy acceptance FAILED:'; cr.
    failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
UserGlobals at: #'Grail_flask_failures' put: failures size.
System commit.
%
logout

! ===========================================================================
! Session B2 -- fresh login: a NEW app on the deployed framework (#2938)
! ===========================================================================
! Not the deployed fixture: an app built in this session, as an application's
! own code would, whose first request runs the framework's call-time imports.
! With re, threading, dataclasses and itertools (a Python file then)
! un-registered (as scripts/deployFrameworks.gs left them before #2938), that first request
! rebuilt them: about 700 written objects, among them their classes.  Now each
! is the deployed instance, bound, and no class or metaclass is written.
!
! Nor anything else (#2952).  test_client() and the request import
! flask.testing, click.testing, importlib.metadata (with _adapters and _text)
! and encodings.idna at call time; until scripts/deployFrameworks.gs deployed
! them, each cold import set the new module on its committed parent and the
! request wrote about 150 objects.  And a bare ``import importlib'' re-stored
! four names into the committed importlib module (#3586).  So any written
! object fails here, and the failure names the written objects' classes.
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
| out failures r written deployed sysMods before |
out := GsFile stdout.
failures := OrderedCollection new.
[
  before := (importlib @env1:modules) keys asSet.
  r := (PythonTestCase new) eval: 'import flask
app = flask.Flask("grail_flask_deploy_b2")
@app.route("/")
def index():
    return "hi"
app.test_client().get("/").data'.
  (r @env1:__eq__: ('hi' @env1:encode)) == true
    ifFalse: [failures add: 'a new app''s first request answers b''hi'' (#2938): ' , r printString].
  deployed := importlib ___canonicalModules___.
  sysMods := importlib @env1:modules.
  #('re' 'reprlib' 'threading' 'dataclasses') do: [:nm | | inst |
    inst := deployed at: nm otherwise: nil.
    (inst notNil and: [inst isCommitted])
      ifFalse: [failures add: nm , ' is deployed (#2938)'].
    (sysMods at: nm otherwise: inst) == inst
      ifFalse: [failures add: 'a new app''s first request bound the deployed ' , nm , ', not a rebuild (#2938)']].
  written := System _writtenObjects ifNil: [#()].
  (written select: [:o | o isBehavior]) isEmpty
    ifFalse: [failures add: 'a new app''s first request wrote no class (#2938): '
      , ((written select: [:o | o isBehavior]) collect: [:c | c name]) asArray printString].
  (written isEmpty and: [System needsCommit not]) ifFalse: [| byClass |
    "By class, with a count, so the failure says what was written: a module
    instance or a SymbolAssociation names a cold import, a registry
    collection names a registration."
    byClass := Dictionary new.
    written do: [:o | | nm |
      nm := o class name asString.
      byClass at: nm put: (byClass at: nm ifAbsent: [0]) + 1].
    failures add: 'a new app''s first request wrote nothing (#2952): wrote '
      , written size printString , ' object(s), needsCommit '
      , System needsCommit printString , ': '
      , ((byClass keys asSortedCollection asArray)
          collect: [:k | k , ' ' , (byClass at: k) printString]) printString.
    "The modules the request added to sys.modules that are not a committed
    instance: the cold imports a deploy would cover."
    out nextPutAll: '  cold imports in this request: '
      , ((((importlib @env1:modules) keys asArray reject: [:k | before includes: k])
          select: [:k | ((importlib @env1:modules) at: k) isCommitted not])
          collect: [:k | k asString]) asSortedCollection asArray printString; cr].
] on: AbstractException do: [:e |
  failures add: 'B2 UNEXPECTED ERROR: ' , e messageText printString.
  e return: nil].
failures isEmpty
  ifTrue: [out nextPutAll: 'Flask deploy, a new app on the deployed framework: all checks passed.'; cr]
  ifFalse: [
    out nextPutAll: 'Flask deploy, a new app on the deployed framework FAILED:'; cr.
    failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
System abortTransaction.
UserGlobals at: #'Grail_flask_failures'
  put: (UserGlobals at: #'Grail_flask_failures' otherwise: 1) + failures size.
System commit.
%
logout

! ===========================================================================
! Session C -- cleanup (always), then report the recorded verdict
! ===========================================================================
login
run
| out failCount |
out := GsFile stdout.
failCount := UserGlobals at: #'Grail_flask_failures' ifAbsent: [999].

"Surgical cleanup: restore the registries + PythonModules to session A's
pre-import snapshot, leaving any standing framework deployment intact."
importlib ___canonicalRegistryRestore___:
  (UserGlobals at: #'Grail_flask_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
UserGlobals removeKey: #'Grail_flask_snap' ifAbsent: [].
UserGlobals removeKey: #'Grail_flask_module' ifAbsent: [].
UserGlobals removeKey: #'Grail_flask_failures' ifAbsent: [].
UserGlobals removeKey: #'GrailPersistentModuleState' ifAbsent: [].
System commit.

failCount = 0
  ifTrue: [ExitClientError signal: 'Flask deploy acceptance passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'Flask deploy acceptance had '; print: failCount;
      nextPutAll: ' failure(s) -- see session B output above.'; cr.
    ExitClientError signal: 'Flask deploy acceptance failed!' status: 1].
%
logout
! Reachable only when the run aborted before its ExitClientError status
! report -- fail loudly instead of exit 0.
exit 1
