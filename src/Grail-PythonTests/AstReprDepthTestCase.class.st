"repr() of an AST node stops three nodes deep, as CPython 3.14's does: then
``Name(...)'', a list or tuple field shows only its first and last items, and
a node met again inside its own repr shows as ``List(...)''.  Every field is
read, so a node missing one raises AttributeError.  Grail printed the whole
tree and left out the fields a node lacked (ast.py, _repr_max_depth).

The test loads tests/python/ast_repr_depth.py and compares every check with
CPython's answer."
Class {
	#name : 'AstReprDepthTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstReprDepthTestCase >> fixtureCheckCount [

	^ 46

]

{ #category : 'Grail-Fixture' }
AstReprDepthTestCase >> fixtureModuleName [

	^ 'ast_repr_depth'

]

{ #category : 'Grail-Fixture' }
AstReprDepthTestCase >> fixturePath [

	^ 'tests/python/ast_repr_depth.py'

]
