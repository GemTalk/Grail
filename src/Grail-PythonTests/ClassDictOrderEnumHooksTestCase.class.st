"A class's __dict__ order in three shapes (#3031) -- a type() class, its
__annotate_func__, an enum's members -- and an enum's __new__, __init__,
_missing_ and _generate_next_value_ bound as values (#3035).

The test loads tests/python/class_dict_order_enum_hooks.py and compares
every check with CPython's answer."
Class {
	#name : 'ClassDictOrderEnumHooksTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassDictOrderEnumHooksTestCase >> fixtureCheckCount [

	^ 22

]

{ #category : 'Grail-Fixture' }
ClassDictOrderEnumHooksTestCase >> fixtureModuleName [

	^ 'classdictorderenumhooks'

]

{ #category : 'Grail-Fixture' }
ClassDictOrderEnumHooksTestCase >> fixturePath [

	^ 'tests/python/class_dict_order_enum_hooks.py'

]
