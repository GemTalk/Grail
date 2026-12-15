Class {
	#name : 'BuiltinInitCalledByASubclassInitTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
BuiltinInitCalledByASubclassInitTestCase >> testASubclassInitCallingTheBuiltinOneRunsTheBuiltinOne [

	"tests/python/builtin_init_called_by_a_subclass_init.py: super().__init__()
	and Base.__init__(self, ...) from a subclass's own __init__ run the
	built-in one, for every built-in exception and for json.JSONDecoder.
	UnicodeError's and JSONDecoder's came back to the subclass's, until the
	stack ran out.  Each check agrees with CPython 3.14."

	| fixture |

	importlib @env1:modules removeKey: #'builtin_init_called_by_a_subclass_init' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/builtin_init_called_by_a_subclass_init.py')
		name: 'builtin_init_called_by_a_subclass_init'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '5 checks, 0 disagreeing [], keys match: True'

]
