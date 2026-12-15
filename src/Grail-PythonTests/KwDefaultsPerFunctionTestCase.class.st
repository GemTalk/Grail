Class {
	#name : 'KwDefaultsPerFunctionTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
KwDefaultsPerFunctionTestCase >> testEachFunctionADefMakesHasItsOwnKwDefaults [
	"tests/python/kwdefaults_per_function.py: reading, assigning and deleting
	``__kwdefaults__'' on the second and later functions one nested def makes
	acts on THAT function -- its calls and its attribute -- and leaves the
	first alone.  Grail used to find every function's keyword-only-defaults
	cell through the def site's record of the first one.  Each EXPECTED check
	agrees with CPython 3.14, for plain, closure, generator, coroutine,
	looped and exec()'d defs, and for lambdas."

	| fixture |
	importlib @env1:modules removeKey: #'kwdefaults_per_function' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/kwdefaults_per_function.py')
		name: 'kwdefaults_per_function'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '15 checks, 0 disagreeing [], keys match: True'

]
