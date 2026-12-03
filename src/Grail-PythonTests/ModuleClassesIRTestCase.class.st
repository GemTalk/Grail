"
Module-level class statements behave as CPython's do, on both codegen arms
(plan P4.4).

tests/python/module_classes_ir.py and its body hold the shapes, measured
against CPython 3.14.8: binding and rebinding, the namespace, class-body
control flow, walrus and locals(), nested qualnames, classes in if / try /
for / with, class decorators applied from the module frame at their lines,
metaclasses with class keywords, __init_subclass__ and __set_name__, super()
and __class__, Enum, IntFlag, dataclass, NamedTuple, TypedDict, __slots__,
annotations and PEP 695 generic classes.  Until P4.4 builds them through the
P3 class-build emitter every module-level class is a text helper on the IR
arm, so both tests pin what that move must keep.  What it is expected to
change is listed in the body's docstring and left out.
"
Class {
	#name : 'ModuleClassesIRTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
ModuleClassesIRTestCase >> ___disagreementsIn___: aModule [
	^ ((aModule @env1:___pyAttrLoad___: #'DISAGREEMENTS') @env1:__repr__) asString

]

{ #category : 'Grail-Private' }
ModuleClassesIRTestCase >> ___loadIR: irBoolean [
	"The driver and its body, fresh, with the IR arm forced on or off."

	self ___reset___.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/module_classes_ir.py'
		name: 'module_classes_ir'

]

{ #category : 'Grail-Private' }
ModuleClassesIRTestCase >> ___reset___ [
	#('module_classes_ir' 'module_classes_ir_body') do: [:n |
		(importlib @env1:modules) removeKey: n asSymbol ifAbsent: [].
		self ___forgetCanonicalModule___: n]

]

{ #category : 'Grail-Setup' }
ModuleClassesIRTestCase >> tearDown [
	importlib ___irStrictForce___: nil.
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	self ___reset___.
	super tearDown

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testAgreesWithCPythonOnTheTextArm [
	| mod |
	mod := self ___loadIR: false.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testAgreesWithCPythonThroughIR [
	"Strict, so an IR build that fails raises rather than falling back."

	| mod |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___loadIR: true.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testTheCensusCountsEveryModuleLevelClass [
	"The ``mc:'' census rows (importlib class >> ___irCensusModuleClasses___:)
	count every module-level class statement of the body -- 31 at the top and
	9 in an if, a for, a try or a with -- and not its two PEP 695 classes,
	which the parser makes classes inside scope functions.  The shape rows
	were checked against CPython's ast of the body."

	| rows |
	importlib ___irCensusReset___.
	importlib ___irCensusOn: true.
	[self ___loadIR: importlib ___irCodegenSupported___]
		ensure: [importlib ___irCensusOn: false].
	rows := (importlib ___irCensus___ at: #byModule) at: 'module_classes_ir_body'.
	importlib ___irCensusReset___.
	self assert: (rows at: #'mc:class' ifAbsent: [0]) equals: 40.
	self assert: (rows at: #'ms:ClassDef' ifAbsent: [0]) equals: 31.
	self assert: (rows at: #'mc:place:ClassDef' ifAbsent: [0]) equals: 31.
	self assert: (rows at: #'mc:place:Try' ifAbsent: [0]) equals: 5.
	self assert: (rows at: #'mc:place:If' ifAbsent: [0]) equals: 2.
	self assert: (rows at: #'mc:place:For' ifAbsent: [0]) equals: 1.
	self assert: (rows at: #'mc:place:With' ifAbsent: [0]) equals: 1.
	self assert: (rows at: #'mc:bases:none' ifAbsent: [0]) equals: 28.
	self assert: (rows at: #'mc:body:walrus' ifAbsent: [0]) equals: 1.
	self assert: (rows at: #'mc:metaclass' ifAbsent: [0]) equals: 1.
	self assert: (rows at: #'mc:keywords' ifAbsent: [0]) equals: 2.
	"Meta, Registry, SuperChild and SuperGrandchild: zero-argument super()
	or __class__ in a method (#2388)."
	self assert: (rows at: #'mc:classCell' ifAbsent: [0]) equals: 4

]
