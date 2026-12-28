"A raised exception's __del__ runs once it is collected, as in CPython.
Grail runs a __del__ only for an instance watched when it was made (Object >>
___grailWatchForDel___), and three paths allocated an exception without
watching it: ``raise E(...)'' (BaseException class >>
___signalNew___:kw:cause:), ``raise E'' (the kernel's #signal) and an explicit
``Exception.__new__(E)'' (___excStaticNew:kw:).  test_unittest's
test_no_exception_leak counted its exceptions with __del__ and read 1.

The test loads tests/python/raise_finalizes_exception.py and compares every
check with CPython's answer."
Class {
	#name : 'RaiseFinalizesExceptionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RaiseFinalizesExceptionTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
RaiseFinalizesExceptionTestCase >> fixtureModuleName [

	^ 'raise_finalizes_exception'

]

{ #category : 'Grail-Fixture' }
RaiseFinalizesExceptionTestCase >> fixturePath [

	^ 'tests/python/raise_finalizes_exception.py'

]
