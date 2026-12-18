# Temporal's Python API on GemDB

**Status:** superseded as the direction by [Durable_API.md](Durable_API.md)
(2026-12-17). That proposal drops the drop-in goal in favour of a native
API. This document stays as the record of what drop-in would cost, and as
the `temporalio` 1.38.0 research that the migration kit builds on.

**Original status:** proposal (2026-12-17). Nothing here is built. It builds on the
spike in [Durable_Execution.md](Durable_Execution.md) and says what has to
change underneath it.

**Checked against `temporalio` 1.38.0**, the current release (PyPI,
2026-12-09; sdk-core 0.13.0). The API inventory below comes from that
wheel's source, not from memory. Server limits come from Temporal's
published docs. Appendix A lists what the check changed.

**Goal.** A team running Temporal moves its Python workflows to GemDB
without rewriting them: `from temporalio import workflow, activity`, the
decorators, `execute_activity`, signals, queries and the client calls all
behave as they do on Temporal. Then GemDB offers more than Temporal does,
because the workflow engine and the application database are one system,
so durable execution and durable state commit in the same transaction.

**Related:** [Durable_Execution.md](Durable_Execution.md) (the continuation
spike and its limits), [GemDB_Module.md](GemDB_Module.md),
[Persistent_Modules_and_Classes.md](Persistent_Modules_and_Classes.md)
(deploying code once for every gem), [Support_Pydantic.md](Support_Pydantic.md),
[Concurrency.md](Concurrency.md).

---

## 1. The position: GemDB as the durable backend

A Temporal deployment has three stateful parts: the Temporal cluster, its
persistence store (Cassandra, Postgres or MySQL), and the application's own
database. Workflows coordinate, and the application database holds the
business data. These are two stores with no shared transaction, so an
activity that writes the application database is at-least-once with respect
to the workflow that called it. Every Temporal user ends up designing
idempotency keys to cover that gap.

GemDB folds all three into one:

| Temporal stack | GemDB |
| --- | --- |
| Temporal server (frontend, history, matching, timers) | executor gems plus persistent `Run`, task-queue and timer objects |
| persistence store holding event histories | the workflow's live state as committed objects. There is no history to replay. |
| application database | the same repository. A workflow's state and the business objects it changes commit together. |
| workflow worker fleet, with code deployed to each worker | code deployed once into the repository, which every gem sees ([Persistent_Modules_and_Classes.md](Persistent_Modules_and_Classes.md)) |

The pitch has two halves, and the order matters:

1. **Drop-in.** Temporal Python code runs unchanged. This is how teams get
   in, and §§3–7 are about it.
2. **What Temporal cannot do** (§8): exactly-once activities when the effects
   stay in GemDB, workflow state you can query as objects, no history-size or
   payload limits, no replay or determinism tax, and in-flight runs that keep
   running the code they started with. This is why teams stay.

Code written to Temporal's rules runs on GemDB. Code that uses the GemDB
extras does not run on Temporal. That one-way door is deliberate, and §10
lists it as a decision.

## 2. What "drop-in" has to cover

A Temporal Python application touches four surfaces, and each runs in a
different place:

| Surface | Typical code | Where it runs today | Where it runs on GemDB |
| --- | --- | --- | --- |
| **Workflow definitions** | `@workflow.defn` classes, `async def run`, signal, query and update handlers | Temporal worker (CPython), sandboxed, under replay | **In the gem (Grail)**, as persistent objects. This is the core of the work. |
| **Activities** | `@activity.defn` functions calling HTTP, S3, SQL, LLM APIs | Temporal worker (CPython) | In the gem when Grail can import them. Otherwise in **CPython activity workers that are unchanged** (§7). |
| **Client** | `Client.connect`, `start_workflow`, `handle.signal`, `handle.result` | the application (FastAPI, Django, cron, scripts) | In the gem for Grail apps. For CPython apps, the **unmodified `temporalio` client** talking to a GemDB gateway (§7). |
| **Ops** | Temporal Web UI, `temporal` CLI, metrics, schedules, the testing environment | Temporal server and tooling | Visibility and a synthesized history behind the same gateway (§7, phase 3) |

Workflow code is the part that has to run in Grail, and it is usually the
easiest code to move. Temporal's sandbox (on by default: `@workflow.defn(sandboxed=True)`)
already pushes it towards pure orchestration with few imports. Activities
are where the CPython ecosystem lives (boto3, httpx, SQLAlchemy, vendor
SDKs). Requiring those to run in Grail would make "drop-in" false for most
teams, so activities must be able to stay in CPython.

