Class {
	#name : 'InspectSingleDispatchMethodTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
InspectSingleDispatchMethodTestCase >> loadFixture [

	importlib @env1:modules removeKey: #'inspect_singledispatchmethod' ifAbsent: [].
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/inspect_singledispatchmethod.py'
		name: 'inspect_singledispatchmethod'

]

{ #category : 'Grail-Tests' }
InspectSingleDispatchMethodTestCase >> testInspectAndHelpDescribeItAsCPythonsDo [

	"tests/python/inspect_singledispatchmethod.py: inspect counts a
	singledispatchmethod as a routine, and help() prints its signature among the
	methods.  Each check agrees with CPython 3.14."

	self
		assert: (self loadFixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '24 checks, 0 disagreeing [], keys match: True'

]
