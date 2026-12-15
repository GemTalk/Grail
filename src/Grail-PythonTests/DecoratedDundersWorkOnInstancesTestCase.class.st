Class {
	#name : 'DecoratedDundersWorkOnInstancesTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
DecoratedDundersWorkOnInstancesTestCase >> testADecoratedDunderIsFoundOnInstances [

	"tests/python/decorated_dunders_work_on_instances.py: a @classmethod or
	@staticmethod __call__, operator or conversion works on the class's
	instances although no base defines the name, through overriding, multiple
	inheritance and super() (Behavior >>
	___grailInstallClassSideForwarders___).  Each check agrees with CPython
	3.14."

	| fixture |

	importlib @env1:modules removeKey: #'decorated_dunders_work_on_instances' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/decorated_dunders_work_on_instances.py')
		name: 'decorated_dunders_work_on_instances'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '13 checks, 0 disagreeing [], keys match: True'

]
