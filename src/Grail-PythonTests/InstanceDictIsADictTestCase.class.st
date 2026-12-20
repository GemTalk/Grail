Class {
	#name : 'InstanceDictIsADictTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
InstanceDictIsADictTestCase >> testAnInstanceDictHasAllOfDictsMethods [
	"tests/python/instance_dict_is_a_dict.py: ``del obj.__dict__[name]'',
	popitem, fromkeys, ``|'' and ``|='' work on an instance's __dict__, and so
	do dict's methods called through the type, ``dict.pop(obj.__dict__, k)'',
	which ended the session with a MessageNotUnderstood.  An unhashable key is
	refused.  It compares equal to a mapping whose keys() is a view.  Each
	check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'instance_dict_is_a_dict' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/instance_dict_is_a_dict.py')
		name: 'instance_dict_is_a_dict'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '25 checks, 0 disagreeing [], keys match: True'

]
