output pushnew runModuleBindTest.out
! file tests/scripts/runModuleBindTest.gs
!
! Phase-5 acceptance test (docs/Persistent_Modules_and_Classes.md par.10.6):
! a warm import BINDS the committed module instance -- the body never
! re-runs -- so definition-time wiring (@dataclass against its MISSING
! sentinel, @enum.global_enum name injection, decorator registrations) is
! never torn from the state it captured.  This is THE gate the canonical
! flag must pass before it could ever default on.
!
! Why outside the SUnit suite: observable only across a commit + logout +
! login boundary, and the suite must not commit.
!
! Session A (flag on): import the fixture (cold), verify it, mutate module
!   state post-import (events add: 'A'), build + mutate a Widget, commit.
!   The commit sweeps the canonical registries -- classes, hashes, and the
!   MODULE INSTANCES of the imported closure (fixture + dataclasses + ...).
! Session B (fresh login, flag on): import must warm-BIND the committed
!   instance (identity!); body did NOT re-run (events = ['boot', 'A']);
!   the committed Widget still works; a NEW Widget() built in B gets its
!   defaults (the MISSING-coherence discriminator); global_enum's injected
!   names resolve; the registry holds exactly the committed class.
!   Then importlib.reload() must be the explicit COLD path (re-executes on
!   the same instance, refreshing classes in place).  Finally the par.10.5
!   guard: del sys.modules + re-import of a DEPLOYED module raises
!   ImportError pointing at reload().
! Session C: cleanup -- remove the committed keys + the PythonModules
!   entries this test added (snapshot-diff), leaving the repository clean.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session A -- flag on, cold import, mutate, commit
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
| out mod widgetCls w d |
out := GsFile stdout.
"Snapshot the canonical registries + PythonModules BEFORE any import so
session C removes exactly what this test's commit adds -- a standing
framework deployment survives."
UserGlobals at: #'Grail_bind_snap' put: importlib ___canonicalRegistrySnapshot___.

mod := importlib
  loadModuleFromPath: (importlib grailDir , '/tests/python/grail_module_bind_fixture.py')
  name: 'grail_module_bind_fixture'.

"Deploy a SHIM alongside it, whose whole body is ``from
grail_module_bind_fixture import *'' -- the ``decimal'' shape.  Session B binds
only the shim, so the fixture module is reachable through committed globals
without ever being imported, which is the state
___restoreCanonicalMiRecords___ exists for.  The search root is needed because
the shim names its target by MODULE NAME, not by path."
importlib @env1:addSearchRoot: (importlib grailDir , '/tests/python').
importlib
  loadModuleFromPath: (importlib grailDir , '/tests/python/grail_module_bind_shim.py')
  name: 'grail_module_bind_shim'.

"Sanity before committing anything."
((mod @env1:injected_ok) == true)
  ifFalse: [^ self error: 'setup: global_enum injection failed cold'].
widgetCls := mod @env1:Widget.
d := widgetCls @env1:value: { } value: nil.
((d @env1:describe) = 'unnamed:0')
  ifFalse: [^ self error: 'setup: cold default Widget broken: ' , (d @env1:describe) printString].

"par.4.3 CONTROL: the MI record and the subclass links, as the class BUILD
writes them.  Checked cold so a failure in session B is unambiguously about
BINDING rather than about the fixture."
(((mod @env1:class_structure) @env1:__getitem__: 'both_bases') @env1:__len__) = 2
  ifFalse: [^ self error: 'setup: cold MI bases wrong: ' ,
    ((mod @env1:class_structure) @env1:__getitem__: 'both_bases') printString].

"Session tier: the hook ran once after the cold body (0 + 1)."
((mod @env1:init_count) = 1)
  ifFalse: [^ self error: 'setup: __session_init__ did not run on cold import: ' , (mod @env1:init_count) printString].

"Phase 8: the shared registries must be reduced-conflict collections so
concurrent first importers of DIFFERENT modules merge instead of
conflicting at commit."
((importlib ___canonicalClassRegistry___) isKindOf: RcKeyValueDictionary)
  ifFalse: [^ self error: 'setup: class registry is not reduced-conflict'].
((importlib ___canonicalModules___) isKindOf: RcKeyValueDictionary)
  ifFalse: [^ self error: 'setup: module registry is not reduced-conflict'].
((importlib ___canonicalModuleHashes___) isKindOf: RcKeyValueDictionary)
  ifFalse: [^ self error: 'setup: hash registry is not reduced-conflict'].
