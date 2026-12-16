Class {
	#name : 'SingleDispatchRegisterValuesTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
SingleDispatchRegisterValuesTestCase >> loadFixture [

	importlib @env1:modules removeKey: #'singledispatch_register_values' ifAbsent: [].
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/singledispatch_register_values.py'
		name: 'singledispatch_register_values'

]

{ #category : 'Grail-Tests' }
SingleDispatchRegisterValuesTestCase >> testRegisterTakesWhatCPythonsDoes [

	"tests/python/singledispatch_register_values.py: plain @g.register evaluates
	the first annotation, so it can name the program's own classes, an alias or a
	union, and register() itself takes a union and its keywords.  Each check
	agrees with CPython 3.14."

	self
		assert: (self loadFixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '15 checks, 0 disagreeing [], keys match: True'

]
