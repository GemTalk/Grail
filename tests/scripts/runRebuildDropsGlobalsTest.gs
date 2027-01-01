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
! The body runs without them, too, as a fresh build does (#3097): it used to
! re-run over all of them, so a body that read its own namespace before
! binding a name found the previous build's -- socket.py's IntEnum._convert_
! collected an AF_UNIX that _socket no longer defined, and kept it.
!
! A database built before #3693 holds a star import's names in the module's
! dictionary entries as well as its globals, and the drop has to take out both
! homes (#3192): the entry answered every read after the global was dropped,
! so socket.AF_UNIX outlived _socket's.  An entry the record names goes even
! when its global is already gone; one no record names stays, as the import
! system writes that home too.
!
! A class the rebuild reuses loses the attribute-shadow forwarders its old
! body asked for and its new body does not (#3471): one stood in front of the
! base's new plain value, and an instance read a bound method.
!
! A name the new source binds with a def, where the previous build imported
! it, answers the def (#3047): the def is a method of the module class, the
! body stores nothing for it, and the old import's slot answered in its place.
!
! What must still stay: a global something else stored into the module (no
! build's record names it), a submodule the import system bound on a
! package, and what importlib.reload() leaves, as CPython's reload does.  A
! module built before the record existed keeps its leftovers once, and is
! recorded for the next rebuild.
!
! Session A: write a module and a package, import them cold, store a global
!   from outside, commit.
! Session B: fresh.  New source for both; the body sees none of the old names,
!   and the rebuild drops them and keeps the rest.  Commit.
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
#('grail_rebuild_drop_mod' 'grail_rebuild_drop_help' 'grail_rebuild_drop_pkg.sub' 'grail_rebuild_drop_pkg' 'grail_rebuild_drop_star' 'grail_rebuild_drop_star_src' 'grail_rebuild_drop_cls') do: [:each |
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
write value: 'grail_rebuild_drop_help.py' value: 'def hf(*args, **kw):
    return ''helper f''
'.
write value: 'grail_rebuild_drop_mod.py' value: 'import enum
import json
from grail_rebuild_drop_help import hf as swapped

AF_X = 1
AF_Y = 2
enum.IntEnum._convert_(''Fam'', __name__, lambda C: C.startswith(''AF_''))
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
write value: 'grail_rebuild_drop_star_src.py' value: '__all__ = [''SA'', ''SB'']
SA = 1
SB = 2
'.
write value: 'grail_rebuild_drop_star.py' value: 'from grail_rebuild_drop_star_src import *
SC = 3
'.
write value: 'grail_rebuild_drop_cls.py' value: 'class Base:
    @property
    def size(self):
        return 1

    def meth(self):
        return ''base''

    def run(self):
        return self.meth()


class K(Base):
    size = 2048
    meth = lambda self: ''sub''
'.
[
  importlib @env1:addSearchRoot: dir.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m, grail_rebuild_drop_pkg.sub as s
m.EXT = ''ext''
import grail_rebuild_drop_pkg as p
repr((m.X, m.DYN, m.gone(), p.OLD, p.sub.S, sorted(m.Fam.__members__)))'.
  check value: 'A: rev 1 imports: got ' , answer value: answer = '(1, 4, 2, 2, 1, [''AF_X'', ''AF_Y''])'.
  rec := importlib ___canonicalBodyNames___ ifNotNil: [:reg | reg at: 'grail_rebuild_drop_mod' otherwise: nil].
  check value: 'A: the build recorded the globals it bound'
    value: (rec notNil and: [#(#X #'_Y' #'NONE_OLD' #'DYN_OLD' #DYN #kept #gone #Kept #json #NEVER) allSatisfy: [:n | rec includes: n]]).
  check value: 'A: ...and not one stored into the module afterwards'
    value: (rec notNil and: [(rec includes: #EXT) not]).
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m
m.swapped()'.
  check value: 'A: rev 1 imports swapped from the helper: got ' , answer value: answer = 'helper f'.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_star as s, grail_rebuild_drop_cls as c
repr((s.SA, s.SB, c.K().size, c.K().run()))'.
  check value: 'A: rev 1 star import and class: got ' , answer value: answer = '(1, 2, 2048, ''sub'')'.
  "What a build before #3693 left (#3192): SB in the dictionary entries as
  well as the globals, which is how its star import stored a name; SC, which
  the record names, in the entries alone, its global gone; and KEPT_ENTRY in
  the entries alone with no record naming it, as the import system writes."
  [:star |
    star at: #SB put: (star dynamicInstVarAt: #SB).
    star removeDynamicInstVar: #SC.
    star at: #SC put: 3.
    star at: #'KEPT_ENTRY' put: 9]
      value: (importlib @env1:lookupModule: 'grail_rebuild_drop_star').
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
write value: 'grail_rebuild_drop_mod.py' value: 'SEEN = sorted(n for n in (''X'', ''_Y'', ''NONE_OLD'', ''DYN_OLD'', ''DYN'', ''json'', ''gone'', ''EXT'')
              if n in globals())
try:
    X
    X_SEEN = True
except NameError:
    X_SEEN = False
try:
    gone
    GONE_SEEN = True
except NameError:
    GONE_SEEN = False
import enum

AF_X = 1
enum.IntEnum._convert_(''Fam'', __name__, lambda C: C.startswith(''AF_''))
X2 = 5
globals()[''DYN''] = 6


def kept():
    return 10


def swapped():
    return ''def swapped''


class Kept:
    pass
'.
write value: 'grail_rebuild_drop_pkg/__init__.py' value: 'SEEN = (''OLD'' in globals(), ''sub'' in globals())
A = 2
'.
write value: 'grail_rebuild_drop_star_src.py' value: '__all__ = [''SA'']
SA = 1
'.
write value: 'grail_rebuild_drop_star.py' value: 'SEEN = [n for n in (''SB'', ''SC'') if n in globals()]
from grail_rebuild_drop_star_src import *
'.
write value: 'grail_rebuild_drop_cls.py' value: 'class Base:
    size = 2048

    def meth(self):
        return ''base''

    def run(self):
        return self.meth()


class K(Base):
    pass
'.
[
  importlib @env1:addSearchRoot: dir.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m, grail_rebuild_drop_pkg as p
names = (''X'', ''_Y'', ''NONE_OLD'', ''DYN_OLD'', ''gone'', ''json'', ''NEVER'', ''X2'', ''DYN'', ''kept'', ''Kept'', ''EXT'')
repr(([n for n in names if hasattr(m, n)], m.kept(), m.DYN, m.EXT, p.A, hasattr(p, ''OLD''), p.sub.S))'.
  check value: 'B: the rebuild holds the new globals, what was stored from outside, and nothing else: got ' , answer
    value: answer = '([''X2'', ''DYN'', ''kept'', ''Kept'', ''EXT''], 10, 6, ''ext'', 2, False, 1)'.
  "What the body saw while it ran: a fresh build's namespace (#3097).  The
  rebuild ran it over the committed instance, which still held every global
  the previous build bound, so a body reading its own namespace before binding
  a name -- socket.py's IntEnum._convert_ collecting AF_* from globals() --
  found the old one.  What the drop keeps stays in sight: a store from
  outside, and a package's submodule."
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m, grail_rebuild_drop_pkg as p
repr((m.SEEN, m.X_SEEN, m.GONE_SEEN, p.SEEN))'.
  check value: 'B: the body saw only what the drop keeps of the previous build: got ' , answer
    value: answer = '([''EXT''], False, False, (False, True))'.
  "socket.py's shape: an enum made from the module's own AF_ globals."
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m
repr((sorted(m.Fam.__members__), hasattr(m, ''AF_Y'')))'.
  check value: 'B: _convert_ did not bring back the AF_ name the source dropped: got ' , answer
    value: answer = '([''AF_X''], False)'.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m
try:
    m.gone()
    r = ''called''
except AttributeError:
    r = ''AttributeError''
r'.
  check value: 'B: the dropped def is not still answered by its method: got ' , answer
    value: answer = 'AttributeError'.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m
repr((m.swapped(), m.swapped.__module__))'.
  check value: 'B: an imported name the new source defines answers the def (#3047): got ' , answer
    value: answer = '(''def swapped'', ''grail_rebuild_drop_mod'')'.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_star as s
repr((hasattr(s, ''SA''), hasattr(s, ''SB''), hasattr(s, ''SC''), s.SEEN, s.KEPT_ENTRY))'.
  check value: 'B: the old names are gone from both homes, the body saw neither, and an entry no record names stays (#3192): got ' , answer
    value: answer = '(True, False, False, [], 9)'.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_cls as c
repr((c.K().size, ''size'' in c.K.__dict__, c.K().meth(), c.K().run()))'.
  check value: 'B: the reused class lost the forwarders its new body does not ask for (#3471): got ' , answer
    value: answer = '(2048, False, ''base'', ''base'')'.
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
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_mod as m
m.swapped()'.
  check value: 'C: a warm bind answers the def too (#3047): got ' , answer
    value: answer = 'def swapped'.
  answer := (PythonTestCase new) eval: 'import grail_rebuild_drop_star as s, grail_rebuild_drop_cls as c
repr((hasattr(s, ''SB''), hasattr(s, ''SC''), c.K().size, ''size'' in c.K.__dict__, c.K().run()))'.
  check value: 'C: a warm bind answers what the rebuild committed for the star import and the class: got ' , answer
    value: answer = '(False, False, 2048, False, ''base'')'.
  check value: 'C: ...and binding them left nothing to commit' value: System needsCommit not.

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
#('grail_rebuild_drop_mod' 'grail_rebuild_drop_help' 'grail_rebuild_drop_pkg.sub' 'grail_rebuild_drop_pkg' 'grail_rebuild_drop_star' 'grail_rebuild_drop_star_src' 'grail_rebuild_drop_cls') do: [:each |
  importlib ___forgetCanonicalModule___: each.
  importlib removeModule: each].
(importlib ___canonicalBodyNames___ ifNil: [false] ifNotNil: [:reg | reg includesKey: 'grail_rebuild_drop_mod'])
  ifTrue: [failures add: 'D: forgetting the module dropped its record'].
importlib ___canonicalRegistryRestore___:
  (UserGlobals at: #'Grail_rdrop_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
dir := UserGlobals at: #'Grail_rdrop_dir' ifAbsent: [nil].
dir ifNotNil: [
  #('grail_rebuild_drop_mod.py' 'grail_rebuild_drop_help.py' 'grail_rebuild_drop_pkg/__init__.py' 'grail_rebuild_drop_pkg/sub.py'
     'grail_rebuild_drop_star.py' 'grail_rebuild_drop_star_src.py' 'grail_rebuild_drop_cls.py') do: [:each |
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
