Class {
	#name : 'AttributeHooksAndDictDescriptorsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
AttributeHooksAndDictDescriptorsTestCase >> testAttributeHooksAndDictDescriptorsMatchCPython [

	"tests/python/attribute_hooks_and_dict_descriptors.py: a class-body
	__getattribute__ that is a descriptor rather than a def takes over reads; a
	non-string key in an instance __dict__ is compared against the name being
	read, as CPython's dict probe compares it; object.__setattr__ refuses a
	class unless it came from type; type.__dict__['__doc__'] is a getset that
	sets and refuses as the class store does; and an instance's __dict__ can be
	deleted, an exception's replaced but not deleted, and a module's neither.
	Each check agrees with CPython 3.14.  Loaded through loadModuleFromPath:,
	so its module-level class is canonical."

	| fixture |

	importlib @env1:modules removeKey: #'attribute_hooks_and_dict_descriptors' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/attribute_hooks_and_dict_descriptors.py')
		name: 'attribute_hooks_and_dict_descriptors'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '10 checks, 0 disagreeing [], keys match: True'

]
