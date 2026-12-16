Class {
	#name : 'StatementNamesTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
StatementNamesTestCase >> testGlobalNonlocalAndImportPathsTakeOnlyNames [
	"tests/python/statement_names.py: ``global 5'', ``nonlocal x,'' and
	``import a.'' are invalid syntax at the token that is not a name, ahead of
	any conflict with an earlier use of the name.  Each check agrees with
	CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'statement_names' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/statement_names.py')
		name: 'statement_names'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '8 checks, 0 disagreeing [], keys match: True'

]
