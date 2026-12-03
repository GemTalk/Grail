"
#2322: a class statement that writes no ``metaclass='' takes its metaclass
from its bases on every build, including a re-import that reuses the class.

Grail reuses a module-level class's identity across imports (the canonical
class registry) and records a class's metaclass per session, keyed by the
class (object >> ___grailSetMetaclass___:).  An enum subclass E2 of an enum
that names a Python metaclass IDM got a record of its own on its first build;
on a re-import the inheriting walk in object class >>
___grailPrepareNamespace___:bases:keywords: started at E2 and stopped at that
stale record, so E2 dispatched to the FIRST import's IDM.  A class statement
now forgets its class's own records before it records the metaclass.

tests/python/enum_metaclass_reimport.py holds the checks, measured against
CPython 3.14.8; these tests load it on each arm and read its verdict.
"
Class {
	#name : 'EnumMetaclassReimportTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
EnumMetaclassReimportTestCase >> ___disagreementsIn___: aModule [
	^ ((aModule @env1:___pyAttrLoad___: #'DISAGREEMENTS') @env1:__repr__) asString

]

{ #category : 'Grail-Private' }
EnumMetaclassReimportTestCase >> ___loadIR: irBoolean [
	"The driver, fresh, with the IR arm forced on or off.  It imports its body
	three times itself."

	self ___reset___.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/enum_metaclass_reimport.py'
		name: 'enum_metaclass_reimport'

]

{ #category : 'Grail-Private' }
EnumMetaclassReimportTestCase >> ___reset___ [
	#('enum_metaclass_reimport' 'enum_metaclass_reimport_body') do: [:n |
		(importlib @env1:modules) removeKey: n asSymbol ifAbsent: [].
		self ___forgetCanonicalModule___: n]

]

{ #category : 'Grail-Setup' }
EnumMetaclassReimportTestCase >> tearDown [
	importlib ___irStrictForce___: nil.
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	self ___reset___.
	super tearDown

]

{ #category : 'Grail-Tests' }
EnumMetaclassReimportTestCase >> testAgreesWithCPythonOnTheTextArm [
	"The record is runtime state, so the text arm had the defect too."

	| mod |
	mod := self ___loadIR: false.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'

]

{ #category : 'Grail-Tests' }
EnumMetaclassReimportTestCase >> testAgreesWithCPythonThroughIR [
	"Strict, so an IR build that fails raises rather than falling back."

	| mod |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___loadIR: true.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
EnumMetaclassReimportTestCase >> testTheReimportsReuseTheClass [
	"The defect needs a REUSED class: a fresh one has no stale record.  So the
	fixture is only a regression test while Grail keeps E2's identity across
	its three imports (CPython mints a new class each time)."

	| mod |
	mod := self ___loadIR: importlib ___irCodegenSupported___.
	self assert: (mod @env1:___pyAttrLoad___: #'E2_REUSED') equals: true

]
