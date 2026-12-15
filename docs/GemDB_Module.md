# The `gemdb` Module

`gemdb` is the public Python API for persistence in GemDB — the module a
Python developer is *meant* to import, as distinct from the [`gemstone`
module](Gemstone_Module.md), which remains the low-level Smalltalk bridge
that `gemdb` is built on. It lives in the ported stdlib
(the `src/python/stdlib/gemdb/` package) and is importable wherever Grail is:

```python
import gemdb
```

Its design goal, inherited from GemDB Code: introduce Python developers
to a persistent object database without making it feel complex. The
audience knows MongoDB or PostgreSQL; the API should be recognizable to
them while making the one big difference unmissable — **there is no
mapping layer, because there is nothing to map.**

## The whole surface

```python
gemdb.root                  # the persistent namespace: a dict-like object
gemdb.transaction()         # commit boundary: with-block or decorator
gemdb.commit()              # explicit commit (interactive work)
gemdb.abort()               # discard uncommitted changes, refresh the view
gemdb.refresh()             # see others' commits; refuses if you have changes
gemdb.needs_commit()        # does the session hold uncommitted changes?
gemdb.use_namespace(name)   # persistent globals; modules deployed apart from others'
gemdb.namespace()           # the current namespace's name, or None
gemdb.GemDBError            # base exception
gemdb.ConflictError         # a commit lost the race; carries the live objects
gemdb.PendingChangesError   # a block/refresh refused to run over pending work
gemdb.SessionStateError     # GemStone refused a commit: it reaches a session-bound object

gemdb.admin                 # repository administration, namespaces -- see below
gemdb.sessions              # who is connected -- see below
```

That is deliberately all of it. Everything reachable from `gemdb.root`
persists at commit — plain dicts, lists, sets, and instances of the
user's own classes, unchanged. No schema, no serializer, no `save()`,
no `session.add()`. The absence of those calls *is* the message:

```python
import gemdb

orders = gemdb.root.setdefault("orders", [])   # find-or-create: the first line
orders.append(Order("widget", 3))              # of most GemDB programs

with gemdb.transaction():
    orders.append(Order("gadget", 1))          # committed on exit
```

For a MongoDB/PostgreSQL reader:

| They know                             | In GemDB                                       |
| ------------------------------------- | ---------------------------------------------- |
| `db.orders.insert_one({...})`          | `gemdb.root["orders"].append(order)` — a plain list of your own objects |
| `SELECT` / `find()` returning copies   | you already hold the live objects; navigate them |
| `session.commit()` after ORM mapping   | `gemdb.commit()` — nothing was mapped          |
| `BEGIN … COMMIT`                       | `with gemdb.transaction():`                    |

## Transactions: the design decision

GemStone sessions are always inside a transaction, and a commit commits
**everything the session has touched** — there is no per-block write
set. So a Python `with` block over commit/abort had three candidate
semantics:

1. **Commit boundary.** Enter does nothing; exit commits. Honest about
   the machinery, but the block silently sweeps in changes made before
   it — a block that commits things it doesn't contain.
2. **Manual-begin mode.** Make blocks real isolation scopes by running
   sessions in manual transaction mode. Truthful, but hostile to the
   notebook and the shell, GemDB's primary surfaces, where users mutate
   objects across cells and then decide to commit.
3. **Clean-entry check** *(chosen)*. Entering the block refuses
   (`PendingChangesError`) if the session already holds uncommitted
   changes; otherwise it aborts — which, since the session is clean,
   discards nothing and only refreshes to the latest committed view —
   runs the body, and commits on exit.

Option 3 gets isolation-scope semantics *by construction*: because entry
required a clean session, "commit everything the session touched" and
"commit what the block did" are the same set. The block starts from a
fresh snapshot, like `BEGIN`. And nothing is ever silently discarded or
silently committed — the failure mode is a clear, early exception with
instructions, not quiet data movement.

The full rules:

* **Enter:** raise `PendingChangesError` if `needs_commit`; otherwise
  abort (a pure view refresh, given the clean check) and run the body.
* **Clean exit:** commit. On a conflict, capture the conflict details,
  abort (a session that failed a commit cannot commit again until it
  aborts), and raise `ConflictError` with `aborted=True`.
* **Exception exit:** abort, propagate the exception.
* **No nesting**, and no explicit `commit()`/`abort()`/`refresh()`
  inside a block — each raises `GemDBError` immediately rather than
  corrupting the block's meaning.

### Explicit commit stays first-class

