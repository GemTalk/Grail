Class {
	#name : 'InstanceAttributeOverMethodTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests - Object Model' }
InstanceAttributeOverMethodTestCase >> testASelfSendFindsAnAttributeStoredByAnyRoute [
	"tests/python/instance_attribute_over_method.py: ``self.m()'' runs what the
	instance holds under m, whether it was stored by ``obj.m = f'', through the
	instance's __dict__ in any of its spellings, or by ``self.m = f'' in a method
	of the class, where the store writes the instance's slot directly.

	THE CONTROLS are the names the TYPE answers for whatever the instance
	holds: the special methods, and a property whose value is kept in the
	__dict__ under its own name.  Each check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'instance_attribute_over_method' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/instance_attribute_over_method.py')
		name: 'instance_attribute_over_method'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '38 checks, 0 disagreeing [], keys match: True'

]
