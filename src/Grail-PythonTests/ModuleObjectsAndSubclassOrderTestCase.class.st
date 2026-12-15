Class {
	#name : 'ModuleObjectsAndSubclassOrderTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
ModuleObjectsAndSubclassOrderTestCase >> testModuleObjectsAndSubclassOrderMatchCPython [

	"tests/python/module_objects_and_subclass_order.py: ModuleType.__new__ takes
	the class first and only allocates, so an uninitialized module has no
	__name__, an empty __dict__, no dir() and the repr <module '?'>, and a miss
	on it says ``module has no attribute''; a property a ModuleType subclass
	declares -- assigned, decorated or inherited, __dict__ and __name__ among
	them -- wins over the module's namespace for reads, stores and deletes;
	dir() of a plain module or a Python subclass lists only the namespace;
	dir(Ellipsis) equals dir(object()); and __subclasses__() answers in
	definition order.  Each check agrees with CPython 3.14."

	| fixture |

	importlib @env1:modules removeKey: #'module_objects_and_subclass_order' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/module_objects_and_subclass_order.py')
		name: 'module_objects_and_subclass_order'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '13 checks, 0 disagreeing [], keys match: True'

]