Two findings from 1.38.0 qualify "few imports":

* **pydantic models as workflow arguments are common**
  (`temporalio.contrib.pydantic.pydantic_data_converter`). Grail already
  runs `pydantic.BaseModel` through the CPython shim
  ([Support_Pydantic.md](Support_Pydantic.md), phases 0–6). That turns a
  likely blocker into a test to run.
* **AI-agent workflows import heavy SDKs into the workflow itself.** 1.38.0
  ships contrib integrations for OpenAI Agents, LangGraph, Google ADK,
  Strands, Deep Agents and LangSmith, and the agent loop runs as workflow
  code. These are the workflows least likely to import in Grail. They are
  also the fastest-growing Temporal Python use, so the phase 0 import
  census (§9) has to include them.

## 3. The gate: durable coroutines

The spike makes a *synchronous* function durable. **Every Temporal workflow
is `async def`**, and every suspension point is an `await`:

```python
@workflow.defn
class Fulfil:
    @workflow.run
    async def run(self, order: Order) -> str:
        try:
            await workflow.execute_activity(charge, order,
                                            start_to_close_timeout=timedelta(seconds=30))
        except ActivityError:
            await workflow.execute_activity(release, order, ...)   # compensation
            raise
        await workflow.wait_condition(lambda: self.approved, timeout=timedelta(days=2))
        await asyncio.gather(*(workflow.execute_activity(ship, p, ...) for p in order.parcels))
        return "done"
```

The spike cannot make this durable today, for three reasons, all checked
against the code:

1. **A Grail coroutine is a `GsProcess` plus two Semaphores**
   (`PyGeneratorBase`, `_forkBody`). Neither class can be persisted, so a
   commit refuses them (Durable_Execution §6, first limit).
2. **`await` chains span processes.** `PyGeneratorBase >> ___grailAwait___:`
   delegates through `___yieldFrom___:`, so `run` awaiting a helper coroutine
   that awaits an activity future is three processes, one per coroutine. A
   continuation copies only the stack of the process that captured it.
3. **`try/except` around an `await` is refused** (`durable._resume_hazard`,
   Kermit 52132). In Temporal code that is not an edge case. It is how sagas
   and compensations are written, and it appears in most of the samples.
   `async with`, and `wait_condition(lambda: self.x)` closing over `self`,
   are the next most common shapes that sit near the same defect.

So the first deliverable is not the API. It is **making an `async def`
suspended at an `await` committable, correct across a resume, and
resumable in any gem.** There are two ways to get there.

### Option A: stackful tasks on continuations (extends the spike)

* In a durable context, `await <fresh coroutine>` runs the callee's body
  **inline on the awaiting stack**. Grail's old class-side `___grailAwait___:`
  already did this. The whole `await` chain is then one stack.
* Each asyncio task (`run`, every `create_task` or `gather` member, every
  signal or update handler) runs on its own forked process whose base frame
  is `_entry`. A durable future's `__await__` captures a continuation and
  parks the task. The event loop is a persistent scheduler object that is
  never on the stack.
* A quiescent workflow is then: the instance object, a set of
  `{task: continuation, awaiting: future}`, and the futures. All of it can
  be committed.

**Cost:** small. Most of it is already in `durable.py`.
**Blocked on GemTalk:** Kermit 52132 (stale `VariableContext` in blocks
created before capture), without which `try/except/finally/with` across an
`await` stays refused. Also the leak of one `debug` `GsProcess` per resume
(Durable_Execution §6), which becomes one leaked process per `await`.
**Leaves open:** fixing a stuck workflow by deploying new code (§6.3). A
continuation pins `GsNMethod`s and instruction pointers, and remapping a
frame onto recompiled code is not tractable.

### Option B: coroutines as heap frames (a codegen change)

