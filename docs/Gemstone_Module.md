# The `gemstone` Module

Grail's `gemstone` module is the bridge between Python code and the
surrounding GemStone session: transaction control, the session's symbol
list, and named globals. It is a built-in module (a `module` subclass in
the `Python` SymbolDictionary, implemented in
`src/smalltalk/Python/gemstone.gs`) and is always importable:

```python
import gemstone
```

> **Note:** this is the *Grail-native* gemstone module (single object
> space). The embedded CPython REPL has its own `gemstone` module with an
> async API (`await gemstone.commit()`, `gemstone.root`) — see
> [Embedding_CPython_integration.md](Embedding_CPython_integration.md).

## Transaction control: `gemstone.system`

`gemstone.system` is the GemStone `System` class itself. Transaction
control is dispatched through it:

```python
import gemstone

gemstone.system.commit()   # System commit  — True on success, False on conflict
gemstone.system.abort()    # System abort   — discards uncommitted changes
```

`commit` and `abort` are env-1 class-side methods compiled directly onto
`System` (see `src/smalltalk/Python/System.gs`). Because they live on the
real kernel class, any reference to that class — `gemstone.system` or
`gemstone["System"]` — supports them. `System` belongs to the
SystemUser-owned security policy, so `System.gs` is filed like the other
kernel-class method files: per-user as session methods by `install.gs`
(see `scripts/kernel_class_extensions.gs`).

> **History:** these calls replace the former module-level
> `gemstone.commit()` / `gemstone.abort()`, which now raise
> `AttributeError`.

`commit` wraps `System commitTransaction`, the Boolean-returning
primitive — *not* the kernel `System commit` convenience, which signals
`TransactionError` on a conflict (measured on 4.0) and so could never
deliver the False-on-conflict this method promises. The
False-on-conflict contract is what the [`gemdb`
module](GemDB_Module.md)'s `ConflictError` handling stands on.

> **Which module should I use?** Application code should prefer
> [`gemdb`](GemDB_Module.md) — the public, Pythonic persistence API
> (`gemdb.root`, `with gemdb.transaction():`, `ConflictError`).
> `gemstone` is the low-level bridge gemdb is built on.

## The session's symbol list: `gemstone.mySymbolList`

`gemstone.mySymbolList` returns a Python list of the session's
`SymbolDictionary` instances, in symbol-list order (from
`GsCurrentSession currentSession symbolList`):

```python
import gemstone

for sd in gemstone.mySymbolList:
    print(len(sd))                       # SymbolDictionaries support len()

user_globals = gemstone.mySymbolList[6]  # position depends on your symbol list
user_globals["UserGlobals"] is user_globals   # True — UserGlobals names itself
```

The list itself is a fresh copy on every read — mutating it cannot
disturb the session's real symbol list — but its elements are the *live*
SymbolDictionary objects. They answer Python `len()` and string
subscripts (`sd["name"]`) through Grail's dict protocol.

Note that the position of a given dictionary is installation-specific: in
a stock Grail image the Grail dictionaries (`Python`, `PythonAst`, …)
precede `UserGlobals`, so `gemstone.mySymbolList[0]` is `Python`, not
`UserGlobals`. For name-based access, prefer the subscript protocol
below.

## Named globals: `gemstone[name]`

The module supports the subscript protocol for session-namespace access:

```python
import gemstone

gemstone["UserGlobals"]        # any name visible to the session (objectNamed:)
gemstone["x"] = 42             # updates an existing Association anywhere in the
                               # symbol list, else adds to UserGlobals
del gemstone["x"]              # removes from UserGlobals (KeyError if absent)
```

* **Read** resolves through `GsCurrentSession >> objectNamed:` — the full
  symbol list, not just UserGlobals. A miss raises `KeyError`.
* **Write** updates the existing Association if the name already resolves
  anywhere in the symbol list; otherwise the entry is created in
  `UserGlobals`.
* **Delete** removes the key from `UserGlobals` only; a missing key
  raises `KeyError`.

Nothing is committed automatically — pair writes with
`gemstone.system.commit()` to persist them:

```python
import gemstone

gemstone["greeting"] = "Hello, Grail!"
gemstone.system.commit()
```

## Metadata: `gemstone.version`

```python
import gemstone
gemstone.version               # e.g. '3.7.5' — System stoneVersionAt: 'gsVersion'
```

