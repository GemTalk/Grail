"A method with a private name keeps its decorator.

A class body knew a def by two names: the one it binds (``_C__m'') and the one
it was written with (``__m'').  The decorators' result was stored under the
second, where nothing looks, so self.__m() ran without them; the property
table, the metaclass namespace, the abstract names, and every question that
compares a def with a name read elsewhere in the body mixed the two the same
way.  They ask for the bound name now (FunctionDefAst and ClassDefAst >>
___mangledName___).

The tests load tests/python/private_name_decorators.py and compare every check
with CPython's answer, on the IR arm and on the text arm."
Class {
	#name : 'PrivateNameDecoratorsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
PrivateNameDecoratorsTestCase >> ___checkFixtureUnderIR___: irCodegen [
	"Compile the fixture on the IR arm (irCodegen true) or the text arm, and
	assert that every check agrees with CPython."

	| mod bad |
	self ___forget___.
	importlib ___irCodegenForce___: irCodegen.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/private_name_decorators.py'
		name: 'privatenamedecorators'.
	self assert: ((mod @env1:___pyAttrLoad___: #'RESULTS') @env1:__len__) equals: 270.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: bad size) collect: [:i | (bad at: i) asString]) printString

]

{ #category : 'Grail-Helpers' }
PrivateNameDecoratorsTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: #'privatenamedecorators' ifAbsent: [].
	self ___forgetCanonicalModule___: 'privatenamedecorators'

]

{ #category : 'Grail-Setup' }
PrivateNameDecoratorsTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
PrivateNameDecoratorsTestCase >> testTheFixtureAgreesWithCPython [

	importlib ___irCodegenSupported___ ifFalse: [^ self].
	self ___checkFixtureUnderIR___: true

]

{ #category : 'Grail-Tests' }
PrivateNameDecoratorsTestCase >> testTheFixtureAgreesWithCPythonOnTheTextArm [

	self ___checkFixtureUnderIR___: false

]
