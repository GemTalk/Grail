"ast.parse(..., mode='func_type') parses a function's type, as a ``# type:''
comment on a def writes it, into a FunctionType(argtypes, returns) by
CPython's func_type rule, and compile() refuses the mode without
PyCF_ONLY_AST (PythonParser >> ___parseFuncTypeInput___, FunctionTypeAst).

The test loads tests/python/ast_func_type.py and compares every check with
CPython's answer."
Class {
	#name : 'AstFuncTypeTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AstFuncTypeTestCase >> fixtureCheckCount [

	^ 63

]

{ #category : 'Grail-Fixture' }
AstFuncTypeTestCase >> fixtureModuleName [

	^ 'ast_func_type'

]

{ #category : 'Grail-Fixture' }
AstFuncTypeTestCase >> fixturePath [

	^ 'tests/python/ast_func_type.py'

]