## Repository administration: `gemstone.repository`

`gemstone.repository` is the `SystemRepository` instance, with env-1
methods compiled by `src/smalltalk/Python/Repository.gs` — the same
relationship `gemstone.system` has to `System.gs`:

```python
import gemstone

repo = gemstone.repository
repo.file_size()               # bytes, the extent-file total
repo.free_space()              # bytes free inside the extents
repo.full_backup(path)         # '.gz' -> compressed; raises OSError on failure
repo.mark_for_collection()     # the GC scan; returns its report string
```

The destructive operations are instance methods on a kernel class, not
module methods, on purpose: a unary module method is performed by a bare
attribute read, so any introspection that reads every name would have run
them — `help()`, `inspect.getmembers()`, a REPL completer. `dir()` itself
is safe, answering names rather than values: measured, `dir(gemstone)`
returns 15 strings and performs nothing, while
`inspect.getmembers(gemstone)` performs every accessor. Prefer
[`gemdb.admin`](GemDB_Module.md) in application code — it adds the
pending-changes guard rails.

## Sessions: `session_serial`, `session_ids`, `describe_session`

```python
import gemstone

gemstone.session_serial              # this session's serial (accessor)
gemstone.session_ids                 # every current session's serial (accessor)
gemstone.describe_session(serial)    # dict: session_id, user, pid, host, name, current
```

`describe_session` raises `KeyError` for a missing or logged-out
serial; reading another session's description requires the
SessionAccess privilege. Prefer [`gemdb.sessions`](GemDB_Module.md) in
application code.

## Transaction state: `needs_commit`, `uncommitted_imports`, `transaction_conflicts`

Three more value attributes (Grail-Accessors: performed on read), added as
the primitives under the [`gemdb` module](GemDB_Module.md)'s transaction
API:

```python
import gemstone

gemstone.needs_commit            # System needsCommit — bool
gemstone.uncommitted_imports     # module names this session built, uncommitted
gemstone.transaction_conflicts   # System transactionConflicts — a dict
```

`uncommitted_imports` answers the follow-up question to a true
`needs_commit`: *what wrote?* — for the one writer a user never typed.
Importing a module compiles it into `PythonModules`, in the running
transaction, so a cold import dirties the session before the user's first
statement; gemdb's refusals read this to name the modules instead of
blaming the user for the machinery. It reports **modules only**, so an
empty list does not mean the session is clean — that is what
`needs_commit` is for. A native `.gs` module never appears — it compiles
nothing.

An already-deployed module appears **when this session rebuilt it**. Editing
a deployed module's source and re-importing recompiles its methods in place,
reusing the committed class's identity, so its class stays committed — but the
recompile is still a write, and it is the write a developer is most likely to
be looking at. It is reported by asking whether this transaction wrote the
class's method dictionaries, so a plain warm bind (hash unchanged, nothing
recompiled) still answers nothing, and a commit or abort clears it.

`transaction_conflicts` converts the Smalltalk conflict dictionary:
Symbol keys and values (the `commitResult`) become `str`s, Array values
become lists of the **live** conflicting objects, `nil` becomes `None`.
Read it after a failed commit and *before* the abort that releases the
failed transaction — abort discards the conflict information.

## Pre-deploy audit: `gemstone.deploy_check(module)`

A commit carries everything reachable from what you commit, so committing a
module to deploy it sweeps in whatever its graph happens to hold — including
values that cannot survive a fault into a later session. `deploy_check` names
them before you commit:

```python
import gemstone, operator

gemstone.deploy_check(operator)      # [] -- this module's new closure is clean
gemstone.deploy_check('operator')    # a dotted-name string works too
```

It walks what committing the module would write, starting at the module's
instance, and returns a Python list of one-line descriptions, one per
session-bound value it reaches, each naming the value by its Python path:

```python
gemstone.deploy_check("myapp")
# ["myapp.conns['primary']._sock (a socket) -> GsSocket (open socket -- dead after commit/logout)",
#  "myapp.gen (a generator) -> Semaphore (non-persistable -- commit will FAIL, error 2407)"]
```

