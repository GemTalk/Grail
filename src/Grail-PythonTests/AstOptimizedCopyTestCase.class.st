"compile(tree, f, mode, flags=PyCF_OPTIMIZED_AST) answers a NEW tree,
folded, and leaves the caller's tree as it was, as CPython's does; Grail
folded ``__debug__'' in the caller's tree and answered that same tree.  It
also checks the root against the mode, as compiling a tree to code already
did (builtins >> ___foldedAstCopy___:optimize:).

The test loads tests/python/ast_optimized_copy.py and compares every check
with CPython's answer."
Class {
	#name : 'AstOptimizedCopyTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstOptimizedCopyTestCase >> fixtureCheckCount [

	^ 28

]

{ #category : 'Grail-Fixture' }
AstOptimizedCopyTestCase >> fixtureModuleName [

	^ 'ast_optimized_copy'

]

{ #category : 'Grail-Fixture' }
AstOptimizedCopyTestCase >> fixturePath [

	^ 'tests/python/ast_optimized_copy.py'

]
