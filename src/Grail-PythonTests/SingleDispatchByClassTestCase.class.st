Class {
	#name : 'SingleDispatchByClassTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
SingleDispatchByClassTestCase >> loadFixture [

	importlib @env1:modules removeKey: #'singledispatch_by_class' ifAbsent: [].
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/singledispatch_by_class.py'
		name: 'singledispatch_by_class'

]

{ #category : 'Grail-Tests' }
SingleDispatchByClassTestCase >> testAnObjectWhoseClassIsNoClassUsesItsOwn [

	"A C extension's object reports its C type, a proxy that no registry can
	hold, so the dispatcher falls back to the object's own class."

	self
		assert: (self loadFixture @env1:not_a_class) asArray
		equals: #( 'default' 'Odd' )

]

{ #category : 'Grail-Tests' }
SingleDispatchByClassTestCase >> testEachArgumentDispatchesAsCPythonsDoes [

	"tests/python/singledispatch_by_class.py: singledispatch and
	singledispatchmethod look up args[0].__class__, so functions, methods,
	built-ins, modules, metaclasses and proxies reach the implementation
	registered for their type.  Each check agrees with CPython 3.14."

	self
		assert: (self loadFixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '15 checks, 0 disagreeing [], keys match: True'

]
