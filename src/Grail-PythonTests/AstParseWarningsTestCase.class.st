"ast.parse warns as CPython's parser does: once, and only the parser.

compile(..., PyCF_ONLY_AST) gives the tokenizer's and the parser's warnings
once each and none of the code generator's.  Grail parsed the source twice
for a tree, so each parser warning came twice, and gave the code generator's
warnings as well (builtins >> _compile:kw:, ___astTreeFrom___:source:mode:optimized:level:).

What the parse sets in the session ends before its SyntaxError is raised, so
a with-statement's __exit__, which runs before the parse unwinds, imports
modules as ordinary code.

The test loads tests/python/ast_parse_warnings.py and compares every check
with CPython's answer."
Class {
	#name : 'AstParseWarningsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstParseWarningsTestCase >> fixtureCheckCount [

	^ 67

]

{ #category : 'Grail-Fixture' }
AstParseWarningsTestCase >> fixtureModuleName [

	^ 'ast_parse_warnings'

]

{ #category : 'Grail-Fixture' }
AstParseWarningsTestCase >> fixturePath [

	^ 'tests/python/ast_parse_warnings.py'

]