`gemdb.commit()` and `gemdb.abort()` are not a deprecated escape hatch:
a `with` block cannot span notebook cells or shell lines, and
interactive work is GemDB's front door. The two forms differ on one
point, deliberately: when an **explicit** `commit()` conflicts, the
failed transaction is *not* aborted — the user's uncommitted changes
stay in place so they can inspect `ConflictError.conflicts` and decide;
`ConflictError.aborted` says which behavior happened. A block auto-
aborts because its contract is atomicity; an interactive session never
has work destroyed without asking.

`gemdb.refresh()` exists because "show me other sessions' commits" is a
daily operation, and in GemStone it is spelled *abort* — a verb no
Mongo/Postgres user would guess, and a destructive one. `refresh()` is
the same operation guarded: it refuses with `PendingChangesError` when
the session holds changes, so the routine action can never destroy work,
while `abort()` remains the explicit "discard my changes."

### Conflicts and retry

`ConflictError.conflicts` is the GemStone conflict dictionary converted
to Python: category names (`"Write-Write"`, …) mapped to **lists of the
live objects fought over** — something no mapped database can offer.
Resolving a conflict means abort-and-replay, and only code the library
can call again is replayable. A `with` block's suite is not; a function
is. So retry is decorator-only:

```python
@gemdb.transaction(retries=3)
def transfer(a, b, amount):
    a.balance -= amount
    b.balance += amount
```

Each attempt is a full transaction (fresh view, commit at return);
`retries=3` replays up to three extra times on `ConflictError` before
letting it propagate. Passing `retries=` to the `with` form raises a
`TypeError` explaining the decorator form. (PyMongo made the same split
for the same reason: `start_transaction()` is a plain context manager,
retry lives in `with_transaction(callback)`.)

### A refused commit

GemStone refuses a commit outright, rather than losing a race, when it
reaches an object that cannot outlive the session. Today that is a
generator, or anything holding one (its GsProcess waits on a Semaphore,
which GemStone never commits). `commit()` and the block raise
`SessionStateError`, a `TypeError` too, as CPython's `pickle` raises for
such objects. It is never retried: replaying the function would store the
same object again.

The error says where the commit found the object, in Python terms:

```
gemdb.SessionStateError: commit refused: gemdb.root['jobs'][1].task (a generator)
holds a Semaphore, which GemStone never commits; this transaction can no longer
be committed -- gemdb.abort() discards it, and commits work again after that
```

`SessionStateError.path` is that path alone (`"gemdb.root['jobs'][1].task"`),
or `None` when it cannot be traced. Finding it costs up to about a tenth of
a second (measured), on the refusal only.

Unlike a conflict, the refused transaction cannot be committed even after
removing the object: GemStone allows no further commit until an abort. So
the block aborts before raising (`aborted=True`), and after an explicit
`commit()` (`aborted=False`) the next `commit()` raises `GemDBError` until
`gemdb.abort()` discards the transaction.

Sockets and open files are not refused yet: they commit, and fail in the
next session. Keep them out of the commit: `__transient__` for a module
global, and for an attribute a class-level `__transient__`, with a
`__session_init__` that rebuilds it in a later session:

```python
class Connection:
    __transient__ = ("_sock",)          # never committed

    def __init__(self, address):
        self.address = address
        self._sock = socket.create_connection(address)

    def __session_init__(self):         # first use in a later session
        self._sock = socket.create_connection(self.address)
```
 Asking GemStone to refuse them too, and to let a refused
transaction be fixed and retried, is
[GemStone_Feature_Requests.md §1.8](GemStone_Feature_Requests.md); the
decision is in [App_Namespaces_Design.md §6.2](App_Namespaces_Design.md).

### Imports belong inside the transaction that commits them

A cold import is a **write**. Compiling a Python module creates its class in the
committed `PythonModules` dictionary, so `needs_commit` is true before the user's
first statement — and the clean-entry check then refuses, describing changes the
user did not make:

```python
import my_app                    # cold: builds the module's class
with gemdb.transaction():        # PendingChangesError -- the import's writes
    ...
```

The refusal names them, so the writer is never a mystery — it reads them from
[`gemstone.uncommitted_imports`](Gemstone_Module.md):

```
PendingChangesError: the session already has uncommitted changes, which the
transaction block would otherwise sweep into its commit. An import wrote them:
my_app -- compiling a module creates its class in the repository. gemdb.commit()
to keep them and then enter the block, or gemdb.abort() to discard them (the
next import rebuilds). Doing the import inside the block publishes it with the
block's own work.
```

