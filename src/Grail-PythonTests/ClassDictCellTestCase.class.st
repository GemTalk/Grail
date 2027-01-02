"
What a class body's namespace holds for a metaclass: the cell CPython 3.14 adds under __classdictcell__ (#2746).
"
Class {
	#name : 'ClassDictCellTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassDictCellTestCase >> fixtureCheckCount [

	^ 49

]

{ #category : 'Grail-Fixture' }
ClassDictCellTestCase >> fixtureModuleName [

	^ 'class_dict_cell'

]

{ #category : 'Grail-Fixture' }
ClassDictCellTestCase >> fixturePath [

	^ 'tests/python/class_dict_cell.py'

]

{ #category : 'Grail-Fixture' }
ClassDictCellTestCase >> fixtureResultsName [

	^ #'r'

]
