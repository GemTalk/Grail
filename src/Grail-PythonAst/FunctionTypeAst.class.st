"FunctionType(expr* argtypes, expr returns): what compile(..., 'func_type',
PyCF_ONLY_AST) and ast.parse(..., mode='func_type') answer for a function's
type, written as a ``# type:'' comment on a def would write it:
``(int, *str, **Any) -> float''.  The parser builds it as the one statement of
a module (PythonParser >> ___parseFuncTypeInput___), and the tree is re-rooted
on it when exported (builtins >> ___astTreeFrom___:source:mode:optimized:level:).
It is never compiled."
Class {
	#name : 'FunctionTypeAst',
	#superclass : 'AbstractNode',
	#instVars : [
		'argtypes',
		'returns'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-Accessing' }
FunctionTypeAst >> argtypes [

	^ argtypes

]

{ #category : 'Grail-Accessing' }
FunctionTypeAst >> argtypes: aCollection [

	argtypes := aCollection

]

{ #category : 'Grail-Accessing' }
FunctionTypeAst >> returns [

	^ returns

]

{ #category : 'Grail-Accessing' }
FunctionTypeAst >> returns: aNode [

	returns := aNode

]
