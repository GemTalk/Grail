"@staticmethod over a decorated def is static through an instance too.

The class held what the decorators under @staticmethod returned, an ordinary
function, so an instance bound itself to it: self.f(1) under ``@staticmethod
@functools.lru_cache'' raised ``takes 1 positional argument but 2 were given''.
The class statement re-applies the staticmethod over the decorators now, as it
did for classmethod (FunctionDefAst >> ___staticMethodIsOutermost___).

The tests load tests/python/decorated_staticmethod.py and compare every check
with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'DecoratedStaticMethodTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
DecoratedStaticMethodTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/decorated_staticmethod.py'
		name: 'decoratedstaticmethod'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 85.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
DecoratedStaticMethodTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'decoratedstaticmethod' ifAbsent: [].
	self ___forgetCanonicalModule___: 'decoratedstaticmethod'

]

{ #category : 'Grail-Setup' }
DecoratedStaticMethodTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
DecoratedStaticMethodTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
DecoratedStaticMethodTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
