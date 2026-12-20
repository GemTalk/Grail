"f-strings in annotation text as CPython's C unparser writes them: PEP 563
stores ``x: f'{a=}''' as ``f'a={a!r}''', not the ___fformat___ calls Grail
lowers the f-string to.  AbstractNode >> ___unparseFStringOn___: walks the
lowering back.

The test loads tests/python/annotation_fstring.py and compares every check
with CPython's answer."
Class {
	#name : 'AnnotationFStringTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AnnotationFStringTestCase >> fixtureCheckCount [

	^ 62

]

{ #category : 'Grail-Fixture' }
AnnotationFStringTestCase >> fixtureModuleName [

	^ 'annotation_fstring'

]

{ #category : 'Grail-Fixture' }
AnnotationFStringTestCase >> fixturePath [

	^ 'tests/python/annotation_fstring.py'

]
