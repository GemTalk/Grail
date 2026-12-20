Class {
	#name : 'ClassBodyNamespaceTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'testModule'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
ClassBodyNamespaceTestCase >> resultAt: key [
	^ (testModule @env1:___pyAttrLoad___: #r) @env1:__getitem__: key

]

{ #category : 'Grail-Setup' }
ClassBodyNamespaceTestCase >> setUp [
	"Reload tests/python/class_body_namespace.py fresh each test."

	| mods |
	mods := importlib @env1:modules.
	mods removeKey: #'class_body_namespace' ifAbsent: [].
	testModule := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/class_body_namespace.py')
		name: 'class_body_namespace'.

]

{ #category : 'Grail-Tests - Refusing a write' }
ClassBodyNamespaceTestCase >> testANamespaceCanRefuseADuplicate [
	"What the whole path exists to make reachable.  enum.EnumDict refuses a
	reused member name, and the refusal raises out of the class statement."

	self assert: (self resultAt: 'duplicate') asString equals: '''a'' already defined as 1'.

]

{ #category : 'Grail-Tests - Enums get one too' }
ClassBodyNamespaceTestCase >> testAnEnumBodyRunsInANamespaceWithoutNamingAMetaclass [
	"""Grail's enum metaclass is Smalltalk (``Enum class''), so there is no
	``metaclass='' keyword to carry it -- which is why the gate on an explicit
	keyword had to go.  The namespace comes from the metaclass chain instead.

	Members, autos and aliases are all unaffected: the namespace is a route,
	not a replacement."""

	self assert: (self resultAt: 'enum_members') asString equals: '[''RED'', ''GREEN'']'.
	self assert: (self resultAt: 'enum_autos') asString equals: '1,2'.
	self assert: (self resultAt: 'enum_alias') asString equals: 'True'.

]

{ #category : 'Grail-Tests - Known gaps' }
ClassBodyNamespaceTestCase >> testAnInheritedMetaclassIsNotAskedWhichIsAKnownGap [
	"Recorded, NOT endorsed.  Grail does not install a Python metaclass as the
	Smalltalk metaclass, so a subclass has nothing to ask for a namespace.  That
	is a pre-existing modelling gap rather than one this stage introduces, and
	it is what confines the change to class statements naming a metaclass."

	self assert: (self resultAt: 'inherited_metaclass_a_known_gap') asString equals: '[]'.

]

{ #category : 'Grail-Tests - Classes without a metaclass' }
ClassBodyNamespaceTestCase >> testAnOrdinaryClassEmitsWhatItAlwaysDid [
	"The change is confined to class statements that NAME a metaclass, which is
	what keeps a corpus-wide codegen change to zero regressions.  Both
	assignments still run, in order, and the last still wins."

	self assert: (self resultAt: 'ordinary_calls') asString equals: '[''first'', ''second'']'.
	self assert: (self resultAt: 'ordinary_value') asString equals: '''second'''.

]

{ #category : 'Grail-Tests - Refusing a write' }
ClassBodyNamespaceTestCase >> testAReservedSunderIsTheOtherComplaint [
	self assert: (self resultAt: 'sunder') asString
		equals: '_sunder_ names, such as ''_a_sunder_'', are reserved for future Enum use'.

]

{ #category : 'Grail-Tests - Enums get one too' }
ClassBodyNamespaceTestCase >> testAReusedMemberNameIsRefusedWhereItIsWritten [
	"""And so the value reported is the one the mapping ALREADY HOLDS.

	Grail used to name the surviving binding instead -- the metaclass hook
	noticed the clash only after the earlier store was gone -- and
	ClassBodyRebindingTestCase recorded that as a deviation.  CPython's own test
	pins the reading: test_dynamic_members_with_static_methods expects
	``'FOO_CAT' already defined as 'aloof''', the existing value."""

	self assert: (self resultAt: 'enum_duplicate') asString
		equals: '''red'' already defined as 1'.

]

{ #category : 'Grail-Tests - Enums get one too' }
ClassBodyNamespaceTestCase >> testAutoIsResolvedAtAssignment [
	"""The first thing the namespace bought that a later pass could not: a body
	that USES a member it just defined sees the number rather than an unresolved
	marker, so ``ALL = nonmember(A | B)'' works.

	This is what the READ-BACK exists for -- ___grailNsStore___ stores what the
	namespace answers, not what it was handed, so EnumDict substituting the
	resolved value is what lands on the class.  Pinned in full by
	EnumAutoAtAssignmentTestCase."""

	self assert: (self resultAt: 'auto_at_assignment') asString equals: '3'.

]

{ #category : 'Grail-Tests - Known gaps' }
ClassBodyNamespaceTestCase >> testDefsAndNestedClassesAreSeenToo [
	"Was ``...BypassItWhichIsAKnownGap'', recorded rather than endorsed since
	stage 1: a ``def'' and a nested ``class'' bind a name, CPython's namespace
	sees both, and each of Grail's had its own emission path that bypassed it.

	Stage 6 closed it -- the name is offered at its own source position, with
	the value read back off the class, since neither statement produces one
	where the body binds the name.  The gap this test recorded was the
	prerequisite for handing a faithful namespace to a metaclass's __new__.

	See ClassBodyNamespaceDefsTestCase for the full stage-6 coverage; this
	assertion stays here because it is the one that was WRONG before, and the
	pair reads as the before/after."

	self assert: (self resultAt: 'def_seen') asString equals: 'True'.
	self assert: (self resultAt: 'nested_class_seen') asString equals: 'True'.

]

{ #category : 'Grail-Tests - EnumDict construction' }
ClassBodyNamespaceTestCase >> testEnumDictTakesAClassName [
	"CPython's EnumDict records the class name so a mangled private name can be
	told from a reserved sunder.  The inherited dict constructor reads a
	positional argument as the mapping to build FROM, so ``EnumDict('Colour')''
	raised -- which is exactly what a __prepare__ returning EnumDict(cls) hit,
	and it hit it silently until the guard swallowing it was removed."

	self assert: (self resultAt: 'enumdict_named') asString equals: 'EnumDict:1'.
	self assert: (self resultAt: 'enumdict_bare') asString equals: 'EnumDict'.

]

{ #category : 'Grail-Tests - The namespace sees the body' }
ClassBodyNamespaceTestCase >> testEveryBindingIsOfferedInSourceOrder [
	"Body-level, inside a ``with'', and inside an ``if'' -- plus __doc__, which
	CPython also puts in the namespace.

	``method'' and ``Nested'' join the list at stage 6, after ``in_if'', which
	is where the body binds them.  That they arrive IN ORDER rather than in a
	pass of their own is the part that matters: CPython executes a body top to
	bottom, so a mapping that transforms or refuses a write has to see the
	same sequence.

	__module__, __qualname__ and __firstlineno__ come first, as a CPython body
	binds them before its first statement, and __static_attributes__ last.
	CPython 3.14 then offers __classdictcell__ too, for a class with a def or an
	annotation; Grail does not, which is the one place this list and CPython's
	differ."

	self assert: (self resultAt: 'seen') asString
		equals: '[''__module__'', ''__qualname__'', ''__firstlineno__'', ''__doc__'', ''plain'', ''handle'', ''in_with'', ''in_if'', ''method'', ''Nested'', ''__static_attributes__'']'.

]

{ #category : 'Grail-Tests - Refusing a write' }
ClassBodyNamespaceTestCase >> testTheRefusalReachesACompoundStatement [
	"test_enum puts the duplicate inside a ``with'' block, not at body level, so
	routing only the body-level assignments would have looked right and closed
	nothing.  Both funnel through ___classBodyDefinitionalStore___:put:."

	self assert: (self resultAt: 'duplicate_in_with') asString
		equals: '''a'' already defined as 1'.

]

{ #category : 'Grail-Tests - The namespace sees the body' }
ClassBodyNamespaceTestCase >> testTheValuesStillReachTheClass [
	"The namespace is a route, not a replacement: every value still lands on the
	class exactly as before."

	self assert: (self resultAt: 'plain') asString equals: '1'.
	self assert: (self resultAt: 'in_with') asString equals: '2'.
	self assert: (self resultAt: 'in_if') asString equals: '3'.

]

{ #category : 'Grail-Tests - Known gaps' }
ClassBodyNamespaceTestCase >> testVarsInABodyIsNotTheNamespaceObjectWhichIsAKnownGap [
	"Recorded, NOT endorsed, and now NARROWER than it was.  ``vars()'' in a
	class body used to answer a plain dict, so the write-into-vars() idiom was
	out of reach entirely.  It answers a live ClassBodyLocals instead: a write
	through it binds the class attribute and IS offered to the prepared
	namespace, which the two assertions below pin.  CPython's answer here is
	the Watch instance itself.

	What remains is that the object is not the namespace, so an alias held
	across statements reports the names bound up to the call rather than
	growing with the body.  See ClassBodyLocalsTestCase."

	self assert: (self resultAt: 'vars_in_body_kind') asString
		equals: 'ClassBodyLocals'.
	self assert: (self resultAt: 'vars_write_reaches_namespace') asString
		equals: 'True'.
	self assert: (self resultAt: 'vars_write_binds_attribute') asString
		equals: '1'.

]
