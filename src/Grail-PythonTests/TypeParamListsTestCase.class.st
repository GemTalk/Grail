Class {
	#name : 'TypeParamListsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
TypeParamListsTestCase >> testATypeParameterListIsParsedNotSplit [
	"tests/python/type_param_lists.py: ``def f[*]()'' and ``def f[5]()'' are
	SyntaxErrors located as CPython locates them, where the first ended the
	process and the second compiled; a bound, a default or a lambda holding a
	comma or an ``='' compiles.  Each check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'type_param_lists' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/type_param_lists.py')
		name: 'type_param_lists'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '11 checks, 0 disagreeing [], keys match: True'

]
