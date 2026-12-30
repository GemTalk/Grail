"
A class listed before list, set, tuple, str or bytes hides the built-in's
methods of the names they share, and an __init__ inherited from a Python class
runs instead of the built-in's (#2832).

The test loads tests/python/mixin_before_builtin_collection.py and compares
every check with CPython's answer.
"
Class {
	#name : 'MixinBeforeBuiltinCollectionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MixinBeforeBuiltinCollectionTestCase >> fixtureCheckCount [

	^ 315

]

{ #category : 'Grail-Fixture' }
MixinBeforeBuiltinCollectionTestCase >> fixtureModuleName [

	^ 'mixin_before_builtin_collection'

]

{ #category : 'Grail-Fixture' }
MixinBeforeBuiltinCollectionTestCase >> fixturePath [

	^ 'tests/python/mixin_before_builtin_collection.py'

]
