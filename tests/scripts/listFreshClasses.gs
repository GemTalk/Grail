! file tests/scripts/listFreshClasses.gs
!
! The test classes the gate runs in sessions of their own, beside its shards
! (PythonTestCase class >> runsInAFreshSession; CPythonFixtureTestCase says
! why), for scripts/run_tests.sh.  Builds the plan every shard builds
! (tests/scripts/runTestsShard.gs: GRAIL_TEST_WORKERS, the timings file and
! GRAIL_TEST_SHARD0_RESERVE_S) and names each such class with the shard that
! owns it, so the CI job that hosts that shard -- and only that job -- runs
! it.  Emits
!   GRAIL_FRESH_PLAN|digest=<d>|workers=<n>|classes=<c>|tests=<t>
!   GRAIL_FRESH_CLASS|<shard>|<ClassName>|<tests>|<plannedMs>   longest first
! The digest is the shards' own (GRAIL_SHARD_PLAN), which run_tests.sh
! compares: a listing that planned differently from the shards could run a
! class twice or not at all.
iferr 1 where
iferr 2 output pop
iferr 3 where
iferr 4 exit 1
iferr_clear
login
run
| dir |
dir := importlib grailDir.
dir ifNotNil: [
  (System gemEnvironmentVariable: 'GRAIL_DIR') = dir ifFalse: [
    System gemEnvironmentVariable: 'GRAIL_DIR' put: dir]].
%
level 1
run
| out n timings plan all |
out := GsFile stdout.
n := (System gemEnvironmentVariable: 'GRAIL_TEST_WORKERS') ifNil: ['1'].
n := n isEmpty ifTrue: [1] ifFalse: [[n asNumber] on: Error do: [:ex | ex return: 1]].
(n isNil or: [n < 1]) ifTrue: [n := 1].
timings := GrailShardPlan readTimings: GrailShardPlan defaultTimingsPath.
plan := GrailShardPlan
  workers: n
  leaves: (GrailShardPlan leavesOf: PythonTestCase suite)
  timings: timings
  memory: (GrailShardPlan readMemory: GrailShardPlan defaultTimingsPath)
  reserveMs: GrailShardPlan reserveMsFromEnvironment.
all := OrderedCollection new.
0 to: n - 1 do: [:i | all addAll: (plan freshClassesOn: i)].
out nextPutAll: 'GRAIL_FRESH_PLAN|digest='; nextPutAll: plan digest printString;
  nextPutAll: '|workers='; nextPutAll: n printString;
  nextPutAll: '|classes='; nextPutAll: all size printString;
  nextPutAll: '|tests='; nextPutAll: ((0 to: n - 1) inject: 0 into: [:sum :i | sum + (plan freshTestCountOn: i)]) printString; lf.
"Longest first, so the slowest start while the rest queue behind them."
(all asSortedCollection: [:a :b | | ta tb |
  ta := timings at: a ifAbsent: [0]. tb := timings at: b ifAbsent: [0].
  ta > tb or: [ta = tb and: [a <= b]]]) do: [:each |
    out nextPutAll: 'GRAIL_FRESH_CLASS|'; nextPutAll: (plan shardOf: each) printString;
      nextPutAll: '|'; nextPutAll: each;
      nextPutAll: '|'; nextPutAll: (plan testCountOf: each) printString;
      nextPutAll: '|'; nextPutAll: (timings at: each ifAbsent: [0]) printString; lf].
%
logout
