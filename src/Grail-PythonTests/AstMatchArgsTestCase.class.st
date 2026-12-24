"ast node classes carry CPython's __match_args__: () on AST and the
categories, a node's _fields on the node, so ``case ast.BinOp(left, op,
right):'' matches positionally.  Grail's had none, and every such pattern
raised TypeError.

The test loads tests/python/ast_match_args.py and compares every check with
CPython's answer."
Class {
	#name : 'AstMatchArgsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstMatchArgsTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
AstMatchArgsTestCase >> fixtureModuleName [

	^ 'ast_match_args'

]

{ #category : 'Grail-Fixture' }
AstMatchArgsTestCase >> fixturePath [

	^ 'tests/python/ast_match_args.py'

]
