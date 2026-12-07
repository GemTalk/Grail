"
Module-level class statements behave as CPython's do, on both codegen arms
(plan P4.4).

tests/python/module_classes_ir.py and its body hold the shapes, measured
against CPython 3.14.8: binding and rebinding, the namespace, class-body
control flow, walrus and locals(), nested qualnames, classes in if / try /
for / with, class decorators applied from the module frame at their lines,
metaclasses with class keywords, __init_subclass__ and __set_name__, super()
and __class__, Enum, IntFlag, dataclass, NamedTuple, TypedDict, __slots__,
annotations and PEP 695 generic classes.  Both arms must agree with CPython
on them, before and after P4.4b moved a class at the top of a module body
from a text helper to an IR statement and an IR class helper of its own.

What P4.4b changes on the IR arm is tests/python/module_class_frames_ir.py's:
a class body is a frame of its own (#2348), its header is evaluated in
__build_class__ order (#2257), a try in it catches in that frame, and an error
out of it has an entry for it.  The text arm keeps the class body in the
module frame (decision D3), and its test lists what it answers there.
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
ModuleClassesIRTestCase >> ___loadCellIR: irBoolean [
	"The ``__class__'' cell fixture, fresh, with the IR arm forced on or off."

	self ___reset___.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/module_class_cell_ir.py'
		name: 'module_class_cell_ir'

]

{ #category : 'Grail-Private' }
ModuleClassesIRTestCase >> ___loadFramesIR: irBoolean [
	"The frames driver and its body, fresh, with the IR arm forced on or off."

	self ___reset___.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/module_class_frames_ir.py'
		name: 'module_class_frames_ir'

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
	#('module_classes_ir' 'module_classes_ir_body' 'module_class_frames_ir'
	  'module_class_frames_ir_body' 'module_class_frames_ir_raise' 'module_class_cell_ir') do: [:n |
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
ModuleClassesIRTestCase >> testClassCellAgreesWithCPythonThroughIR [
	"P4.4d: a module-level class's methods read the class its statement built
	out of the ``__class__'' cell stored on it, not the module's name for it
	(#2388) -- ``class B(B)'', a decorator returning a wrapper or a subclass,
	the name rebound, a second class of the name, a class in an ``if'' and in
	a loop -- and zero-argument super() checks its receiver (#2176).  Strict,
	so an IR build that fails raises."

	| mod |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___loadCellIR: true.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	"The fixture's KNOWN: a @dataclass(slots=True) class's new copies of its
	methods, and the second class a loop builds from one statement."
	self assert: ((mod @env1:___pyAttrLoad___: #'KNOWN_DISAGREEING') @env1:__repr__) asString
		equals: '[''dataclass_slots'', ''in_loop'']'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testClassCellOnTheTextArm [
	"The text arm still reads a module-level class's ``__class__'' and its
	zero-argument super()'s class by NAME off the module (decision D3 of the
	P4.4 design): every check in which that name no longer holds the class
	disagrees there (``during_build'' too: a metaclass or __init_subclass__
	calls the method before the name is bound), and so does the receiver
	check, which that read cannot make.  The rest agree."

	| mod |
	mod := self ___loadCellIR: false.
	self assert: (self ___disagreementsIn___: mod)
		equals: '[''class_body'', ''decorated_subclass'', ''decorated_wrapper'', ''during_build'', ''in_if'', ''mixin'', ''rebound_later'', ''receiver_check'', ''same_name'', ''second_same_name'']'

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testClassFramesAgreeWithCPythonThroughIR [
	"P4.4b: a module-level class body is a frame of its own, named for the
	class, at its own lines; its header is evaluated in __build_class__ order;
	a try or a with in it catches in it; and an error out of its body, out of
	a function it calls and out of its metaclass is walked to the importer
	with CPython's frames.  Strict, so an IR build that fails raises."

	| mod |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___loadFramesIR: true.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	self assert: ((mod @env1:___pyAttrLoad___: #'KNOWN_DISAGREEING') @env1:__repr__) asString
		equals: '[''decorated_first_line'']'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testClassFramesOnTheTextArm [
	"The text arm builds a module-level class inline in the module body, as it
	always has (decision D3 of the P4.4 design): the class body runs in the
	``<module>'' frame and the decorators are evaluated after the class is
	built.  Only the metaclass's traceback agrees with CPython there."

	| mod |
	mod := self ___loadFramesIR: false.
	self assert: (self ___disagreementsIn___: mod)
		equals: '[''body_caught'', ''body_frame'', ''comprehension_frame'', ''header_order'', ''nested_frame'', ''raise_body'', ''raise_call'']'

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testEveryTopLevelClassIsBuiltThroughIR [
	"P4.4b: every class at the top of the body but one is an IR module
	statement (``msi:ClassDef''), built by an IR class helper of its own on the
	module class (``th:irModuleHelper'').  The one is ``class Walrus'', whose
	body binds a walrus, which no IR class helper builds yet (plan row H,
	P4.4f): it stays text, counted as ``msr:class:walrus''.  The classes nested
	in an if, a for, a try or a with stay text too (``msr:nested:ClassDef'',
	P4.4c)."

	| rows body helpers |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	importlib ___irCensusReset___.
	importlib ___irCensusOn: true.
	[self ___loadIR: true]
		ensure: [importlib ___irCensusOn: false].
	rows := (importlib ___irCensus___ at: #byModule) at: 'module_classes_ir_body'.
	importlib ___irCensusReset___.
	self assert: (rows at: #'ms:ClassDef' ifAbsent: [0]) equals: 31.
	self assert: (rows at: #'msi:ClassDef' ifAbsent: [0]) equals: 30.
	self assert: (rows at: #'msr:class:walrus' ifAbsent: [0]) equals: 1.
	self assert: (rows at: #'th:irModuleHelper' ifAbsent: [0]) equals: 30.
	self assert: ((rows keys select: [:k | k beginsWith: 'msr:class:']) asArray)
		equals: #(#'msr:class:walrus').
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0.
	body := ((importlib @env1:modules) at: #'module_classes_ir_body') class.
	helpers := (body selectorsForEnvironment: 1) select: [:sel |
		(BaseException ___classBodyHelperClassNameFor___: sel) notNil
			and: [(body categoryOfSelector: sel environmentId: 1) = #'Grail-IR Class Helpers']].
	"Beside the module-level classes' helpers the module class holds the
	method-local ones of its defs (the PEP 695 scope functions'), so the
	module-level ones are checked by name."
	helpers := helpers collect: [:sel | BaseException ___classBodyHelperClassNameFor___: sel].
	#('Later' 'Plain' 'Decorated' 'Meta' 'WithMeta' 'Colour' 'Point' 'NT' 'TD' 'Slotted' 'Annotated')
		do: [:n | self assert: (helpers includes: n) description: n].
	self deny: (helpers includes: 'Walrus')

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
