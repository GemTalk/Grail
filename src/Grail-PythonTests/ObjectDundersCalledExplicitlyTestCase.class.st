"#2427: ``object.__repr__(x)'' and ``super().__repr__()'' run object's
default, not a ``__repr__'' the class was given by setattr (@dataclass,
``C.__repr__ = f''), while repr() and the other virtual paths still reach it.
The same for __str__, __format__, __hash__, __eq__, __ne__ and the orderings."
Class {
	#name : 'ObjectDundersCalledExplicitlyTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
ObjectDundersCalledExplicitlyTestCase >> testObjectsDundersCalledExplicitlyAreTheDefaults [
	"tests/python/object_dunders_called_explicitly_are_the_defaults.py: the
	explicit and super() forms of object's dunders answer object's defaults,
	whatever the class was given after it was built; repr(), str(), format(),
	``!r'' and ``%r'' still reach the installed method.  Each check agrees
	with CPython 3.14.  (object.__ne__ negating the truth of a non-bool
	__eq__ is ne_from_a_non_bool_eq.py's, NeFromANonBoolEqTestCase.)"

	| fixture |
	importlib @env1:modules removeKey: #'object_dunders_called_explicitly_are_the_defaults' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/object_dunders_called_explicitly_are_the_defaults.py')
		name: 'object_dunders_called_explicitly_are_the_defaults'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '13 checks, 0 disagreeing [], keys match: True'

]
