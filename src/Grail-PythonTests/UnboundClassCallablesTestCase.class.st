"What is stored on a class over a method, and is not a function, is called
without the instance.

Once something is stored over a compiled method a dispatcher stands in for it,
and object >> ___grailCallOverride___:name:args:kw: passed self to whatever it
found there: a Mock recorded call(self, x) for a method's own self.m(x).
Super >> ___bindHolderValue___: did the same for super().m, and so did the
constructors for a stored __init__.  All now ask object >>
___typeAttrBound___:.

The test loads tests/python/unbound_class_callables.py and compares every check
with CPython's answer."
Class {
	#name : 'UnboundClassCallablesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnboundClassCallablesTestCase >> fixtureCheckCount [

	^ 96

]

{ #category : 'Grail-Fixture' }
UnboundClassCallablesTestCase >> fixtureModuleName [

	^ 'unboundclasscallables'

]

{ #category : 'Grail-Fixture' }
UnboundClassCallablesTestCase >> fixturePath [

	^ 'tests/python/unbound_class_callables.py'

]