((UserGlobals at: #'GrailCanonicalClassSet' ifAbsent: [nil]) isKindOf: RcIdentityBag)
  ifFalse: [^ self error: 'setup: canonical class set is not reduced-conflict'].

"#2362: the body's ``del'' of its own def left the marker in the fresh module."
((mod @env1:call_deleted_by_body) = 'NameError')
  ifFalse: [^ self error: 'setup: a body-deleted def still answered a bare call cold: ' ,
    (mod @env1:call_deleted_by_body) printString].
((mod dynamicInstVarAt: #'deleted_by_body') class == GrailUnboundDef)
  ifFalse: [^ self error: 'setup: no marker in the body-deleted def''s slot'].

"Post-import module-state mutation: the bind-vs-re-run discriminator."
(mod @env1:events) @env1:append: 'A'.

"A committed instance with non-default state."
w := widgetCls @env1:value: { 'gizmo' } value: nil.
"Read ``tags'' as Python reads it.  A bare unary ``w @env1:tags'' is a CALL
under GRAIL_DIRECT_CALLS (PythonInstance >> doesNotUnderstand:args:envId:),
so it called the list."
(w @env1:___pyAttrLoad___: #tags) @env1:append: 'x'.
(w @env1:___pyAttrLoad___: #tags) @env1:append: 'y'.
((w @env1:describe) = 'gizmo:2')
  ifFalse: [^ self error: 'setup: mutated Widget broken: ' , (w @env1:describe) printString].

UserGlobals at: #'Grail_bind_widget' put: w.
UserGlobals at: #'Grail_bind_module' put: mod.
System commit.
out cr; nextPutAll: 'sessionA: committed fixture module instance + Widget'; cr.
%
logout

! ===========================================================================
! Session B -- fresh login, warm-BIND + verify + reload-cold + guard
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
| out results failures check mod committedMod w widgetCls fresh guardMsg reloadedEvents
  structure unloaded unloadMsg reguardMsg shimMod shimBoth shimMixin
  helperMsg helperBound |
out := GsFile stdout.
results := OrderedCollection new.
failures := OrderedCollection new.
check := [:label :bool | bool ifTrue: [results add: label] ifFalse: [failures add: label]].

[
  committedMod := UserGlobals at: #'Grail_bind_module'.
  w := UserGlobals at: #'Grail_bind_widget'.

  "THE SHIM CHECK COMES FIRST, and the order is the whole point.  Binding the
  fixture module below runs the per-module restore for it, which repairs the MI
  record and hides the defect; these two lines have to be read while the only
  thing this session has bound is the SHIM.

  A deployed module's body does not run, so the shim's ``from ... import *''
  never executes and grail_module_bind_fixture is never imported -- yet Both,
  Base and Mixin are reachable through the shim's committed globals.  Before
  ___restoreCanonicalMiRecords___, Both.__mro__ lost Mixin and issubclass
  answered False in exactly this window; measured the same way on the stdlib's
  decimal/_pydecimal pair."
  importlib @env1:addSearchRoot: (importlib grailDir , '/tests/python').
  shimMod := importlib
    loadModuleFromPath: (importlib grailDir , '/tests/python/grail_module_bind_shim.py')
    name: 'grail_module_bind_shim'.
  shimBoth := shimMod @env1:Both.
  shimMixin := shimMod @env1:Mixin.
  check value: 'SHIM: an unbound module''s MI class keeps Mixin in its __mro__'
    value: ((importlib ___mroOf___: shimBoth) includesIdentical: shimMixin).
  check value: 'SHIM: issubclass sees the secondary base without binding its module'
    value: (((Python at: #builtins) ___instance___
              @env1:issubclass: shimBoth _: shimMixin) == true).
  check value: 'SHIM: the fixture module was NOT bound by any of that'
    value: ((importlib @env1:lookupModule: 'grail_module_bind_fixture') isNil).

  mod := importlib
    loadModuleFromPath: (importlib grailDir , '/tests/python/grail_module_bind_fixture.py')
    name: 'grail_module_bind_fixture'.

  check value: 'WARM BIND: import returned the committed module instance (identity)'
    value: (mod == committedMod).
  "A NATIVE module the committed module imported: the reference it holds must
  be the one this session's sys.modules answers, and a session-set attribute
  must be visible through it (the deployed-codecs / mock.patch('builtins.open')
  seam).  Both failed while native instances were minted per session."
  check value: 'NATIVE: the committed module''s builtins is this session''s builtins (identity)'
    value: ((mod @env1:builtins) == (importlib @env1:lookupModule: 'builtins')).
  ((Python at: #builtins) ___instance___) @env1:___pyAttrStore___: #grail_bind_probe put: 42.
  check value: 'NATIVE: a session-set builtins attribute is visible through the committed reference'
    value: (((mod @env1:builtins) @env1:___pyAttrLoad___: #grail_bind_probe) = 42).
  ((Python at: #builtins) ___instance___) @env0:removeDynamicInstVar: #grail_bind_probe.
  check value: 'body did NOT re-run (events = [boot, A], len 2)'
    value: (((mod @env1:events) @env1:__len__) = 2).
  widgetCls := mod @env1:Widget.
  check value: 'committed Widget instance class == bound module Widget (isinstance holds)'
    value: ((w class) == widgetCls).
  check value: 'committed Widget still runs (describe = gizmo:2)'
    value: ((w @env1:describe) = 'gizmo:2').

  "THE hybrid discriminator: a NEW instance in this session exercises the
  synthesized __init__ against the field objects + MISSING sentinel the
  class captured at deploy time."
  fresh := widgetCls @env1:value: { } value: nil.
  check value: 'NEW Widget() in session B: defaults apply (describe = unnamed:0)'
    value: ((fresh @env1:describe) = 'unnamed:0').
  (fresh @env1:___pyAttrLoad___: #tags) @env1:append: 'z'.
  check value: 'default_factory per instance: fresh mutation does not touch committed instance'
    value: ((w @env1:describe) = 'gizmo:2').

  check value: 'global_enum injected names present without body re-run (injected_ok)'
    value: ((mod @env1:injected_ok) == true).
  check value: 'injected CRIMSON is Color.CRIMSON'
    value: ((mod @env1:___pyAttrLoad___: #'CRIMSON')
              == ((mod @env1:Color) @env1:___pyAttrLoad___: #'CRIMSON')).
  check value: 'decorator registry intact: REGISTRY[Widget.__name__] is the canonical class'
    value: (((mod @env1:REGISTRY) @env1:__getitem__: (widgetCls @env1:__name__)) == widgetCls).
  check value: 'decorator registry has exactly one entry'
    value: (((mod @env1:REGISTRY) @env1:__len__) = 1).

  "#2362: the deploy's body run deleted a def in a module built fresh, so the
  marker committed with the module: a bare call in a BINDING session raises
  NameError, as CPython's does, and the name is gone for reads."
  check value: 'DELETED DEF: the committed marker holds in a binding session'
    value: ((mod dynamicInstVarAt: #'deleted_by_body') class == GrailUnboundDef).
  check value: 'DELETED DEF: a bare call of the body-deleted def raises NameError'
    value: ((mod @env1:call_deleted_by_body) = 'NameError').
  check value: 'DELETED DEF: and it is no attribute of the module'
    value: ((mod @env1:___bindsGlobal___: #'deleted_by_body') not).

  "par.4.3: the MI bases/MRO record and the direct-subclass links are the two
  things ONLY the class build writes, so before they were restored from the
  committed side a warm-bound MI class reported just its Smalltalk superclass
  and every __subclasses__() came back empty.  Read live in THIS session --
  class_structure() is a function for exactly that reason.  This is what
  functools.singledispatch resolves through: with the MRO truncated it silently
  chose a different implementation."
  structure := mod @env1:class_structure.
  check value: 'STRUCTURE: MI class reports its DECLARED bases, not just the Smalltalk one'
    value: (((structure @env1:__getitem__: 'both_bases') @env1:__len__) = 2
      and: [((structure @env1:__getitem__: 'both_bases') @env1:__getitem__: 1)
              @env0:asString = 'Mixin']).
  check value: 'STRUCTURE: the SECONDARY base is in __mro__'
    value: ((structure @env1:__getitem__: 'mixin_in_mro') == true).
  check value: 'STRUCTURE: __subclasses__ of the primary base lists the MI class'
    value: ((structure @env1:__getitem__: 'base_subclasses') @env0:asString = 'Both').
  check value: 'STRUCTURE: __subclasses__ of the SECONDARY base lists it too'
    value: ((structure @env1:__getitem__: 'mixin_subclasses') @env0:asString = 'Both').
  check value: 'STRUCTURE: a single-inheritance subclass is linked to its base'
    value: ((structure @env1:__getitem__: 'both_subclasses') @env0:asString = 'Derived').

  "Session tier (par.10.4): the warm BIND ran __session_init__ exactly
  once -- the committed value was 1 (session A's cold run), so this
  session sees 2, session-locally (this session does not commit it)."
  check value: 'SESSION INIT: hook ran on warm bind (init_count = committed 1 + 1 = 2)'
    value: ((mod @env1:init_count) = 2).

  "reload() is the EXPLICIT re-execution path (par.10.5): body re-runs on
  the SAME instance (events rebinds to [boot]); the identity-reused classes
  are refreshed in place, and the closure's warm-bound dataclasses module
  supplies the SAME MISSING sentinel, so re-decoration stays coherent."
  (importlib @env1:instance) @env1:reload: mod.
  reloadedEvents := mod @env1:events.
  check value: 'reload: body re-ran on the same instance (events rebound to [boot])'
    value: ((reloadedEvents @env1:__len__) = 1).
  check value: 'reload: class identity preserved (Widget is same object)'
    value: ((mod @env1:Widget) == widgetCls).
  check value: 'reload: committed instance still works after in-place refresh'
    value: ((w @env1:describe) = 'gizmo:2').
  check value: 'reload: NEW Widget() after reload still gets defaults'
    value: (((widgetCls @env1:value: { } value: nil) @env1:describe) = 'unnamed:0').
  check value: 'reload: __session_init__ re-ran after the body (init_count = 0 + 1)'
    value: ((mod @env1:init_count) = 1).
  "#2362: a reload re-runs the body over the COMMITTED instance, where a
  delete stores no marker (module >> ___mayMarkDeletedDef___): the name is
  tombstoned for this session, and a bare call reaches the method -- the
  divergence kept for committed modules."
  check value: 'reload: the body-deleted def is still gone for reads'
    value: ((mod @env1:___bindsGlobal___: #'deleted_by_body') not).
  check value: 'reload: no marker is stored over the committed instance'
    value: ((mod dynamicInstVarAt: #'deleted_by_body') isNil).
  check value: 'reload: a bare call reaches the method there (the committed-module divergence)'
    value: ((mod @env1:call_deleted_by_body) = 'deleted_by_body').

  "par.10.5 guard: del sys.modules + re-import of a DEPLOYED module raises
  with instructions instead of silently binding stale-looking state."
  (importlib @env1:modules) removeKey: #'grail_module_bind_fixture' ifAbsent: [].
  guardMsg := nil.
  [importlib
      loadModuleFromPath: (importlib grailDir , '/tests/python/grail_module_bind_fixture.py')
      name: 'grail_module_bind_fixture']
    on: AbstractException
    do: [:e | guardMsg := e messageText. e return: nil].
  out nextPutAll: 'guardMsg: '; nextPutAll: guardMsg printString; cr.
  check value: 'GUARD: delete-and-reimport raised'
    value: (guardMsg notNil).
  check value: 'GUARD: message names the condition (canonical (deployed))'
    value: (guardMsg notNil and: [(guardMsg includesString: 'canonical (deployed)')]).
  check value: 'GUARD: message points at importlib.reload'
    value: (guardMsg notNil and: [(guardMsg includesString: 'importlib.reload(')]).
  "The advice has to be followable: the deletion that trips the guard is
  also what discards the module object reload() takes, so the message now
  names the two Smalltalk operations that are still reachable (#824)."
  check value: 'GUARD: message names the reachable unload (removeModule:)'
    value: (guardMsg notNil and: [(guardMsg includesString: 'removeModule:')]).
  check value: 'GUARD: message names the reachable un-deploy'
    value: (guardMsg notNil and:
      [(guardMsg includesString: '___forgetCanonicalModule___:')]).

  "#824: removeModule: is Grail's OWN unload -- ``use this instead of a raw
  modules removeKey:'', its comment says -- and D6 says an entry the
  machinery itself unloads is not the delete-and-reimport pattern, because
  ``the session's hash-state verdict is dropped with it''.  It was not:
  removeModule: swept sys.modules and the session caches and left the
  verdict, which is precisely the state this guard fires on.  So the
  SANCTIONED unload armed the guard, and the next import of a deployed
  module raised at a caller who had deleted nothing by hand.

  Both halves are asserted, because only the pair distinguishes the fix
  from simply disabling the guard: a bare removeKey: must STILL raise (it
  is a Python ``del sys.modules[m]'', the documented divergence), and
  removeModule: must not."
  importlib removeModule: 'grail_module_bind_fixture'.
  unloadMsg := nil.
  unloaded := [importlib
      loadModuleFromPath: (importlib grailDir , '/tests/python/grail_module_bind_fixture.py')
      name: 'grail_module_bind_fixture']
    on: AbstractException
    do: [:e | unloadMsg := e messageText. e return: nil].
  check value: 'UNLOAD: removeModule: then re-import does NOT raise the guard'
    value: (unloadMsg isNil).
  check value: 'UNLOAD: the re-import bound the deployed instance, as a fresh session would'
    value: (unloaded == mod).
  check value: 'UNLOAD: sys.modules holds it again'
    value: ((importlib @env1:lookupModule: 'grail_module_bind_fixture') == mod).

  "And the guard still fires for the pattern it is FOR -- the same delete,
  spelled the CPython way.  Without this the check above is satisfied by
  deleting the guard."
  (importlib @env1:modules) removeKey: #'grail_module_bind_fixture' ifAbsent: [].
  reguardMsg := nil.
  [importlib
      loadModuleFromPath: (importlib grailDir , '/tests/python/grail_module_bind_fixture.py')
      name: 'grail_module_bind_fixture']
    on: AbstractException
    do: [:e | reguardMsg := e messageText. e return: nil].
  check value: 'UNLOAD: a bare removeKey: still raises (the divergence D6 reports)'
    value: (reguardMsg notNil and: [(reguardMsg includesString: 'canonical (deployed)')]).

  "The same delete, then grail._forget_session_import: what
  test.support.import_helper's modules_cleanup and CleanImport do when they
  take a module out of sys.modules to put back what a test found.  That is
  the harness restoring state, not a request to run the body again, so the
  next import binds the deployed instance, as removeModule:'s does.  The
  check above is the same delete without the forget, and it still raises."
  (importlib @env1:modules) removeKey: #'grail_module_bind_fixture' ifAbsent: [].
  (grail @env0:___instance___) @env1:_forget_session_import: 'grail_module_bind_fixture'.
  helperMsg := nil.
  helperBound := [importlib
      loadModuleFromPath: (importlib grailDir , '/tests/python/grail_module_bind_fixture.py')
      name: 'grail_module_bind_fixture']
    on: AbstractException
    do: [:e | helperMsg := e messageText. e return: nil].
  check value: 'FORGET: a delete then grail._forget_session_import does NOT raise the guard'
    value: (helperMsg isNil).
  check value: 'FORGET: the re-import bound the deployed instance'
    value: (helperBound == mod).
] on: AbstractException do: [:e |
  failures add: 'UNEXPECTED ERROR: ' , e messageText printString.
  e return: nil].

out cr; cr.
failures isEmpty
  ifTrue: [out nextPutAll: 'Module-bind acceptance (phase 5): all checks passed.'; cr]
  ifFalse: [
    out nextPutAll: 'Module-bind acceptance (phase 5) FAILED:'; cr.
    failures do: [:each | out nextPutAll: '  '; nextPutAll: each; cr]].
UserGlobals at: #'Grail_bind_failures' put: failures size.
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
failCount := UserGlobals at: #'Grail_bind_failures' ifAbsent: [999].

"Surgical cleanup: restore the registries + PythonModules to session A's
pre-import snapshot (removes this test's fixture + its imported closure),
leaving any standing framework deployment intact."
importlib ___canonicalRegistryRestore___:
  (UserGlobals at: #'Grail_bind_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
UserGlobals removeKey: #'Grail_bind_snap' ifAbsent: [].
UserGlobals removeKey: #'Grail_bind_widget' ifAbsent: [].
UserGlobals removeKey: #'Grail_bind_module' ifAbsent: [].
UserGlobals removeKey: #'Grail_bind_failures' ifAbsent: [].
UserGlobals removeKey: #'GrailPersistentModuleState' ifAbsent: [].
System commit.

failCount = 0
  ifTrue: [ExitClientError signal: 'Module-bind acceptance passed!' status: 0]
  ifFalse: [
    out nextPutAll: 'Module-bind acceptance had '; print: failCount;
      nextPutAll: ' failure(s) -- see session B output above.'; cr.
    ExitClientError signal: 'Module-bind acceptance failed!' status: 1].
%
logout
! Reachable only when the run aborted before its ExitClientError status
! report -- fail loudly instead of exit 0.
exit 1
