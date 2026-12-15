Class {
	#name : 'SupportChannelsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
SupportChannelsTestCase >> testSupportChannelsImportsWithCPythonsNames [
	"tests/python/support_channels.py: ``test.support.channels'' imports, with
	CPython's ``__all__'', its channel errors as RuntimeErrors, and no channels
	to list.  test_types' SubinterpreterTests imports it in setUpClass after
	``concurrent.interpreters'', which Grail has, so its absence was an
	ImportError that unittest counts as an error.  Each EXPECTED check agrees with
	CPython 3.14.

	The one KNOWN_DIVERGENCE is creating a channel, which raises InterpreterError
	because Grail has no subinterpreters.  Grail must still answer it, so a
	change updates the fixture rather than passing unnoticed."

	| fixture |
	importlib @env1:modules removeKey: #'support_channels' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/support_channels.py')
		name: 'support_channels'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '10 checks, 0 disagreeing [], keys match: True'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #DIVERGING) asString
		equals: '1 of 1 diverging as Grail diverges'

]
