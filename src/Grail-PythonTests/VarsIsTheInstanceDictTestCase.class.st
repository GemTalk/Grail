"vars(x) is x.__dict__, and every instance of a class Python code made from a built-in type has one (#3892)."
Class {
	#name : 'VarsIsTheInstanceDictTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
VarsIsTheInstanceDictTestCase >> fixtureCheckCount [

	^ 149

]

{ #category : 'Grail-Fixture' }
VarsIsTheInstanceDictTestCase >> fixtureModuleName [

	^ 'vars_is_the_instance_dict'

]

{ #category : 'Grail-Fixture' }
VarsIsTheInstanceDictTestCase >> fixturePath [

	^ 'tests/python/vars_is_the_instance_dict.py'

]
