"A class-body def the body binds as a value -- one a later ``del`` takes back,
a def of a body that can unbind names dynamically, a declared name's --
evaluates each parameter default once, where it stands, as CPython does.  The
class body also stored per-class defaults for it, a second evaluation nothing
read (#3187).

The test loads tests/python/class_body_value_def_defaults.py and compares
every check with CPython's answer."
Class {
	#name : 'ClassBodyValueDefDefaultsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBodyValueDefDefaultsTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
ClassBodyValueDefDefaultsTestCase >> fixtureModuleName [

	^ 'class_body_value_def_defaults'

]

{ #category : 'Grail-Fixture' }
ClassBodyValueDefDefaultsTestCase >> fixturePath [

	^ 'tests/python/class_body_value_def_defaults.py'

]