That is not the check misfiring. The module becoming part of the database *is*
the write, and committing is what keeps it (see
[the model](Persistent_Modules_and_Classes.md), §4.2 — there is no separate
deploy step to remember). So the rule is one line: **do the import inside the
transaction that commits it.**

```python
with gemdb.transaction():
    import my_app                # built here, published by the block's commit
    my_app.setup()
```

```python
import my_app                    # the interactive spelling
gemdb.commit()
```

**What an abort does to an import:** it discards it. The module's class, its
registration and its source hash were all written in that transaction, so the
session stops finding the module by name and the next `import` rebuilds it cold
— which is what you want, because the repository has never heard of it. One
residual is worth knowing: a reference you *already hold* keeps working, and
committing an instance of it persists a class nothing names. After an abort,
re-import rather than reusing the module object you were holding.

`refresh()` will not do this to you by accident. It refuses with
`PendingChangesError` exactly when the session holds changes, and after a cold
import it does — so the routine "show me other sessions' commits" cannot silently
throw away a module you just built. Discarding one takes the explicit
`abort()`.

**In production, preload instead.** One session imports the list your
application needs and commits once, so application sessions start warm, compile
nothing, and cannot conflict with one another the first time two of them import
the same module. That is what the scripts below are.

## `gemdb.root`

A dict-like view (subscripts, `in`, `len`, iteration, `get`,
`setdefault`, `pop`, `keys/values/items`) over one persistent dictionary
stored under the name `GemDBRoot` in UserGlobals — visible under that
name to Smalltalk tools, and per-user, like UserGlobals itself. Two
deliberate behaviors:

* **Reads never create.** The backing dictionary is created on the
  first *write*; reads on an empty database answer emptiness without
  leaving anything to commit (which would otherwise trip the very entry
  check the transaction design depends on).
* **In a named namespace it is that namespace's globals.** With
  `gemdb.use_namespace`, the root is a view of the top file's globals rather
  than `GemDBRoot`; see `gemdb.use_namespace` below.
* **`repr` answers the first question.** `repr(gemdb.root)` prints the
  key names, not the contents — "what is in this database?" is the first
  thing everyone asks at the shell.

## Session hygiene: what the clean-entry check required

`PendingChangesError` is only useful if a session that has merely
*imported and read things* is clean — otherwise the check blames the
user for the machinery's writes and fires on hello-world. Getting a
fresh session to `needs_commit == False` surfaced four distinct writers,
each now handled; anything new added to Grail must respect the same
invariant (**readonly user actions must not dirty the transaction**):

1. **`functools` initialize re-stored `__hash__ = None`** on the
   committed `cmp_to_key` holder every session (module singletons are
   session-local, so module `initialize` runs per session — but this
   store lands on the *committed* class-attribute holder). Fixed with a
   store-only-when-absent guard in `functools.gs`; the first import of a
   session no longer dirties anything on a deployed image.
2. **A function-level `import` is a repeated write.** Grail binds the
   imported name into the importing module's dict on every call; on a
   committed module that dirties the session. `gemdb/__init__.py` therefore binds
   everything at module-body time (committed with the module) and calls
   `gemstone.sessionDict` directly rather than through
   `_grail_session.SessionDict`, whose lazy `import gemstone` still has
   this cost (harmless today because nothing observes `needsCommit`
   around it, but worth fixing upstream eventually).
