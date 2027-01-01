"
ast.parse answers a t-string as a TemplateStr with an Interpolation per field.
"
Class {
	#name : 'TemplateStringTreeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TemplateStringTreeTestCase >> fixtureCheckCount [

	^ 132

]

{ #category : 'Grail-Fixture' }
TemplateStringTreeTestCase >> fixtureModuleName [

	^ 'template_string_tree'

]

{ #category : 'Grail-Fixture' }
TemplateStringTreeTestCase >> fixturePath [

	^ 'tests/python/template_string_tree.py'

]

{ #category : 'Grail-Fixture' }
TemplateStringTreeTestCase >> fixtureResultsName [

	^ #'r'

]
