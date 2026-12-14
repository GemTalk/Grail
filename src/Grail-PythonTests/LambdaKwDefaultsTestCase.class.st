Class {
	#name : 'LambdaKwDefaultsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
LambdaKwDefaultsTestCase >> testALambdaHasLiveKwDefaults [
	"tests/python/lambda_kwdefaults.py: a lambda's ``__kwdefaults__'' reports
	its keyword-only defaults, and assigning, deleting or mutating it changes
	what its calls bind -- for that lambda only.  A lambda used to keep each
	keyword-only default in a temp of its own, so the attribute was None for
	every lambda and writing it changed nothing.  Each EXPECTED check agrees
	with CPython 3.14, including lambdas nested in functions and lambdas that
	have keyword-only defaults of their own, which is where the cells shadow
	one another.

	The fixture's one KNOWN_DIVERGENCE is inspect.signature for a parameter
	that gains its first default through ``__kwdefaults__'', which defs share.
	Grail must still answer it, so a fix updates the fixture rather than
	passing unnoticed."

	| fixture |
	importlib @env1:modules removeKey: #'lambda_kwdefaults' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/lambda_kwdefaults.py')
		name: 'lambda_kwdefaults'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '19 checks, 0 disagreeing [], keys match: True'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #DIVERGING) asString
		equals: '1 of 1 diverging as Grail diverges'

]
