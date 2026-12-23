"A class body that deletes its own def through a delete the compiler cannot
see (#2840): ``exec(''del f'')'', ``ns = locals(); del ns[''f'']'',
``locals().pop(''f'')''.

A body that calls locals(), vars(), eval() or exec() in its own scope binds
each of its top-level defs but a dunder or sunder one as a value, which such
a delete takes back.

The test loads tests/python/class_body_dynamic_deletes.py and compares every
check with CPython's answer.  ClassBodySeesItsLocalsTestCase checks which
bodies and defs the rule reaches."
Class {
	#name : 'ClassBodyDynamicDeletesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ClassBodyDynamicDeletesTestCase >> fixtureCheckCount [

	^ 22

]

{ #category : 'Grail-Fixture' }
ClassBodyDynamicDeletesTestCase >> fixtureModuleName [

	^ 'classbodydynamicdeletes'

]

{ #category : 'Grail-Fixture' }
ClassBodyDynamicDeletesTestCase >> fixturePath [

	^ 'tests/python/class_body_dynamic_deletes.py'

]
