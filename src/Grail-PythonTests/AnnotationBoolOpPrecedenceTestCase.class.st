"PEP 563 stores an ``and''/``or'' annotation as CPython's C unparser writes
it, every operand one level above the operator (append_ast_boolop), so
``x: A or B and C'' is stored as ``A or B and C''.  Grail had ast._Unparser's
rule, which raises the level per operand and wrote ``A or (B and C)''.

The test loads tests/python/annotation_boolop_precedence.py and compares
every check with CPython's answer."
Class {
	#name : 'AnnotationBoolOpPrecedenceTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AnnotationBoolOpPrecedenceTestCase >> fixtureCheckCount [

	^ 51

]

{ #category : 'Grail-Fixture' }
AnnotationBoolOpPrecedenceTestCase >> fixtureModuleName [

	^ 'annotation_boolop_precedence'

]

{ #category : 'Grail-Fixture' }
AnnotationBoolOpPrecedenceTestCase >> fixturePath [

	^ 'tests/python/annotation_boolop_precedence.py'

]
