Class {
	#name : 'ScopeDeclarationsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
ScopeDeclarationsTestCase >> testADeclarationIsCheckedInEveryScope [
	"tests/python/scope_declarations.py: ``x = 1; global x'' is refused in a
	module and a class body as in a function, what counts as using x is what
	CPython counts, and a syntax error elsewhere in the source comes first.
	Each check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'scope_declarations' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/scope_declarations.py')
		name: 'scope_declarations'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '16 checks, 0 disagreeing [], keys match: True'

]