* Compile `async def` (and generators and async generators) into
  **resumable frame objects**: locals in slots, a resume label, and a
  `step(value)` method that dispatches on the label. This is the
  [regenerator](https://github.com/facebook/regenerator)/C# state-machine
  transform. It can be done as a Python-AST-to-Python-AST rewrite ahead of
  the existing IR codegen, so everything downstream stays the same.
* A suspended coroutine is then an ordinary object. Standard asyncio
  `Task.__step` drives it with `coro.send()`, and the workflow event loop is
  ordinary Python. No continuations are needed for Temporal at all.
  Temporal does the same thing on its side: its workflow runtime,
  `_WorkflowInstanceImpl`, is itself an `asyncio.AbstractEventLoop`
  subclass that drives the workflow's coroutines. GemDB's loop takes its
  place, and makes the loop and its tasks persistent.

**Cost:** large, and it touches shared machinery (`Grail-PythonAst`, so
tier 2 in CLAUDE.md terms). `try/finally/with`, loops and comprehensions
that cross an `await` are the hard part, as they were for regenerator.
`test_coroutines`, `test_generators` and `test_asyncgen` in the CPython
suite are the gate.
**Gains:** it does not depend on 52132 at all, because each `step()`
creates fresh handler blocks. It also does not depend on the process leak.
**Generators become durable** (Durable_Execution §6, first limit, closed).
A suspended workflow can be read and migrated as a set of named locals at a
named await point, which is what fix-forward (§6.3) needs. A gem can drive
thousands of workflows without a `GsProcess` each. And generators may well
get faster than a process switch per `next()`, which should be measured.

### Recommendation

**Lean B as the end state, and decide at gate G1 (§9) on measurements.**
The deciding criteria:

1. Correctness of the 21 park shapes in `tests/durable/park_shapes.py`, plus
   their `async` equivalents, with **no refusals**.
2. Cost of one park-and-resume, and stored bytes per parked task.
3. Whether a parked run can be moved onto a recompiled workflow method.

Whichever option is chosen, write the API layer (§§4–5) against a small
internal interface (`park(task, future)`, `resume(task, value | exception)`,
`snapshot(workflow)`) so that A can carry phase 1 while B is built.

If GemTalk can fix 52132 and the resume leak in 4.0, A becomes a viable
product path and not only a stopgap. Since that is a GemTalk product
decision, it is listed in §10.

## 4. How Temporal concepts map onto GemDB

| Temporal | GemDB realization | Note |
| --- | --- | --- |
| Namespace | a `gemdb.use_namespace` namespace | already exists |
| Workflow Execution (`workflow_id`, `run_id`) | persistent `Run`. `workflow_id` is unique among open runs in an `RcKeyValueDictionary`; `run_id` is a UUID | id reuse and conflict policies are checked at `start` |
| Workflow instance (`self`) | **a persistent object**. Signal handlers mutate it, and queries read it | the center of the durable-state story |
| Event History | **not used for execution.** An append-only audit log of the same events, for UI, CLI and debugging | §6.4 |
| Workflow Task / activation | an executor leases the run, steps every ready task until all are parked, and commits | one commit per activation |
| Task Queue | a persistent `RcQueue` per name, and an executor serves a set of queues | routing matters mainly for activities |
| Activity Task | a record in its queue: attempt, retry policy, timeouts, heartbeat details, lease | retries and backoff are computed when scheduling, not by the worker |
| Timer (`asyncio.sleep`, `workflow.sleep`, `wait_condition` timeout, every activity timeout) | an entry in one **timer index** ordered by fire time | replaces `_pick`'s scan of every run |
| Signal | appended to the run's `RcQueue` inbox; the handler runs as a task at the next activation | Rc, so a sender never conflicts with the activation's commit |
| Query | **read-only call on the instance object in any session, which then aborts** | no replay and no worker round trip |
| Update (+ validator) | the validator runs read-only; the handler runs as a task; the caller waits on the update's result record | |
| Child workflow | a `Run` with a parent link and a parent-close policy | |
| `continue_as_new` | close this run and start a new run with the same `workflow_id` | must exist because code calls it; GemDB has no history growth that would require it |
| Cancellation | a cancel request marks the run; the parked task's future resumes with `asyncio.CancelledError` | covers the spike's missing cancellation |
| Local activity | runs inline in the activation and commits with it | this is the spike's unbuilt `@step` |
| Standalone activity (`Client.start_activity`, `execute_activity`, `list_activities`) | an activity record with no parent run: the same queue, retry and timeout machinery | new since the first draft. Temporal markets it as durable job processing |
| Worker Versioning: `@workflow.defn(versioning_behavior=PINNED \| AUTO_UPGRADE)` | `PINNED` is GemDB's default: a parked run keeps the code it started with. `AUTO_UPGRADE` is frame migration (§6.3) | Temporal's own vocabulary for the property §8.5 claims |
| `workflow.info().is_continue_as_new_suggested()`, `get_current_history_length()`/`_size()` | `False`, and the audit log's length and size | there is no history limit to approach |
| Schedules, cron | persistent schedule objects and a scheduler executor | phase 3 |
| Search attributes, `list_workflows(query)` | indexed attributes on `Run`, plus a parser for Temporal's list-filter syntax | phase 3 |

**Executors.** The spike runs one workflow per gem and polls every 50 ms.
The design calls for many gems, each serving task queues and each running
many activations. Under B these run on one process. Under A they need one
process per *running* task (parked tasks cost nothing). Wake-ups should come
from `RcQueue` arrival and gem-to-gem signals rather than polling, so that
starting a workflow or completing an activity is not delayed by a poll
interval.

**Conflict discipline.** Concurrent writers touch only Rc structures:
inboxes, task queues, the timer index, and the run registry (the spike's
plain dict is replaced by an `RcKeyValueDictionary`). A run's own fields are
written only by the executor that holds its lease. A conflict *retries* the
activation, where the spike aborts.

## 5. The API surface, by priority

The 1.38.0 `temporalio.workflow` package exports **148 names** (its
`__all__`; about 125 of them public), so "the API" has to be cut into
priorities. Here is the cut.

**P0, phase 1 (the samples-python hello set):**

* `temporalio.workflow`:
  * definition: `defn` (with `name`, `sandboxed`, `dynamic`,
    `failure_exception_types`), `run`, `init`, `signal`, `query`, `update`
    (+ `validator`).
  * activities: `execute_activity`/`start_activity` and their `_method` and
    `_class` forms, and the `execute_local_activity` family.
  * child and external workflows: `execute_child_workflow`/
    `start_child_workflow`, `get_external_workflow_handle(_for)`.
  * waiting and time: `wait_condition`, `sleep`, `now`, `time`, `time_ns`.
  * values and context: `random`, `new_random`, `uuid4`, `uuid7`, `info`,
    `instance`, `in_workflow`, `logger`, `memo`/`memo_value`.
  * lifecycle: `continue_as_new`, `patched`/`deprecate_patch`,
    `all_handlers_finished`, `cancellation_reason`.
  * `unsafe.*`: `imports_passed_through`, `is_replaying`, `in_sandbox`,
    `sandbox_unrestricted`, `is_read_only`. All are accepted, and most are
    constant on GemDB.
* **`workflow.wait` and `workflow.as_completed`.** These are Temporal's
  deterministic replacements for `asyncio.wait` and `asyncio.as_completed`,
  which order results through a `set`. GemDB has no reason to need them,
  but Temporal code calls them, so they must exist.
* asyncio inside workflows: `asyncio.sleep`, `gather`, `wait_for`,
  `create_task`, `Event`, `Lock`, `Semaphore`, `Queue`, `TaskGroup`,
  cancellation. All of it runs on the **durable event loop** (§3).
* `temporalio.activity`: `defn`, `info`, `heartbeat`, `is_cancelled`,
  `cancellation_details`, `wait_for_cancelled(_sync)`,
  `is_worker_shutdown`/`wait_for_worker_shutdown(_sync)`,
  `raise_complete_async`, `client`, `in_activity`. Both sync activities
  (`activity_executor`) and async ones.
* `temporalio.client`: `Client.connect`, `start_workflow`, `execute_workflow`,
  `get_workflow_handle(_for)`. On the handle: `result`, `signal`, `query`,
  `execute_update`/`start_update`/`get_update_handle`, `cancel`, `terminate`,
  `describe`.
* `temporalio.worker.Worker(client, task_queue, workflows, activities, ...)`,
  `run()`, `async with`. On GemDB, starting a worker registers which types
  and queues this gem serves, and then runs the executor loop. Of
  `Worker`'s 49 constructor arguments, most tune Temporal's pollers, sticky
  cache and versioning. They are accepted and ignored, except for
  `workflow_failure_exception_types` (§6.3) and the activity concurrency
  limits.
* `temporalio.common.RetryPolicy`, the id-reuse and id-conflict policies, and
  `temporalio.exceptions`: `ApplicationError` (`type`, `non_retryable`,
  `next_retry_delay`, `category`, `details`), `ActivityError`,
  `ChildWorkflowError`, `CancelledError`, `TerminatedError`, `TimeoutError`,
  `FailureError`, `WorkflowAlreadyStartedError`, `client.WorkflowFailureError`.

**P1, phase 2:**

* `temporalio.testing` (`WorkflowEnvironment.start_local`,
  `start_time_skipping` on a virtual clock in the timer index, and
  `ActivityEnvironment`).
* Data converters, the pydantic converter, and payload codecs at the
  CPython boundary.
* Interceptors, plugins (`temporalio.plugin`), and dynamic workflows and
  handlers (`set_dynamic_*_handler`).
* Update-with-start (`execute_update_with_start_workflow`), and
  `workflow.signal_with_start_workflow`.
* **Standalone activities**: `Client.start_activity`, `execute_activity`,
  `get_activity_handle`, `list_activities`, `count_activities`.
* `upsert_memo`, `get_last_completion_result`/`get_last_failure` (needed
  for schedules).

**P2, phase 3:** schedules (`create_schedule`, and `ScheduleHandle`'s
`trigger`, `pause`, `backfill` and `update`), search attributes and the
list query language, `fetch_history` and `fetch_history_events`
(synthesized), OpenTelemetry and `metric_meter`, Worker Versioning options,
Event Groups (`create_event_group`, experimental in 1.38.0), Nexus,
`contrib.workflow_streams` (§8.7), and the AI-agent contribs (§2).

**Packaging.** Ship the implementation as `gemdb.temporal`, plus a thin
`temporalio` package in Grail's path that re-exports it, so the user's
import lines do not change. The real `temporalio` should not be loaded in
Grail. Its core, `temporal_sdk_bridge.abi3.so`, is a 31 MB PyO3 build of
the Rust sdk-core that talks gRPC to a Temporal server. It is abi3 PyO3,
like the pydantic-core build Grail already loads, so getting it to load
might be possible. But the core's job is to replay history, which is the
thing this design removes. Product naming should say "Temporal-compatible
API", and the trademark use should be checked before any public material.

## 6. Where behaviour differs, on purpose or by necessity

Drop-in is only credible if these differences are documented up front and
each one is either matched or explained.

### 6.1 Determinism APIs keep their meaning without replay

`workflow.now()`, `time()`, `random()`, `new_random()`, `uuid4()` and
`uuid7()` return real values, recorded as locals in committed frames.
`random_seed()` answers a seed that is stored on the run.
`is_replaying()` and `is_replaying_history_events()` are always `False`.

`patched()` answers `True`. The 1.38.0 docstring says it returns true when
the workflow "is either not replaying or is replaying and has seen this
patch before", and GemDB is never replaying, so patched code follows its
new branch. The sandbox and `imports_passed_through` are accepted and do
nothing. Code that follows
Temporal's rules behaves the same. Code that breaks them also works on GemDB,
but only on GemDB.

### 6.2 Arguments are copied at the boundary by default

Temporal serializes every argument and result, so a workflow can never
alias the caller's object. GemDB passes references. **The default must be
Temporal's semantics**: deep-copy arguments and results at the start,
activity, child and update boundaries, or an existing workflow that mutates
its input will behave differently. Passing live objects by reference (a
workflow operating on *the* `Order`) is the GemDB extra, and it is opt-in
per call or per workflow type. At the CPython boundary, values are real
payloads produced by the standard `json/plain` converter, so CPython users'
dataclass and pydantic converters keep working.

### 6.3 A bug in a workflow, and fixing it forward

On Temporal, an exception that is not a `FailureError` (a `KeyError`, for
example) **does not fail the workflow**. It fails the *workflow task*, which
retries until a fixed worker is deployed, and replay carries the run onto
the new code. Teams depend on this.

1.38.0 makes the choice configurable in two places, and GemDB has to
honour both:

* `@workflow.defn(failure_exception_types=[...])`, per workflow;
* `Worker(workflow_failure_exception_types=[...])`, per worker.

Listing `Exception` fails the workflow on any user exception. Anything not
listed suspends the run.

GemDB has to match the suspend behaviour with a `stuck` status, a rollback
to the last committed park, and a retry after each deploy. That retry
picks up fixed code only in functions that are not yet on the stack. A
fix inside the frame that is already suspended needs **frame
migration**: mapping a parked frame (its locals by name, its await point by
label) onto the new version of the method. Under option B that is
a bounded problem. Under option A it is not practical. It is also the
operational answer to Durable_Execution §5's "policy for migrating a
long-parked run".

### 6.4 History is an audit log

The Temporal UI, `temporal workflow show`, and `fetch_history` all expect an
event history. GemDB records the same events
(`WorkflowExecutionStarted`, `ActivityTaskScheduled`/`Started`/`Completed`,
`TimerStarted`/`Fired`, `WorkflowExecutionSignaled`, ...) for observability
only. The `Replayer` and replay-based tests have no equivalent. They pass
trivially or are marked unsupported, and the docs have to say so.

### 6.5 Limits that disappear, and Temporal's answer to them

Temporal's published limits are:

* **History:** 51,200 events or 50 MB per execution, with a warning at
  10,240 events or 10 MB. Past the hard limit the execution is terminated.
* **Payloads:** 2 MB each by default (on Temporal Cloud, and configurable
  when self-hosted).
* **Requests:** 4 MB per gRPC request and per history transaction.

([Workflow Execution limits](https://docs.temporal.io/workflow-execution/limits),
[blob size errors](https://docs.temporal.io/troubleshooting/blob-size-limit-error)).

GemDB has none of these. `continue_as_new` still works, but nothing forces
it.

Temporal has started to address payload size. 1.38.0 has **external
payload storage** (`DataConverter(external_storage=...)`, experimental in
the SDK and in public preview since May 2026), which moves large payloads
to S3 or similar and keeps a reference in history. The comparison is
therefore not "limited against unlimited". It is "a second store with no
shared transaction" against "the same store, in the same commit". The
history-length limit has no such workaround: it is the reason
`is_continue_as_new_suggested()` exists.

## 7. The CPython edge: a gateway speaking Temporal's gRPC

For the client and for activities that have to stay in CPython, the
strongest form of drop-in is **no change at all on the CPython side**: the
real `temporalio` SDK, pointed at a GemDB address with
`Client.connect("gemdb-host:7233")`. That requires GemDB to answer the part
of Temporal's `WorkflowService` gRPC API that clients and activity-only
workers use:

* **Connect:** `GetSystemInfo`, `DescribeNamespace`.
* **Client:** `StartWorkflowExecution`, `SignalWorkflowExecution`,
  `SignalWithStartWorkflowExecution`, `QueryWorkflow`,
  `UpdateWorkflowExecution` and `PollWorkflowExecutionUpdate`,
  `ExecuteMultiOperation` (update-with-start),
  `RequestCancelWorkflowExecution`, `TerminateWorkflowExecution`,
  `DescribeWorkflowExecution`, and `GetWorkflowExecutionHistory`.
  `handle.result()` waits by long-polling that last RPC with
  `wait_new_event=True` and the close-event filter (checked in
  `client/_workflow.py`).
* **Activity workers:** `PollActivityTaskQueue`,
  `RespondActivityTaskCompleted`, `RespondActivityTaskFailed` and
  `RespondActivityTaskCanceled` (and their `ById` forms), and
  `RecordActivityTaskHeartbeat(ById)`, whose response carries the cancel
  request. The core also has `RecordWorkerHeartbeat` and `ShutdownWorker`,
  for worker lifecycle.
* **Standalone activities, phase 2:** `StartActivityExecution`,
  `PollActivityExecution`, `DescribeActivityExecution`,
  `RequestCancelActivityExecution`, `TerminateActivityExecution`, and
  `List`/`CountActivityExecutions`.
* **Phase 3, ops:** `ListWorkflowExecutions`, `CountWorkflowExecutions`, the
  schedule RPCs, and enough `GetWorkflowExecutionHistory` for the Temporal
  Web UI and CLI to work against GemDB.

All of these names exist in 1.38.0's generated service stubs. The full
`WorkflowService` there has about 120 RPCs, and the stubs list 234 calls
across all services, including Cloud and operator calls. GemDB needs a
small fraction of that.

**What source reading cannot settle** is exactly which calls an
activity-only worker makes when it starts. That logic is inside the Rust
core, not in the Python package. Phase 2 therefore starts by running an
unmodified 1.38.0 worker against a Temporal dev server through a logging
gRPC proxy, and taking the observed call set as the contract.

GemDB does **not** answer `PollWorkflowTaskQueue`. Workflows run in GemDB
and nowhere else, and that is what removes replay.

This gateway also lets Go, Java and TypeScript *clients* start and signal
Python workflows, and lets activity workers written in those languages
serve them. Temporal users are polyglot, and that matters.

**Where the gateway runs** is an open decision (§10). There are three
candidates:

1. A separate process (Go or Rust, built on Temporal's published protos)
   that calls into gems over GCI.
2. grpcio in CPython embedded in a gem (`EmbeddedPython`), so each RPC is a
   call in the gem's own session.
3. A Grail-native HTTP/2 server, which does not exist yet.

The first is the lowest risk. The second has no hop between the gateway and
the database, but it needs grpcio running in an embedded interpreter inside
a gem, which has not been tried.

For an application that already runs in Grail, the client and in-gem
activities need no gateway. `Client.connect` inside a gem returns a
GemDB-local client.

## 8. What GemDB adds that Temporal cannot

These make up the positioning, and each claim needs a measurement or a test
before it appears in any external material.

1. **Exactly-once activities when their effects stay in GemDB.** An in-gem
   activity's writes, its completion record and the workflow's wake-up
   commit in one transaction, or not at all. Temporal offers at-least-once
   plus your own idempotency key. *Test:* kill the gem mid-activity in a
   loop and check the invariants.
2. **Workflow state you can query as objects.** A query reads the instance
   object without a replay or a worker round trip. And because runs are
   objects, so are cross-workflow questions: "every order workflow waiting
   on approval with a total over 10k" is an indexed GemStone query, not a
   search-attribute workaround. *Measure:* query latency against Temporal's.
3. **No replay and no determinism tax.** Resume cost is proportional to the
   size of the parked state, not to the length of the history. There is no
   sandbox and no non-determinism errors. *Measure:* resume latency at 10,
   1,000 and 10,000 prior events, against a Temporal dev server.
4. **Durable entities without `continue_as_new`.** The "entity workflow"
   pattern (a long-lived workflow per customer or account) is simply a
   persistent object with handlers.
5. **Versioning without a deployment system.** Temporal's Worker
   Versioning calls this `PINNED`: a run stays on the worker build it
   started on, which takes deployment versions, build IDs and keeping old
   worker fleets running. On GemDB it is the default and needs no
   infrastructure, because an in-flight run keeps the code it started with
   (Durable_Execution §5). `AUTO_UPGRADE` is frame migration (§6.3).
6. **One system to operate.** No separate Temporal cluster and persistence
   store, no external payload store (§6.5), and no fleet-wide deploy of
   workflow code. For GemDB Cloud this is one tenant VM.
7. **Durable AI agents.** These are where Temporal is pushing its Python
   SDK: 1.38.0 has six agent-framework contribs, plus
   `contrib.workflow_streams`, an experimental "durable, offset-addressed
   event channel built from Signals and polling Updates", around 100 ms a
   round trip by its own README. An agent's conversation memory is exactly
   the state that runs into history and payload limits. On GemDB it is an
   ordinary persistent object, and a stream is a persistent queue that gems
   can be signalled about. *Measure:* stream round trip, and how a
   long-running agent behaves with 10,000 turns of history.

Claims to avoid until they are measured: throughput (workflows or
activities per second) and tail latency. The spike says "nothing here is
tuned for load", and Temporal's numbers are well published.

## 9. Plan

Each phase has a gate. The **compatibility corpus** is
[temporalio/samples-python](https://github.com/temporalio/samples-python)
(MIT): every sample is run unmodified and reported in a scoreboard like
`CPython_Suite_Scoreboard.md`. "N of M samples pass" is the honest public
metric for drop-in. The scoreboard names the `temporalio` release it was
measured against, starting with 1.38.0, and is re-measured on each minor
release. Temporal ships often: its stubs already carry standalone
activities, Event Groups and Nexus.

| Phase | Deliverable | Gate, "done when" |
| --- | --- | --- |
| **0: spikes** | G1: option A and option B prototyped on one workflow: `try/except` around an activity `await`, a `gather` of three, a signal, and a kill -9 between awaits. G2: the 52132 and resume-leak status agreed with GemTalk. G3: a census of which samples-python workflow and activity modules *import* in Grail, using a stub `temporalio`. It includes the pydantic converter samples and the AI-agent contribs (§2), counted separately. | G1 decided on the §3 criteria. The census number recorded. |
| **1: in-gem compatibility** | the durable event loop; `gemdb.temporal` plus the `temporalio` alias at P0; in-gem activities with retries, timeouts and heartbeats; the timer index; Rc queues; many runs per executor; the `stuck` status and retry; copy-at-boundary | samples-python `hello/*` passes unmodified in Grail, driven by a Grail client. The kill -9 matrix passes. Durable_Execution §6 limits are closed or restated. |
| **2: CPython edge** | first, the observed RPC set of an unmodified 1.38.0 client and activity-only worker, recorded through a logging proxy (§7). Then the gRPC gateway for that set; payloads through the standard and pydantic converters; standalone activities; `temporalio.testing` | the **unmodified CPython `temporalio`** client starts, signals, queries and awaits GemDB workflows, and an unmodified CPython activity worker serves them. A Go client does the same. A samples-python run with activities in CPython reaches its target pass count. |
| **3: ops and visibility** | synthesized history, list and count with the filter syntax, search attributes, schedules, metrics; Temporal Web UI and `temporal` CLI pointed at GemDB | the UI lists runs and shows a run's history. `temporal workflow list` and `show` work. |
| **4: GemDB-native extras** | by-reference arguments, transactional activities, object queries across runs, frame migration | each §8 claim backed by its test or measurement |

Work that sits beside the phases: benchmarks against a Temporal dev server
on Postgres (start-to-complete latency, activity round trip, resume after
long histories), and a "migrating from Temporal" guide built from the §6
differences.

## 10. Decisions needed

1. **Suspension mechanism, A or B** (gate G1). B is the lean.
2. **GemTalk product work.** Will Kermit 52132 (stale block contexts after a
   continuation resume) and the per-resume `debug` process leak be fixed in
   4.0? A depends on both. B depends on neither, though the sync `durable`
   API keeps needing both.
3. **Default argument semantics.** Copy, matching Temporal, is proposed.
   By-reference is opt-in.
4. **The CPython edge.** A gRPC gateway (proposed; it keeps the real SDK
   unchanged on the CPython side), or a GemDB client library with a
   `temporalio`-shaped API. If the gateway, where it runs (§7).
5. **Polyglot workflows.** Running *workflows* written in Go, Java or
   TypeScript would mean implementing `PollWorkflowTaskQueue` and real event
   histories, which turns GemDB into a Temporal-server reimplementation with
   replay. That is a different product. This proposal keeps it out of scope.
6. **The one-way door.** Do we market the GemDB extras (§8) from day one,
   knowing that code using them no longer runs on Temporal, or lead with
   pure compatibility and introduce the extras later?
7. **Which Temporal users first.** Classic orchestration (orders, sagas,
   provisioning) is the easier drop-in: small workflow code with few
   imports. AI agents (§8.7) are where Temporal is investing and where its
   limits hurt most, but their workflow code imports the agent SDKs. The
   G3 census should settle whether agents can be a phase 1 audience or have
   to wait.

## Appendix A. What the check against 1.38.0 changed

The first draft was written from memory. Checking it against the
`temporalio` 1.38.0 wheel (2026-12-09) and Temporal's published limits
found the following.

| Finding | Effect on this doc |
| --- | --- |
| `temporalio.workflow` is now a package that exports 148 names. The draft's P0 list missed `workflow.wait`/`as_completed` (deterministic `asyncio` replacements), `uuid7`, `new_random`, `time_ns`, `instance`, `in_workflow`, `cancellation_reason`, the `_class` activity forms, and `signal_with_start_workflow` from inside a workflow | §5 rewritten from the source |
| **Failing on a workflow exception is configurable**: `@workflow.defn(failure_exception_types=...)` and `Worker(workflow_failure_exception_types=...)`. The default is still to suspend on task failure | §6.3: GemDB honours both |
| **Standalone activities** are in the client (`Client.start_activity`, `execute_activity`, `list_activities`, `get_activity_handle`), with matching `*ActivityExecution` RPCs | added to §4, §5 (P1) and §7 |
| **External payload storage** (`DataConverter(external_storage=...)`, experimental) moves large payloads out of history | §6.5 and §8.6: GemDB's edge is one transactional store, not just "no limit" |
| The limits are confirmed: 51,200 events or 50 MB of history (warning at 10,240 or 10 MB; terminated past the limit), 2 MB per payload by default, 4 MB per request or transaction | §6.5 states the exact figures and cites them |
| **Worker Versioning** `PINNED`/`AUTO_UPGRADE` (`@workflow.defn(versioning_behavior=...)`) | §4 and §8.5: GemDB's pinned code is Temporal's `PINNED` with no deployment system |
| Temporal's workflow runtime is itself an `asyncio.AbstractEventLoop` subclass (`_WorkflowInstanceImpl`) | §3 option B: a durable loop takes the same place |
| `patched()` returns true "if not replaying", per its docstring | §6.1: answering `True` matches Temporal |
| `handle.result()` long-polls `GetWorkflowExecutionHistory` with the close-event filter | §7 |
| Six AI-agent contribs (OpenAI Agents, LangGraph, Google ADK, Strands, Deep Agents, LangSmith) and `workflow_streams` | §2 (import risk), §8.7 (positioning), decision 7 |
| The SDK core is a 31 MB abi3 PyO3 Rust library (sdk-core 0.13.0) | §5 packaging: it might load through the shim, but it is not wanted |
| `Worker` has 49 constructor arguments, mostly poller, cache and versioning tuning | §5: accepted and ignored except the failure types and concurrency |
| Which RPCs an activity-only worker calls on start is decided in the Rust core, so reading the Python source cannot settle it | §7, phase 2: record the call set through a proxy first |

Unchanged by the check: the central finding (§3, durable coroutines), the
option A/B analysis, the mapping in §4, copy-by-default (§6.2), and the
gateway shape (§7).
