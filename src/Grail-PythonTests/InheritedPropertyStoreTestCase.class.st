Class {
	#name : 'InheritedPropertyStoreTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
InheritedPropertyStoreTestCase >> testAStoreReachesTheSetterOfAnInheritedProperty [
	"tests/python/inherited_property_store.py: ``self.p = v'' in a method goes
	to the data descriptor the class's MRO finds for p, wherever in the MRO it
	is, and to the instance when there is none (Object class >>
	___grailDataDescriptorTakes___:in:).  Each check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'inherited_property_store' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/inherited_property_store.py')
		name: 'inherited_property_store'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '11 checks, 0 disagreeing [], keys match: True'

]
