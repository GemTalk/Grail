"A ``from ... import'' statement and its names carry their columns in the
tree ast.parse answers: the export finds a node's source text through
AbstractNode >> ___moduleAst___, not ``module'', which ImportFromAst answers
with the name it imports from.

The test loads tests/python/ast_importfrom_location.py and compares every
check with CPython's answer."
Class {
	#name : 'AstImportFromLocationTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstImportFromLocationTestCase >> fixtureCheckCount [

	^ 14

]

{ #category : 'Grail-Fixture' }
AstImportFromLocationTestCase >> fixtureModuleName [

	^ 'ast_importfrom_location'

]

{ #category : 'Grail-Fixture' }
AstImportFromLocationTestCase >> fixturePath [

	^ 'tests/python/ast_importfrom_location.py'

]
