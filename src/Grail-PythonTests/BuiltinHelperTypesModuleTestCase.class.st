"The __module__ of the built-in iterator, view and module types.
CPython defines the types that iter(), reversed() and a dict's keys(),
values() and items() answer, and the module type, in builtins; Object class
>> ___pythonBuiltinTypeModule___ answers 'builtins' for Grail's classes that
stand in for them.  These checks pin that, a scan of the classes pickle and
functools hold, instances that still have no __module__, and same-named
classes a program defines, which keep their own.

The test loads tests/python/builtin_helper_types_module.py and compares every
check with CPython's answer."
Class {
	#name : 'BuiltinHelperTypesModuleTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
BuiltinHelperTypesModuleTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
BuiltinHelperTypesModuleTestCase >> fixtureModuleName [

	^ 'builtin_helper_types_module'

]

{ #category : 'Grail-Fixture' }
BuiltinHelperTypesModuleTestCase >> fixturePath [

	^ 'tests/python/builtin_helper_types_module.py'

]
