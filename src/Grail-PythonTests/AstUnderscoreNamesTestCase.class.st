"``ast'' reports ``_'' where the source wrote ``_''.  The parser renames
``_'', and the AST export mapped only its first spelling back, so a second
``def _'' was ``___unused2___'' in FunctionDef.name, Name.id, the names of a
``global'' or ``nonlocal'' and ast.unparse, and a ``f(_=1)'' keyword had the
arg ``___unused___'' (test_pyclbr test_cases, #3049).

The test loads tests/python/ast_underscore_names.py and compares every check
with CPython's answer."
Class {
	#name : 'AstUnderscoreNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstUnderscoreNamesTestCase >> fixtureCheckCount [

	^ 13

]

{ #category : 'Grail-Fixture' }
AstUnderscoreNamesTestCase >> fixtureModuleName [

	^ 'ast_underscore_names'

]

{ #category : 'Grail-Fixture' }
AstUnderscoreNamesTestCase >> fixturePath [

	^ 'tests/python/ast_underscore_names.py'

]
