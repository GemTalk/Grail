"
A bare eval() or exec() in a function runs its source in two namespaces, the
function's locals and the module's globals, as eval(src, globals(), locals())
does (#3584).

Grail merged them into one copy, so locals() in the source listed every module
global and globals() listed the function's locals.

The test loads tests/python/bare_eval_two_namespaces.py and compares every check
with CPython's answer.
"
Class {
	#name : 'BareEvalTwoNamespacesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BareEvalTwoNamespacesTestCase >> fixtureCheckCount [

	^ 26

]

{ #category : 'Grail-Fixture' }
BareEvalTwoNamespacesTestCase >> fixtureModuleName [

	^ 'bare_eval_two_namespaces'

]

{ #category : 'Grail-Fixture' }
BareEvalTwoNamespacesTestCase >> fixturePath [

	^ 'tests/python/bare_eval_two_namespaces.py'

]
