"``self.k(...)'' where k is a class or static method of a mixin joined with a
built-in.

``class Failure(Mixin, Exception)'', and a method of Mixin that calls its own
@classmethod as ``self.k()'': the send ``_k:kw:'' missed on the instance and
ended the session, since the recovery that loads the attribute and calls it
declined the packed spelling (Object >> ___directCallRecover___:args:).

The test loads tests/python/mixin_classmethod_self_call.py and compares every
check with CPython's answer."
Class {
	#name : 'MixinClassmethodSelfCallTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MixinClassmethodSelfCallTestCase >> fixtureCheckCount [

	^ 73

]

{ #category : 'Grail-Fixture' }
MixinClassmethodSelfCallTestCase >> fixtureModuleName [

	^ 'mixinclassmethodselfcall'

]

{ #category : 'Grail-Fixture' }
MixinClassmethodSelfCallTestCase >> fixturePath [

	^ 'tests/python/mixin_classmethod_self_call.py'

]
