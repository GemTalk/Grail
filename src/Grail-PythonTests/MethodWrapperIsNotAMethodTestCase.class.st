"A method-wrapper is not a types.MethodType, and a callable's own slots are
method-wrappers.  Grail counted ``'x'.__add__'' a MethodType, so
inspect.ismethod answered True and pydoc titled it a method (#3092); it
reported ``f.__call__'', ``sorted.__call__'' and ``C().m.__repr__'' as type
method (#2633); and ``int.__add__.__get__(1)'' was a method too.

The test loads tests/python/method_wrapper_is_not_a_method.py and compares
every check with CPython's answer."
Class {
	#name : 'MethodWrapperIsNotAMethodTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MethodWrapperIsNotAMethodTestCase >> fixtureCheckCount [

	^ 273

]

{ #category : 'Grail-Fixture' }
MethodWrapperIsNotAMethodTestCase >> fixtureModuleName [

	^ 'method_wrapper_is_not_a_method'

]

{ #category : 'Grail-Fixture' }
MethodWrapperIsNotAMethodTestCase >> fixturePath [

	^ 'tests/python/method_wrapper_is_not_a_method.py'

]