Session-bound means: open `GsFile`/`GsSocket` handles, an instance of a
non-persistent class such as `Semaphore` (a generator holds one), a
`GsProcess` that is not a continuation, a raw `CPointer` or `CByteArray`, an
`SrePattern` that cannot recompile (no `compileArgs`), an `SreMatch`, a
`WeakReference`. A compiled pattern that kept its `compileArgs` is clean (it
rebuilds its pointer), and so is a `threading.Lock`, which commits and works in
a later session. An empty list means the module's new closure is commit-clean.

It also reports a committed class-body container of the module's classes that
the current transaction has written: `Registry._cache[k] = v` on a deployed
class mutates the committed dict in place. A name the class lists in
`__transient__` is a per-session copy instead, and is not reported
([Persistent_Modules_and_Classes.md §8.2](Persistent_Modules_and_Classes.md)).

* It is an **audit, not a write barrier** — it never commits and never mutates,
  and nothing calls it for you. Run it before the commit that deploys a module.
* It is bounded to what the commit would **write**: objects not yet committed,
  and committed objects this transaction has written (the VM dirty set, `System
  _writtenObjects`), so a new socket stored in an already-committed dict is
  found. An unwritten committed object is the existing image rather than this
  deploy's concern, and cannot reference anything new.
* A module not imported in this session comes back as a one-element list saying
  so, not an exception. The walk truncates at 300000 objects with a final
  `'... deploy_check truncated'` line.

Prefer this over reasoning about what a module holds:
[`gemdb`](GemDB_Module.md)'s transaction API stands on the same distinction, and
the session-tier rule it enforces (`__session_init__` and `sessionDict`, so
session-bound values live *outside* the module instance) is what makes a clean
result achievable at all. See
[Persistent_Modules_and_Classes.md §6.3](Persistent_Modules_and_Classes.md) for
what a commit carries and §8.4 for the v1 gap.

## Session-local storage: `gemstone.sessionDict(name)` (internal)

`sessionDict(name)` returns a per-session Python dict stored in
`SessionTemps` (never committed). Grail's stdlib uses it (via
`_grail_session.SessionDict`, a view that a module can store; the native class
`PySessionDict`) for caches that hold
process-bound objects — compiled regex patterns, jinja2 lexers. It is an
implementation detail rather than a public API, but is safe to use for
session-lifetime caching.

## Continuations (internal): `___captureContinuation___`, `___isContinuation___`, `___resumeContinuation___`, `___tryCommit___`

The primitives under stdlib `durable` ([Durable_Execution.md](Durable_Execution.md)).
`___captureContinuation___()` answers a `GsProcess` continuation of the
calling stack (`GsProcess continuationFromLevel: 1`): a committable copy of
every frame from the base to the caller, temps included. Committed and
fetched by another session, `___resumeContinuation___(k, value)` replaces
*that* process's stack with the copy and continues it, with `value` as the
result of the original capturing call — so the same Python call returns
twice, once with the continuation and once, possibly in another gem, with
the value. `___isContinuation___(x)` tells the two returns apart.
`___tryCommit___()` is `System commit` with the one failure Python cannot
otherwise catch turned into data: a commit that GemStone *refuses* because
a session-bound object (a Semaphore, a generator's process, an open file)
is reachable signals TransactionError 2407 in Smalltalk, which unwinds
straight through Python frames; the method answers the message as a `str`
instead (True/False remain success/conflict). After such a refusal the
session must abort before it can commit again (ImproperOperation 2424).

## Implementation notes

* Value attributes (`system`, `mySymbolList`, `version`) are unary env-1
  methods compiled in the `Grail-Accessors` category; `___pyAttrLoad___`'s
  module branch *performs* methods in that category on attribute reads,
  instead of wrapping them as `BoundMethod`s.
* `gemstone.system.commit()` compiles to load-then-call:
  `___pyAttrLoad___: #system` returns `System`, then
  `___pyAttrLoad___: #commit` on the class wraps the env-1 class-side
  method in a `BoundMethod`, which `value:value:` invokes.

## Tests

* `GemStoneTestCase` (src/smalltalk/PythonTests/) covers the module's
  surface — including that `commit`/`abort` resolve to `BoundMethod`s —
  but deliberately never commits or aborts mid-suite.
* `tests/scripts/runGemstoneSystemTest.gs` (wired into
  `scripts/run_tests.sh`) exercises the real thing across two sessions:
  commit persistence, abort discarding an uncommitted overwrite, and
  cleanup that leaves the repository unchanged.
