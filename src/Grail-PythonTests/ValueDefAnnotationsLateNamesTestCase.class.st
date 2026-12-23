"A def a class body builds as a value -- in a class-body if, try, loop or
with -- reads a name the class binds after it in its annotations, as CPython
does.  Its annotation reads were class-body value reads, decided by what the
body had bound before the def, so a later name went to the module (#2998).

The test loads tests/python/value_def_annotations_late_names.py and compares
every check with CPython's answer."
Class {
	#name : 'ValueDefAnnotationsLateNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ValueDefAnnotationsLateNamesTestCase >> fixtureCheckCount [

	^ 16

]

{ #category : 'Grail-Fixture' }
ValueDefAnnotationsLateNamesTestCase >> fixtureModuleName [

	^ 'value_def_annotations_late_names'

]

{ #category : 'Grail-Fixture' }
ValueDefAnnotationsLateNamesTestCase >> fixturePath [

	^ 'tests/python/value_def_annotations_late_names.py'

]
