Class {
	#name : 'TimeClockTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests - Clocks' }
TimeClockTestCase >> testClockIdsAreEachPlatformsOwn [
	"time's CLOCK_* ids go to libc as they are, so each platform needs its own
	<time.h>'s names and numbers (#2981).  Both rows are checked here, from
	whichever machine runs this, so the Linux row is not left to CI alone;
	and the module carries this machine's row."

	| row installed |
	row := [:isDarwin | | d out |
		d := time @env1:___clockIdsDarwin: isDarwin.
		out := OrderedCollection new.
		(d keys asSortedCollection: [:a :b | a <= b]) do: [:k | out add: k; add: (d at: k)].
		out asArray].
	self assert: (row value: true) equals: #(#CLOCK_MONOTONIC 6 #CLOCK_MONOTONIC_RAW 4
		#CLOCK_MONOTONIC_RAW_APPROX 5 #CLOCK_PROCESS_CPUTIME_ID 12 #CLOCK_REALTIME 0
		#CLOCK_THREAD_CPUTIME_ID 16 #CLOCK_UPTIME_RAW 8 #CLOCK_UPTIME_RAW_APPROX 9).
	self assert: (row value: false) equals: #(#CLOCK_BOOTTIME 7 #CLOCK_MONOTONIC 1
		#CLOCK_MONOTONIC_RAW 4 #CLOCK_PROCESS_CPUTIME_ID 2 #CLOCK_REALTIME 0
		#CLOCK_TAI 11 #CLOCK_THREAD_CPUTIME_ID 3).
	installed := time @env1:___clockIds.
	self assert: (self eval: 'import time
len([n for n in dir(time) if n.startswith(''CLOCK_'')])') equals: installed size.
	self assert: (self eval: 'import time
time.CLOCK_THREAD_CPUTIME_ID') equals: (installed at: #CLOCK_THREAD_CPUTIME_ID)

]

{ #category : 'Grail-Tests - Monotonic' }
TimeClockTestCase >> testMonotonicAdvancesAcrossASleep [
	"A 60ms sleep must show up as at least ~50ms of monotonic time (slack
	for the ms truncation in time.sleep and scheduler latency)."

	self assert: (self eval: 'import time
t0 = time.monotonic_ns()
time.sleep(0.06)
(time.monotonic_ns() - t0) >= 50_000_000') equals: true

]

{ #category : 'Grail-Tests - Monotonic' }
TimeClockTestCase >> testMonotonicFloatAgreesWithNs [
	"monotonic() is monotonic_ns() in seconds; they must not drift apart."

	self assert: (self eval: 'import time
ns = time.monotonic_ns()
s = time.monotonic()
abs(s - ns / 1_000_000_000) < 0.5') equals: true

]

{ #category : 'Grail-Tests - Monotonic' }
TimeClockTestCase >> testMonotonicIsNotTheWallClock [
	"REGRESSION: monotonic() was ``^ self time''.  Its epoch is documented
	as arbitrary, so it must NOT read as a Unix timestamp -- the old
	implementation did, which is how the aliasing hid for so long."

	self assert: (self eval: 'import time
abs(time.monotonic() - time.time()) > 1000') equals: true

]

{ #category : 'Grail-Tests - Monotonic' }
TimeClockTestCase >> testMonotonicNeverGoesBackwards [
	"The defining property, and the one the wall-clock aliasing could not
	promise: repeated reads are non-decreasing."

	self assert: (self eval: 'import time
xs = [time.monotonic_ns() for _ in range(50)]
all(b >= a for a, b in zip(xs, xs[1:]))') equals: true

]

{ #category : 'Grail-Tests - Monotonic' }
TimeClockTestCase >> testPerfCounterAdvancesAndIsMonotonic [
	self assert: (self eval: 'import time
t0 = time.perf_counter()
time.sleep(0.03)
t1 = time.perf_counter()
t1 > t0 and (t1 - t0) < 60') equals: true

]

{ #category : 'Grail-Tests - Process time' }
TimeClockTestCase >> testProcessTimeExcludesSleep [
	"REGRESSION: process_time() mirrored monotonic(), i.e. reported ELAPSED
	time, so any caller measuring CPU cost counted every sleep and I/O wait.
	CPU time must barely move across a sleep, while monotonic does."

	self assert: (self eval: 'import time
c0 = time.process_time()
m0 = time.monotonic()
time.sleep(0.20)
cpu = time.process_time() - c0
wall = time.monotonic() - m0
wall >= 0.15 and cpu < 0.10') equals: true

]

{ #category : 'Grail-Tests - Process time' }
TimeClockTestCase >> testProcessTimeFloatAgreesWithNs [
	self assert: (self eval: 'import time
ns = time.process_time_ns()
s = time.process_time()
isinstance(ns, int) and abs(s - ns / 1_000_000_000) < 0.5') equals: true

]

{ #category : 'Grail-Tests - Process time' }
TimeClockTestCase >> testProcessTimeRisesWithWork [
	"The other half: real CPU work must move it."

	self assert: (self eval: 'import time
c0 = time.process_time_ns()
total = 0
for i in range(20000):
    total += i
time.process_time_ns() > c0') equals: true

]
