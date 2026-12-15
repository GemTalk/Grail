Class {
	#name : 'CompileOnlyAstCompilesNothingUnderTheFlagTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
CompileOnlyAstCompilesNothingUnderTheFlagTestCase >> testTheExportRunsWithTheParseModeOff [
	"tests/python/compile_only_ast_compiles_nothing_under_the_flag.py:
	compile(..., PyCF_ONLY_AST) answers its tree even when reading the ast
	module compiles Python -- as rebuilding a stale deployed ast does on the
	import that first reaches it -- and f-strings compile normally afterwards.
	The export ran while the parser's ast mode was still set, so that compile
	kept an f-string as a JoinedStr, the import failed, and compile() raised
	``cannot build an AST for this source''.  Each check agrees with CPython
	3.14."

	| fixture |
	importlib @env1:modules removeKey: #'compile_only_ast_compiles_nothing_under_the_flag' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/compile_only_ast_compiles_nothing_under_the_flag.py')
		name: 'compile_only_ast_compiles_nothing_under_the_flag'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '6 checks, 0 disagreeing [], keys match: True'

]
