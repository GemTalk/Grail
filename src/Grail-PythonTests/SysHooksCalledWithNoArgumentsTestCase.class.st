"sys's hooks, called through sys, check their arguments (#3537).
``sys.excepthook()'' compiles to a send of the bare name, which was the
accessor an attribute read used, so the call answered the hook itself, and
after ``del sys.excepthook'' it raised a Smalltalk LookupError no Python
handler catches.  CPython raises TypeError and AttributeError.
sys.unraisablehook checked its count in words of its own and took any object.
The rows call each hook and its dunder twin three ways, as sys.name(...),
through vars(sys) and through a variable, then assign, restore and delete it.

The test loads tests/python/sys_hooks_called_with_no_arguments.py and
compares every check with CPython's answer."
Class {
	#name : 'SysHooksCalledWithNoArgumentsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SysHooksCalledWithNoArgumentsTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
SysHooksCalledWithNoArgumentsTestCase >> fixtureModuleName [

	^ 'sys_hooks_called_with_no_arguments'

]

{ #category : 'Grail-Fixture' }
SysHooksCalledWithNoArgumentsTestCase >> fixturePath [

	^ 'tests/python/sys_hooks_called_with_no_arguments.py'

]

{ #category : 'Grail-Fixture' }
SysHooksCalledWithNoArgumentsTestCase >> fixtureResultsName [

	^ #'r'

]
