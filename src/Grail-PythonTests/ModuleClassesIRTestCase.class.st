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

P4.4c does the same for a class NESTED in a module-level if, try, with, for or
while loop or match case: tests/python/module_nested_classes_ir.py, whose
checks also cover a new class per loop iteration, break, continue and the
loops' else, the match cases, __exit__ and finally on an error out of the
body, and a decorator applied once per iteration.

P4.4e builds the statements the parser makes of a PEP 695 class or generic
type alias at module level -- a scope function, ``C =
deco(___generic_parameters_of_C___())'' and a del -- through IR, where the
assignment and the del were kept on text (``msr:typeParams''):
tests/python/module_pep695_classes_ir.py.
"
Class {
	#name : 'ModuleClassesIRTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
ModuleClassesIRTestCase >> ___disagreeing___: keys in: aModule [
	"Those of keys whose R entry is not the fixture's EXPECTED one, by repr."

	| r expected |
	r := aModule @env1:___pyAttrLoad___: #'R'.
	expected := aModule @env1:___pyAttrLoad___: #'EXPECTED'.
	^ (keys reject: [:k |
		((r @env1:__getitem__: k) @env1:__repr__) asString
			= ((expected @env1:__getitem__: k) @env1:__repr__) asString]) asArray

]

{ #category : 'Grail-Private' }
ModuleClassesIRTestCase >> ___disagreementsIn___: aModule [
	^ ((aModule @env1:___pyAttrLoad___: #'DISAGREEMENTS') @env1:__repr__) asString

]

{ #category : 'Grail-Private' }
ModuleClassesIRTestCase >> ___loadCellConfigured [
	"The ``__class__'' cell fixture, fresh, on the arm GRAIL_IR_CODEGEN
	selects (the IR arm by default, the text arm in the merge queue's
	GRAIL_IR_CODEGEN=0 run)."

	self ___reset___.
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/module_class_cell_ir.py'
		name: 'module_class_cell_ir'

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
ModuleClassesIRTestCase >> ___loadNestedIR: irBoolean [
	"The nested-classes driver and its body, fresh, with the IR arm forced on
	or off."

	self ___reset___.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/module_nested_classes_ir.py'
		name: 'module_nested_classes_ir'

]

{ #category : 'Grail-Private' }
ModuleClassesIRTestCase >> ___loadPep695IR: irBoolean [
	"The PEP 695 driver and its body, fresh, with the IR arm forced on or off."

	self ___reset___.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/module_pep695_classes_ir.py'
		name: 'module_pep695_classes_ir'

]

{ #category : 'Grail-Private' }
ModuleClassesIRTestCase >> ___reset___ [
	#('module_classes_ir' 'module_classes_ir_body' 'module_class_frames_ir'
	  'module_class_frames_ir_body' 'module_class_frames_ir_raise'
	  'module_nested_classes_ir' 'module_nested_classes_ir_body'
	  'module_nested_classes_ir_raise' 'module_class_cell_ir'
	  'module_pep695_classes_ir' 'module_pep695_classes_ir_body'
	  'module_pep695_classes_ir_raise' 'module_pep695_classes_ir_raise_top') do: [:n |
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
	"The fixture's KNOWN: a re-pointed class's OLD class, which keeps its own
	cell -- so a slots=True dataclass's staticmethod, which runs on the old
	class, reads it too.  ``in_loop'' agrees since P4.6a: the second run of a
	class statement finds its def ids in the session id cache and builds
	through IR, with the class cell, where it compiled the text literal."
	self assert: ((mod @env1:___pyAttrLoad___: #'KNOWN_DISAGREEING') @env1:__repr__) asString
		equals: '[''dataclass_slots_static'', ''repoint_old_class'']'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testClassCellOnTheTextArm [
	"The text arm still reads a module-level class's ``__class__'' and its
	zero-argument super()'s class by NAME off the module (decision D3 of the
	P4.4 design): every check in which that name no longer holds the class
	disagrees there (``during_build'' too: a metaclass or __init_subclass__
	calls the method before the name is bound), and so does the receiver
	check, which that read cannot make, and ``repoint_by_hand'''s copy of a
	class, which reads the new class by name before its cell is re-pointed.
	The rest agree -- ``class_body'' too since #2375: a zero-argument super()
	whose frame is the class body raises ``no arguments'' before it reads the
	class at all."

	| mod |
	mod := self ___loadCellIR: false.
	self assert: (self ___disagreementsIn___: mod)
		equals: '[''decorated_subclass'', ''decorated_wrapper'', ''during_build'', ''in_if'', ''mixin'', ''rebound_later'', ''receiver_check'', ''repoint_by_hand'', ''same_name'', ''second_same_name'']'

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testClassFramesAgreeWithCPythonThroughIR [
	"P4.4b: a module-level class body is a frame of its own, named for the
	class, at its own lines; its header is evaluated in __build_class__ order;
	a try or a with in it catches in it; and an error out of its body, out of
	a function it calls and out of its metaclass is walked to the importer
	with CPython's frames.  The class-body frame's code starts at the class's
	first line (#2412), and its f_locals -- and so builtins.locals(), vars()
	and dir() called as values -- is the class namespace (#2410), module-level
	and method-local.  Strict, so an IR build that fails raises."

	| mod |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___loadFramesIR: true.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	self assert: ((mod @env1:___pyAttrLoad___: #'KNOWN_DISAGREEING') @env1:__repr__) asString
		equals: '[]'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testClassFramesOnTheTextArm [
	"The text arm builds a module-level class inline in the module body, as it
	always has (decision D3 of the P4.4 design): the class body runs in the
	``<module>'' frame and the decorators are evaluated after the class is
	built.  Only the metaclass's traceback agrees with CPython there.  With no
	class-body frame there is no class-body first line (#2412) and no frame
	whose f_locals is the class namespace (#2410); plan step P6 retires both."

	| mod |
	mod := self ___loadFramesIR: false.
	self assert: (self ___disagreementsIn___: mod)
		equals: '[''body_caught'', ''body_frame'', ''class_body_locals'', ''class_body_locals_write'', ''comprehension_frame'', ''decorated_first_line'', ''header_order'', ''local_class_body_locals'', ''local_first_lines'', ''nested_frame'', ''plain_first_line'', ''raise_body'', ''raise_call'', ''recursive_class_body_locals'']'

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testDataclassSlotsCellOnTheConfiguredArm [
	"#2428: @dataclass(slots=True) builds a NEW class, and CPython 3.14's
	dataclasses re-points the methods' ``__class__'' cell at it through
	``f.__code__.co_freevars'' and ``f.__closure__''.  Its super() and
	``__class__'' read the new class, a method that uses neither reports no
	free variable, and one cell serves every method, a classmethod and a
	property included -- with a mixin, in a module-level ``if'' and
	method-local.  On whichever arm the run selects: the text arm reads the
	name, which holds the new class, and must keep agreeing."

	| mod |
	mod := self ___loadCellConfigured.
	self assert: (self ___disagreeing___: #('dataclass_slots' 'dataclass_slots_cell'
			'dataclass_slots_mixin' 'dataclass_slots_in_if' 'dataclass_slots_local')
			in: mod)
		equals: #()

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testDataclassSlotsCellThroughIR [
	"#2428 on the IR arm, strict and with no fallback: setting the cell
	``__closure__'' reports re-points what the methods read -- the class,
	stored on the NEW class under the class statement's key -- and the old
	class keeps its own entry.  ``repoint_by_hand'' does it outside
	dataclasses: a type() copy of the namespace fails super()'s receiver
	check until its cell is set."

	| mod old new key holder |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___loadCellIR: true.
	self assert: (self ___disagreeing___: #('dataclass_slots' 'dataclass_slots_cell'
			'dataclass_slots_mixin' 'dataclass_slots_in_if' 'dataclass_slots_local'
			'repoint_by_hand')
			in: mod)
		equals: #().
	old := mod @env1:___pyAttrLoad___: #'Repointed_old'.
	new := mod @env1:___pyAttrLoad___: #'Repointed'.
	self deny: old == new.
	holder := old @env1:___dynInstVars___.
	key := (holder dynamicInstanceVariables select: [:k |
		old @env1:___grailIsModuleClassCellKey___: k]) asArray.
	self assert: key size equals: 1.
	key := key first.
	self assert: (holder dynamicInstVarAt: key) == old.
	self assert: ((new @env1:___dynInstVars___) dynamicInstVarAt: key) == new.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testEveryNestedClassIsBuiltThroughIR [
	"P4.4c: a class in a module-level if, try, with, loop or match case is no
	longer a reason to keep its statement on text (``msr:nested:ClassDef''):
	the statement is IR, and the class is built by an IR class helper of its
	own on the module class (``th:irModuleHelper''), as a top-level class is.
	The nested-classes body holds 33 such classes in 23 statements, and two
	at the top, and refuses no statement;
	the module-classes body's nine nested classes, in six statements, join its
	31 top-level ones (30 until plan P4.4f built ``class Walrus'')."

	| rows body helpers |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	importlib ___irCensusReset___.
	importlib ___irCensusOn: true.
	"Each load resets the other's modules out of sys.modules; the census rows
	stay, and the nested body, loaded last, is the one read below."
	[self ___loadIR: true. self ___loadNestedIR: true]
		ensure: [importlib ___irCensusOn: false].
	rows := (importlib ___irCensus___ at: #byModule) at: 'module_nested_classes_ir_body'.
	self assert: ((rows keys select: [:k | k beginsWith: 'msr:']) asArray) equals: #()
		description: rows printString.
	self assert: (rows at: #'th:irModuleHelper' ifAbsent: [0]) equals: 35.
	rows := (importlib ___irCensus___ at: #byModule) at: 'module_classes_ir_body'.
	importlib ___irCensusReset___.
	self assert: (rows at: #'msr:nested:ClassDef' ifAbsent: [0]) equals: 0.
	self assert: (rows at: #'th:irModuleHelper' ifAbsent: [0]) equals: 40.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0.
	body := ((importlib @env1:modules) at: #'module_nested_classes_ir_body') class.
	helpers := ((body selectorsForEnvironment: 1) select: [:sel |
		(BaseException ___classBodyHelperClassNameFor___: sel) notNil
			and: [(body categoryOfSelector: sel environmentId: 1) = #'Grail-IR Class Helpers']])
		collect: [:sel | BaseException ___classBodyHelperClassNameFor___: sel].
	#('InIf' 'InElif' 'InTry' 'InExcept' 'InFinally' 'InTryElse' 'InExceptStar' 'BodyRaises'
	  'InWith' 'ReadsWithTarget' 'ReadsHandlerName' 'InFor' 'Loop2' 'ForElse' 'InWhile' 'Matched' 'MatchFrame' 'Ordered' 'Stamped'
	  'Boomed' 'Catches' 'Comprehends' 'Outer' 'Deep')
		do: [:n | self assert: (helpers includes: n) description: n].
	"One helper per class STATEMENT: the four ``Matched'' are four."
	self assert: (helpers select: [:n | n = 'Matched']) size equals: 4

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testEveryTopLevelClassIsBuiltThroughIR [
	"P4.4b: every class at the top of the body is an IR module statement
	(``msi:ClassDef''), built by an IR class helper of its own on the module
	class (``th:irModuleHelper'').  ``class Walrus'', whose body binds a walrus,
	was the one left on text (``msr:class:walrus'') until plan P4.4f.  The classes nested
	in an if, a for, a try or a with are built through IR as well since P4.4c
	(testEveryNestedClassIsBuiltThroughIR), so they have helpers too."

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
	self assert: (rows at: #'msi:ClassDef' ifAbsent: [0]) equals: 31.
	self assert: (rows at: #'th:irModuleHelper' ifAbsent: [0]) equals: 40.
	self assert: ((rows keys select: [:k | k beginsWith: 'msr:']) asArray)
		equals: #().
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0.
	body := ((importlib @env1:modules) at: #'module_classes_ir_body') class.
	helpers := (body selectorsForEnvironment: 1) select: [:sel |
		(BaseException ___classBodyHelperClassNameFor___: sel) notNil
			and: [(body categoryOfSelector: sel environmentId: 1) = #'Grail-IR Class Helpers']].
	"Beside the module-level classes' helpers the module class holds the
	method-local ones of its defs (the PEP 695 scope functions'), so the
	module-level ones are checked by name."
	helpers := helpers collect: [:sel | BaseException ___classBodyHelperClassNameFor___: sel].
	#('Later' 'Plain' 'Decorated' 'Meta' 'WithMeta' 'Colour' 'Point' 'NT' 'TD' 'Slotted' 'Annotated'
	  'Walrus')
		do: [:n | self assert: (helpers includes: n) description: n]

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testNestedClassesAgreeWithCPythonThroughIR [
	"P4.4c: a class in a module-level if, elif, try (body, handler, else,
	finally, except*), with, for or while (body and else) or match case runs
	its body in a frame of its own, at its own lines, called from ``<module>''
	at the class line; an error out of it has an entry for it, caught or
	walked to the importer, through __exit__ and finally; a loop builds a new
	class every iteration; the header is evaluated in __build_class__ order
	and the decorators are applied from the module frame.  Strict, so an IR
	build that fails raises."

	| mod |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___loadNestedIR: true.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	"A frame that calls out of an except* handler reads the line of the raise
	in its try, on both arms and for any call: not the class build's."
	self assert: ((mod @env1:___pyAttrLoad___: #'KNOWN_DISAGREEING') @env1:__repr__) asString
		equals: '[''except_star_frame'']'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testNestedClassesOnTheTextArm [
	"The text arm builds a nested class inline in the module body, as it
	always has (decision D3 of the P4.4 design): its body runs in the
	``<module>'' frame and its decorators are evaluated after the class is
	built.  What does not read a frame agrees with CPython there: the loops'
	new class per iteration, the match cases, a decorator per iteration and
	a raising one."

	| mod |
	mod := self ___loadNestedIR: false.
	self assert: (self ___disagreementsIn___: mod)
		equals: '[''body_calls'', ''body_frame_holds'', ''body_raises'', ''deep'', ''finally_raise'', ''for'', ''for_break'', ''header_order'', ''if'', ''match_frame'', ''raise_if'', ''raise_loop'', ''raise_try'', ''raise_with'', ''try'', ''while'', ''with'']'

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testPep695ClassesAgreeWithCPythonThroughIR [
	"P4.4e: a PEP 695 class or generic type alias at module level -- its
	parameters, generic base, lazy bounds, name resolution, __class__ cell and
	super(), decorators at their lines, the class body's frame and the
	tracebacks out of it, at the top of the body, in an ``if'' and in a
	function -- agrees with CPython.  Strict, so an IR build that fails
	raises."

	| mod |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___loadPep695IR: true.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	"On every arm: the scope function's frame name, ``class C[T](C)'', and
	the frames a lazy bound is evaluated in."
	self assert: ((mod @env1:___pyAttrLoad___: #'KNOWN_DISAGREEING') @env1:__repr__) asString
		equals: '[''lazy_bound_frames'', ''scope_frame_name'', ''self_base'']'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testPep695ClassesOnTheTextArm [
	"The text arm builds a PEP 695 class inline in its scope function, as it
	always has (decision D3 of the P4.4 design): the class body has no frame
	of its own, so the checks that read it disagree.  The rest agree."

	| mod |
	mod := self ___loadPep695IR: false.
	self assert: (self ___disagreementsIn___: mod)
		equals: '[''body_frames'', ''in_if_frames'', ''method_local_frames'', ''raise_body'', ''raise_top'']'.
	self assert: ((mod @env1:___pyAttrLoad___: #'KNOWN_DISAGREEING') @env1:__repr__) asString
		equals: '[''lazy_bound_frames'', ''scope_frame_name'', ''self_base'']'

]

{ #category : 'Grail-Tests' }
ModuleClassesIRTestCase >> testPep695StatementsAreBuiltThroughIR [
	"P4.4e: no statement of the PEP 695 body is kept on text.  The 22 classes
	and 2 aliases are each a scope def, an assignment and a del: the dels
	alone are 24 ``msi:Delete'' rows, where they were ``msr:typeParams''.  Each
	class is built by an IR class helper of its own, a method-local one of its
	scope function (P3), and the statement helpers' Python holds the class's
	header line but not its body, which is that helper's (#1137)."

	| rows body helpers sources |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	importlib ___irCensusReset___.
	importlib ___irCensusOn: true.
	[self ___loadPep695IR: true]
		ensure: [importlib ___irCensusOn: false].
	rows := (importlib ___irCensus___ at: #byModule) at: 'module_pep695_classes_ir_body'.
	importlib ___irCensusReset___.
	self assert: ((rows keys select: [:k | k beginsWith: 'msr:']) asArray) equals: #()
		description: rows printString.
	self assert: (rows at: #'msi:Delete' ifAbsent: [0]) equals: 24.
	self assert: (rows at: #'msi:FunctionDef' ifAbsent: [0])
		equals: (rows at: #'ms:FunctionDef') description: rows printString.
	self assert: (rows at: #'msi:Assign' ifAbsent: [0])
		equals: (rows at: #'ms:Assign') description: rows printString.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0.
	body := ((importlib @env1:modules) at: #'module_pep695_classes_ir_body') class.
	helpers := ((body selectorsForEnvironment: 1) select: [:sel |
		(BaseException ___classBodyHelperClassNameFor___: sel) notNil
			and: [(body categoryOfSelector: sel environmentId: 1) = #'Grail-IR Class Helpers']])
		collect: [:sel | BaseException ___classBodyHelperClassNameFor___: sel].
	#('Plain' 'Many' 'Lazy' 'Res' 'Private' 'Sup' 'Later' 'Decorated' 'Wrapped' 'FrameProbe'
	  'NT' 'Proto' 'WithMeta' 'DC')
		do: [:n | self assert: (helpers includes: n) description: n].
	sources := ((body selectorsForEnvironment: 1) select: [:sel | ModuleBodySeam isHelperSelector: sel])
		collect: [:sel | (body compiledMethodAt: sel environmentId: 1) sourceString].
	self assert: (sources anySatisfy: [:src | (src indexOfSubCollection: 'class Sup[T](Base):') > 0]).
	self deny: (sources anySatisfy: [:src |
		(src indexOfSubCollection: 'return ''Sup>'' + super().f()') > 0])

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
