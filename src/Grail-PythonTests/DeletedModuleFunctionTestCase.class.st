"A function deleted from a module is not there to call (#3567).  ``del
os.getcwd; os.getcwd()'' answered the directory: a call through a module is a
send of the function's method, which the delete leaves in place.  A delete now
diverts those sends, as an assignment does (module >>
___divertDeletedCalls___:), and a delete through vars(m) does what ``del m.f''
does.

The test loads tests/python/deleted_module_function.py and compares every check
with CPython's answer."
Class {
	#name : 'DeletedModuleFunctionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
DeletedModuleFunctionTestCase >> fixtureCheckCount [

	^ 24

]

{ #category : 'Grail-Fixture' }
DeletedModuleFunctionTestCase >> fixtureModuleName [

	^ 'deleted_module_function'

]

{ #category : 'Grail-Fixture' }
DeletedModuleFunctionTestCase >> fixturePath [

	^ 'tests/python/deleted_module_function.py'

]

{ #category : 'Grail-Fixture' }
DeletedModuleFunctionTestCase >> fixtureResultsName [

	^ #'r'

]
