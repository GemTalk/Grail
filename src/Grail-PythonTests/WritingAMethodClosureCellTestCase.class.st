"Writing ``cell_contents`` of a method's closure cell writes the enclosing
function's variable, whether or not a method of the class assigns it.  The
class statement kept a writer only for the names some method assigned, so for
a variable the methods only read the write raised ``AttributeError: readonly
attribute`` (#2919).

The test loads tests/python/writing_a_method_closure_cell.py and compares
every check with CPython's answer."
Class {
	#name : 'WritingAMethodClosureCellTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
WritingAMethodClosureCellTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
WritingAMethodClosureCellTestCase >> fixtureModuleName [

	^ 'writing_a_method_closure_cell'

]

{ #category : 'Grail-Fixture' }
WritingAMethodClosureCellTestCase >> fixturePath [

	^ 'tests/python/writing_a_method_closure_cell.py'

]
