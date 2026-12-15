Class {
	#name : 'CallThroughPropertyTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
CallThroughPropertyTestCase >> testACallOfAPropertyCallsItsValue [
	"tests/python/call_through_property.py: ``self.x(v)'' and ``self.x()'' read
	the property x and call what it holds, whether the class declares the
	property, inherits it, or gets it from a later base -- and every store still
	reaches the setter (ClassDefAst >> ___propertySetterStubSourceFor___:,
	object >> ___directCallPaired___:).  Each check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'call_through_property' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/call_through_property.py')
		name: 'call_through_property'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '20 checks, 0 disagreeing [], keys match: True'

]