3. **Function-attribute reads cache BoundMethods on the module
   instance** (module.gs, for CPython's stable function identity). On a
   committed module the first `gemdb.commit`-style attribute read per
   session is a write. `gemdb/__init__.py` warms every cache in its module body —
   `getattr` on itself through `sys.modules` during the cold import — so
   the caches ship inside the same commit that deploys the module and
   later sessions only read. (A bare-name read does not warm them: the
   module-scope path wraps unary defs without caching; only the getattr
   path caches.)
4. **The kernel `System commit` signals `TransactionError`** on a
   conflict instead of answering false (measured on 4.0), so the env-1
   `System class >> commit` never actually delivered its documented
   False-on-conflict — a real conflict tore through Python as a
   Smalltalk error. `System.gs` now calls `System commitTransaction`,
   the Boolean-returning primitive, which is what `gemdb`'s
   `ConflictError` handling stands on.

5. **A dotted import re-stored the submodule binding on the committed
   parent.** `import gemdb.sessions` wrote `gemdb`'s dict and dynamic
   slot every session even when the binding already held that exact
   module, while `from gemdb import sessions` never wrote — the two
   spellings left different session state. Fixed with an identity guard
   in importlib's `___bind:onParent:as:`.
6. **Capturing output by reassigning `Transcript` dirtied every
   evaluation.** The global is a committed SymbolAssociation, so an
   embedder that pointed it at a capture stream per evaluation (GemDB's
   notebook, shell, and CLI all did) marked the session as needing a
   commit before the user's code even ran. Grail's console writes —
   `print()`'s default target, `input()`'s prompt echo, `help`,
   warnings — now resolve through `builtins ___console___`: the
   session-local `SessionTemps` `#GrailConsole` override when one is
   installed, else the Transcript. Embedders install the override
   (transient, clean) instead of reassigning the global. The override
   is stored **boxed in an Array**, for the reason first measured at
   `stdinProvider:`: `SessionTemps>>at:put:` sends to the value it
   stores, and a streaming override is a ClientForwarder — a root class
   that forwards even those internal sends to a client that cannot
   answer them.

Session state that must never be committed (the in-a-block flag) lives
in SessionTemps via `gemstone.sessionDict("gemdb")`. Submodules follow
the same rules as the package root: module-body imports only, and each
warms its own function-attribute caches during the cold import
(`gemdb.sessions` additionally warms `gemstone.describe_session`, an
argument-taking method whose BoundMethod would otherwise be cached onto
the committed gemstone module by the first call of a session).

## Deploying: the preload, not a second decision

A deploy is just the cold import committed — the same commit any session makes,
run once by an installer so that no application session has to:

```python
import gemdb   # then commit (the test scripts and image builds do this)
```

That one cold import commits the package (its `__init__` pulls in the
submodules), every function-cache warm-up, and the
`gemstone.sessionDict` / `describe_session` caches, so every later
session imports gemdb with nothing left to commit — which is what makes `with gemdb.transaction():` work
as the first statement of a fresh program.
`tests/scripts/runGemdbTest.gs` asserts exactly this property.

`scripts/deployGemdb.gs` is the standalone deploy — gemdb alone, no
frameworks — for installers that want the clean-session contract
without adding framework megabytes to the image. **Grail's own
`install.sh` runs it**, so a normal install already has
it; GemDB's `resources/install-grail.sh` does the same. Measured on gs40:
a fresh session's `import gemdb` modifies **14** committed objects
undeployed and **0** deployed, and `with gemdb.transaction():` as the
very first statement goes from `PendingChangesError` to working.
(`GRAIL_NO_DEPLOY=1 ./install.sh` skips it.)
`scripts/deployFrameworks.gs` used to deploy gemdb as well, for Grail's
own test runs, and deliberately no longer does: the suite would then
supply the clean-session property itself and pass whether or not
`install.sh` had delivered it. The suite now exercises the install's
deploy. Committing once is the whole requirement: canonical modules are
unconditional (the feature flag was retired in 2026-08), so any later
session warm-binds the committed package with no per-session setup.

What a preload buys is startup cost and contention, not correctness: an
application that never preloads still works, with each session paying the cold
compile and two sessions importing the same module for the first time racing for
`PythonModules` (first commit wins, the loser retries).

## The submodules: organized by who needs it, not by implementation

`System` in GemStone accreted forty years of unrelated surface — object
locks next to cache statistics next to transaction control. `gemdb`
takes the opposite bet: organize by *who needs it and when*, so the top
level never silts up. A developer who only writes Python never types
any of these, and never learns GemDB *has* administration.

### `gemdb.admin` — the repository itself

```python
import gemdb.admin

gemdb.admin.size()                     # {"bytes": ..., "free_bytes": ...}
gemdb.admin.backup("/backups/mon.gz")  # .gz -> compressed, else plain
gemdb.admin.garbage_collect()          # mark-for-collection; returns its report
gemdb.admin.namespaces()               # ["blog", "shop"] -- see gemdb.use_namespace
gemdb.admin.drop_namespace("blog")     # remove a namespace and everything deployed in it
```

`drop_namespace` refuses (`ValueError`, saying how many) while the repository
holds instances of the namespace's classes, as `gemdb.modules.forget` does.
That count includes what the namespace's own globals hold, which would go with
it. So to retire a namespace: join it, unbind what its globals keep, commit,
`garbage_collect()`, then `drop_namespace` from a session not in it. It also
refuses the namespace the session is in, needs a clean transaction, and
commits itself.

`backup` and `garbage_collect` refuse (`PendingChangesError`) while the
session has uncommitted changes — a backup covers only committed state,
so pending work would silently not be in it; the collector likewise
walks the committed graph. Kernel failures come back as ordinary Python
exceptions (`OSError` from backup, `RuntimeError` from the collector)
rather than tearing through as Smalltalk errors.

The primitives are env-1 *instance* methods on the kernel `Repository`
class (`Repository.gs`), reached through the `gemstone.repository`
accessor — the same relationship `gemstone.system` has to `System.gs`.
They are deliberately **not** methods on the gemstone module: a unary
method on a module class is *performed by a bare attribute read* (the
accessor protocol), so a module-level `mark_for_collection` would run
from any introspection that reads every name — `help()`,
`inspect.getmembers()`, a REPL completer. (`dir()` itself is safe: it
answers names, not values. Measured: `dir(gemstone)` returns 15 strings
and performs nothing, while `inspect.getmembers(gemstone)` performs every
accessor.) Instance attribute reads only wrap; nothing runs
until the caller writes parentheses. Put destructive primitives on
kernel instances, never on module classes.

### `gemdb.schema` — changing a class that has instances

```python
import gemdb.schema

gemdb.schema.layout(Account)                    # what it stores, by position
gemdb.schema.report()                           # classes holding unused attributes
gemdb.schema.drop(Account, "balance")           # delete an attribute's values
gemdb.schema.rename(Account, "phone", "phones")
gemdb.schema.compact(Account)                   # reclaim the holes a drop left

gemdb.schema.rebase("billing.Account")          # the class changed its bases
gemdb.schema.rename_class("billing.Person", "Customer")
gemdb.schema.drop_class("billing.Invoice")      # the class is gone from the source
```

The point of the submodule is how little is in it. Grail stores an
instance's attributes by *position*, from a per-class layout that only
grows, so adding an attribute, no longer using one, or moving one
between a parent and a child rewrites nothing at all — those are edits,
not operations ([Schema_Evolution.md](Schema_Evolution.md)). What is
here are the three operations that genuinely write instances — so none of
them can happen as a side effect of an import — and the two reports that
tell you whether to run them.

`layout` answers one row per position with a `kind`: `"assigned"` (a
current body assigns or declares it), `"unassigned"` (nothing assigns it
any more, but instances that have a value still read it), `"hole"` (a
position a drop freed). `report` is the repository-wide version, adding
`holding` — how many instances still carry a value — which is what a
decision to `drop` should rest on. Grail deliberately does *not* make an
unused attribute an import error: the rebuild runs in whichever session
imports the edited source first, which may be production, and a refactor
must not halt an application. The report is the record instead.

`drop` is the only thing that removes a stored value. It refuses while
any method still assigns the name (the next instance would bring it
back) and commits every `batch` instances, so a large class is handled
and an interrupted run is safe to repeat. `rename` is free when the new
name has no position yet — it relabels the position and touches no
instance — and moves values when the new name was already appended by a
deploy; it refuses when an instance holds a value under both names.
`compact` reclaims holes and is the one step that cannot be batched,
because every instance has to move together. `drop` and `rename` also
refuse a name this class only *inherits*, naming the class that handed
the position out: a layout is copied downwards, so freeing or
relabelling a position on a subclass alone would leave that one position
with two names.

**The class-level half** answers the three edits Grail refuses at import,
because each of them replaces the class object and would otherwise leave
its instances on the old one: a changed base, a class the source no longer
defines, and a class renamed. Each refusal is an `ImportError` naming the
class and its command. `rebase`, `rename_class` and `drop_class` rebuild the
module and move every instance onto the class the new source defines, by
**name** rather than by position, so an edit that also reorders or removes
attributes is safe. `drop_class` refuses while any instance exists, and its
count is what the repository *holds* — an object unlinked in an earlier
transaction is there until it is collected, so
`gemdb.admin.garbage_collect()` may be the step between. A computed base
(`class Point(namedtuple(...))`) is never refused. At module scope it now keeps
its identity across a rebuild like any other class (#1802); where it does not —
a namedtuple whose class could not be reused — it is a fresh class, and so is
its subclass, as before.

**A rename usually needs no call at all.** `__renamed__ = {"old":
"new"}` in the class body does the free relabel at import, beside the
edit that changes the name, and is a no-op on a repository that has
already caught up — so one source file deploys everywhere
([Schema_Evolution.md](Schema_Evolution.md) §3.5). What it will not do is
*move* values: if a deployed version already appended the new name, the
import refuses with an `ImportError` naming both, and `gemdb.schema.rename`
is how that migration runs, under a clean transaction of its own.

Every operation but `layout` scans the repository, and a scan aborts
first, so each refuses with `PendingChangesError` on a dirty session and
commits its own work. A refusal about the *request* — dropping a name the
class still assigns, naming an attribute that is not there, a rename that
would collide — is a `ValueError`, translated in Smalltalk for the reason
the administration primitives translate theirs: a Smalltalk
`ImproperOperation` raised inside Python code is not a Python exception
and tears through `except Exception`. The repository-wide report is an env-1 method on
the kernel `Repository` instance (`Repository.gs`), for the reason the
administration primitives are: a unary method on a *module* class is
performed by a bare attribute read, so a module-level spelling would run
a full repository scan from `inspect.getmembers(gemstone)`.

### `gemdb.modules` — which file a module name stands for

```python
import gemdb.modules

gemdb.modules.relocate("models")   # same module, it moved: then import it, then commit
gemdb.modules.forget("models")     # a different module under the name: un-deploy it
```

A deployed module name stands for one source file in the repository
([Persistent_Modules_and_Classes.md](Persistent_Modules_and_Classes.md) D10).
An import that finds a *different file with different source* under that name
raises `ImportError` and names both paths and both commands. Without that,
two programs that each have a `models.py` would take turns rebuilding one set
of classes under each other's stored objects. `relocate` writes nothing; the
next import of the name in this session from a new file rebuilds the module in
place from that file and records it, whether or not its source changed (an
unchanged module is otherwise warm-bound and keeps naming the old file).
`forget`
scans the repository like `gemdb.schema.drop_class`, so it refuses on a dirty
session, refuses (`ValueError`) while instances of the module's classes exist,
and commits itself.

```python
gemdb.modules.deployed()           # every deployed module, as it was built, and what changed since
gemdb.modules.changes("models")    # what importing models.py now would change, definition by definition
```

Every build of a module from a file is recorded with Rowan, as the module's
definitions in file order: its statements, functions, and classes with their
methods (`GrailSourceModuleReader`; Rowan's `Rowan-SourceUnits`). A statement
that assigns one name, such as `RATE = 3`, is named by it. That record is what
both calls read.

- **`deployed()`** lists every module in every namespace: `app`, `name`,
  `path`, `fingerprint`, the `source` it was built from, `builtin`, and
  whether it is `dirty`. `edits` lists what was changed *in the database*
  since the build. A store that commits into a user module's globals is an
  edit of the definition it replaces (`m.price = f`, `m.RATE = 5`) or an
  addition (`m.NEW = 1`), told to Rowan again only when what it is told
  changes (`importlib class >> ___noteEditOf___:global:value:removed:`). An
  edit's `new` text is the `def`'s source when the new value is a function
  that a notebook cell, a GemDB Shell line or an `exec()` of this session
  defined (each doit's source is kept, weakly, for as long as the doit lives:
  `ModuleAst class >> ___rememberDoitSource:for:`), and `None` for anything
  else: data, a lambda, a function imported from elsewhere.
  Deleting what the database added, or a rebinding of a def the file made,
  takes the edit back. Not edits: the module's own body running, binding it
  in a new session, a dunder, a name listed in `__persistent__` (changing
  those is what they are for), and anything in a module that ships with
  Grail, whose globals are session-local. Class attributes are session-local
  too (D3 in Persistent_Modules_and_Classes.md), so patching a class records
  nothing.
- **`changes(name, app=None)`** reads the file the module was built from and
  answers what importing it now would change: `kind` (`added`, `changed`,
  `removed`), `name` (`price`, `Policy.renew`, `RATE`, `statement 3`), and the
  `old` and `new` text. `[]` means the file is what was deployed.

Building the module again, by an import that finds its file changed or by
`importlib.reload`, records the new source and clears its edits. A Rowan older
than the source registry (before Rowan `masterV4` `8bc7230dc`) records nothing,
and `deployed()` raises `NotImplementedError`. A Rowan without per-definition
edits (before `c11ed55ea`) marks the whole module `dirty` with no `edits`.

### `gemdb.use_namespace` — your globals are the database

```python
import gemdb
gemdb.use_namespace("shop")   # first, before the program's own imports
import models                 # shop's models, whatever other namespaces call theirs
```

A named namespace gives a program two things
([App_Namespaces_Design.md](App_Namespaces_Design.md)): its top file's globals
persist from run to run (below), and the modules it imports are deployed apart
from every other program's. Two programs that each have a `models.py` can both
be deployed, each with its own classes, where without namespaces the second
import is refused (D10 above). **The file decides where a module goes, not its
name:** the modules that ship with Grail (the standard library, the vendored
frameworks, `gemdb` itself, all under `src/python/`) stay in the shared base
every namespace uses, and anything else, a venv's packages included, belongs to
the namespace. So a program's own `json.py` and the stdlib's `json` can both be
deployed.

`use_namespace` comes before the program's own imports. In a top file it must
be the first statement after the docstring and imports, and the file then runs
again from the top in the namespace, so that its globals are the namespace's
(below); the imports before it are found already loaded and the call does
nothing the second time. Anywhere else in a top file it raises `RuntimeError`.
It also raises `RuntimeError` once a module that would belong to the namespace
is already imported (naming it), or when the session is already in a
different namespace; the same name again does nothing. A new namespace is created in the
current transaction and kept by the next commit, as an import is.
`gemdb.namespace()` answers the current namespace's name, or `None`.
`./grail --namespace shop shop.py` and `GEMDB_NAMESPACE=shop` choose the
namespace before the script's first line.

The name is deliberately not "app": Django, which Grail vendors, already has
apps, and one GemDB namespace would hold several of them.

**In a named namespace, the top file's globals are the database.** The script
run as `__main__` is the namespace's canonical top file, and its globals are
persistent, with GemStone's semantics:

```python
import gemdb                        # run with ./grail --namespace shop shop.py
__transient__ = ["conn"]            # session state: never committed

conn = open_connection()            # rebound by every run
if "orders" not in globals():
    orders = []                     # first run only; later runs find it
orders.append(Order("widget", 3))
gemdb.commit()
```

- **Each run starts with the globals of the last commit.** The top file's
  classes keep their identity from run to run, so an object stored by one
  run is an instance of the class the next run defines. After an edit, it
  runs the edited methods.
- **An assignment is a write**, visible at once in the session and to other
  sessions after a commit. A store of the object a global already holds (or
  of an equal string, int or tuple of them) is skipped, so a re-run of an
  unchanged top file writes nothing.
- **`gemdb.abort()` reloads the committed values.** A rebound global reads its
  committed value again, and a global first bound since the commit is gone.
- **`__transient__` names the exceptions**: those globals are kept per
  session, never committed, left alone by an abort, and unbound in each new
  session, so the top file's own assignment rebinds them. It works in any
  module, not only in a named namespace. Outside one, a module's globals stay
  per-session unless D4's `__persistent__` names them.
- **`gemdb.root` in a named namespace is a view of these globals**:
  `gemdb.root["orders"]` is the global `orders`. Dunder names are left out of
  iteration. A session that joins the namespace without running the top file
  (a worker, a shell) sees the committed globals. Before the top file has run,
  the root reads as empty and refuses writes.
- **A namespace has one top file.** A different file run as `__main__` in the
  same namespace is refused, as D10 refuses any module.
- **`Final` initializes once.** A module-level `app: Final = Flask(__name__)`
  (or `Final[T]`, or `typing.Final`) that finds its name already bound in
  persistent globals keeps the committed value and **does not evaluate the
  right-hand side**, like Clojure's `defonce`. So re-runs write nothing for it,
  and several sessions starting the program cannot conflict on it. Where the
  globals start empty (a first run, a session-local `__main__` outside a named
  namespace, every CPython run) the statement runs as written. This is the one
  departure from CPython: the initializer is skipped on a re-run, which is the
  point.

**A first namespace, start to finish:**

```bash
./grail --namespace shop shop.py    # first run: classes built, globals committed
./grail --namespace shop shop.py    # re-run: same objects, nothing rebuilt
$EDITOR shop.py                     # add a field to Order
./grail --namespace shop shop.py    # Order rebuilt in place; stored orders keep working
```

and from any session, `gemdb.use_namespace("shop"); gemdb.root["orders"]` reads
the same list. `gemdb.admin.namespaces()` lists the namespaces, and
`gemdb.admin.drop_namespace` removes one.

Not yet: the commit-time error for session-bound objects (the design's cut 5).
Today a socket, a lock or an open file in a committed global commits without
complaint and is useless in the next session, so name such globals in
`__transient__`.

### `gemdb.sessions` — who is connected

```python
import gemdb.sessions

gemdb.sessions.current()   # {"session_id", "user", "pid", "host", "name", "current"}
gemdb.sessions.all()       # every session, the system's own gems included
```

`name` is set for the system's service gems (`"symbolgem"`, ...) and
`None` for ordinary logins. Backed by `gemstone.session_serial` /
`session_ids` (accessors) and `gemstone.describe_session(serial)`.

### Still reserved

* `gemdb.stats` — cache and I/O statistics, for diagnosis.
* `gemdb.locks` — if ever exposed: `with gemdb.locks.write(obj):`,
  the `threading.Lock` idiom.

Also deliberately deferred: queries and indexed collections (the
feature Mongo users will ask for first — it deserves its own design,
not a bolt-on) and restore (it is not a live-session operation). Schema
evolution for persistent instances of user classes was on this list and
is now `gemdb.schema`, above.

## Testing

* `tests/scripts/runGemdbTest.gs` (wired into `run_tests.sh` as
  `gemdb`) — the single-session surface plus the fresh-session
  properties, two logins, leaves the repository clean. Includes a refused
  commit (a stored generator) through `commit()`, the block and the
  retrying decorator: `SessionStateError`, the abort it needs, no retry, and
  the path it names (through dict keys, a list index and an attribute). Also
  `deploy_check` finding a new socket inside a committed, written dict. Commits and
  aborts, so it cannot be an SUnit test.
* `tests/scripts/runSchemaTest.gs` (wired in as `gemdb-schema`) — the
  `gemdb.schema` surface over a two-class fixture: the three layout
  kinds, the report's holding counts, the dirty-session refusals, a
  batched drop, a relabel-rename, a compaction and the declared
  `__renamed__` over a committed class, with its two import refusals.
  Commits, for the same reason.
* `tests/scripts/runModulePathTest.gs` (wired in as `module-source-path`) —
  the D10 rule over a deployed fixture with a committed instance: a different
  file refused (and the session left clean), an identical copy accepted,
  `forget` refused while the instance exists and succeeding on a module with
  none, then in a fresh session `relocate` rebuilding a moved, edited file in
  place under the stored instance, and the old file refused afterwards; and
  `relocate` of an UNCHANGED module whose old file is deleted recording the
  new file, so reload and an edit there both work (issue #1734).
* `tests/scripts/runAppNamespaceTest.gs` (wired in as `app-namespaces`) — two
  namespaces each deploy a module of one name from their own file, unrefused,
  and store an instance; a fresh session rejoining the first namespace
  warm-binds its module without writing, both stored instances keep their own
  namespace's class and code, the other namespace's file is the foreign one
  within the first, a second `use_namespace` is refused, and `GEMDB_NAMESPACE`
  chooses the namespace for a `runPath:` script. Then
  `gemdb.admin.namespaces()` lists them, `drop_namespace` refuses a namespace
  whose module holds a stored instance, the session's own namespace and an
  unknown name, and drops a namespace with a class and no instances.
  `AppNamespaceTestCase` covers the in-session half, and
  `test_grail_launcher.sh` the `--namespace` option.
* `tests/scripts/runAppMainTest.gs` (wired in as `app-main`) — `__main__` in a
  named namespace over three sessions. The first run commits; a transient global is never
  committed. An unchanged re-run runs over the committed globals, writes
  nothing, keeps its stored object and rebinds the transient. `gemdb.root` is
  the globals (the rabbits double through it). An abort reloads a rebound
  global, unbinds a new one and leaves a transient alone. After an edit, the
  stored instance and a new one share the rebuilt class. A different top file
  in the namespace is refused. A module-level `Final` evaluates on the first run and
  keeps its committed value, without evaluating, on the re-run and after the
  edit.
* `tests/scripts/runClassTransientTest.gs` (wired in as `class-transient`) —
  class-level `__transient__` over two sessions. A deploy audit before the
  deploying commit finds nothing in a module global holding a transient socket;
  the committed object stores no socket and no `_sock`; a store on a committed
  object is not a write and survives an abort. In a new session
  `__session_init__` rebuilds the attribute once per object, through a dict in
  `gemdb.root`, a subclass, and a deployed module's global. A transient class
  attribute (`_cache = {}`): mutating the session's copy is not a write and
  leaves the committed template empty; a new session gets a fresh copy; and
  `deploy_check` names a committed class-body dict written in place, but not
  the transient one. Forgetting the module prunes the seeding registry.
  `ClassTransientTestCase` covers the in-session half: layout, `vars()`, `del`,
  the subclass union, which names are class attributes, and the three errors.
* `tests/scripts/runClassSchemaTest.gs` (wired in as `gemdb-class-schema`)
  — the class-level half over a fixture module with a committed instance:
  the refusals for a changed base, a removed class and a renamed one, and
  `rebase`, `drop_class` and `rename_class` answering each. Session 2 checks
  that a fresh session then imports the edited source cleanly.
* `tests/scripts/run_gemdb_conflict_test.sh` /
  `runGemdbConflictRpc.gs` (wired in as `gemdb-conflict`) — two RPC
  sessions interleaved with `set session:`; a real write-write conflict
  through the block path, the `ConflictError` contract (`aborted=True`,
  live objects, session usable afterward), and the retry decorator.
