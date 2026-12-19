"ast.parse(..., feature_version=(3, N)) refuses syntax newer than 3.N, as
CPython's grammar does (CHECK_VERSION): ``<feature> only supported in
Python 3.N and greater'', for the inner construct first, and only for a
parse that builds a tree (compile() with PyCF_ONLY_AST).  Grail accepted
feature_version and ignored it (PythonParser >> ___requireVersion___:for:).

The test loads tests/python/ast_feature_version.py and compares every check
with CPython's answer."
Class {
	#name : 'AstFeatureVersionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstFeatureVersionTestCase >> fixtureCheckCount [

	^ 62

]

{ #category : 'Grail-Fixture' }
AstFeatureVersionTestCase >> fixtureModuleName [

	^ 'ast_feature_version'

]

{ #category : 'Grail-Fixture' }
AstFeatureVersionTestCase >> fixturePath [

	^ 'tests/python/ast_feature_version.py'

]
