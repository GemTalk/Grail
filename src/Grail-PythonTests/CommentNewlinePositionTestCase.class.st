"An error at the end of a line that ends in a comment, reported where
CPython reports it: from the comment's ``#''.  CPython's lexer starts the
NEWLINE that ends such a line at the ``#'', so ``x = 1 +  # c'' is invalid
syntax over ``# c'' and its newline, where Grail reported the newline alone
(#3219).  A type comment, with type comments asked for, is a token of its
own, and the NEWLINE after it still starts at the newline.

The test loads tests/python/comment_newline_position.py and compares every
check with CPython's answer."
Class {
	#name : 'CommentNewlinePositionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
CommentNewlinePositionTestCase >> fixtureCheckCount [

	^ 56

]

{ #category : 'Grail-Fixture' }
CommentNewlinePositionTestCase >> fixtureModuleName [

	^ 'comment_newline_position'

]

{ #category : 'Grail-Fixture' }
CommentNewlinePositionTestCase >> fixturePath [

	^ 'tests/python/comment_newline_position.py'

]
