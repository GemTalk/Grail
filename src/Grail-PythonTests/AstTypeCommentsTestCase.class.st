"ast.parse(..., type_comments=True) reads ``# type:'' comments, as CPython's
parser does: each goes to the assignment, ``for'', ``with'', def or
parameter it types, one anywhere else is a SyntaxError, and ``# type:
ignore'' goes to Module.type_ignores (PythonTypeComment, PythonTokenizer >>
___noteTypeCommentFrom___:ownLine:).

The test loads tests/python/ast_type_comments.py and compares every check
with CPython's answer."
Class {
	#name : 'AstTypeCommentsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstTypeCommentsTestCase >> fixtureCheckCount [

	^ 114

]

{ #category : 'Grail-Fixture' }
AstTypeCommentsTestCase >> fixtureModuleName [

	^ 'ast_type_comments'

]

{ #category : 'Grail-Fixture' }
AstTypeCommentsTestCase >> fixturePath [

	^ 'tests/python/ast_type_comments.py'

]
