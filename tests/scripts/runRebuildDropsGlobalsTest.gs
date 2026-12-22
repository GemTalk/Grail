output pushnew runRebuildDropsGlobalsTest.out
! file tests/scripts/runRebuildDropsGlobalsTest.gs
!
! A deployed module rebuilt from changed source holds what a fresh build of
! that source would: the globals only the previous build bound are gone
! (#2779).  A rebuild re-runs the body over the committed module instance, and
! used to keep every global the new source no longer defined, for good, in
! every later session.  CI builds from a fresh extent, so only a database
! that had the old source ever saw it.
!
! What must still stay: a global something else stored into the module (no
! build's record names it), a submodule the import system bound on a
! package, and what importlib.reload() leaves, as CPython's reload does.  A
! module built before the record existed keeps its leftovers once, and is
! recorded for the next rebuild.
!
! Session A: write a module and a package, import them cold, store a global
!   from outside, commit.
! Session B: fresh.  New source for both; the rebuild drops the old names and
!   keeps the rest.  Commit.
! Session C: fresh.  A warm bind answers the same; reload() keeps old names
!   (aborted); with its record gone, a rebuild keeps its leftovers and
!   records them, and the next rebuild drops what that record names.
! Session D: forget both, clean up, report.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session A -- deploy rev 1, store a global from outside, commit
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
| out dir write failures check answer rec |
out := GsFile stdout.
failures := OrderedCollection new.
check := [:label :ok | ok ifFalse: [failures add: label]].
"SELF-HEAL: a run that stopped before session D leaves its deployment behind."
#('grail_rebuild_drop_mod' 'grail_rebuild_drop_pkg.sub' 'grail_rebuild_drop_pkg') do: [:each |
  importlib ___forgetCanonicalModule___: each.
  importlib removeModule: each].
System commit.
UserGlobals at: #'Grail_rdrop_snap' put: importlib ___canonicalRegistrySnapshot___.
dir := importlib grailDir , '/out/rebuild_drops_globals'.
{ importlib grailDir , '/out' . dir . dir , '/grail_rebuild_drop_pkg' } do: [:each |
  (GsFile existsOnServer: each) == true ifFalse: [GsFile createServerDirectory: each]].
UserGlobals at: #'Grail_rdrop_dir' put: dir.
write := [:name :text | | f |
  f := GsFile openWriteOnServer: dir , '/' , name.
  f nextPutAll: text.
  f close].
write value: 'grail_rebuild_drop_mod.py' value: 'import json

X = 1
_Y = 2
NONE_OLD = None
globals()[''DYN_OLD''] = 3
globals()[''DYN''] = 4


def kept():
    return 1


def gone():
    return 2


class Kept:
    pass


if False:
    NEVER = 1
'.
write value: 'grail_rebuild_drop_pkg/__init__.py' value: 'A = 1
OLD = 2
'.
write value: 'grail_rebuild_drop_pkg/sub.py' value: 'S = 1
'.
[
  importlib @env1:addSearchRoot: dir.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m, grail_rebuild_drop_pkg.sub as s
m.EXT = ''ext''
import grail_rebuild_drop_pkg as p
repr((m.X, m.DYN, m.gone(), p.OLD, p.sub.S))'.
  check value: 'A: rev 1 imports: got ' , answer value: answer = '(1, 4, 2, 2, 1)'.
  rec := importlib ___canonicalBodyNames___ ifNotNil: [:reg | reg at: 'grail_rebuild_drop_mod' otherwise: nil].
  check value: 'A: the build recorded the globals it bound'
    value: (rec notNil and: [#(#X #'_Y' #'NONE_OLD' #'DYN_OLD' #DYN #kept #gone #Kept #json #NEVER) allSatisfy: [:n | rec includes: n]]).
  check value: 'A: ...and not one stored into the module afterwards'
    value: (rec notNil and: [(rec includes: #EXT) not]).
] on: AbstractException do: [:exception |
  failures add: 'A: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
UserGlobals at: #'Grail_rdrop_failures' put: failures asArray.
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
out nextPutAll: 'sessionA: '; print: failures size; nextPutAll: ' failure(s)'; cr.
%
logout

! ===========================================================================
! Session B -- rev 2: the rebuild drops the old names and keeps the rest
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
| out dir write failures check answer |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_rdrop_failures').
check := [:label :ok | ok ifFalse: [failures add: label]].
dir := UserGlobals at: #'Grail_rdrop_dir'.
write := [:name :text | | f |
  f := GsFile openWriteOnServer: dir , '/' , name.
  f nextPutAll: text.
  f close].
write value: 'grail_rebuild_drop_mod.py' value: 'X2 = 5
globals()[''DYN''] = 6


def kept():
    return 10


class Kept:
    pass
'.
write value: 'grail_rebuild_drop_pkg/__init__.py' value: 'A = 2
'.
[
  importlib @env1:addSearchRoot: dir.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m, grail_rebuild_drop_pkg as p
names = (''X'', ''_Y'', ''NONE_OLD'', ''DYN_OLD'', ''gone'', ''json'', ''NEVER'', ''X2'', ''DYN'', ''kept'', ''Kept'', ''EXT'')
repr(([n for n in names if hasattr(m, n)], m.kept(), m.DYN, m.EXT, p.A, hasattr(p, ''OLD''), p.sub.S))'.
  check value: 'B: the rebuild holds the new globals, what was stored from outside, and nothing else: got ' , answer
    value: answer = '([''X2'', ''DYN'', ''kept'', ''Kept'', ''EXT''], 10, 6, ''ext'', 2, False, 1)'.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m
try:
    m.gone()
    r = ''called''
except AttributeError:
    r = ''AttributeError''
r'.
  check value: 'B: the dropped def is not still answered by its method: got ' , answer
    value: answer = 'AttributeError'.
] on: AbstractException do: [:exception |
  failures add: 'B: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
UserGlobals at: #'Grail_rdrop_failures' put: failures asArray.
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
out nextPutAll: 'sessionB: '; print: failures size; nextPutAll: ' failure(s)'; cr.
%
logout

! ===========================================================================
! Session C -- warm bind; reload() keeps; no record keeps once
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
| out dir write failures check answer rec |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_rdrop_failures').
check := [:label :ok | ok ifFalse: [failures add: label]].
dir := UserGlobals at: #'Grail_rdrop_dir'.
write := [:name :text | | f |
  f := GsFile openWriteOnServer: dir , '/' , name.
  f nextPutAll: text.
  f close].
[
  importlib @env1:addSearchRoot: dir.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m
names = (''X'', ''_Y'', ''NONE_OLD'', ''DYN_OLD'', ''gone'', ''json'', ''NEVER'', ''X2'', ''DYN'', ''kept'', ''Kept'', ''EXT'')
repr([n for n in names if hasattr(m, n)])'.
  check value: 'C: a warm bind answers what the rebuild committed: got ' , answer
    value: answer = '[''X2'', ''DYN'', ''kept'', ''Kept'', ''EXT'']'.
  check value: 'C: binding it left nothing to commit' value: System needsCommit not.

  "importlib.reload() keeps the old names, as CPython's does."
  write value: 'grail_rebuild_drop_mod.py' value: 'def kept():
    return 1


class Kept:
    pass
'.
  answer := (PythonTestCase new) eval: 'import importlib, grail_rebuild_drop_mod as m
importlib.reload(m)
repr((m.kept(), hasattr(m, ''X2''), hasattr(m, ''DYN'')))'.
  check value: 'C: reload() keeps a name the new source no longer defines: got ' , answer
    value: answer = '(1, True, True)'.
  System abort.
  importlib removeModule: 'grail_rebuild_drop_mod'.

  "A module built before records were kept: its leftovers stay this once."
  importlib ___canonicalBodyNames___ removeKey: 'grail_rebuild_drop_mod' ifAbsent: [].
  System commit.
  importlib loadModuleFromPath: dir , '/grail_rebuild_drop_mod.py' name: 'grail_rebuild_drop_mod'.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m
repr((m.kept(), hasattr(m, ''X2''), hasattr(m, ''DYN''), hasattr(m, ''EXT'')))'.
  check value: 'C: with no record, a rebuild keeps its leftovers: got ' , answer
    value: answer = '(1, True, True, True)'.
  rec := importlib ___canonicalBodyNames___ ifNotNil: [:reg | reg at: 'grail_rebuild_drop_mod' otherwise: nil].
  check value: 'C: ...and records only what it bound'
    value: (rec notNil and: [(rec includes: #kept) and: [(rec includes: #X2) not]]).
  System commit.
  importlib removeModule: 'grail_rebuild_drop_mod'.
  write value: 'grail_rebuild_drop_mod.py' value: 'class Kept:
    pass
'.
  importlib loadModuleFromPath: dir , '/grail_rebuild_drop_mod.py' name: 'grail_rebuild_drop_mod'.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m
repr((hasattr(m, ''kept''), hasattr(m, ''X2''), hasattr(m, ''Kept'')))'.
  check value: 'C: the next rebuild drops what that record names, and only that: got ' , answer
    value: answer = '(False, True, True)'.
] on: AbstractException do: [:exception |
  failures add: 'C: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
System abort.
UserGlobals at: #'Grail_rdrop_failures' put: failures asArray.
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
out nextPutAll: 'sessionC: '; print: failures size; nextPutAll: ' failure(s)'; cr.
%
logout

! ===========================================================================
! Session D -- cleanup (always), then the verdict
! ===========================================================================
login
run
| out failures dir |
out := GsFile stdout.
failures := OrderedCollection withAll:
  (UserGlobals at: #'Grail_rdrop_failures' ifAbsent: [#('D: no verdict recorded')]).
System abort.
#('grail_rebuild_drop_mod' 'grail_rebuild_drop_pkg.sub' 'grail_rebuild_drop_pkg') do: [:each |
  importlib ___forgetCanonicalModule___: each.
  importlib removeModule: each].
(importlib ___canonicalBodyNames___ ifNil: [false] ifNotNil: [:reg | reg includesKey: 'grail_rebuild_drop_mod'])
  ifTrue: [failures add: 'D: forgetting the module dropped its record'].
importlib ___canonicalRegistryRestore___:
  (UserGlobals at: #'Grail_rdrop_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
dir := UserGlobals at: #'Grail_rdrop_dir' ifAbsent: [nil].
dir ifNotNil: [
  #('grail_rebuild_drop_mod.py' 'grail_rebuild_drop_pkg/__init__.py' 'grail_rebuild_drop_pkg/sub.py') do: [:each |
    (GsFile existsOnServer: dir , '/' , each) == true
      ifTrue: [GsFile removeServerFile: dir , '/' , each]]].
#(#'Grail_rdrop_snap' #'Grail_rdrop_dir' #'Grail_rdrop_failures') do: [:key |
  UserGlobals removeKey: key ifAbsent: []].
System commit.
failures isEmpty
  ifTrue: [ExitClientError signal: 'rebuild drops globals: all checks passed!' status: 0]
  ifFalse: [
    failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
    out nextPutAll: 'rebuild drops globals had '; print: failures size;
      nextPutAll: ' failure(s) -- see above.'; cr.
    ExitClientError signal: 'rebuild drops globals FAILED!' status: 1].
%
