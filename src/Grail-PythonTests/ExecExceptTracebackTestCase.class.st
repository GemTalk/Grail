"
The traceback of an exception caught INSIDE exec'd code: frames, lines, file
name, sys.exc_info(), a re-raise, a chained exception, a nested try, a def,
a generator, a with statement's __exit__, an except*, single mode and eval
(plan P5.3).

The test loads tests/python/exec_except_traceback.py and compares every
check with CPython's answer; on the IR arm it also checks, from importlib
___irStats___, that every one of the fixture's doits was built through IR,
so the IR except clauses and frames are what was checked.
"
Class {
	#name : 'ExecExceptTracebackTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecExceptTracebackTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
ExecExceptTracebackTestCase >> fixtureModuleName [

	^ 'exec_except_traceback'

]

{ #category : 'Grail-Fixture' }
ExecExceptTracebackTestCase >> fixturePath [

	^ 'tests/python/exec_except_traceback.py'

]

{ #category : 'Grail-Fixture' }
ExecExceptTracebackTestCase >> fixtureResultsName [

	^ #'CHECKS'

]

{ #category : 'Grail-Tests' }
ExecExceptTracebackTestCase >> testEveryDoitRunsThroughIR [
	"On the IR arm each of the fixture's 26 doits is built
	(``built'' in ___irStats___'s #doit) and none runs as text.

	The count is of the fixture's doits ALONE, so the fixture is loaded once
	before it is counted: the modules its doits import (traceback, and what
	traceback imports on first use) run doits of their own the first time,
	and how many depends on the stdlib, not on this change -- since
	collections took CPython's namedtuple, tokenize's TokenInfo builds its
	__new__ with an eval, which made the count 27 in a session that had not
	imported tokenize yet.  The second load finds them in sys.modules."

	| doits |
	importlib ___irCodegenEnabled___ ifFalse: [^ self].
	self ___forget___.
	importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	self ___forget___.
	importlib ___irStatsReset___.
	importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	doits := importlib ___irStats___ at: #doit.
	self assert: (doits at: 'built' otherwise: 0) = 26 description: doits printString.
	self assert: (doits keys reject: [:k | k = 'built']) isEmpty description: doits printString

]
