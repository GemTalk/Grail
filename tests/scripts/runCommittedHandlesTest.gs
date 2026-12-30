output pushnew runCommittedHandlesTest.out
! file tests/scripts/runCommittedHandlesTest.gs
!
! Committed state seen from a LATER session: a deployed module's functions keep
! one identity (#3033), and a repr() of a committed class writes nothing
! (#2939).
!
! #3033.  A module function's handle is cached in the module's slot only while
! the module is being built; once committed, a read answers a per-session
! intern (#851).  A module built LATER that reads ``a.f'' stores the intern of
! its build session and commits it, so in every later session ``b.f is a.f''
! was False -- os.path.exists against genericpath.exists, hmac.compare_digest
! against _hashlib.compare_digest, and most such pairs in the deployed stdlib.
!
! #2939.  reprlib.recursive_repr kept its guard set in the wrapper's closure,
! and deque, defaultdict's factory repr and ast kept theirs as class or module
! attributes, all committed with the class: every repr() wrote them.
!
! Session A:  deploy grail_ch_a (the provider) and the stdlib providers.
! Session A2: deploy grail_ch_b, built against the committed grail_ch_a, and
!   the stdlib modules built against the committed providers.
! Session B:  fresh.  b.f is a.f, the stdlib census finds no pair that differs,
!   and neither the reads nor a repr() of a dataclass, a recursive_repr class,
!   a cyclic deque, a defaultdict or an ast node leaves anything to commit.
! Session C:  change grail_ch_a's source and rebuild both.
! Session D:  fresh.  The new function, still one identity, and a rebinding
!   ``a.f = ...'' still reaches a bare call inside the module.
! Session E:  forget the modules (their handle records go too), clean up.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1

! ===========================================================================
! Session A -- deploy the providers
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
| out failures dir file |
out := GsFile stdout.
failures := OrderedCollection new.
"SELF-HEAL: a run that stopped before session E leaves its deployment behind."
#('grail_ch_b' 'grail_ch_a') do: [:each |
  importlib ___forgetCanonicalModule___: each.
  importlib removeModule: each].
System commit.
UserGlobals at: #'Grail_ch_snap' put: importlib ___canonicalRegistrySnapshot___.
dir := importlib grailDir , '/out/committed_handles'.
{ importlib grailDir , '/out' . dir } do: [:each |
  (GsFile existsOnServer: each) == true ifFalse: [GsFile createServerDirectory: each]].
UserGlobals at: #'Grail_ch_dir' put: dir.
file := GsFile openWriteOnServer: dir , '/grail_ch_a.py'.
file nextPutAll: 'def f():
    return ''f''


def g(x):
    return x


def unused():
    return ''unused''


def call_f():
    return f()
'.
file close.
file := GsFile openWriteOnServer: dir , '/grail_ch_b.py'.
file nextPutAll: 'from grail_ch_a import f
from grail_ch_a import *
import grail_ch_a
import ast
import collections
import dataclasses
import reprlib

captured = [f, g, grail_ch_a.unused]


@dataclasses.dataclass
class P:
    x: int
    y: int = 0


class N:
    def __init__(self, v):
        self.v = v
        self.kids = []

    @reprlib.recursive_repr()
    def __repr__(self):
        return ''N(%r, %r)'' % (self.v, self.kids)


class Factory:
    dd = None

    def __call__(self):
        return 0

    def __repr__(self):
        return ''Factory(%r)'' % (self.dd,)
'.
file close.
[
  importlib @env1:addSearchRoot: dir.
  (PythonTestCase new) eval: 'import grail_ch_a
import genericpath, heapq, reprlib, abc, gettext, _hashlib, base64, bisect
import email._parseaddr, collections, ast, dataclasses
0'.
] on: AbstractException do: [:exception |
  (exception isKindOf: Notification) ifTrue: [exception resume: nil].
  failures add: 'A: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
UserGlobals at: #'Grail_ch_failures' put: failures asArray.
System commit.
out nextPutAll: 'sessionA: deployed grail_ch_a and the stdlib providers'; cr.
%
logout

! ===========================================================================
! Session A2 -- deploy what is built against the committed providers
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
| out failures answer |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_ch_failures').
[
  importlib @env1:addSearchRoot: (UserGlobals at: #'Grail_ch_dir').
  answer := (PythonTestCase new) eval: 'import grail_ch_b as b, grail_ch_a as a
import posixpath, os, hmac, difflib, argparse, email.utils, importlib.util, collections.abc, contextlib
repr([b.f is a.f, b.g is a.g])'.
  answer = '[True, True]'
    ifFalse: [failures add: 'A2: the building session sees one handle: got ' , answer].
] on: AbstractException do: [:exception |
  (exception isKindOf: Notification) ifTrue: [exception resume: nil].
  failures add: 'A2: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
UserGlobals at: #'Grail_ch_failures' put: failures asArray.
System commit.
out nextPutAll: 'sessionA2: deployed grail_ch_b and the stdlib consumers'; cr.
%
logout

! ===========================================================================
! Session B -- one identity, and reads and reprs write nothing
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
| out failures check expect answer |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_ch_failures').
check := [:label :condition | condition ifFalse: [failures add: label]].
expect := [:label :code :expected | | got |
  got := (PythonTestCase new) eval: code.
  got = expected ifFalse: [failures add: label , ': got ' , got printString].
  check value: label , ' left nothing to commit' value: System needsCommit not.
  "So that one write does not fail every check after it."
  System needsCommit ifTrue: [System abort]].
[
  importlib @env1:addSearchRoot: (UserGlobals at: #'Grail_ch_dir').
  check value: 'B: a fresh session starts with nothing to commit' value: System needsCommit not.
  "First, while nothing has imported importlib in this session: registering
  the committed importlib re-stored four names into it, so the import wrote
  it and four associations (#3586)."
  expect value: 'B: import importlib.util'
    value: 'import importlib.util
importlib.util.__name__'
    value: 'importlib.util'.
  expect value: 'B: a module built against a committed one holds the handle every session answers (#3033)'
    value: 'import grail_ch_a as a, grail_ch_b as b
repr([b.f is a.f, b.g is a.g, b.captured[0] is a.f, b.captured[1] is a.g, b.captured[2] is a.unused, b.call_f is a.call_f, a.f is a.f, a.f(), b.f(), b.call_f()])'
    value: '[True, True, True, True, True, True, True, ''f'', ''f'', ''f'']'.
  expect value: 'B: os.path.exists is genericpath.exists, hmac.compare_digest is _hashlib.compare_digest'
    value: 'import os, genericpath, hmac, _hashlib, difflib, heapq, dataclasses, reprlib
repr([os.path.exists is genericpath.exists, hmac.compare_digest is _hashlib.compare_digest, difflib._nlargest is heapq.nlargest, dataclasses.recursive_repr is reprlib.recursive_repr])'
    value: '[True, True, True, True]'.
  expect value: 'B: repr() of a committed dataclass (#2939)'
    value: 'import grail_ch_b as b
repr(b.P(1))'
    value: 'P(x=1, y=0)'.
  expect value: 'B: repr() of a committed recursive_repr class, with a cycle'
    value: 'import grail_ch_b as b
n = b.N(1)
n.kids.append(n)
repr(n)'
    value: 'N(1, [...])'.
  expect value: 'B: repr() of a cyclic deque'
    value: 'import collections
d = collections.deque([1])
d.append(d)
repr(d)'
    value: 'deque([1, [...]])'.
  expect value: 'B: repr() of a defaultdict whose factory reprs it'
    value: 'import collections, grail_ch_b as b
fac = b.Factory()
dd = collections.defaultdict(fac)
fac.dd = dd
repr(dd)'
    value: 'defaultdict(Factory(defaultdict(..., {})), {})'.
  expect value: 'B: repr() of an ast node'
    value: 'import ast
repr(ast.parse(''x'').body[0])'
    value: 'Expr(value=Name(id=''x'', ctx=Load()))'.
  "The census: every global of a loaded module that is a function defined in
  another loaded module is that module's attribute.  CPython: no pair differs.
  Last, because the walk over every module's vars() writes on its own, which
  is not this test's to check."
  answer := (PythonTestCase new) eval: 'import sys, types
import posixpath, os, hmac, difflib, argparse, email.utils, importlib.util, collections.abc, contextlib
def census():
    mods = {n: m for n, m in list(sys.modules.items()) if isinstance(m, types.ModuleType) and n not in (''sys'', ''builtins'', ''__main__'')}
    pairs, differ = 0, []
    for name in sorted(mods):
        try:
            items = list(vars(mods[name]).items())
        except Exception:
            continue
        for kv in items:
            if kv[0] == ''_recordList'':
                continue
            v = kv[1]
            if not isinstance(v, types.FunctionType):
                continue
            try:
                owner, qn = v.__module__, v.__qualname__
            except Exception:
                continue
            if owner == name or owner not in mods or ''.'' in qn or ''<'' in qn:
                continue
            try:
                w = getattr(mods[owner], qn)
            except Exception:
                continue
            if not isinstance(w, types.FunctionType):
                continue
            pairs += 1
            if w is not v:
                differ.append(name + ''.'' + kv[0])
    return pairs, differ
p, d = census()
repr((p >= 30, d))'.
  answer = '(True, [])'
    ifFalse: [failures add: 'B: the stdlib census finds at least 30 pairs and none that differs: got ' , answer].
] on: AbstractException do: [:exception |
  (exception isKindOf: Notification) ifTrue: [exception resume: nil].
  failures add: 'B: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
System abort.
UserGlobals at: #'Grail_ch_failures' put: failures asArray.
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
out nextPutAll: 'sessionB: '; print: failures size; nextPutAll: ' failure(s)'; cr.
%
logout

! ===========================================================================
! Session C -- change grail_ch_a's source and rebuild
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
| out failures dir file answer |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_ch_failures').
[
  dir := UserGlobals at: #'Grail_ch_dir'.
  file := GsFile openWriteOnServer: dir , '/grail_ch_a.py'.
  file nextPutAll: 'def f():
    return ''f2''


def g(x, y=0):
    return x + y


def h():
    return ''h''


def unused():
    return ''unused''


def call_f():
    return f()
'.
  file close.
  importlib @env1:addSearchRoot: dir.
  answer := (PythonTestCase new) eval: 'import grail_ch_a as a, grail_ch_b as b
repr([a.f(), b.f(), b.f is a.f, a.h()])'.
  answer = '[''f2'', ''f2'', True, ''h'']'
    ifFalse: [failures add: 'C: the rebuild answers the new functions: got ' , answer].
] on: AbstractException do: [:exception |
  (exception isKindOf: Notification) ifTrue: [exception resume: nil].
  failures add: 'C: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
UserGlobals at: #'Grail_ch_failures' put: failures asArray.
System commit.
out nextPutAll: 'sessionC: rebuilt grail_ch_a from new source'; cr.
%
logout

! ===========================================================================
! Session D -- the new functions, one identity, and rebinding still works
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
| out failures check answer |
out := GsFile stdout.
failures := OrderedCollection withAll: (UserGlobals at: #'Grail_ch_failures').
check := [:label :condition | condition ifFalse: [failures add: label]].
[
  importlib @env1:addSearchRoot: (UserGlobals at: #'Grail_ch_dir').
  answer := (PythonTestCase new) eval: 'import grail_ch_a as a, grail_ch_b as b
repr([a.f(), b.f(), a.g(1, 2), a.h(), b.f is a.f, b.captured[0] is a.f, a.h is a.h])'.
  answer = '[''f2'', ''f2'', 3, ''h'', True, True, True]'
    ifFalse: [failures add: 'D: the rebuilt module''s functions, one handle each: got ' , answer].
  check value: 'D: reading them left nothing to commit' value: System needsCommit not.
  answer := (PythonTestCase new) eval: 'import grail_ch_a as a
a.f = lambda: ''rebound''
repr([a.call_f(), a.f()])'.
  answer = '[''rebound'', ''rebound'']'
    ifFalse: [failures add: 'D: rebinding a.f reaches the bare call in call_f: got ' , answer].
] on: AbstractException do: [:exception |
  (exception isKindOf: Notification) ifTrue: [exception resume: nil].
  failures add: 'D: raised ' , exception class name asString , ': ' ,
    ((exception messageText ifNil: ['']) asString copyFrom: 1
      to: (((exception messageText ifNil: ['']) asString size) min: 100)).
  exception return: nil].
System abort.
UserGlobals at: #'Grail_ch_failures' put: failures asArray.
System commit.
failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
out nextPutAll: 'sessionD: '; print: failures size; nextPutAll: ' failure(s)'; cr.
%
logout

! ===========================================================================
! Session E -- cleanup (always), then the verdict
! ===========================================================================
login
run
| out failures dir reg |
out := GsFile stdout.
failures := OrderedCollection withAll:
  (UserGlobals at: #'Grail_ch_failures' ifAbsent: [#('E: no verdict recorded')]).
System abort.
reg := UserGlobals at: #'GrailCanonicalFunctionHandles' otherwise: nil.
(reg notNil and: [reg includesKey: 'grail_ch_a'])
  ifFalse: [failures add: 'E: the deployed module had a committed handle record'].
#('grail_ch_b' 'grail_ch_a') do: [:each |
  importlib ___forgetCanonicalModule___: each.
  importlib removeModule: each].
(reg notNil and: [reg includesKey: 'grail_ch_a'])
  ifTrue: [failures add: 'E: forgetting the module dropped its handle record'].
importlib ___canonicalRegistryRestore___:
  (UserGlobals at: #'Grail_ch_snap' ifAbsent: [importlib ___canonicalRegistrySnapshot___]).
dir := UserGlobals at: #'Grail_ch_dir' ifAbsent: [nil].
dir ifNotNil: [
  #('grail_ch_a.py' 'grail_ch_b.py') do: [:each |
    (GsFile existsOnServer: dir , '/' , each) == true
      ifTrue: [GsFile removeServerFile: dir , '/' , each]]].
#(#'Grail_ch_snap' #'Grail_ch_dir' #'Grail_ch_failures') do: [:key |
  UserGlobals removeKey: key ifAbsent: []].
System commit.
failures isEmpty
  ifTrue: [ExitClientError signal: 'committed handles: all checks passed!' status: 0]
  ifFalse: [
    failures do: [:each | out nextPutAll: 'FAIL '; nextPutAll: each; cr].
    out nextPutAll: 'committed handles had '; print: failures size;
      nextPutAll: ' failure(s) -- see above.'; cr.
    ExitClientError signal: 'committed handles FAILED!' status: 1].
%
logout
