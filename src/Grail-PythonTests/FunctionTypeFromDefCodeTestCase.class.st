Class {
	#name : 'FunctionTypeFromDefCodeTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
FunctionTypeFromDefCodeTestCase >> testFunctionTypeRunsADefsCodeWhereItCan [
	"tests/python/function_type_from_def_code.py: types.FunctionType over a
	def's code object calls the def's compiled body when the def reads
	nothing but its arguments, or when it is a module-level def given its own
	globals; binds the arguments as CPython does for the code, with the new
	function's defaults and CPython's messages; and carries the attributes
	func_new gives it.  Each EXPECTED check agrees with CPython 3.14.

	Under any other globals Grail refuses, when the function is called,
	rather than run the body against names it was not compiled to read.
	Those four checks are the fixture's KNOWN_DIVERGENCES, and all four must
	refuse: a refusal that turned into an answer would be the body reading
	its own module's names under globals that should hide them."

	| fixture |
	importlib @env1:modules removeKey: #'function_type_from_def_code' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/function_type_from_def_code.py')
		name: 'function_type_from_def_code'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '16 checks, 0 disagreeing [], keys match: True'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #REFUSED) asString
		equals: '4 of 4 refused as Grail refuses'

]
