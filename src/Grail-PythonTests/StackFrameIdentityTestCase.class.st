"A frame is the same object each time it is reached (BaseException class >>
___canonicalFrameChain___:of:).  tests/python/frame_identity.py holds what
CPython and Grail agree on; these pin what they do not, and check that the
table frames are kept in holds none of them alive."
Class {
	#name : 'StackFrameIdentityTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
StackFrameIdentityTestCase >> fixtureSummary: aName [
	"The SUMMARY of tests/python/<aName>.py, loaded afresh."

	| fixture |
	importlib @env1:modules removeKey: aName asSymbol ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/' , aName , '.py')
		name: aName.
	^ (fixture @env1:___pyAttrLoad___: #SUMMARY) asString

]

{ #category : 'Grail-Tests' }
StackFrameIdentityTestCase >> testAKeptFrameShowsTheLatestWalksLine [
	"A DIVERGENCE, pinned.  CPython's f_lineno is live: read after the
	function moved on, it is the line running now -- [True, False].  Grail's
	is the line the most recent walk of that position saw, here the second
	_getframe's.  It used to be the line the frame was MADE at, which was
	wrong in the same way."

	self
		assert: (self eval: 'import sys
def kept_line():
    f = sys._getframe(); a = f.f_lineno
    b = sys._getframe().f_lineno
    return [a < b, f.f_lineno == b]
kept_line()') printString
		equals: (self eval: '[True, True]') printString

]

{ #category : 'Grail-Tests' }
StackFrameIdentityTestCase >> testATracebackFrameIsNotTheLiveFrame [
	"A DIVERGENCE, pinned.  CPython answers True: the traceback's frame is the
	activation's one frame object.  Grail builds a traceback's frames when the
	exception is raised, apart from the identity table, because a traceback
	outlives its activation -- exactly when a frame named by position
	(___canonicalFrameChain___:of:) could be handed to a later call.  Its
	f_back IS the live frame, as frame_identity.py checks."

	self
		assert: (self eval: 'import sys
def h():
    try:
        raise ValueError
    except ValueError:
        return sys.exc_info()[2].tb_frame is sys._getframe()
h()')
		equals: false

]

{ #category : 'Grail-Tests' }
StackFrameIdentityTestCase >> testAWalkMakesNoLocalsDictUntilOneIsRead [
	"sys._getframe() answers a chain of frames, and most callers read no
	f_locals, so a frame holds what its dict is made of until the first read
	makes it (#3276).  Frames nobody asks keep it that way."

	| mod frame caller |
	mod := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/frame_locals_read_late.py')
		name: 'frame_locals_read_late'.
	frame := mod @env1:second_read_frame.
	caller := frame dynamicInstVarAt: #'f_back'.
	self assert: ((frame dynamicInstVarAt: #'___liveLocals___') isKindOf: PyPendingLocals).
	self assert: ((caller dynamicInstVarAt: #'___liveLocals___') isKindOf: PyPendingLocals).
	self assert: ((frame @env1:f_locals) @env1:__getitem__: 'total') equals: 3.
	self assert: ((frame dynamicInstVarAt: #'___liveLocals___') isKindOf: PyDict).
	self assert: ((caller dynamicInstVarAt: #'___liveLocals___') isKindOf: PyPendingLocals).
	importlib @env1:modules removeKey: #'frame_locals_read_late' ifAbsent: []

]

{ #category : 'Grail-Tests' }
StackFrameIdentityTestCase >> testTheFixturesAgreeWithCPython [
	"tests/python/frame_identity.py: _getframe asked twice, f_back, another
	thread's frame through _current_frames, a returned call, a traceback
	frame's caller.  tests/python/unittest_case_module.py: TestCase lives in
	unittest.case, so a test method's caller reports that module."

	self
		assert: (self fixtureSummary: 'frame_identity')
		equals: '7 checks, 0 disagreeing [], keys match: True'.
	self
		assert: (self fixtureSummary: 'unittest_case_module')
		equals: '4 checks, 0 disagreeing [], keys match: True'

]

{ #category : 'Grail-Tests' }
StackFrameIdentityTestCase >> testTheTableKeepsNoFrameAlive [
	"The identity table holds its frames WEAKLY: a frame nothing else
	references is collected once its function has returned, as CPython's is
	freed, together with the locals its snapshot holds.  (Grail's frames take
	a weak reference; CPython's refuse one, so this cannot be a fixture.)"

	self
		assert: (self eval: 'import sys, weakref, gc
def g():
    return weakref.ref(sys._getframe())
r = g()
gc.collect()
r() is None')
		equals: true

]

{ #category : 'Grail-Tests' }
StackFrameIdentityTestCase >> testTwoCallsFromOnePlaceShareAFrame [
	"A DIVERGENCE, pinned.  CPython answers 3: each call has a frame of its
	own.  Grail names an activation by its position on the stack and its
	method, having no per-activation identity to use, so calls that return
	and are made again from the same place before any walk sees the stack
	shallower are one frame (___canonicalFrameChain___:of:).  With a walk in
	between, each gets its own, as frame_identity.py checks."

	self
		assert: (self eval: 'import sys
def g():
    return sys._getframe()
frames = [g() for _ in range(3)]
len({id(f) for f in frames})')
		equals: 1

]
