# Persistent Modules and Classes in Grail

**Status:** implemented and unconditional. The canonical module/class machinery
was feature-flagged from 2026-07 to 2026-08; the flag
(`importlib ___canonicalClassesEnabled___`) has been **retired** — there is one
code path, and what a session sees depends only on what has been committed.
Retiring it was not only a tidy-up: the flag defaulted *off*, so every session
that did not opt in (an embedder, the MCP session, the whole CPython suite)
recompiled from source whatever had already been deployed, and dirtied its
transaction doing so. Those sessions now bind what is committed and modify
**0** persistent objects (§8.1).

Instance migration for a changed class *shape* is the one large piece still
missing (§8.3). Two bugs the flag had been hiding — a bind losing an MI class's
bases/MRO and its subclass links, and a deployed module pinning
`copyreg.dispatch_table` — were found by the CPython corpus once it started warm
binding, and are fixed (§4.3;
[history](Persistence_Design_History.md#h-two-bugs-the-flag-was-hiding)).

**Related:** [Persistence_Design_History.md](Persistence_Design_History.md) is
the evidence log — the alternatives that were implemented and falsified, and the
findings that produced the rules below. [LEGB.md](LEGB.md) covers name
resolution; [GemDB_Module.md](GemDB_Module.md) covers the user-facing
persistence API; the code is
[importlib.gs](../src/smalltalk/Python/importlib.gs),
[module.gs](../src/smalltalk/Python/module.gs), and the class-side machinery in
[Object.gs](../src/smalltalk/Python/Object.gs) and
[ClassDefAst.gs](../src/smalltalk/PythonAst/ClassDefAst.gs).

---

## 1. The collision

CPython runs Python in one process against one heap. A module is imported once
per process: the file is read, compiled, executed, and cached in `sys.modules`;
the classes it defines are the same class objects for the life of the process;
and when the process exits, everything — code and data alike — is gone.

Grail runs Python on a shared, persistent GemStone repository. Objects created
in one session are committed and faulted back by later sessions and other users.
In GemStone an object holds a direct pointer to its class, and a class is an
ordinary object: it persists, it is shared, and its method dictionaries persist
with it.

So the two systems disagree about what a module *is*. In CPython it is a
per-process artifact. In Grail it cannot be, because the data it defines the
shape of outlives the process. Everything below follows from that one sentence.

---

## 2. Why not the pure CPython model

The obvious first answer is: change nothing. Let every session import from
scratch, exactly as CPython does — read the source, compile it, execute the body,
mint fresh classes — and let the extent hold only the user's data.

This was Grail's original design, and it does not work. **The type of a
persisted object must match the currently-defined class**, and under
re-import-from-scratch it cannot.

A committed instance holds a pointer to *the class object that made it*.
Re-executing the module body in a later session builds a **different** class:
Grail's Python classes are anonymous (`Class.gs`'s `___subclass___` creates every
one with `inDictionary: nil`), so nothing dedupes them by name. The consequences
are not subtle:

- `isinstance(persisted_obj, ReimportedClass)` is **False**. The instance's class
  and the imported class have the same name, the same methods, the same source —
  and different identity. The original divergence probe recorded exactly this.
- **Edits never reach persisted instances.** They are frozen on the class version
  of the session that created them, because that is the object they point at.
- **The extent accumulates near-duplicate classes** — one per session that ever
  imported the module and committed anything reachable from it.
- `pickle`, `copy`, `__subclasses__()`, and every registry keyed by class
  identity see two unrelated types where the user sees one.

The tempting reply is "then don't commit the classes" — but that is not on
offer. GemStone commits by reachability: the moment a user commits an object,
its class goes with it. There is no mode in which the data persists and the code
does not. So the pure model is not a simpler design with fewer features; it is
**incoherent in a persistent image**. The data is persistent whether or not the
code is, and the two have to agree.

There is a second, milder reason: cost. Re-executing every module per session
means re-parsing and re-compiling every module per session. Measured on the test
suite, compiling the flask/werkzeug/jinja2/twilio closure is ~110s *per session*;
binding the committed equivalent is milliseconds, and that difference is most of
the suite's wall clock (full gate 194s → 104s).

---

## 3. Why not "a commit saves everything"

The opposite pole is equally simple to state: run the body once, commit whatever
it produced, share all of it. Every session then sees one module, one set of
classes, one set of globals.

This fails on the *contents* of a real module body. Python has one syntax for
values with completely different intended lifetimes:

```python
NEXT_INVOICE = 1          # shared, must survive and be updated transactionally
_cache = {}               # scratch; sharing it across users is a bug
_lock = threading.Lock()  # meaningless outside the session that made it
_conn = socket.create_connection(...)   # dead in any other session
```

Nothing in the source distinguishes them, and no static analysis can: `x = expr`
is `x = expr`. Committing them all produces three distinct failure families,
each of which Grail has actually hit:

1. **Write-write conflicts between sessions that only *read* the module.** The
   original bug report that started this work: a module keeping mutable state in
   its committed instance made two users' unrelated imports collide on commit.
   This is why module instances and the several class-identity registries live in
   `SessionTemps` today.
2. **Values that cannot be committed at all.** `threading.Lock()` wraps a
   GemStone `Semaphore`, a non-persistable kernel class; the first real deploy of
   a Flask app failed with `TransactionError 2407` on exactly that. (`PyThreadLock`
   is now `#dbTransient` with a lazily re-created mutex.)
3. **Values that commit and then fault in *dead*.** Compiled regexes holding C
   pointers (werkzeug's URL rules), `GsFile`/`GsSocket` handles, `WeakReference`s
   (flask held `weakref.proxy(app)`, which faults in dead by contract), `os.environ`
   snapshots, clock and seed captures.

So "commit everything" is not a conservative choice — it silently converts
session-scoped junk into permanent, shared, sometimes unusable state. And it
answers the invoice-number case no better than the cache case, because it
treats them identically.

**Neither pole works, and the reason is the same in both directions:** a module
body interleaves three kinds of thing, and a model that gives all three the same
treatment is wrong about two of them.

---

## 4. The model

Two sentences:

> **A module is a compiled artifact in the database, produced by one execution of
> its body per source version, and *bound* — never rebuilt — by every import
> afterwards.**
>
> **What that one execution produced is the artifact and persists with it;
> everything a later session does is that session's own and dies with it.**

The first sentence is CPython's import cache, lifted from *per process* to *per
repository*. That is not a departure from Python: `import` of an
already-imported module never re-executes in CPython either. Grail widens
"already imported" to "already in this database", which is the whole point of an
image.

The second sentence is the line that resolves §3. It is **temporal, not
categorical**: the question is not *what kind of value is this* but *when was it
made*. Everything the definitional run produces — classes, functions, compiled
methods, the sentinels and registries the body built, decorator side effects — is
one consistent graph, committed together. Everything after it is session state.

### 4.1 The three tiers

| Tier | Examples | Treatment | Where it lives |
|---|---|---|---|
| **Code** | classes, functions, compiled methods, the module class, class-body attribute defaults, `__annotations__` | committed once per deployed source version | the module class in `PythonModules`; anonymous user classes reachable from the module instance |
| **Persistent state** | body-created singletons (`dataclasses.MISSING`), decorator registries, computed constants, `__persistent__` globals | committed **with** the module instance — same execution, same graph | the module instance's dynamic instVars; `GrailPersistentModuleState` for `__persistent__` names |
| **Session state** | sockets, `GsFile`/`Transcript` handles, locks, C pointers, caches, `os.environ` | rebuilt per session, never committed | `SessionTemps` via `SessionDict` / `gemstone.sessionDict(name)`; re-bound by `__session_init__` |

The middle tier is the one both poles in §2 and §3 get wrong, and the one that
makes the temporal rule necessary. `dataclasses.MISSING` is a plain module
global — "state" by any categorical test — but every committed dataclass's
default-detection compares against it *by identity*. It must be exactly as
persistent as the classes that reference it, and it is, because the same body
run made both.

### 4.2 The two verbs

**`import` binds or builds. `commit` publishes.** Nothing else writes, and there
is no third verb.

- `import` never calls `commit`. A hidden commit inside `import` would flush
  whatever else the session had in flight — surprising and wrong in a database
  where the developer owns the transaction boundary.
- **A commit after an import is the whole of "deploying".** There is no separate
  deploy step to remember, and deliberately so: a session that imported a module
  and then commits has already decided to keep it, and asking for a second,
  differently-spelled decision would hide the module from the next session on a
  technicality. This is Python's "a second import is a no-op" widened from the
  process to the repository — the second import is a no-op for the next
  *session* too. (Decided 2026-08-25; an explicit deploy verb was the earlier
  design, and §8.1 records why it was dropped.)
- So the rule a developer follows is about the transaction, not about a verb:
  **do the import inside the transaction that commits it** — inside a
  `with gemdb.transaction():` block, or followed by `gemdb.commit()`
  ([GemDB](GemDB_Module.md)). An import neither committed nor aborted leaves the
  module built but unpublished; an import that is *aborted* is discarded, and
  the session stops finding it by name (D9).
- [deployFrameworks.gs](../scripts/deployFrameworks.gs) /
  [deployGemdb.gs](../scripts/deployGemdb.gs) /
  [deployUnicodedata.gs](../scripts/deployUnicodedata.gs) are not that second verb. They are
  a **preload**: one session imports a known list — building each module
  once, however many names on the list its closure covers — and commits once, so
  application sessions start warm, compile nothing, and cannot conflict with one
  another on first use. That is an operational choice about startup cost and
  contention — production wants one, a developer's edit loop does not. Note what
  is *not* preloaded: `install.sh` commits Grail's Smalltalk runtime and lays
  the vendored `.py` files on disk, but commits no Python module, so a freshly
  installed extent has nothing to bind (§8.1).
- "Deployed" keeps a precise meaning in the code — **`isCommitted`** — and in
  prose it is shorthand for "committed, usually by a preload". A registry entry
  a session recorded in its own transaction and never committed is not deployed,
  and a session that never commits therefore gets CPython-style cold semantics
  throughout. It is also what `GRAIL_TEST_COLD=1` now means: skip the preload, so
  the shards find nothing committed to bind. Note the weakened guarantee — that
  is *fully* cold only on an extent which has never been preloaded; where an
  earlier run committed a closure, it still binds (§8.5).

### 4.3 What a bind has to restore

The body not running is the point of a bind — and it is also the trap. Anything
Grail keeps in **session-local** storage that only the class build or the module
body writes is, by construction, absent in a session that binds. Each of these
records was wrong for a bound module before it was fixed:

| Record | Home | Restored by |
|---|---|---|
| `metaclass=` | `SessionTemps`, written by the class build | `___restoreCanonicalMetaclasses___:` from a committed per-module registry |
| an MI class's declared bases + MRO | `___miRegistry___` (SessionTemps) | `___restoreCanonicalClassStructure___:` from `GrailCanonicalClassStructure` |
| direct-subclass links (`__subclasses__()`) | `___subclassRegistry___` (SessionTemps) | the same method, *derived*: a class is rooted at its Smalltalk superclass |
| a module function's signature spec and `__annotate__` | `GrailModuleFunctionSignatures` / `GrailModuleFunctionAnnotations` (SessionTemps), written by the body | read through, not replayed: `module >> ___recordFunctionMeta___:name:value:` also records them in the committed `GrailCanonicalFunctionMeta` (keyed by module name, dropped when the body runs again), and the readers fall back to it |
| the def-time names of a function the body made (`__name__`, `__qualname__`, `__module__`, `__doc__`, `__code__`, ...) and a `functools.wraps` wrapper's copied names and `__wrapped__` | `ExecBlockAttrs` def-site and per-object tables (SessionTemps), written when the def runs and by `update_wrapper` | read through, not replayed: `importlib >> ___recordFunctionSlotsOf___:name:` walks the module's globals and classes when its body ends and records the entries in the committed `GrailCanonicalFunctionSlots` (keyed by the committed block and its method, superseded when the body runs again); a bind only marks it due, and the first read that misses merges every record into the session's tables (#2407) |

**The rule, stated once so the next such record is caught by review rather than
by a user:** if the class build writes it and it is not on the class, a bind
cannot see it. Either commit a record and restore it at every acquisition point
that skips the body — the warm bind *and* the lazy singleton adopt — or derive it
from the class. A Smalltalk `Class` cannot hold dynamic instVars, which is why
these records live beside the class rather than on it, and why §7 proposes moving
them onto it with reserved slots.

**The write side of the same rule, still open.** A body that *registers* something
into session-local storage loses the registration in every session that binds,
because the body does not run. `re` does exactly this — `copyreg.pickle(Pattern,
_pickle, _compile)` at module level — and it is the only vendored module that
does. It is safe today only because `re` is never deployed (`deployFrameworks.gs`
excludes it for an unrelated reason: the suite resets it). Deploy `re`, or write a
module that registers a reducer at import time, and pickling those types breaks
silently in the next session. The fix, when it is needed, is the third instance of
the pattern above: record what the body registered and replay it on bind.

`atexit.register()` is a registration that does: `logging` gives it its
`shutdown()`. The callbacks are recorded in `GrailCanonicalExitCallbacks`
(`___noteExitCallback___:`) and registered again on bind
(`___replayExitCallbacksOf___:`), those of the modules the bound one imports
included, whether or not the session goes on to bind them.

**Class-attribute stores are the first registration that does this.** A body's
store on an already-canonical class (its own class after the class statement,
or another module's) goes to the session overlay by D3, and so it was lost on
bind as well. typing's `ByteString` alias forwards `_removal_version` onto
`collections.abc.ByteString`, and jinja2 ends `environment.py` with
`Environment.template_class = Template`. Both were missing in every session
that bound the deployed modules. `importlib >> ___recordBodyClassAttr___:name:value:`
now records such a store under the module whose body made it. The record is
committed in `GrailCanonicalBodyClassAttrs`, dropped when that body runs
again, and `___restoreAllBodyClassAttrs___` replays it at both acquisition
points. Replay happens once per session per module, and only into an empty
overlay slot. Only plain data is recorded (None, booleans, numbers, strings,
classes, tuples of those), and never abc's `_abc_*` cache stamps, because the
record commits with the deployment. The one other value recorded is an
instance of a class the same body defined whose attributes are, recursively,
such values, with lists, sets and dicts of them allowed among its attributes
(`importlib >> ___isReplayableBodyValue___:of:`). CPython's logging needs it:
its body ends `Logger.root = root` and `Logger.manager = Manager(Logger.root)`,
and without the record every session that bound the deployed module raised
from `getLogger()` (#3068). Such an instance commits with the deployment as
the same body's module globals already do, and one that reaches a lock, a
socket or another module's object is refused whole. Any other value stays
session-local, as before.

The mirror-image trap applies to module state: a **deployed** module's committed
globals hold whatever its body captured, so an early-bound name
(`from copyreg import dispatch_table`) freezes the deploy session's object while
the rest of the system moves on. For a native module the *module object* is no
longer part of the trap — each one has a single committed instance and keeps its
state per session (D8), so a committed `import builtins` is this session's
`builtins`. A mutable *value* out of a native module's state still is: that value
is rebuilt per session, so it must be reached through the module, never captured.
`sys.modules` and `copyreg.dispatch_table` are held class-side in `SessionTemps`
for exactly this reason, and `copy.py`/`pickle.py` read the table through
`copyreg`.

### 4.4 What a module is current against

"One execution of its body per source version" needs a precise *source*. A body
captures values out of what it imports — `from D import x`, but equally
`X = D.CONST * 2` or a class built on `D.Base` — so a module whose own file is
unchanged is still stale once anything it imported has changed. CPython never has
to ask, because a new process re-executes everything; here nothing re-executes
unless something decides it must.

So each cold build records what its body imported, in `GrailCanonicalModuleDeps`:
the module's **build generation** and, per dependency, the generation it had at
build time. A deployed module is reused only while its own source hash matches
**and** every recorded dependency is itself current and still has that generation
(`___isCurrentModule___:`); otherwise it is *deployed-stale* exactly as if its own
file had been edited. A change anywhere below therefore makes everything above it
stale, and so does a dependency rebuilt in another session since. Whichever
module is imported first checks the whole closure below it. A body that raises
records nothing.

The generation moves **only when a build was caused by a change**: a first
build, a new source hash, or a stale dependency. A re-run of a module that was
already current keeps it. The first version recomputed a Merkle hash of the
inputs on every build instead, and churned: inside an import cycle the inputs
depend on build order, so `deployFrameworks` loading `werkzeug.http` a second
time by name gave it a different value, and 46 of 156 freshly deployed modules
read as stale in every later session — each test session then cold-rebuilt the
framework closure and ran out of temporary memory.

That second load was a defect of its own, now fixed: the deploy scripts skip a
name an earlier name's closure already built. Nothing is committed during a
deploy, so a second `loadModuleFromPath:` re-executed the module into a *new*
instance, while whatever the first build had handed out kept the first alive — a
`BoundMethod` captured from `werkzeug.local` did — and after the commit five
`werkzeug` modules each had two committed instances, one of them not the
registry's. A deploy now commits exactly one instance per module.

Three more details keep the record from churning:

- a dependency that is **not tracked** — native, C extension, namespace package,
  or un-deployed (a test that forgets one in its own session to rebuild it) —
  is not evidence either way and is skipped;
- a dependency still **executing** when the module finishes (a circular import)
  is left out of the record, since its effective hash is not final yet;
- only imports made while the **body** runs are recorded. A function-level import
  runs through the import machinery on every call, so it checks itself.

Each source file is hashed at most once per session, however many dependents ask.
Measured on a deployed extent, in a fresh session: checking `flask`'s closure
hashes 149 files in 29 ms, and the whole warm `import flask` takes 29 ms and
modifies zero persistent objects.

A stale deployed module is rebuilt **into its committed instance**, as
`importlib.reload()` does, never into a new one. Every committed reference to it —
another deployed module's `import m`, an application object — is to that
instance, and a second instance was the split this replaces: new methods (the
class is recompiled in place, D2) over the old globals, while `sys.modules`
answered a different object. The body re-executes over the existing namespace, so
a name the new source no longer defines survives, again as `reload()` leaves it.
A rebuild that raises puts the old source hash back, so the next import retries
instead of binding the half-built instance.

`runModuleCoherenceTest.gs` drives all of it across commits: an edit to a leaf
module rebuilds the two modules above it, each into its committed instance, with
both kinds of capture updated, and the session after that binds warm with zero
persistent objects modified.

A package also **carries** its submodules. `registerModule:with:` binds each
submodule onto its package, as CPython's import machinery does, and a committed
package keeps those bindings, so in a fresh session `import pkg; pkg.mod` reaches
whatever `pkg.mod` was when the package was committed. Nothing imports it, so no
staleness check runs on it. The dependency record covers it only when the
package's own body imported it (issue #1223). So each session judges a package's
carried submodules where it acquires the package: at the warm bind, and after a
rebuild into the committed instance. It judges each one by the same generation test as
a dependency. A stale one is loaded through the ordinary path, parents first, which
rebuilds it in place and registers it. A current one stays bound and unimported,
and what it carries is judged in turn. A rebuild that fails is left for the import
that asks for the submodule, which raises; the package import succeeds, as it would in
CPython.

The difference from CPython that remains is the binding itself. A fresh CPython
process has no `pkg.mod` until something imports it, while a current carried
submodule here reads as though the import that bound it had run in this session.
Matching CPython exactly would need a check on every module attribute read.
`runCarriedSubmoduleTest.gs` drives it across commits.

---

## 5. Departures from the model, and why each exists

The model above is the target. Eight things depart from it. Each is here because
of a specific failure, and each is a place where a future simplification would
have to answer that failure.

### D1. There is a cold path (development)

Requiring a deploy before code can run at all is intolerable in development, so a
module with no committed artifact — or whose source hash no longer matches —
parses, compiles, and executes **in the current transaction, without
committing**. Edit, re-run, repeat; you commit when you decide to.

The cost is real and is §8.1: the cold path is the only part of `import` that
writes committed objects, and it therefore leaves the transaction dirty before
the user's first line.

### D2. A source edit reuses the class's identity (the hybrid)

Strictly, "one artifact per source version" would make an edited module a *new*
artifact with new classes, stranding every persisted instance on the old one.
Instead, a stale-hash rebuild **reuses the registered class object's identity**
and recompiles its methods in place, so persisted instances follow the edit.

That makes the rebuild a hybrid — the object is the previous body's, the code is
the new body's — and hybrids need reconciliation in both directions:

- an attribute or method the new body **dropped** is written by nobody and
  removed by nobody, so it survives the edit. `___grailResetClassNamespace___`
  and `___grailResetClassMethods___` clear the class's own namespace and its
  three wholly-derived method categories at the point in the rebuild
  corresponding to CPython handing the class statement a fresh namespace.
- an attribute the new body **added** used to need a new classInstVar slot, and
  a reused class cannot grow one (slots live on the metaclass; a metaclass is
  never modifiable). `___canonicalSlotsSatisfied___` detected this and declined
  the reuse, which re-minted — losing identity and stranding every persisted
  instance. **Retired 2026-09-15:** a class attribute now lives in the per-class
  `___dynInstVars___` holder and its accessor pair is protocol only, so the
  metaclass shape no longer depends on the class body and an added attribute
  reuses the identity like any other edit
  ([Class_Attribute_Single_Home.md](Class_Attribute_Single_Home.md)). The
  synthetic slots (`__module__`, `_fields`, `__annotations__`,
  `___annotatedFields___`) moved with it, so every generated class declares
  exactly one classInstVar and `___canonicalSlotsSatisfied___` is gone.

The **module instance** follows the same rule: a stale deployed module is
rebuilt into its committed instance rather than a new one (§4.4).

A rebuild into the committed instance has to write what a first build writes,
or a later session binds a module that is missing it. Until D7 made every
install a rebuild, four such gaps went unnoticed, because a rebuild only
followed a source edit:

- **a function's handle** — a rebuild of a *committed* module did not cache
  the `BoundMethod` its body read (`___mayCacheFunctionHandles___`), and
  nothing cached a 0-arg function's at all, so `f.attr = v` in the body went
  with the session (`typing.NamedTuple.__mro_entries__`);
- **a decorated def's base** — the chain read the slot the previous body's
  decorator had filled, and wrapped the old wrapper (`typing._tp_cache`);
- **a reused class's decorator stores** — the class was still canonical from
  the build before, so `@dataclass`'s stamps went to the session overlay (D3)
  and the protocol forwarders they need were not compiled on a committed class;
  the reuse now takes it out of the canonical set and marks it rebuilding
  until the end of its class statement (`___grailClassIsRebuilding___`);
- **an enum's members** — the body made new member objects; a rebuild now
  keeps the previous ones, by name (`Enum class >> ___grailKeepPreviousMember:named:in:`).

- **a class built by a call** — `collections.namedtuple`, whose class
  statement runs inside the function, and `type(name, bases, ns)`, which is
  also what a metaclass call and a metaclass that rewrites a class statement's
  bases (`typing.NamedTuple`, `TypedDict`) come down to. Nothing keyed it, so
  every rebuild minted a new class and stranded every stored instance (#1802).
  Such a call made while a module body runs now **claims** the next class
  creation (`importlib ___claimBuiltClass___:`, taken by `Class >>
  ___subclass___:...`), keyed `module.Name()` — the running module, the name
  the caller asked for, and a suffix that keeps it apart from a class
  statement's `module.Name` (`class Point(namedtuple('Point', 'x y'))` makes
  both). The reuse is a class statement's: same identity, fresh namespace, the
  build re-run onto it, marked rebuilding until the body ends. Only the first
  claim of a key in one body run reuses (a second `namedtuple('P', ...)` is a
  second class, as in CPython), only while the superclass and instVars still
  fit, and never a class something else is rebuilding. A built class does not
  join the canonical class set, so D3 does not apply to it, as before; a key
  the body stopped claiming is forgotten, not refused. A module deployed by a
  Grail that recorded no such key is matched through its committed instance's
  old globals instead (`___previousBuiltClass___:module:parent:`), so the first
  upgrade keeps the class as well. `importlib.reload` keeps them too: it runs
  the body as the initializing module, as a load does (#1974). Still new on
  every rebuild: a class statement inside a function other than namedtuple's.

- **a float or int subclass** — `class PF(float)`, `class PI(int)`, and an
  enum mixed with either (`class Size(float, Enum)`). Float and Integer are
  sealed, so `Class >> ___subclass___:` roots such a class at a storage class,
  `AbstractPyFloat` or `AbstractPyInt`. Both reuse tests — the class
  statement's and the built class's — compared the registered class's
  superclass with the parent the statement *named*, so the two never matched
  and every rebuild minted a new class, stranding stored instances and enum
  members (#1863). Both sides now ask `importlib ___subclassRootOf___:` where
  a parent's subclasses are rooted. Every other built-in base (`str`,
  `complex`, `bytes`, `tuple`, `frozenset`, ...) is rooted where it is named
  and always kept its class.

- **an enum built by the functional API** — `Enum('Color', 'RED GREEN')`,
  `IntEnum('Level', ...)`, `Enum('Rank', ..., type=int)`, a call on a mixin
  base. `Enum class >> ___grailFunctional:...` created its class with a bare
  `___subclass___:`, so every rebuild minted a new class and new members,
  stranding stored members (#1950). It now claims the creation as `type()`
  does, so the class is reused under the key `module.Name()`, and keeps the
  previous build's member objects by name as the class-syntax builder does
  (`___grailKeepPreviousMember:named:in:`). That includes a StrEnum's
  members, which are pointer-format (`AbstractPyStr`), and a `str` or `bytes`
  mixin's, which are byte-format and take the new member's contents (#1974).

- **a class Grail moved to another of its own modules**. Classes are keyed by
  module, so a database made before the move holds the class under the old
  module's key. Left alone, the new module would mint a second class and leave
  the stored instances on the first, and the old module could not be rebuilt at
  all: its source no longer defines the class, which is refused as a vanished
  one. `importlib ___movedClassSource___:` names the old module for each new one,
  and the first build of the new module takes each class over under its own key
  (`___adoptMovedClass___:name:`). `_types` is the one entry: `FunctionType`,
  `SimpleNamespace` and the other types Grail writes in Python were in `types`
  until December 2026. This is for Grail's own modules only. No `gemdb.schema`
  command moves an app's class from one module to another.

Details and the failure table are in the history log, §B.

### D3. Runtime class-attribute mutation is session-local

CPython lets you assign to a class at runtime (`Cls.x = v`, `setattr`,
`@dataclass`'s stamping). On a *shared, committed* class that write would dirty
the class for every user. So a store on a **canonical** class routes into a
session-local overlay (`GrailClassAttrOverlay`), consulted ahead of the committed
value by the four read paths, with `del Cls.x` removing the overlay entry and
letting the committed value show through again.

The boundary is temporal, as in §4: class-body and decorator stores run *before*
the class is registered canonically and therefore land on the class and commit
with it; stores after registration are runtime mutation and go to the overlay.

This is a deliberate departure from CPython (a mutation is not visible to other
sessions) and *not* a departure from the model — it is the model's second
sentence applied at class scope.

### D4. `__persistent__` opts module globals back into sharing

The invoice-number case from §3 needs a way to say "this global is shared and
committed". It is a declaration, not an inference:

```python
count = 0
registry = RcKeyValueDictionary.new()
__persistent__ = ['count', 'registry']
```

Listed names bind from a committed per-module store on import (the initializer
runs, the committed value wins), and rebinding one writes through at the
developer's own `gemstone.system.commit()`. Concurrency is explicitly the
developer's problem: a bare shared counter *will* produce write-write conflicts,
which is the signal to choose a conflict-tolerant value (an `RC*` collection, a
per-session key). Grail neither forces nor forbids `RC*`.

### D5. `__session_init__` rebuilds the session tier

Because the body does not re-run, a module that needs per-session resources gets
one hook, run once per session at every point a session *acquires* the module —
after a cold body run, after a warm bind, and after `reload()`. A `sys.modules`
cache hit does not re-run it.

### D6. `del sys.modules[m]` then re-import raises

Deleting the cache entry is a deliberate "give me fresh execution" request.
Handing back the committed artifact would silently run the caller's next lines
against state they just tried to discard, so the import raises with instructions
to use `importlib.reload()` instead. The guard applies only to that
within-session pattern; the session-boundary bind is silent, because it is the
feature. An entry the machinery itself unloads (D9) is not this pattern: the
session's hash-state verdict is dropped with it, so the next import is simply
cold rather than a "you deleted this" raise.

`atexit` is the one exception (`___isBuiltAgainWhenDeleted___:`): it is built
again for the session, as CPython builds it, and the deployed module is left
alone. It has no state of its own to discard, because its callbacks belong to
the session, so two instances share them.

The contract this buys is worth stating plainly: **within a session, Grail either
behaves as CPython does or raises with instructions. The only silent divergence
is at the session boundary.**

### D7. An install makes every deployment stale

An install may change Grail's runtime and codegen, so a module deployed under
the previous install may hold compiled code that no longer matches them. The
post-load bumps `GrailRuntimeGeneration`, and `___recordDepsOf___:` records,
with each module it builds, the generation it was built under.
`___isCurrentModule___:` answers false for a module built under another one, and
its next import rebuilds it **into its committed instance and classes**, as a
source edit does (D2). **An install is a runtime upgrade, and a runtime upgrade
implies a rebuild** — enforced rather than remembered.

Nothing is discarded, because an install keeps Grail's classes: Rowan patches the
loaded project in place, and the pre-load keeps Grail's dictionaries, session
methods and singletons. So a stored instance of an app's class, or of a stdlib
class such as `Decimal`, is still an instance of the class its module rebuilds,
and `except AppError` still catches a stored `AppError`.
`___canonicalGenerationCheck___` (memoised once per session) only stamps
`GrailCanonicalDeployGeneration`.

It used to discard every canonical registry, because `install.gs` recreated
Grail's classes with new identity and a deployed module's references to the old
ones were dead. That stranded every stored instance of a Python class on the
class its module had before the install
(`tests/scripts/run_grail_upgrade_test.sh` measures it).

Native modules (D8) keep their committed instances across installs for the same
reason: `import sys` in a deployed module binds that instance.

**The lazy first-touch bind enforces it too** (issue #1805). Committed code can
reach a module it never imported through `module class >> instance`: a deployed
Flask closure resolving contextvars' `_MISSING` while serving a request does.
That path, `___canonicalInstanceForModuleClass___:`, used to adopt the committed
instance as it stood, on the reasoning that "staleness is the next explicit
import's concern". That was harmless while only a source edit made a module
stale, but now every install does. So when `redeployModules.gs` was
skipped (`GRAIL_NO_REDEPLOY=1`) or failed for a module, code that reached it
lazily ran the previous install's compiled code against the new runtime, in
exactly the sessions that never imported it.

The lazy bind now judges the module the way an import does
(`___lazyBindIsStale___:`, through `___generationNowOf___:`). A stale one is
rebuilt **into its committed instance**, through the ordinary loader and parents
first (`___rebuildStaleLazyBind___:instance:`). When that rebuild fails, the bind
raises an ImportError that names the module and the failure. It never falls
back to the stale build.

It rebuilds rather than refusing because the lazy bind stands in for an import,
and an import of a stale module rebuilds it. A refusal would turn an install
whose redeploy was skipped into a failure at every first touch of a module the
new runtime builds perfectly well. The rebuild costs what any import of a stale
module costs: it writes in the session's transaction (§8.1), so a
`with gemdb.transaction():` after it refuses, and a commit publishes it. The way
to pay neither cost is the redeploy `install.sh` runs. A module whose source
file is gone, but that is otherwise current, is still adopted as it stands.
`runLazyBindStaleTest.gs` drives all of this across commits.

### D8. Native (`.gs`) modules: one committed instance, session state

`sys`, `os`, `builtins`, `socket`, `time`, `gemstone`, … are Smalltalk classes
installed and committed by `install.sh`. They never go through
`loadModuleFromPath:`, so they are never canonical-bound. Importing one is a pure
read — measured: **0 persistent objects modified**.

Their instances used to be minted fresh in every session, and that made a seam.
A deployed `.py` module that did `import builtins` committed the *deploy
session's* instance in its globals, so every later session had two `builtins`:
the one `sys.modules` answered and the one the deployed module held.
`mock.patch('builtins.open')` patched the first, the deployed `codecs` called the
second, and `codecs.open` recursed (`test_codecs`, only after `run_tests.sh` had
deployed). `sys.modules` and `copyreg.dispatch_table` had each been patched for
this one at a time (history log, §H.2).

Now every native module subclasses `NativeModule`
([NativeModule.gs](../src/smalltalk/Python/NativeModule.gs)):

- **Identity.** `install.sh` creates one instance per class and commits it, and
  `instance` answers it in every session, so a committed reference and
  `sys.modules` agree.
- **State.** The instance holds nothing in the repository. Its dynamic instVars
  and dictionary entries — the two homes a module global can have; the third,
  class methods, is install-stable — are redirected to `SessionTemps`, keyed by
  class. A setattr, a `mock.patch`, `__spec__`, a submodule binding and the
  `BoundMethod` a lazy read caches never touch a committed object, which keeps
  the pure-read property above and keeps concurrent sessions from conflicting.
  Keying by class also means an instance committed before this rule reads the
  same state.
- **Enforcement.** The committed instance is invariant, so a write path the
  redirection misses raises at once instead of silently dirtying the repository.

`initialize` still runs once per session and writes only session state.
`EmbeddedExtensionModule` (C extensions) is not a `NativeModule`: it is loaded per
session and keeps its state in C.

**A monkey-patch is session state too.** Assigning over a *method-backed* name
has to reach call sites that are plain Smalltalk sends: a bare `open(...)`
compiles to a direct send to `builtins`, and `self.m()` to a send on the
receiver's class. So a patch installs methods — `builtins` forwarders, or a
self-send dispatcher — and those used to be compiled **persistently**, writing
the class's method and category dictionaries (3–5 persistent objects per patch,
measured), plus the `BoundMethod` pin class variables. A session that then
committed kept them, and the next session's `len('abc')` called a forwarder whose
override slot was empty: `'UndefinedObject' object is not callable`.

They are now **transient session methods**
(`Behavior >> ___compileSessionMethod:category:scope:environmentId:`), installed
through `GsPackagePolicy >> updateMethodLookupCacheForSelector:method:in:environmentId:`
— the kernel's own `compileTransientMethod:dictionaries:environmentId:` refuses
every environment-1 method, and cannot be patched as a session method because it
is protected. A patch writes nothing, no other session sees it or pays for it,
and two patching sessions cannot conflict. The selector pins moved to a
per-session holder the same way. `runSessionPatchTest.gs` guards it.

**A committed override is data, not a patch.** `g.word = f` followed by a commit
of `g` must keep `g.greet()` — `self.word()` — reaching `f` in every later
session, and a session-only dispatcher does not: measured before the fix, a later
session's `g.word()` answered `f` while `g.greet()` ran the original. The same
holds for a class-body store over a method in a deployed module, whose body never
re-runs. So the *names* are recorded persistently
(`object class >> ___grailCommittedSelfSendOverrides___`, a reduced-conflict
class → names record) and each session installs the recorded dispatchers once,
from importlib's per-session generation check and from its first native-module
singleton (`___grailInstallRecordedSelfSendOverrides___`). The dispatchers stay
session methods; only the record is committed. A generation bump wipes it with
the other registries.

**The store notes a pair; the commit writes it (#1466).** Writing the record
at the store made a patch of a throwaway local dirty the session (`needsCommit`
true) for an entry nobody asked to keep. The store now notes the pair in
session state, and `GrailCommitCoordinator` writes it as part of the session's
next commit. The kernel's `System class >> _commit:` hands every commit —
`System commit`, `commitTransaction`, a GCI or topaz commit, gemdb — to
`System _commitCoordinator` (session state) when one is set, so the record
travels with whichever commit the session makes, and a session that never
commits writes nothing. The coordinator is installed by a session's first note
and only into an empty slot; under someone else's coordinator the record is
written at the store, as before. The remaining over-approximation: a session
that patches a throwaway instance and later commits something else still
records the pair — since #1465 that costs a dispatcher in later sessions and
nothing in behaviour.

A class carrying session methods also changes what the kernel can do to it:
`removeSelector:environmentId:` looks the selector up in the (protected)
transient dictionary first and fails for **every** selector. Grail records what it
installs and removes through `Behavior >> ___removeSelector:environmentId:`, which
drops the class's transient dictionaries in protected mode
(`GsPackagePolicy >> sessionMethodRemoveAllMethodsFor:`), removes the selector and
reinstalls the rest; a class rebuild forgets its patches outright.

Two fast paths come with it, both reading a value as a literal association
compiled into a session method rather than probing:

- **patched native-module names.** A native module has one instance and Python
  cannot store on its class, so its instance attribute is the only possible
  override. Its dispatchers and `builtins`' forwarders read the override from a
  per-(class, name) holder that `NativeModule >> dynamicInstVarAt:put:` keeps
  current, so a re-patch or an unpatch recompiles nothing. An ordinary class
  keeps the full probe — an instance attribute on one object must not reach its
  siblings — and in the patching session a *sibling* of a patched instance pays
  it on every self-send (measured about 1.8 µs).
- **native-module state.** The first access in a session installs a session
  method answering the state dictionary as a literal, so native attribute loads
  are back to their cost before the state moved into `SessionTemps` (1.2–1.4 µs
  against 1.8–1.9 µs; 1.2–1.3 µs before).

### D9. An abort unloads what it rolled back

CPython's `sys.modules` is authoritative: nothing outside the process can
invalidate an entry. Here the module's *class* is repository state — a cold
import writes the generated class, its `PythonModules` registration, its
canonical-registry entry and its source hash, all in the running transaction —
while `sys.modules` is session state that an abort does not touch. So an abort
(`gemdb.abort()`, `gemdb.refresh()`, or a transaction block abandoned by an
exception) leaves the two disagreeing: the repository has never heard of the
module, and the session goes on serving it from cache.

That disagreement was silent, and it committed. The next `import` was an
ordinary cache hit, and instances built on it went into the repository carrying
a class **nothing named** — the class rides in by reachability from the
instance, the name a later import needs does not. The next session's import
rebuilt a *different* class, and the committed instances answered `isinstance()`
False against it while continuing to work against their old one.

So a registry hit is not authority, it is a cache, and it is validated on every
read: `lookupModule:` probes `PythonModules` for the key the class was filed
under and compares identity (a *replaced* binding is as stale as a missing one).
A hit the repository no longer names is unloaded — through `removeModule:`, so
the module's submodules and session-local caches, built by the same rolled-back
import, go with it — and reported as a **miss**. The next statement re-imports
cold, rebuilding class, registration and hash together in the transaction that
is running now.

What the session remembers is provenance, not liveness: `___moduleClassKeys___`
records the `PythonModules` key each module class was filed under *at
registration*, and that fact cannot go stale. Modules with no entry are never
second-guessed — the native `.gs` builtins (D8), backend C-extension stand-ins,
and any object assigned straight into `sys.modules`, which is the substitution
D6's own message recommends.

**The rule: session state may cache repository state, never outlive it.** That
is also why this is a check on the read path rather than bookkeeping at `abort`
or at `commit`. The deciding state is a binding GemStone's rollback already
maintains, so nothing has to notice the abort, and there is no invariant
spanning the two tiers to keep in step. An earlier attempt did the repair at the
commit boundary and needed a second correction for the generation stamp — the
first sign that the tiers were being kept in step by hand.

Residual, and deliberate: a reference held *directly* across the abort — a name
an earlier `import` already bound, or a module object in a variable — is not
re-checked, so using it and committing still persists instances of an unnamed
class. Re-import is what re-checks. That is ordinary GemStone (an object created
in an aborted transaction is still yours to commit), and the practical rule
that keeps it from mattering is to do the import inside the transaction that
commits it.

---

### D10. A deployed module name stands for one source file

The import cache is persistent and shared by every program a user runs, so a
dotted name means one module across all of them, not one per process as in
CPython. Two programs that each have their own `models.py` used to take turns
rebuilding ONE set of classes in place. This was measured: app B importing its
own `models` reused app A's `User` (same `id`), and app A's committed user then
answered app B's `hello()` without app A changing anything.

So an import that finds a **different file with different source** under a
**deployed** name raises `ImportError` before building anything
(`importlib class >> ___refuseForeignSourcePath___:for:`). The deployed file is
the committed module's `__spec__.origin`. Paths are compared after `realpath`
on the gem's host, so symlinks, `/tmp` against `/private/tmp`, and relative
`sys.path` entries are not differences. What is *not* refused:

- an edit at the same path: rebuilt in place, as always;
- the same source at another path, such as another checkout or another host.
  It is the same module, so it binds or rebuilds as usual;
- a module stale only because a dependency changed (its own hash is unchanged);
- `__main__` outside a named namespace, which is never deployed (#851). In
  one it is deployed, and a different top file is refused like any module (D11).

No hostname is recorded. A client session's gem may run on any host, and the
same application installed at the same path on several application servers is
the normal deployment. A recorded file that does not exist where this gem
runs is therefore never read as "moved"; it compares as written.

The two ways past the refusal are commands, in `gemdb.modules`:

- `relocate(name)`: the module moved and is the same module. It lifts the
  refusal for the next import of `name` in this session, which rebuilds it in
  place (classes keep their identity, stored instances keep working) and
  records the new file at commit. The allowance is consumed by that import,
  so the old file is foreign afterwards. An import that finds the SAME source
  at the new file is never refused, so relocate also makes it rebuild in place
  instead of warm-binding the committed instance, which would keep naming the
  old file; it keeps its generation, so its dependents stay current.
- `forget(name)`: a different module that shares the name. It un-deploys
  `name` and its submodules so the next import builds afresh. Like
  `gemdb.schema.drop_class`, it refuses while any instance of their classes
  (or subclasses) exists, needs a clean transaction, and commits itself.

`del models` is not an override: it unbinds a name, and the cache entry it
does not touch is `sys.modules['models']`, whose deletion D6 already makes a
raise. Giving each application its own namespace (`gemdb.use_namespace(name)`, D11)
is the general answer to two applications sharing a module name; this rule is
what keeps the default namespace safe, and each named one.
Test: `tests/scripts/runModulePathTest.gs` (`module-source-path`).

### D11. A named namespace holds a program's modules, and its `__main__` is persistent

`gemdb.use_namespace(name)` (or `./grail --namespace NAME`, or
`GEMDB_NAMESPACE`) gives a program its own copy of every name-keyed registry,
its own module-class dictionary, and a canonical `__main__`
([App_Namespaces_Design.md](App_Namespaces_Design.md), which calls it an *app
namespace*). In a top file, `use_namespace` has to be the first statement
after a docstring and imports: the file then restarts in the namespace, since
its `__main__` was built before the call ran. Elsewhere in a top file the call
is refused. Two departures follow, both only inside a named namespace:

- **Where a module goes is decided by its file, not its name.** Grail's own
  sources (`src/python/`: the stdlib, vendored frameworks, `gemdb`) are deployed
  once in the shared base. Everything else, a venv's packages included, is
  deployed in the namespace. So two namespaces can each deploy their own
  `models`, and D10 refuses a foreign file *within* a namespace rather than
  across all of them.
- **`__main__` is a canonical module, and its globals are persistent.** This
  is the departure from #851, which keeps `__main__` session-local, and
  outside a named namespace it still is. In one the top file runs every time, but over
  its committed instance: each run starts with the globals of the last
  commit, an assignment is a write, a failed commit keeps the session's
  changes, and an abort reloads the committed values. The top file's classes
  keep their identity across runs and edits.

  #851's first objection was "the session is dirty before the first line".
  The answer is that **an unchanged re-run writes nothing**:
  - the committed class is reused, so nothing is parsed or compiled, and the
    class statements' probes hit;
  - `module >> dynamicInstVarAt:put:` skips a store of the object a global
    already holds, or of an equal `str`, `int` or tuple of them;
  - a module's PEP 649 `__annotate__` closure is kept when it is the same
    compiled block (`module >> ___storeAnnotate___:`).

  `gemdb.root` in a named namespace is a view of these globals.

`gemdb.admin.namespaces()` lists them. `gemdb.admin.drop_namespace(name)` removes one
with everything deployed in it. It refuses, like `forget`, while instances of
its classes remain. Tests: `tests/scripts/runAppNamespaceTest.gs`
(`app-namespaces`) and `runAppMainTest.gs` (`app-main`).

### D12. `__transient__` keeps named module globals per session

The mirror of D4. Where a module's globals are persistent (a named namespace's top file,
a deployed module), `__transient__ = ["conn", "line"]` names the ones that are
session state. They are:
- never committed;
- left alone by an abort;
- unbound in each new session, so the module's own assignment rebinds them
  (the connection reopened, the loop variable reset).

The names have to be a literal list or tuple of strings in the module body,
known when the class is built. That module's class, and only it, gets
overrides of the three dynamic-instVar accessors, with the names inlined and
the values kept in SessionTemps. A module that declares nothing pays nothing.
The declaration is itself transient, so it is not a write either. The
class-scope `__transient__` (App_Namespaces_Design.md §6.3, and §8.2 below)
covers instance attributes and class attributes.

### D13. A module-level `Final` initializes once

`app: Final = Flask(__name__)` re-executes on every run of a top file. In
persistent globals the new binding is a write, and several sessions starting
the app would conflict on it. So a module-level `name: Final = v` (also
`Final[T]`, `typing.Final`) that finds `name` already bound in a **committed**
module instance keeps the committed value and **does not evaluate `v`**:
Clojure's `defonce`.

Where the globals start empty, as in every CPython run, a first run or a
session-local `__main__`, the statement runs as written. So the only
observable departure is a skipped initializer on a re-run, which is the
point. A type checker already enforces `Final` as single assignment, so no
correct program depends on the re-evaluation.

`AnnAssignAst` wraps the store in `(self ___finalIsBound___: #name) ifFalse:
[...]`. Module-scope annotated stores never take the IR path.

### D14. A change to one of Grail's own modules is the session's

D3 for module globals. Grail's own modules (everything under
`grailDir/src/python/`: the stdlib, gemdb, durable and the vendored
frameworks) are committed once and bound by every session. A program that
patches one, as tests and mocks do, used to change it for every later
session of that user as soon as anything committed. On 2026-10-04 a stress
script's `durable._registry = lambda: ...` was committed into `durable` that
way, and every later gem of the user ran with it. `csv.field_size_limit(n)`
and `gc.disable()` were committed too, because a function's `global` store
writes the same storage.

So a store to such a module's globals is session-local unless the module's
own body is running. That covers `m.x = v`, `setattr`, `del m.x`,
`m.__dict__[k] = v` and a `global` store in one of its functions. The
boundary is §4's: the body, and anything it calls, builds the module and
commits with it; anything later is the session's. The importer's own stores
(`__spec__`, `__file__` and the rest, and the binding of a submodule on its
parent package) also count as building, even on a committed instance being
rebuilt.

- **Where:** `SessionTemps #GrailSessionModuleGlobals`, keyed by the module
  instance, holds the session's values and the names it deleted. Stores
  reach it through `module >> dynamicInstVarAt:put:`, which every global
  store and the kernel's `removeDynamicInstVar:` go through; the decision is
  `___globalStoreIsSessionLocal___`. Reads see it through `dynamicInstVarAt:`
  and `dynamicInstanceVariables` overrides that
  `module class >> ___installSessionGlobalReaders___` installs on the
  module's class as transient session methods, on the first such store. They
  are never committed and other sessions never see them.
- **Cost:** none for a module the session has not changed, whose reads stay
  the primitive. That is deliberate. A first version overrode the readers on
  `module` for every module. A global read then cost about the same (0.87 s
  against 0.86 s for a loop of reads), but the RecursionError conversion runs
  in a reserve of about 343 frames, and
  `BaseExceptionTestCase>>test_recursion_raises_recursion_error` failed or
  passed with the size of that override's frame. A changed module pays one
  send per global read.
- **Lifetime:** never committed, kept across an abort (like D3's overlay),
  gone in a new session. When the module's body runs again (a rebuild, or
  `importlib.reload`), the session's values are dropped and the re-run's
  stores go to the module, as they did before this change. So a reload
  forgets an attribute only the session had set, where CPython keeps it.
- **Not covered:** a user's own modules keep persistent globals, and so does
  an app's `__main__` (D11). A `__dunder__` kept in the module's dictionary
  rather than in a global (`__name__`, `__doc__`) is still written to the
  module. Mutating a *value* the module holds (appending to a module-level
  list) changes that committed object, as before, unless the value's class
  names the attribute in `__session_local__` (D15), as logging's do.
- **Test:** `tests/scripts/run_module_globals_test.sh` (`module-globals`).

### D15. `__session_local__` keeps named instance attributes per session

D14 keeps a *rebinding* of a Grail module's global per session, but not a
change to a *value* the module holds. `logging.getLogger().setLevel(...)`, an
implicit `basicConfig()` from the first `logging.warning()`, and the logger
cache each changed a committed logger. The next commit of anything at all then
configured logging for every later session of the user (#3495). Two sessions
that both logged could even conflict on a commit neither meant to make.
Configuring logging configures one run, not the database. A per-session copy
of the root logger would not be enough either: other modules' bodies commit
references to the loggers they make (`asyncio.log.logger`), and each has to
see its session's configuration.

So a class names the instance attributes whose changes belong to the session
once the module is built:

```python
class Logger(Filterer):
    __session_local__ = ('level', 'handlers', 'propagate', 'disabled', 'parent')
```

The rule follows §4's boundary, as D14 does:

- **Store.** A store goes to the object itself in two cases. One is while the
  object is not in the repository: only this session can reach it, and a
  commit should carry what it holds. The other is while a module body other
  than `__main__` runs, since what a body builds commits with the module.
  Either kind of store drops any value this session had for the name. Every
  other store is the session's, and nothing is written to the object.
- **Read.** The session's value if it has one, else the object's.
- **Copy before mutate.** A plain `list`, `dict` or `set` read from a
  committed object outside a module body is copied into the session first, so
  `logger.handlers.append(h)` changes this session's copy and is not a write.
  Later reads in the session answer that same copy.
- **A body's changes are the object's.** A module body sees the object's
  containers, not the session's copies. When a body starts with none already
  running, every list, dict or set the session holds for a committed object's
  container is set aside, with a snapshot of the object's. That covers both a
  copy and one the session stored. The body then mutates the object's
  container, which commits with the module. When the last body ends, each is
  put back, and what the body did to the object's container since the
  snapshot is done to it too:
  - a list's added and removed elements, by identity;
  - a dict's added, changed and removed keys;
  - a set's added and removed elements.

  So the session sees the body's work and keeps its own. A body that replaced
  or deleted the attribute made the object's value the session's too, and the
  session's container is dropped. Without this, a library imported cold after
  the session used logging registered its `logger = getLogger(__name__)` only
  in the session's copy of the Manager's `loggerDict`. The module committed a
  logger the committed Manager did not hold, and a later session's
  `getLogger(name)` made a second one.
- **Delete.** Outside a body, a delete records a per-session marker: the name
  reads as unbound in this session and keeps its value for every other.

The session's values are never committed, are kept across an abort and are
gone in a new session. So a logging call writes nothing, two sessions that
configure logging differently do not conflict, and each sees its own
configuration.

- **Where:** `SessionTemps #GrailSessionLocalAttrs`, an identity dictionary
  from the object to its name → value entries. Only a committed object ever
  gets an entry, so the registry never keeps alive an object the session made
  and dropped. `SessionTemps #GrailSessionLocalBases` maps each list, dict or
  set the session holds to {object, name, the object's container, snapshot}
  (`___sessionLocalRegister___:name:base:`). `importlib class >>
  ___sessionLocalBuildBegins___` and `___sessionLocalBuildEnds___` read it when
  the first body starts and the last one ends
  (`___pushInitializingModule___:`, `___popInitializingModule___`), and
  `object >> ___sessionLocalStoredAt___:` reads the object's own container past
  every override, by performing the kernel's `dynamicInstVarAt:`.
- **How:** the declaration is a literal tuple, list or str in the class body,
  read as class-scope `__transient__` is (§8.2, App_Namespaces_Design.md
  §6.3), and it uses the same machinery. `___grailInstallTransientAttrs___`
  records the names class-side and compiles the class's env-0 overrides of the
  five dynamic-instVar accessors (`___grailCompileRoutedAttrAccessors___`).
  The overrides carry the names as a literal, unioned along the chain. A
  subclass that declares nothing inherits the overrides, and one that declares
  more compiles its own. The slot installer keeps the names out of the indexed
  layout and the index table. The generic load (`___pyAttrLoad___`) is
  untouched, since its frame width is load-bearing.
- **No new storage:** a bundled stdlib class keeps every instance attribute
  in a dynamic instVar (`___bundledRuntimeSource___:`), and that is what the
  overrides read and write through `super`. So the declaration adds no instVar
  and moves no value, and an instance committed before its class declared the
  name reads what it held.
- **Cost:** a class that declares nothing pays nothing. A routed access to an
  object not in the repository costs one literal-array test before the
  primitive. On a committed object it adds a SessionTemps lookup and an
  identity-dictionary probe. Measured on 2026-12-29 (an A/B of logging's
  `isEnabledFor` shape on one install, Darwin arm64): a routed read of a
  committed object costs about 125 ns more, and about 250 ns once the
  session holds a value for that object. An object not in the repository
  shows no measurable difference. A filtered `debug()` on the committed root
  logger costs about 3.6 µs, of which about 0.5 µs is this.
- **Refused:** a name in both `__slots__` and `__session_local__` raises
  `ValueError`, as one in `__slots__` and `__transient__` does. So does a
  subclass's `__slots__` name its base declares, and a name in both
  `__session_local__` and `__transient__`.
- **Not covered:**
  - A reference a module body took to a committed list (`hs =
    logger.handlers`) is not the session's copy, which a runtime read answers.
  - A session that aborts after a body changed one of its containers keeps the
    body's change in its own copy, though the abort undid it in the object's.
  - A container of any other type (a `list` subclass, a `deque`) is shared as
    it is.
  - The names are instance attributes. A class attribute is D3's.
  - On a database first built by an older Grail, a user subclass whose own
    body assigns one of the names, such as `self.formatter = f` in a `Handler`
    subclass, holds it at an inferred slot position. It keeps that position
    and behaves as before the declaration, because the overrides never read a
    position (`___grailSessionRoutedAttrNames___`). The same class built fresh
    routes the name.
- **Inherited names are routed twice.** A name declared on a base, read
  through a subclass's own overrides, passes the base's on the way to
  `super`. That is harmless: the base's override takes the copy, and the
  subclass's answers that same one (`___sessionLocalStoredValue___:at:`).
- **Test:** `tests/scripts/runSessionLocalAttrsTest.gs` (`session-local-attrs`).
  The committed logger in `tests/upgrade/upgrade_app.py` covers an upgrade.

## 6. Lifecycle

### 6.1 A module

A module is in exactly one of these states, per repository and per session:

| State | Test | What the next `import` does |
|---|---|---|
| **unknown** | no `GrailCanonicalModules` entry | cold: parse, compile, run body, register in-transaction |
| **session-built** | entry present, `isCommitted` false | cold again in a new session (the entry died with the transaction) |
| **deployed** | entry present and `isCommitted`, source hash matches, every recorded dependency unchanged (§4.4) | **bind**: register in `sys.modules`, adopt as singleton, restore metaclasses, run `__session_init__`. The body does not run |
| **deployed-stale** | entry committed; source hash differs, or a recorded dependency changed | cold rebuild **into the committed instance**, reusing class identities where the shape allows (D2, §4.4) |
| **cached** | present in this session's `sys.modules` | nothing — a dict hit, as in CPython |
| **evicted** | loaded this session, then removed from `sys.modules` | raises (D6) |

The cold path, in order ([importlib.gs](../src/smalltalk/Python/importlib.gs)
`loadModuleFromPath:name:`):

1. hash the source; compare with the committed per-module hash, then check the
   recorded dependencies (§4.4); stamp this session's verdict `#stale` (a body
   run is always fully cold).
2. parse; expand `from X import *`; `___buildModuleClass:name:` — `module
   subclass: <name> … inDictionary: PythonModules`, which **re-parents an
   existing class** rather than minting a rival, then compiles stub methods for
   every top-level `def`.
3. record the source hash (in-transaction).
4. take the committed instance when the module is deployed, else create one
   (§4.4); adopt it as the class's session singleton *before*
   running the body (so self-referential module code cannot mint a second one),
   set `__name__` / `__package__` / `__file__` / `__loader__`.
5. register in `sys.modules` **before** executing, so circular imports resolve.
   A body that raises unloads the module and re-signals, so a half-built
   instance is never left cached.
6. run the body. Each module-scope `class` statement goes through
   `___canonicalSubclassOf:` (mint or identity-reuse) and ends with
   `___canonicalClassRegister___` recording the final post-decorator object.
7. `___syncPersistentState___` (D4), then `___runSessionInit___` (D5), then
   record what the body imported (`___recordDepsOf___:srcHash:names:`).
8. record the instance in `GrailCanonicalModules` — in-transaction. A later
   commit makes it a deployment.

The warm path is steps 1 and then: bind the committed instance, adopt, register,
restore the class-side records the body would have written
(`___restoreCanonicalMetaclasses___`, `___restoreCanonicalClassStructure___` —
§4.3), `___runSessionInit___`. **Zero compiles.**

`reload()` is the explicit cold path: force the verdict stale, rebuild in place
on the same instance (identity preserved, as CPython does), update the hash and
registry entry, re-run `__session_init__`.

### 6.2 A class

1. **Minted** by `___subclass___` — anonymous (`inDictionary: nil`). Its only
   references are the module global the class statement binds and the canonical
   registry entry.
2. **Populated** by the class body: methods compile into it; attribute defaults
   become entries in the per-class holder behind getter/setter pairs;
   `__slots__` become positions in the instance's indexed part, recorded in
   the class's `___pySlotLayout___`
   ([Instance_Attribute_Indexed_Slots.md](Instance_Attribute_Indexed_Slots.md)).
3. **Wired**: the metaclass hook (`___pyClassDefined___:`) runs, then decorators
   — which may return a wrapper instead of the class.
4. **Registered**: `___canonicalClassRegister___` records the final object and
   adds the class to `GrailCanonicalClassSet`. *This is the moment the
   definitional window closes* (D3).
5. **Committed** — or not — with its module, by reachability, at the developer's
   or the deploy's commit.
6. **Bound** in later sessions: reached through the module instance's globals; no
   class statement runs.
7. **Refreshed** on a stale rebuild (D2), or **re-minted** if its shape changed
   — which, since class attributes moved into the holder and slots into the
   indexed part, means a changed base; not an added or dropped attribute, and
   not a changed `__slots__` declaration either.

### 6.3 What a commit carries

Everything reachable from what you commit. Committing an *instance* commits its
class, its method dictionaries, its metaclass records, and — because the module
instance holds the module's globals — potentially the module's whole graph. That
is why:

- the session tier must be storable *outside* the module instance
  (`SessionDict`), or a deploy sweeps a dead socket into the repository;
- `gemstone.deploy_check(module)` exists: an on-demand pre-commit audit that
  walks what committing the module would write (new objects, and committed ones
  this transaction wrote) and names the session-bound values a commit would
  sweep in (open handles, `Semaphore`, raw `CPointer`/`CByteArray`,
  unrecompilable `SrePattern`, `SreMatch`, `WeakReference`), each by its Python
  path from the module. It is an audit, not a write barrier.

---

## 7. The registries — and why the class cache is nearly redundant

Five committed structures, all in `UserGlobals`, all reduced-conflict types, all
discarded together by the generation guard (D7):

| Registry | Key → value | Question it answers | Reachable another way? |
|---|---|---|---|
| `GrailCanonicalModules` | dotted name → module instance | what do I bind? | no — this is the artifact |
| `GrailCanonicalModuleHashes` | dotted name → source `sha1Sum` | is the artifact current? | no |
| `GrailCanonicalClasses` | `module.classname` → final class object | which class object does this class statement reuse? | **yes — the module instance's globals** |
| `GrailCanonicalClassSet` | set of class objects | is this class past its definitional window? | it is a *predicate on a class*, not a lookup |
| `GrailCanonicalMetaclasses` | module → (class → metaclass) | what was `metaclass=`? | no — but it is *per-class data with no home on the class* |

**So: is a separate class cache needed? Almost entirely not.** Registration
happens only for `isModuleScopeClassDef` class statements, keyed by the module's
dotted name and the class's simple name, and stores the same post-decorator
object the module global holds. Every key therefore corresponds to a binding in
the committed module instance's own globals — a class *is* always reached via its
module. And the lookup that needs it, `___canonicalSubclassOf:`'s identity reuse,
runs while the *previous* artifact is still registered, so it could read that
instance's globals instead of a parallel map.

Two caveats keep this from being a pure identity. A body that rebinds or deletes
the name after its class statement (`C = wrapper`, `del C`) leaves the registry
holding a class the globals no longer name — the registry is a record of what the
statement *built*, the global of what the module *exports*. And nested classes
(`Outer.Inner`) are not registered at all: only `isModuleScopeClassDef`
statements are, so the registry is a subset of the module's globals, never a
superset.

The two things the class-side registries do that the module cannot are not
lookups at all:

- **the canonical *set*** answers a per-class boolean ("has this class been
  registered yet?") that decides whether a store is definitional or runtime. It
  wants to be a **marker on the class**, not a shared bag — an O(1) local test
  instead of a committed structure every cold import mutates.
- **the metaclass map** exists because a Smalltalk `Class` cannot hold dynamic
  instVars, so `class C(metaclass=M)` has nowhere on `C` to record `M`. Grail
  already gives classes real classInstVar slots for class attributes; **one
  reserved slot** would hold this and delete the registry, the string-keyed join
  in `___restoreCanonicalMetaclasses___`, and a whole class of
  registries-out-of-step bugs.

What the redundancy costs today: five structures to keep in sync, five to wipe on
a generation change, four for a test's `ensure:` block to save and restore, a
`module.classname` string join on every class statement, and the possibility of a
class-registry entry whose module instance is gone. The phase ordering explains
it — the class registry landed in phase 1, the module registry in phase 5, and
by then the class registry was load-bearing — but nothing defends it now.

**Proposed simplification (not implemented):** one committed record per module —
`{instance, sourceHash}` — plus a canonical marker and a metaclass slot on the
class. That is two registries collapsed into one and two moved onto the objects
they describe.

**A related suspicion, worth confirming before it is relied on:**
`___canonicalClassProbe___` may now be unreachable-by-construction. It only
returns a class when this session's verdict for the enclosing module is
`#match`, and every path that runs a module body stamps `#stale` first
(`loadModuleFromPath:` and `reload:` both do); the only path that sets `#match`
is the warm bind, which returns without running a body. If that is airtight, the
probe and its per-class-statement emit can go. It should be settled with an
instrumented run rather than by reading, since the emit is in generated code.

---

## 8. Remaining issues

### 8.1 A cold import dirties the transaction, and the residue is the message

Measured on a fresh 3.7.5 session, counting distinct committed objects via
`System _numPersistentObjsModified`: importing a **deployed** module modifies
**0**, as does any native `.gs` module. Cold-loading an **undeployed** `.py`
module modifies 6 objects for a small fixture and 54 for a larger one.

Which modules are committed is largely a property of the *extent*, not of the
install. `install.sh` commits Grail's Smalltalk runtime and, as its last steps,
deploys **gemdb** (`scripts/deployGemdb.gs`) and **unicodedata**
(`scripts/deployUnicodedata.gs`) — so a freshly installed extent binds gemdb and
its two submodules, and unicodedata with `_ucd`, its two table modules and
`bisect`, and every *other* `.py` import is cold. gemdb is deployed because it
is the module whose own entry check reports the dirt: measured on gs40, a fresh
session's `import gemdb` modified **14** objects undeployed and **0** deployed.
unicodedata is deployed for its CACHE rather than its code: the deploy session
builds both Unicode databases, so the module global `_ucd._databases` is
committed already filled, and a fresh session's first `normalize` goes from
~550 ms (plus ~420 ms for the 3.2.0 database) and 22 written objects to ~4 ms
and none (#1508). Both deploys run after `install.gs`, since the generation
bump (D7) would otherwise discard them. A commit
is what changes that — a preload run, or a developer's own — and it carries its
transitive closure with it: `deployFrameworks.gs` names 16 modules and commits
**147**, because
flask/werkzeug/jinja2/twilio pull that much of the vendored stdlib in with them
(which is why `operator` is warm on a test machine). So the cold path is where
your *own* code lives during the edit loop, and on an undeployed extent it is
where everything lives — which is precisely the session in which an unexpected
`PendingChangesError` is most confusing.

The writer is not `import` but *compiling*: `module subclass: … inDictionary:
PythonModules` adds to (or re-parents inside) a committed `SymbolDictionary`, and
a class that already exists there is recompiled in place. Those writes buy
nothing at runtime — abort right after a cold import and the module still works —
but they make `System needsCommit` true before the user's first statement, which
is exactly what [gemdb](GemDB_Module.md)'s transaction-entry check exists to
refuse.

**Considered and rejected, 2026-08-25.** The fix on the table was: compile an
uncommitted module into a **session-local** dictionary inserted into the compile
symbol list (Grail already does this for per-eval module scopes and for env-1
session methods), and promote the class into `PythonModules` only at deploy. That
buys a true "import modifies no committed object" invariant, and it costs the
explicit deploy verb — a developer's own commit would no longer make a
cold-imported module findable by name in the next session. §4.2 went the other
way, so the price is one this document is no longer willing to pay.

Under the chosen model the writes are not a defect to engineer away. Compiling a
module *into* `PythonModules` is the module becoming part of the database, and
the developer's commit is the decision to keep it; a session that wants neither
aborts, and D9 makes that abort mean what it says. What is left is a **message**
problem rather than a model problem: `with gemdb.transaction():` after a cold
import raises `PendingChangesError` describing writes the user did not make, and
the refusal does not mention imports. Two things fix that, and neither touches
the model — say "an import wrote this" in the refusal, and document the rule
(import inside the transaction that commits it) where a GemDB user will meet it.
The second is done; see [GemDB](GemDB_Module.md).

### 8.2 Mutable class-body values are shared by accident

`_cache = {}` in a class body is definitional by timing, so it commits with the
class; but its *purpose* is nearly always session scratch. D3's overlay catches
*rebinding* (`Cls._cache = {}`) and not *in-place mutation*
(`Cls._cache[k] = v`), which writes a committed dict: dirty transaction,
cross-user conflicts. Same shape at module scope for anything not listed in
`__persistent__`.

Wanted: a class-scope `__transient__ = [...]` (SessionDict-backed, the mirror of
D4; the module-scope one is D12), and a `deploy_check` predicate that flags
mutable class-body containers the way it already flags sockets and locks.

**Done (2026-10-06).** A name in a class's `__transient__` that the class body
also binds is a session-local class attribute:

```python
class Registry:
    __transient__ = ("_cache",)
    _cache = {}               # committed as a template, never mutated
```

- **Each session gets its own shallow copy** (`copy.copy`) of the body's
  value, so `Registry._cache[k] = v`, `self._cache[k] = v` and a subclass's
  `Sub._cache` all reach that session's copy. The committed value stays as the
  body left it. Mutating the copy is not a write; a rebinding goes to the
  session overlay, as D3 already routes it.
- **Seeded into the D3 overlay**, which every class-attribute read consults
  first. That happens after the class statement in the session that runs the
  body, including a warm reuse, and on bind in every later session, beside the
  module-body class-attribute replay. The classes to seed are recorded per
  namespace and pruned when a module or class is forgotten or dropped.
- **A template that cannot be copied is a `TypeError` at class creation.**
  Without the declaration, the template would be shared and mutated; with an
  uncopyable value, every later session would fail instead.
- **Only canonical classes are seeded.** On a session-local class a store goes
  to the class itself, which a copy would hide.
- A name the body does not bind stays an instance attribute
  (App_Namespaces_Design.md §6.3).

**The audit** reports what the declaration exists to prevent, as it happens:
`deploy_check(module)` lists each committed class-body dict, list or set of
the module's classes that the current transaction has written, the container
itself or one of its buckets. That is `Cls._cache[k] = v` on a committed
class. It does not list every container a body binds, since frameworks fill
class-level dicts on purpose at class creation (dataclass fields, enum maps).

    myapp.Registry.shared (a dict) -> committed class-body container written by
    this transaction; name it in __transient__ to keep it per session

### 8.3 Instance migration for a changed class shape

Decided (2026-07-13) that it must never be an import side effect, and deferred
behind the source hash: it is only needed when someone edits a *deployed* module
in a way that changes instVar shape. D2 handles behavior-only edits; a shape
change re-mints and strands existing instances on the old class.

What counts as a shape change shrank on 2026-09-15. An **added class
attribute** was the one edit to an ordinary class that changed the shape,
because a class attribute was a classInstVar on the metaclass; it is now a
holder entry and keeps the identity
([Class_Attribute_Single_Home.md](Class_Attribute_Single_Home.md)). Instance
attributes on the default path are dynamic instVars and never had a shape. The
opt-in residue went on 2026-09-16: a declared `__slots__` name and an inferred
slot (`GRAIL_INFERRED_SLOTS`) are POSITIONS in the instance's indexed part,
allocated from a per-class layout that only appends, so adding one keeps the
class identity and every instance
([Instance_Attribute_Indexed_Slots.md](Instance_Attribute_Indexed_Slots.md)).
What remains is a class rooted at a KERNEL class (Exception, dict, ...), whose
indexed part is its content: a declared slot there is still a named instVar,
and a reused class cannot grow one, so a slot added to such a class on an edit
degrades to dynamic storage and a strict class then refuses a foreign store of
it. No Python-defined class rooted at `PythonInstance` has a named instVar
any more, and no ordinary edit re-mints one. A slot an edit stops assigning
SURVIVES, readable and writable, until the developer runs the explicit drop,
`Cls ___grailDropSlot___: #name` (nils every instance, leaves a `~name` hole),
and optionally the compaction, `Cls ___grailCompactSlots___`, which moves
every instance in the caller's transaction — the two instance migrations
left, both opt-in ([Schema_Evolution_Design.md](Schema_Evolution_Design.md)).

### 8.4 Smaller items

- **Decorator-identity staleness.** `Grail-Dataclass`, `Grail-NamedTuple` and
  `Grail-Annotations` methods are emitted only when a class *is* one of those, so
  dropping the `@dataclass` decorator on an edit leaves its synthesised methods
  behind. Arguably the class is a different class at that point.
- **`deploy_check` v1 gap — closed.** It followed only non-committed
  references, so a new resource held through an already-committed-but-dirty
  object was not reached. The walk now also follows committed objects in the
  VM dirty set (`System _writtenObjects`), so such a resource is reached
  (App_Namespaces_Design.md §6.2).
- **Concurrent same-module cold import** collides on `PythonModules`, which must
  stay a plain `SymbolDictionary` for name resolution. No longer an open item,
  and no longer answered by "publishing should come from one session" — §4.2
  removed that rule, so two sessions racing to first-import one module is
  ordinary. Now covered by `run_concurrent_import_test.sh` phase 2, and what it
  measures is worth stating: both sessions compile their **own** class under the
  same key (distinct oops, printed by the harness), the winner commits, the
  loser's commit is refused, and D9 is what makes the loser's next `import`
  land on the winner's class instead of on the orphan it built. The instance it
  then commits is an instance of the class a fresh session imports. Against a
  pre-D9 build the same harness fails five checks, ending at that one.
- **Hash granularity** is per module, and a module is stale when any module its
  body imported changed (§4.4) — so an edit to a widely imported module rebuilds
  everything above it on the next import, as a CPython restart would. Per class
  would recompile less on an edit.

### 8.5 `GRAIL_TEST_COLD=1` is no longer a complete cold mode

It works by skipping the deploy, which was a complete answer while the retired
feature flag *also* gated warm binding: with the flag off nothing bound, whatever
was committed. Binding is now unconditional, so a previously deployed closure
still binds and the "everything recompiles" claim holds only on an extent that
has never been deployed. The warm-vs-cold discrepancy check is correspondingly
weaker.

Restoring it would need a genuine diagnostic switch — a session setting that
makes `loadModuleFromPath:` ignore committed instances. That is deliberately not
the feature flag returning: the flag decided whether the mechanism existed at
all, where this decides only whether one session uses it, and it should be named
and documented as a debugging aid rather than as configuration.

---

## 9. Invariants worth testing

These are the properties the design stands on. The first two are the ones that
regress silently.

1. **A deployed module's import modifies zero persistent objects.** Assert on
   `System _numPersistentObjsModified` — a count, not `needsCommit`: the count
   localises the writer, and a boolean only says "dirty". This is what
   [gemdb](GemDB_Module.md)'s clean-entry check depends on.
2. **Nothing in the import path commits.** No `System commit` /
   `commitTransaction` reachable from `import`.
3. **A warm bind compiles nothing** — zero `___compileMethod:` sends, which is
   also what makes concurrent importers conflict-free.
4. **A module body runs once per deployed source version** — the `__session_init__`
   / `init_count` checks in `runModuleBindTest.gs`.
5. **Cross-session class identity holds**: a committed instance's class is the
   class a later session's import binds (`isinstance` works).
6. **An edit reaches persisted instances** (D2) — including one that adds a
   class attribute, which `runCanonicalClassTest.gs` revision 3 checks against
   an instance created before the edit — and a genuine shape change re-mints
   rather than failing to build.
7. **A generation bump invalidates deployments** (D7).
8. **A warm-bound class is as reflective as a cold-built one** — it appears in
   its base's `__subclasses__()`, and an MI class reports its declared
   `__bases__`/`__mro__` (§4.3). Guarded by `runModuleBindTest.gs`, whose five
   `STRUCTURE` checks all fail against the pre-fix build. This is the invariant
   that would have caught the `singledispatch` fallout the moment the first
   framework closure was deployed, rather than two months later when the CPython
   corpus started warm binding.
9. **An abort unloads the modules it rolled back** (D9) — after an abort the
   next `import` is cold, and what a later commit persists is an instance of a
   class `PythonModules` names. Guarded by `runAbortReimportTest.gs`, whose
   discriminating check is a *second* session asking `type(w) is m.Gadget`, and
   by `run_concurrent_import_test.sh` phase 2, which reaches the same state the
   way a running system does — by losing a race rather than by calling `abort`.
10. **A registration in a session-local module reaches a deployed consumer** —
   `copyreg.pickle()` is honoured by `copy` and `pickle` (§4.3's mirror image).
   Guarded by `PickleDispatchTableTestCase`, whose discriminating case is a type
   whose default reduction cannot rebuild it.

11. **A committed reference to a native module is this session's module** (D8)
   — guarded by `runModuleBindTest.gs`'s two `NATIVE` checks, whose identity
   check fails when the committed instance is disabled.
12. **A deployed module is current against what it imported** (§4.4): an edit
   below it rebuilds it into its committed instance, and the next session binds
   warm with zero persistent objects modified. Guarded by
   `runModuleCoherenceTest.gs`.
13. **A deployed package's carried submodules are current** (§4.4): binding the
   package rebuilds a stale one in place, leaves a current one unimported, and
   writes nothing when nothing changed. Guarded by `runCarriedSubmoduleTest.gs`.
14. **The lazy first-touch bind never serves a stale module** (D7): a module
   reached through `module class >> instance` after an install made it stale is
   rebuilt into its committed instance, and one whose rebuild fails raises
   ImportError. Guarded by `runLazyBindStaleTest.gs`.

Harnesses: `runCanonicalClassTest.gs` (cross-session reuse, edit workflow),
`runModuleBindTest.gs` (the session-A/B acceptance test, reload, the D6 guard),
`runFlaskDeployTest.gs` (a real framework closure), `runOverlayReuseTest.gs`
(D3), `runPersistentStateTest.gs` (D4), `runAbortReimportTest.gs` (D9),
`runEphemeronCommitTest.gs` (commit-safety), `runModuleCoherenceTest.gs`
(dependency staleness, rebuild in place), `runCarriedSubmoduleTest.gs`
(a package's carried submodules), `runLazyBindStaleTest.gs` (a stale module
reached without an import), `run_concurrent_import_test.sh`
(two interleaved sessions: disjoint modules, then the same module),
`runSessionLocalAttrsTest.gs` (D15).
The sharded SUnit suite runs against the deployed framework closure, so warm
binding is exercised by every run.

---

## 10. Where things live

| Concern | Selector / name |
|---|---|
| module load, warm bind, cold build | `importlib class >> loadModuleFromPath:name:` |
| module class creation | `___buildModuleClass:name:` → `module subclass:… inDictionary: PythonModules` |
| class mint / identity reuse | `___canonicalSubclassOf:name:module:instVarNames:classInstVarNames:` |
| shape check before reuse | `___canonicalSlotsSatisfied___:names:` |
| class-statement epilogue | `___canonicalClassRegister___:name:value:` |
| namespace / method reset on rebuild | `object >> ___grailResetClassNamespace___`, `___grailResetClassMethods___` |
| runtime class-attr overlay | `object >> ___classAttrOverlayStore___:name:value:`, `GrailClassAttrOverlay` |
| session-local module globals (D14) | `module >> ___globalStoreIsSessionLocal___`, `module class >> ___installSessionGlobalReaders___`, `GrailSessionModuleGlobals` |
| session-local instance attributes (D15) | `object >> ___sessionLocalValueAt___:`, `___sessionLocalAttrAt___:put:`, `___sessionLocalStoredValue___:at:`, `___sessionLocalStoredAt___:`, `object class >> ___grailCompileRoutedAttrAccessors___`, `importlib class >> ___sessionLocalBuildBegins___`, `___sessionLocalBuildEnds___`, `GrailSessionLocalAttrs`, `GrailSessionLocalBases` |
| metaclass restore on bind | `___restoreCanonicalMetaclasses___:` |
| lazy first-touch bind | `module class >> instance` → `___canonicalInstanceForModuleClass___:` |
| dependency record, staleness | `___recordDepsOf___:srcHash:names:`, `___isCurrentModule___:`, `GrailCanonicalModuleDeps` |
| rebuild into the committed instance | `___committedInstanceToRebuild___:class:` |
| native module identity + session state | `NativeModule`, `___installCommittedInstances___` (install.gs) |
| registry-hit validation (D9) | `lookupModule:` → `___moduleEntryIsLive___:`, `___moduleClassKeys___`, `___forgetHashStateFor___:` |
| `__persistent__` | `___syncPersistentState___:`, `___flushPersistentState___`, `GrailPersistentModuleState` |
| `__session_init__` | `___runSessionInit___:` |
| session storage for Python | `gemstone.sessionDict(name)`, `_grail_session.SessionDict` |
| generation guard | `___canonicalGenerationCheck___`, `GrailRuntimeGeneration` |
| pre-deploy audit | `importlib ___deployCheck___:` / `gemstone.deploy_check(module)` |
| session refresh after an install | `importlib resetSessionForReinstall` |

Session-local (never committed): `GrailSysModules`, `GrailModuleInstances`,
`GrailModuleHashState`, `GrailMintedThisLoad`, `GrailClassAttrOverlay`,
`GrailSubclassRegistry`, `GrailMiRegistry`, `GrailMroOverrideRegistry`,
`GrailFunctoolsPlaceholder`, `GrailModuleClassKeys`, `GrailNativeModuleSlots`,
`GrailNativeModuleEntries`, `GrailModuleDepCollectors`, `GrailModuleCurrency`,
`GrailSourceHashNow`, `GrailSessionModuleGlobals`, `GrailSessionLocalAttrs`, `GrailSessionLocalBases`, and the `CallAst` compile context.

---

## 11. Where the old paragraph numbers went

This document was rewritten in 2026-08 and renumbered. Roughly forty comments in
the code cite the *old* numbers (`par.10.4`, `par.9.1`, …), and they are cited by
paragraph precisely because that is stabler than quoting prose — so rather than
leave them dangling, here is the mapping. New comments should cite the numbers in
the left-hand column of the *new* scheme, i.e. the right-hand side below.

| Old | Subject | Now |
|---|---|---|
| par.4 / par.4.1 | the import cache; `import` never commits | §4.2 (the two verbs) |
| par.6 / par.6.2 | `__persistent__` module state | §5 D4 |
| par.7 | runtime class-attribute overlay | §5 D3 |
| par.9.1 | phase-1 canonical classes; identity reuse on a stale rebuild | §5 D2, and [history](Persistence_Design_History.md) F |
| par.9.2 | reconciling a reused class with an edited body | [history](Persistence_Design_History.md) B |
| par.10 / par.10.2 | bind the committed module; do not re-run the body | §4 (the model), §6.1 |
| par.10.1 | the falsified reuse-code/re-run-body experiment | [history](Persistence_Design_History.md) A |
| par.10.4 | the session tier; `__session_init__`; `SessionDict` | §4.1 (tiers), §5 D5, [history](Persistence_Design_History.md) C |
| par.10.4b | the generation guard | §5 D7, [history](Persistence_Design_History.md) D |
| par.10.5 | divergences from CPython; the delete-and-reimport guard | §5 D6, [history](Persistence_Design_History.md) E |
| par.10.6 | the session-A/B acceptance test | §9 (invariants), `runModuleBindTest.gs` |
| par.10.7 | rollout phases; the concurrency measurement | [history](Persistence_Design_History.md) F |
| par.8.4 / par.8.7 | the two bugs the flag was hiding | §4.3, [history](Persistence_Design_History.md) H |

---

## 12. Relationship to the annotations work

Function, method and class `__annotations__` sit on the **code** tier (class-side
instVars and compiled class-side methods; module-function annotations in a
session-local table matching the session-local module instance). They ride along
with whatever this design does — no rework needed.
