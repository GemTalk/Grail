Class {
	#name : 'SignalRaiseSignalDeliversAsCPythonsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
SignalRaiseSignalDeliversAsCPythonsTestCase >> testInterruptInsideAConditionsWaitLeavesItsLockRight [
	"An interrupt that comes as Condition.wait() gives its lock up.  Threads
	switch at each release with this switch interval, so the thread interrupts
	inside that release.  KeyboardInterrupt was raised there, and leaving
	``with condition:'' then raised ``release unlocked lock''; the wait inside
	t.start() is one.  A merge-queue run lost to it."

	| result |
	result := self eval: 'import _thread, signal, sys, threading, time
out = []
old = signal.signal(signal.SIGINT, signal.default_int_handler)
interval = sys.getswitchinterval()
sys.setswitchinterval(1e-9)
def interrupt(gate):
    while not gate:
        time.sleep(0)
    _thread.interrupt_main()
try:
    for make in (threading.Lock, threading.RLock):
        for gate in ([1], []):
            condition = threading.Condition(make())
            t = threading.Thread(target=interrupt, args=(gate,))
            try:
                t.start()
                with condition:
                    gate.append(1)
                    condition.wait(0.05)
            except BaseException as e:
                out.append(repr(e))
            t.join()
            out.append((condition.acquire(False), len(condition._waiters)))
finally:
    sys.setswitchinterval(interval)
    signal.signal(signal.SIGINT, old)
repr(out == ["KeyboardInterrupt()", (True, 0)] * 4 or out)'.
	self assert: result asString equals: 'True'

]

{ #category : 'Grail-Tests' }
SignalRaiseSignalDeliversAsCPythonsTestCase >> testRaiseSignalDeliversAsCPythonsDoes [
	"tests/python/signal_raise_signal_delivers_as_cpythons.py: raise_signal
	runs the handler before it returns, with the number and the caller's
	frame, and what the handler raises comes out of it; SIG_IGN and a
	discarding SIG_DFL run nothing; the number is checked as raise(3) checks
	it; the wakeup fd gets the number first, and a failed write is
	unraisable.  Each check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'signal_raise_signal_delivers_as_cpythons' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/signal_raise_signal_delivers_as_cpythons.py')
		name: 'signal_raise_signal_delivers_as_cpythons'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '9 checks, 0 disagreeing [], keys match: True'

]

{ #category : 'Grail-Tests' }
SignalRaiseSignalDeliversAsCPythonsTestCase >> testRaiseSignalFromAnotherThreadRunsTheHandlerOnTheMainOne [
	"raise_signal() on another thread returns at once, and the main thread runs
	the handler when it is back from the join() it waits in (#3965)."

	| result |
	result := self eval: 'import signal, threading
seen = []
out = []
def handler(signalnum, frame):
    seen.append(threading.current_thread() is threading.main_thread())
def worker():
    out.append(signal.raise_signal(signal.SIGUSR1))
    out.append(list(seen))
old = signal.signal(signal.SIGUSR1, handler)
try:
    t = threading.Thread(target=worker)
    t.start()
    t.join()
    signal.raise_signal(signal.SIGUSR1)
finally:
    signal.signal(signal.SIGUSR1, old)
repr((out, seen))'.
	self assert: result asString equals: '([None, []], [True, True])'

]

{ #category : 'Grail-Tests' }
SignalRaiseSignalDeliversAsCPythonsTestCase >> testRaiseSignalRefusesADefaultActionThatWouldEndTheGem [
	"A DELIBERATE DIVERGENCE.  Under SIG_DFL, CPython's raise_signal(SIGTERM)
	ends the process.  Grail's process is the gem, whose own SIGTERM handler
	shuts it down (hostsignal_unix.c, sigtermHandler), so raise_signal refuses
	with NotImplementedError instead.  A signal whose default action discards it (SIGCHLD) still runs
	nothing, as in CPython."

	| result |
	result := self eval: 'import signal
outcomes = []
for signalnum in (signal.SIGTERM, signal.SIGCHLD):
    old = signal.signal(signalnum, signal.SIG_DFL)
    try:
        outcomes.append(repr(signal.raise_signal(signalnum)))
    except NotImplementedError:
        outcomes.append("refused")
    finally:
        signal.signal(signalnum, old)
repr(outcomes)'.
	self assert: result asString equals: '[''refused'', ''None'']'

]
