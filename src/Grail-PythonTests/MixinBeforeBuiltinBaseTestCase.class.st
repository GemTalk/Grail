"A class listed before a built-in base, and a __new__ that is inherited (#3661, #3665, #3671)."
Class {
	#name : 'MixinBeforeBuiltinBaseTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MixinBeforeBuiltinBaseTestCase >> fixtureCheckCount [

	^ 102

]

{ #category : 'Grail-Fixture' }
MixinBeforeBuiltinBaseTestCase >> fixtureModuleName [

	^ 'mixin_before_builtin_base'

]

{ #category : 'Grail-Fixture' }
MixinBeforeBuiltinBaseTestCase >> fixturePath [

	^ 'tests/python/mixin_before_builtin_base.py'

]

{ #category : 'Grail-Fixture' }
MixinBeforeBuiltinBaseTestCase >> fixtureResultsName [

	^ #'r'

]
