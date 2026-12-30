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
	(``built'' in ___irStats___'s #doit) and none runs as text."

	| doits |
	importlib ___irCodegenEnabled___ ifFalse: [^ self].
	self ___forget___.
	importlib ___irStatsReset___.
	importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	doits := importlib ___irStats___ at: #doit.
	self assert: (doits at: 'built' otherwise: 0) equals: 26.
	self assert: (doits keys reject: [:k | k = 'built']) isEmpty description: doits printString

]
