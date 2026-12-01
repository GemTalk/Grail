"
#2166: a top-level ``def'' binds its name when its statement runs, as
CPython's does, on both codegen arms.

A top-level def's function is a method of the module class, compiled before
the body runs, and an absent module slot means that method -- so the name
used to exist from the first line of the body.  The body's first act now
stores a GrailUnboundDef in the slot of every top-level def name
(module >> ___markDefsUnbound___:), each def statement removes it
(module >> ___bindModuleDef___:), and every reader treats it as absent.  A
def that a later def of its name replaces is a closure stored in the slot,
as a def in an if is, and only the last compiles to a method.

tests/python/module_def_binding.py holds the checks, measured against
CPython 3.14.8; these tests load it on each arm and read its verdict.
"
Class {
	#name : 'ModuleDefBindingTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
ModuleDefBindingTestCase >> ___bodyOf___: aDriver [
	^ (importlib @env1:modules) at: #'module_def_binding_body'

]

{ #category : 'Grail-Private' }
ModuleDefBindingTestCase >> ___disagreementsIn___: aModule [
	^ ((aModule @env1:___pyAttrLoad___: #'DISAGREEMENTS') @env1:__repr__) asString

]

{ #category : 'Grail-Private' }
ModuleDefBindingTestCase >> ___loadIR: irBoolean [
	"The driver and its body, fresh, with the IR arm forced on or off."

	self ___reset___.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/module_def_binding.py'
		name: 'module_def_binding'

]

{ #category : 'Grail-Private' }
ModuleDefBindingTestCase >> ___reset___ [
	#('module_def_binding' 'module_def_binding_body' 'module_def_binding_cycle') do: [:n |
		(importlib @env1:modules) removeKey: n asSymbol ifAbsent: [].
		self ___forgetCanonicalModule___: n]

]

{ #category : 'Grail-Setup' }
ModuleDefBindingTestCase >> tearDown [
	importlib ___irStrictForce___: nil.
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	self ___reset___.
	super tearDown

]

{ #category : 'Grail-Tests' }
ModuleDefBindingTestCase >> testAgreesWithCPythonOnTheTextArm [
	"The text arm binds at the statement too: the same marker store opens the
	one text ``initialize'', and the same send closes each def."

	| mod |
	mod := self ___loadIR: false.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'

]

{ #category : 'Grail-Tests' }
ModuleDefBindingTestCase >> testAgreesWithCPythonThroughIR [
	"Strict, so an IR build that fails raises rather than falling back to the
	text it would otherwise agree with."

	| mod |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___loadIR: true.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
ModuleDefBindingTestCase >> testNoMarkerOutlivesTheBody [
	"Once the body has run every def has bound its name, so no slot holds a
	marker: the module is as it was before #2166, and a module-function call
	pays nothing for it.  (A slot may hold the function's cached handle -- a
	read of the function memoises it -- but never a marker.)"

	| body |
	self ___loadIR: importlib ___irCodegenSupported___.
	body := self ___bodyOf___: nil.
	self assert: (body dynamicInstanceVariables
			select: [:k | (body dynamicInstVarAt: k) class == GrailUnboundDef]) isEmpty

]

{ #category : 'Grail-Tests' }
ModuleDefBindingTestCase >> testOnlyTheLastDefOfANameIsAMethod [
	"``def arity(x)'' then ``def arity(x, y)'': only the second is a method of
	the module class.  The first was a closure in the slot while it was bound;
	compiling it as a method as well left ``arity:'' behind, and ``arity(1)''
	ran it after the second def where CPython raises TypeError."

	| cls |
	self ___loadIR: importlib ___irCodegenSupported___.
	cls := (self ___bodyOf___: nil) class.
	self assert: (cls includesSelector: #'arity:_:' environmentId: 1).
	self deny: (cls includesSelector: #'arity:' environmentId: 1).
	self assert: (cls includesSelector: #'dup' environmentId: 1)

]
