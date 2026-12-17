Class {
	#name : 'SingleDispatchMethodBindingTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
SingleDispatchMethodBindingTestCase >> loadFixture [

	importlib @env1:modules removeKey: #'singledispatchmethod_binding' ifAbsent: [].
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/singledispatchmethod_binding.py'
		name: 'singledispatchmethod_binding'

]

{ #category : 'Grail-Tests' }
SingleDispatchMethodBindingTestCase >> testDispatchesAndBindsAsCPythonsDoes [

	"tests/python/singledispatchmethod_binding.py: the first argument the caller
	passes chooses the implementation, so A.m(a, x) dispatches on a, and the chosen
	implementation binds itself, so a classmethod gets the class the method was read
	through.  Each check agrees with CPython 3.14."

	self
		assert: (self loadFixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '17 checks, 0 disagreeing [], keys match: True'

]
