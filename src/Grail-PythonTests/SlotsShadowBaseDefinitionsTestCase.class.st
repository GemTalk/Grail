"A __slots__ name shadows every kind of definition a base has under that
name (#2926): read off the class it is the member descriptor, whether the base
has a def, a classmethod, a staticmethod, a decorated def or a value, and read
off an instance whose slot is unset it raises AttributeError (or runs
__getattr__).  A slot over an @abstractmethod makes the class instantiable.  A
definition nearer than the slot still wins over it.

The test loads tests/python/slots_shadow_base_definitions.py and compares every
check with CPython's answer."
Class {
	#name : 'SlotsShadowBaseDefinitionsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SlotsShadowBaseDefinitionsTestCase >> fixtureCheckCount [

	^ 35

]

{ #category : 'Grail-Fixture' }
SlotsShadowBaseDefinitionsTestCase >> fixtureModuleName [

	^ 'slots_shadow_base_definitions'

]

{ #category : 'Grail-Fixture' }
SlotsShadowBaseDefinitionsTestCase >> fixturePath [

	^ 'tests/python/slots_shadow_base_definitions.py'

]
