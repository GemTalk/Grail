"A built-in method's __module__ is what CPython's type for it answers: a
method descriptor, slot wrapper or method-wrapper has none, and a
builtin_function_or_method bound to anything but a module answers None.
Grail answered 'builtins' for the first, and the receiver's Smalltalk class
name (``'x'.join.__module__'' was 'Unicode7') for the others.

The test loads tests/python/builtin_method_module.py and compares every check
with CPython's answer."
Class {
	#name : 'BuiltinMethodModuleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinMethodModuleTestCase >> fixtureCheckCount [

	^ 53

]

{ #category : 'Grail-Fixture' }
BuiltinMethodModuleTestCase >> fixtureModuleName [

	^ 'builtin_method_module'

]

{ #category : 'Grail-Fixture' }
BuiltinMethodModuleTestCase >> fixturePath [

	^ 'tests/python/builtin_method_module.py'

]
