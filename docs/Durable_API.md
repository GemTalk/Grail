# A native durable API for GemDB

**Status:** proposal (2026-12-17). It replaces drop-in compatibility as the
goal, so [Temporal_Compatibility.md](Temporal_Compatibility.md) becomes the
record of what drop-in would have cost. Its 1.38.0 research feeds the
migration kit (§7) here. Builds on the spike in
[Durable_Execution.md](Durable_Execution.md).

**Checked against:** `dbos` 3.8.0 and `restate-sdk` 1.6.0 (the current
PyPI wheels, read from source) and `temporalio` 1.38.0.

---

## 1. The decision in one paragraph

Go after Temporal's customers without copying Temporal's architecture.
Temporal, DBOS and Restate all replay because none of them can freeze a
running stack and resume it elsewhere (Durable_Execution §1). Temporal adds
a second cost on top: workflow code runs in a worker, away from both its
history and the application's data. On GemDB, code runs inside the database
through Grail, so GemDB's API should look like the systems built on that
premise: **DBOS's
shape** (a library, decorators, plain sync functions, the database as the
only infrastructure), at **Temporal's capability level** (timers that cost
nothing while waiting, messages, queues, schedules, children, entities, and
operations tooling). The mechanism underneath stays GemDB's own: commit the
live stack and resume it, with no journal replay. A Temporal team changes
its code, mostly mechanically (§7). It does not rewrite its logic.

## 2. What dropping drop-in buys

