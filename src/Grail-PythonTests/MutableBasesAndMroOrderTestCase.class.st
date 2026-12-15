Class {
	#name : 'MutableBasesAndMroOrderTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
MutableBasesAndMroOrderTestCase >> testBasesMroAndAssignedAttributesFollowTheMro [

	"tests/python/mutable_bases_and_mro_order.py: an assigned __bases__ changes
	the MRO, method lookup, __subclasses__ and isinstance, is refused for a
	cycle, a duplicate or an MRO conflict, and is undone whole when a subclass's
	mro() fails; a metaclass mro() runs once, after the metaclass __new__, and
	orders lookup, and an unusable answer is refused; and a __hash__, __init__
	or __getattribute__ assigned to any class in the MRO -- a secondary base
	included, before or after the subclass exists -- is found in MRO order.
	Each check agrees with CPython 3.14."

	| fixture |

	importlib @env1:modules removeKey: #'mutable_bases_and_mro_order' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/mutable_bases_and_mro_order.py')
		name: 'mutable_bases_and_mro_order'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '16 checks, 0 disagreeing [], keys match: True'

]
