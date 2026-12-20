"A module's own annotations (PEP 649 and PEP 563) and its classes' method
annotations, which the IR arm builds through IR rather than compiling them from
text: annotations naming later names, a module holding nothing but an
annotation, classmethods, staticmethods, properties, a decorated method, a
method-local class's method, and ``__annotate__'' called with each format.

The test loads tests/python/module_method_annotations.py and compares every
check with CPython's answer."
Class {
	#name : 'ModuleMethodAnnotationsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleMethodAnnotationsTestCase >> fixtureCheckCount [

	^ 37

]

{ #category : 'Grail-Fixture' }
ModuleMethodAnnotationsTestCase >> fixtureModuleName [

	^ 'module_method_annotations'

]

{ #category : 'Grail-Fixture' }
ModuleMethodAnnotationsTestCase >> fixturePath [

	^ 'tests/python/module_method_annotations.py'

]