| Constraint under drop-in | Without it |
| --- | --- |
| Workflows must be `async def`, so durable coroutines became the gate (Temporal_Compatibility §3: a rewrite of Grail's coroutine codegen, or GemStone fixes) | **Workflows are plain `def`.** The spike already makes those durable. Async *steps* still work (§4.2). Async workflows move to a later phase. |
| A gRPC gateway answering part of Temporal's `WorkflowService` | No gateway for workflows. Outside callers reach GemDB through the HTTP that the app serves in Grail, plus a thin client (§4.8). |
| Copy arguments by default, to match Temporal's serialization | **Pass by reference by default.** A workflow operates on *the* `Order`. That is the durable-state pitch. |
| Accept 148 names, many of them ignored (`unsafe.*`, `patched`, `is_replaying`, the sandbox, 49 `Worker` options) | Leave them out. There is no replay, so there is nothing for them to configure. |
| Match Temporal's failure semantics (suspend on task failure) | Choose per workflow (§5.4) |

The cost is real. Moving to GemDB becomes a port and is no longer a
redeploy, and GemDB code no longer runs on Temporal. §7 keeps the port
small, and §9 lists the lock-in risk.

## 3. Who we copy, and for what

All three systems the spike named do *durable functions*. They differ in
where the code runs and how it recovers:

| | Temporal | DBOS | Restate | **GemDB** |
| --- | --- | --- | --- | --- |
| Shape | SDK + worker fleet + Temporal cluster | library in your app, plus Postgres (or SQLite) | SDK handlers + the `restate-server` binary | library in your app, and the app runs *in* the database |
| Recovery | replay event history | re-run the workflow from the top, returning recorded step outputs | replay the invocation journal | **resume the committed stack** |
| Determinism rule | yes | yes, for workflow code | yes, outside `ctx.run` | **none** |
| Waiting a day costs | nothing (the workflow is evicted) | **a thread** in open source; parking is `suspend=True`, which is proprietary Transact Enterprise (`dbos/_enterprise.py`) | nothing (the invocation suspends) | nothing (a committed continuation) |
| App state in the same transaction as progress | no | yes, for `@datasource.transaction` steps in the same Postgres | per-object K/V state only | **yes, for every object** |

**DBOS is the model for the API.** It is the closest in shape: in-process,
database-backed, no orchestration server. Its vocabulary (`@workflow`,
`@step`, `send`/`recv`, `set_event`/`get_event`, `Queue`, `fork_workflow`)
is small, and it is the one a team that has looked for a lighter option
than Temporal will most likely have met. Copying the shape lowers the
learning cost.

**Restate is the model for entities and external completion.** Its
`VirtualObject` (keyed state with serialized handlers), `DurablePromise`
and awakeables (a workflow waits for something outside to complete it),
and durable service-to-service calls are cleaner than Temporal's
equivalents (the entity-workflow pattern, async activity completion).

**Temporal sets the feature bar** customers will check against (§6):
retry policies, timeouts, queue routing, schedules, cancellation,
visibility, and a UI.

## 4. The API

One module, `gemdb.durable`, which replaces the spike's `durable`. The
names follow DBOS where DBOS has a name for the thing.

### 4.1 A whole workflow

```python
from datetime import timedelta
from gemdb import durable

@durable.step(retry=durable.Retry(max_attempts=5, backoff=2.0),
              timeout=timedelta(seconds=30))
def charge(order):                                   # external I/O: retried, result recorded
    return payments.charge(order.card, order.total,
                           idempotency_key=durable.step_key())

@durable.workflow
def fulfil(order):
    order.status = "reserved"                        # a GemDB object: commits with the next checkpoint
    receipt = charge(order)                          # a step: checkpoint after it
    durable.sleep(timedelta(hours=1))                # parks: no thread, no process
    if durable.recv("cancel", timeout=timedelta(days=2)) is not None:
        refund(order, receipt)
        return "cancelled"
    labels = durable.gather(ship.start(p) for p in order.parcels)   # children, in parallel
    durable.set_event("tracking", [l.tracking for l in labels])
    return "done"

h = fulfil.start(order, id=f"order-{order.id}")     # idempotent on id; commits; returns a Handle
h.send("cancel", "customer asked")                   # from any gem, any time
h.get_event("tracking", timeout=60)
h.result()
```

### 4.2 Definitions

| API | Meaning | Borrowed from |
| --- | --- | --- |
| `@durable.workflow(name=, timeout=, max_recoveries=, on_error="fail"\|"suspend")` | A durable function. Calling it inside a workflow runs it as a child and waits. Outside a workflow, it starts the workflow and waits for the result. | DBOS `@DBOS.workflow` (`max_recovery_attempts`) |
| `@durable.step(retry=, timeout=, queue=)` | A side effect: at-least-once, retried, its result recorded. **Only external I/O needs to be a step.** Writes to GemDB objects are already transactional. A step may be `async def`; it runs to completion on an event loop inside the gem. | DBOS `@DBOS.step`; Temporal activity options |
| `durable.Retry(initial=, backoff=, max_interval=, max_attempts=, non_retryable=[...], should_retry=)` | Temporal's `RetryPolicy` fields, plus DBOS's `should_retry` predicate | both |
| `durable.NonRetryable(...)` | An exception that a step raises to stop retrying | Temporal `ApplicationError(non_retryable=True)`, Restate `TerminalError` |

DBOS has three kinds of function: workflow, step, and transaction (a
datasource step that commits in the app's database). **GemDB has two.**
DBOS needs the transaction kind because only those writes share the
checkpoint's transaction. On GemDB every write does.

### 4.3 Inside a workflow

| API | Meaning | Borrowed from |
| --- | --- | --- |
| `durable.sleep(d)`, `sleep_until(t)` | Park. The gem is free, and any executor wakes the run. | all three |
| `durable.recv(topic, timeout=)` | Next message on `topic`, or `None` on timeout | DBOS `recv`, Temporal signal |
| `req = durable.recv(...); req.reply(value)` | Request and response; the caller side is `Handle.call` | Temporal update |
| `durable.set_event(key, value)` | Publish a value that anyone can read with `Handle.get_event` | DBOS events, Temporal query |
| `durable.stream(key).write(v)`, `.close()` | An append-only, offset-addressed stream that readers follow | DBOS `write_stream`/`read_stream`, Temporal `workflow_streams` |
| `durable.promise(name)` → `p.id`, `p.wait(timeout=)`; and `durable.resolve(p.id, value)` / `reject(...)` from anywhere | Completion from outside: webhooks, human approval | Restate `DurablePromise`/awakeable, Temporal async completion |
| `fn.start(*a, **kw)` → `Handle`; `durable.gather(handles)`, `durable.first(handles)` | Parallel children, and waiting for all of them or the first | DBOS `start_workflow`/`wait_first`, Temporal `gather` |
| `durable.checkpoint()` | An explicit commit point. Returns `True` when resumed after a crash. | the spike |
| `durable.info()`, `durable.step_key()` | Run id, attempt and parent. A stable idempotency key, `run_id:step_seq`. | DBOS `workflow_id`/`step_id` |
| `durable.cancelled()` | Polls for cooperative cancellation. Every durable call also checks and raises `durable.Cancelled`. | DBOS, Temporal |

Not needed: `workflow.now()`, `random()` and `uuid4()` (use `time`,
`random` and `uuid`; nothing replays); `patched()` (§5.3); and
`continue_as_new` (there is no history to truncate).

### 4.4 Handles: from anywhere in GemDB

`h = durable.get(id)`, or the return value of `start`.

| Method | Meaning |
| --- | --- |
| `h.id`, `h.status()`, `h.result(timeout=)` | status is `pending`, `queued`, `running`, `sleeping`, `waiting`, `suspended`, `done`, `failed` or `cancelled` |
| `h.send(topic, msg)`, `h.call(topic, msg, timeout=)` | a message, or a request that waits for `reply` |
| `h.get_event(key, timeout=)`, `h.stream(key)` | read published state |
| `h.cancel(reason)` | cooperative cancellation |
| `h.steps()`, `h.history()` | each step with its inputs, output, attempts and timings; and every event with its time and gem |
| `h.workflow`, `h.locals()` | **GemDB-only:** the live arguments and the parked frame's locals, read-only |

### 4.5 Queues and schedules

```python
emails = durable.Queue("emails", concurrency=20, per_gem=4,
                       rate=(100, timedelta(minutes=1)), partition_by=lambda u: u.tenant)
emails.enqueue(send_welcome, user, priority=5, delay=timedelta(minutes=10))
fulfil.start(order, queue=emails)

@durable.schedule("0 3 * * *", tz="UTC")             # cron; durable.schedules.create(...) at run time
def nightly_rollup(scheduled_at): ...
```

These are DBOS's `Queue` options (concurrency, worker concurrency, rate
limiter, partitions, priority, delay). They cover what Temporal task queues
and `max_activities_per_second` are used for, apart from routing to other
hosts (§4.8). Schedules support `pause`, `trigger` and `backfill`, as both
DBOS and Temporal do. `durable.Debouncer` follows later; DBOS has one.

### 4.6 Entities: durable state with serialized access

```python
@durable.entity
class Cart:                                    # the instance IS the state: no get/set API
    def __init__(self, key): self.items = []
    def add(self, sku, qty): self.items.append((sku, qty))      # exclusive: one call at a time
    @durable.shared
    def total(self): return sum(price(s) * q for s, q in self.items)  # concurrent, read-only

Cart.ref("user-42").add("sku-1", 2)            # durable call: queued, exactly-once, from anywhere
Cart.ref("user-42").total()
```

This is Restate's `VirtualObject` and DBOS 3.8's `DurableObject`. Both give
an entity a key/value map (`ctx.get/set`, `DurableObjectState.get/set`). In
GemDB the entity is an ordinary persistent object, so its state is its
attributes. Temporal's equivalent is a long-running workflow with signal
handlers and periodic `continue_as_new`. Entity methods may call workflows
and steps.

### 4.7 Operations

`durable.list(status=, name=, started_after=, where=...)` returns `Run`
objects, so `where` can be any predicate, backed by GemStone indexes on the
common fields. Also `durable.cancel`, `resume`, `restart`, `delete`,
`fork(id, from_step=, version=)`, and `rewind(id, to_step=)` (DBOS 3.8 has
both `fork_workflow` and `rewind_workflow`).

### 4.8 The edges

* **Executors.** `durable.serve(queues=[...])` runs in any gem, and many
  runs share one gem. A parked run costs no process. A running run is one
  green thread.

  This changes a premise of the spike. The spike keeps "the current run"
  and its finished flag in per-session state (`gemstone.sessionDict('durable')`),
  so a gem runs one workflow at a time, and Durable_Execution §6 scales by
  adding gems. Many runs per gem means moving that state to per-process
  storage. Grail already stores per-process state in the `GsProcess`
  environment (`PyGeneratorBase` keeps `#GrailPyGenerator` and
  `#GrailExcState` there). The rule for a resumed process stays the same: a
  resumed stack runs in a new `GsProcess`, so it registers itself again,
  as `_park` does today.
* **HTTP ingress.** `durable.http(app)` mounts start, send, call, result,
  events, promises and entity calls on a Flask or FastAPI app running in
  Grail. Restate exposes every handler over its ingress the same way. This
  is how a CPython service, a webhook or another language starts or signals
  a workflow.
* **A thin CPython client**, `gemdb-durable`, over that HTTP. It provides
  start, send, call, result, get_event and resolve. It does not run
  workflows. This plays the role of DBOS's `DBOSClient`.
* **Remote steps, later.** `@durable.step(queue="gpu")` on a step that
  cannot run in Grail (CUDA, a library the shim cannot load) sends it to a
  small CPython worker that polls that queue over HTTP. This keeps
  Temporal's "activities run where they must" for the few steps that need
  it.

### 4.9 Testing

`durable.testing` provides an in-process executor, a **virtual clock**
(`clock.advance(days=2)` fires timers) and **crash injection**
(`crash_after(step=charge)` kills the run there and recovers it). Because
recovery resumes the stack and does not replay it, a recovery test runs the
real thing.

## 5. Semantics, stated once

### 5.1 Guarantees

Writes to GemDB objects are **exactly-once** with respect to workflow
progress: they commit with the next checkpoint or roll back to the last
one. Steps are **at-least-once**: a step that ran after the last checkpoint
runs again on recovery, and `step_key()` is its idempotency key. This is
the DBOS guarantee, extended to every object.

### 5.2 Determinism

None is required, with one exception. `fork(..., from_step=n,
version=new)` (§5.3) re-runs a workflow on new code up to step `n`, so only
that operation needs the workflow to reach step `n` the same way. That is a
rule for one tool, not for every workflow.

### 5.3 Code versions

A parked run holds references to the methods it was executing, so **an
in-flight run finishes on the code it started with**, and new runs use new
code. Temporal calls this `PINNED`, and it needs Worker Versioning
infrastructure for it. DBOS gets it by recovering a run only on executors of
the same `application_version`. On GemDB it is the default, with nothing to
deploy.

Moving a run onto new code is `fork(id, from_step=n, version=new)`, which
works like DBOS's fork. GemDB already records every step's output for
`h.steps()`, so a fork re-runs the new function from the top and returns
recorded outputs for steps before `n`. This gives a fix-forward path that
works with continuations. Temporal_Compatibility §6.3 had found continuations
alone could not provide one.

### 5.4 Errors

By default, an exception that escapes a workflow fails it (DBOS's
semantics, and the least surprising). `on_error="suspend"` gives Temporal's
behaviour instead: the run is held at its last checkpoint until it is
resumed, typically after a deploy or a fork. When a step exhausts its
retries, its exception is raised inside the workflow, where ordinary
`try/except` handles compensation.

### 5.5 Arguments

Arguments are passed by reference. A workflow and its caller see the same
objects, with GemStone's transactions as the concurrency control: a
conflicting checkpoint retries. `start(..., copy=True)` gives value
semantics where they are wanted. Data crossing HTTP is JSON (or pydantic,
which Grail runs).

### 5.6 The step record: a journal, but not for recovery

This reverses one of the spike's claims. Durable_Execution §5 lists "no
step journal" as a gain over replay systems, because a step's result is a
local in a committed frame. That is still how *recovery* works: a resumed
stack already holds every result it computed, and nothing is looked up.

But `gemdb.durable` does keep a record of each step (its inputs, output,
attempts and timings), for two other reasons:

* **observability:** `h.steps()`, the console, and tracing;
* **`fork`:** re-running a run on new code returns the recorded outputs for
  the steps before `from_step` (§5.3).

The record holds outputs and inputs **by reference**, so it keeps those
objects alive for as long as the record exists. It therefore needs a
retention policy:

* a finished run's step record is dropped after a configurable retention
  period, which also bounds how far back `fork` can reach;
* `durable.delete` and `archive` drop it at once;
* a workflow can opt out with `@durable.workflow(record_steps=False)`,
  giving up `fork` for that run.

Where the record lives, how large it gets, and what retaining it costs the
garbage collector are phase 1 measurements.

### 5.7 Workflows compile on the IR path only

Durable_Execution §6 found that on the text codegen path
(`GRAIL_IR_CODEGEN=0`), loop bodies and many other constructs compile to
blocks, and which ones come back wrong after a resume changes from run to
run. The refusals cannot catch those cases. **`gemdb.durable` therefore
refuses to start or resume a workflow whose code was compiled on the text
path**, and names the function.

Telling the two paths apart needs a marker that IR codegen leaves on the
methods it compiles. Whether one exists already, or has to be added, is a
phase 1 question. The check runs over every frame between `_entry` and
the capture, the same walk that `_resume_hazard` does today.

## 6. Capability parity with Temporal

This is the list a Temporal customer checks. "Spike" means the capability
is already in `durable.py`.

| Temporal capability | GemDB | Phase |
| --- | --- | --- |
| Durable workflow, crash recovery | `@durable.workflow` (spike) | 1 |
| Activities: retries, timeouts, heartbeats | `@durable.step` with `Retry` and `timeout`; `durable.heartbeat()` for long steps (missing from the spike) | 1 |
| Timers and long sleeps | `sleep` (spike) | 1 |
| Signals | `send`/`recv` (spike) | 1 |
| Queries | `set_event`/`get_event`; `h.locals()` | 1 |
| Updates | `h.call` + `req.reply` | 2 |
| Child workflows, parallel fan-out | a call or `start`, and `gather`/`first` | 1 |
| Workflow ID uniqueness and reuse policy | `start(id=, on_conflict=)` | 1 |
| Cancellation | `h.cancel`, `durable.Cancelled` | 2 |
| Task queues, rate limits, concurrency | `durable.Queue` | 2 |
| Routing activities to specific hosts | remote steps | 3 |
| Schedules (cron, backfill, pause) | `@durable.schedule` | 2 |
| Async activity completion | `durable.promise` / `resolve` | 2 |
| Entity workflows | `@durable.entity` | 3 |
| Workflow streams (experimental in 1.38.0) | `durable.stream` | 2 |
| Versioning (`patched`, Worker Versioning) | pinned by default; `fork(version=)` | 1 (pinned), 2 (fork) |
| Reset workflow | `fork`, `rewind` | 2 |
| Visibility and search attributes | `durable.list(where=)` over objects, with indexes | 2 |
| Web UI and CLI | a console app served by Grail | 3 |
| Test environment with time skipping | `durable.testing` with a virtual clock and crash injection | 1 |
| OpenTelemetry, metrics | spans per run and step | 3 |
| Polyglot workers (Go, Java, TS) | HTTP ingress for *callers*. Workflows are Python. | 2 |
| Nexus (cross-namespace operations) | out of scope until asked for | — |

Temporal's limits have no counterpart here. There is no 51,200-event or
50 MB history cap and no 2 MB payload limit, so there is no
`continue_as_new` (Temporal_Compatibility §6.5).

## 7. The migration kit: how Temporal customers port

The pitch is "your logic stays and your infrastructure goes". The changes
are mostly mechanical:

| Temporal (`temporalio` 1.38.0) | GemDB |
| --- | --- |
| `@workflow.defn class W:` + `@workflow.run async def run(self, x)` | `@durable.workflow def w(x)`. A class with methods is also accepted. |
| `await workflow.execute_activity(act, x, start_to_close_timeout=t, retry_policy=p)` | `act(x)`, with `timeout=t, retry=p` moved onto `@durable.step` |
| `await workflow.execute_child_workflow(C.run, x)` | `c(x)` |
| `await asyncio.gather(*(execute_activity(...) ...))` | `durable.gather(act.start(x) for x in xs)` |
| `await asyncio.sleep(d)` / `workflow.sleep(d)` | `durable.sleep(d)` |
| `@workflow.signal def approve(self)` + `await workflow.wait_condition(lambda: self.ok)` | `durable.recv("approve")` |
| `@workflow.query def status(self)` | `durable.set_event("status", ...)`, or read the object |
| `@workflow.update` | `req = durable.recv(...); req.reply(...)` |
| `workflow.now()`, `random()`, `uuid4()` | `time`, `random`, `uuid` |
| `workflow.patched("x")` | delete it (runs are pinned) |
| `workflow.continue_as_new(...)` | delete it (loop) |
| `client.start_workflow(W.run, x, id=i, task_queue=q)` | `w.start(x, id=i, queue=q)`, or `POST /durable/w` from CPython |
| `Worker(client, task_queue=..., workflows=..., activities=...)` | `durable.serve(queues=[...])`. Code is deployed once into GemDB, not to each worker. |
| `activity.heartbeat(d)` | `durable.heartbeat(d)` |

**A codemod** (libcst) can do the mechanical rows: decorators, removing
`async`/`await`, moving activity options onto steps, and renaming calls.
Two things are manual:

* **Signal handlers become `recv` loops.** This is a real restructuring
  where handlers mutate state that a `wait_condition` watches. The
  codemod can flag the places but cannot rewrite them.
* **Activities that cannot run in Grail** become remote steps (§4.8).

**The proof** is to port `temporalio/samples-python` (MIT) with the
codemod and publish the diff size per sample, measured in lines changed
by hand. That number replaces "N of M pass unmodified" as the public
metric.

## 8. The gate is now the GemStone defects

Making workflows sync removes the durable-coroutine gate. What is left is
what the spike's own limits say (Durable_Execution §6), and both items are
GemStone's:

1. **Kermit 52132.** A block created before a capture keeps the old
   context after a resume. Today `durable` refuses to park inside
   `try`/`with`, or with a closure over the frame's locals. In this API,
   `try: charge(o) except PaymentError: compensate()` *is* a park inside a
   `try`, because every step checkpoints. That is the most common shape in
   durable code, so the refusal has to go. The fix belongs in the VM.

   If the fix cannot land in 4.0, the fallback is a Grail codegen
   workaround: emit `except`/`finally` handler blocks that capture nothing
   and read the frame's locals after the resume. This is unsized, and
   phase 0 sizes it.
2. **One leaked `debug` `GsProcess` per resume.** A checkpoint only
   *captures* the stack. The leak comes from *resuming* one (`value:`), and
   that happens on every wake from a park and on every crash recovery. The
   parks are `sleep`, `recv`, waiting on children, promises or a queue, and
   `call`. So the leak grows with a run's parks, not with its steps. A
   long-lived entity or a workflow looping on `recv` still parks without
   end, so the leak must be fixed, or the resumed process must be reclaimed
   safely.

Still open, with known remedies: a live generator across a checkpoint is
refused (`for row in reader: step(row)`). The workaround is a list or an
index loop, and the cure is the Option B codegen, which async workflows need
anyway (phase 4). An open file or socket across a checkpoint stays refused,
and correctly so: that is the session-local rule.

### How the spike's limits are covered

Each limit in Durable_Execution §6, and where this plan deals with it:

| Spike limit (Durable_Execution §6) | Where it is handled |
| --- | --- |
| Kermit 52132: parks inside `try`/`with`, or with closures over locals, are refused | phase 0 gate (item 1 above) |
| One leaked `debug` process per resume | phase 0 gate (item 2 above) |
| One workflow at a time per executor gem | phase 1: per-process run state (§4.8) |
| No heartbeat, so a step longer than the lease looks crashed | phase 1: `durable.heartbeat()` |
| Conflicts abort; the registry is a plain dict | phase 1: an `RcKeyValueDictionary` registry, and a retry on conflict |
| No audit: the refusal names an object, not the local that holds it | phase 1: `CheckpointError` names the frame and the local, by walking the captured frames |
| The text codegen path is unreliable | phase 1: workflows run on IR only (§5.7) |
| Cancellation is not implemented | phase 2: `h.cancel`, `durable.Cancelled` |
| A live generator at a checkpoint is refused | still refused. The workaround is a list or an index loop. Phase 4 cures it with compiled resumable frames. |
| Native code | no action: the multi-gem test passes with `GEM_NATIVE_CODE_ENABLED=2` |

**What phase 0 has to measure:**

* the cost of one checkpoint (capture plus commit) at realistic stack
  depths, against DBOS's one row write per step on Postgres;
* stored bytes per parked run;
* runs per gem;
* how many parks a long-lived run makes per day, which sets the leak's
  growth rate until it is fixed.

## 9. Plan

| Phase | Deliverable | Done when |
| --- | --- | --- |
| **0: gate** | 52132 and the resume leak agreed with GemTalk, or the codegen workaround sized; the checkpoint cost and density measurements; a census of how much Temporal activity code imports in Grail (samples-python activities) | `park_shapes` passes all 21 shapes with the `try`/`with` refusals removed; measurements recorded |
| **1: core** | `gemdb.durable`: workflow, step, Retry, sleep, send/recv, events, start/Handle, ids, gather/first, heartbeat; many runs per gem (per-process run state); an Rc registry with retry on conflict; a timer index; pinned versions; the step record and its retention; the IR-only check; a checkpoint audit that names the local; `durable.testing` with a virtual clock and crash injection; the spike retired | the spike's six-gem test rewritten on the new API; a kill -9 matrix over every primitive |
| **2: Temporal parity** | queues, schedules, promises, streams, call/reply, cancellation, list/cancel/resume/fork/rewind, HTTP ingress, the CPython client | every phase-2 row of §6 has a test. A CPython service starts and signals a workflow over HTTP. |
| **3: durable state and ops** | entities, the console, OpenTelemetry, remote steps; the migration kit (codemod, guide, ported samples) | samples-python ported, with the hand-edit diff per sample published |
| **4: async workflows** | `async def` workflows on compiled resumable frames (Temporal_Compatibility §3, option B), which also makes generators durable | the same tests, written async |

## 10. Decisions needed

1. **Sync-first.** Async workflows wait for phase 4, and async *steps* work
   from phase 1. Is that acceptable for Temporal teams, whose workflows are
   all `async` today? The codemod removes the `await`s, but the team still
   has to accept the change.
2. **GemTalk.** Fixing Kermit 52132 and the resume leak is now the critical
   path, not a nice-to-have.
3. **The API's name and home.** Proposed: `gemdb.durable`, which replaces
   `durable`. Should we use DBOS's names verbatim where they exist
   (`set_event`, `recv`, `Queue`)? This proposal does, to reduce the
   learning cost.
4. **Pass by reference as the default**, with `copy=True` as the opt-out.
5. **Remote steps**: build them in phase 3, or tell customers whose steps
   cannot run in Grail that GemDB is not for them yet?
6. **Positioning against DBOS.** It is the closest competitor and the
   template for the API. The differences to lead with:
   * no determinism rule;
   * parked runs cost nothing, which DBOS charges for;
   * every object, not only datasource steps, shares the checkpoint's
     transaction;
   * entities whose state is real objects.

   Each of these needs a demo before it goes in external material.
