"``ast.parse(s, mode='single')'' answers an Interactive, as CPython's does;
Grail answered a Module (builtins >> ___asInteractiveTree___:source:).  And
compile() checks a tree's root for ``single'' as it does for ``exec'' and
``eval'', which it could not while a single-mode parse was a Module.

The test loads tests/python/ast_interactive_root.py and compares every check
with CPython's answer."
Class {
	#name : 'AstInteractiveRootTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstInteractiveRootTestCase >> fixtureCheckCount [

	^ 37

]

{ #category : 'Grail-Fixture' }
AstInteractiveRootTestCase >> fixtureModuleName [

	^ 'ast_interactive_root'

]

{ #category : 'Grail-Fixture' }
AstInteractiveRootTestCase >> fixturePath [

	^ 'tests/python/ast_interactive_root.py'

]
