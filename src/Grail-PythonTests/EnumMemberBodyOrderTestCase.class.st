"An enum's members are made in the order its class body BOUND their names,
as CPython walks its class namespace (#2325).  Drives
tests/python/enum_member_body_order.py, whose EXPECTED table was measured
under CPython 3.14 and is checked against it by check_python_fixtures.sh, so
the expectations live in one place."
Class {
	#name : 'EnumMemberBodyOrderTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'testModule'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
EnumMemberBodyOrderTestCase >> assertAgreeAt: keys [
	"Each check's answer against the CPython-measured one, named on failure."

	keys do: [:k |
		self assert: (self resultAt: k) asString
			equals: (self expectedAt: k) asString]

]

{ #category : 'Grail-Private' }
EnumMemberBodyOrderTestCase >> expectedAt: key [
	^ (testModule @env1:___pyAttrLoad___: #EXPECTED) @env1:__getitem__: key

]

{ #category : 'Grail-Private' }
EnumMemberBodyOrderTestCase >> resultAt: key [
	^ (testModule @env1:___pyAttrLoad___: #r) @env1:__getitem__: key

]

{ #category : 'Grail-Setup' }
EnumMemberBodyOrderTestCase >> setUp [
	"Reload tests/python/enum_member_body_order.py fresh each test."

	| mods |
	mods := importlib @env1:modules.
	mods removeKey: #'enum_member_body_order' ifAbsent: [].
	testModule := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/enum_member_body_order.py')
		name: 'enum_member_body_order'.

]

{ #category : 'Grail-Tests' }
EnumMemberBodyOrderTestCase >> testAMemberBoundThroughVarsComesBeforeItsLaterAlias [
	"The issue's shape: ``vars()['a'] = 1; b = 1'' is [P.a], b the alias.
	Grail made the plain assignments first, so b was the member -- and a name
	bound through locals() could be swallowed by a LATER alias of it."

	self assertAgreeAt: #('vars_member_before_alias' 'alias_identity'
		'locals_member_not_swallowed' 'auto_through_vars' 'auto_through_vars_values'
		'descriptors_and_dunders_between')

]

{ #category : 'Grail-Tests' }
EnumMemberBodyOrderTestCase >> testCompoundStatementBindingsKeepTheirPlace [
	"A binding inside a class-body try, with, for or if is in the holder rather
	than an accessor pair, and was listed after every plain assignment."

	self assertAgreeAt: #('try_with_for_bindings' 'if_branch_after_vars'
		'chained_then_vars')

]

{ #category : 'Grail-Tests' }
EnumMemberBodyOrderTestCase >> testEveryEnumFlavour [
	"Flag, IntEnum, IntFlag, StrEnum, and an int MIXIN, which gets no EnumDict
	and so resolves its auto() values in the build's own order."

	self assertAgreeAt: #('flag' 'flag_auto' 'flag_auto_values' 'int_enum'
		'int_flag' 'str_enum' 'int_mixin_auto' 'int_mixin_auto_values')

]

{ #category : 'Grail-Tests' }
EnumMemberBodyOrderTestCase >> testEveryFixtureCheckAgrees [
	"Every check in the fixture's EXPECTED table, so a check added there is
	covered here without a second edit."

	| keys |
	keys := OrderedCollection new.
	((testModule @env1:___pyAttrLoad___: #EXPECTED) @env1:keys) do: [:k | keys add: k].
	self assert: keys size >= 32.
	self assertAgreeAt: keys

]

{ #category : 'Grail-Tests' }
EnumMemberBodyOrderTestCase >> testFunctionLocalEnums [
	"The same shapes in a function body."

	self assertAgreeAt: #('local_enum' 'local_flag' 'local_int_enum')

]

{ #category : 'Grail-Tests' }
EnumMemberBodyOrderTestCase >> testGenerateNextValueMustPrecedeEveryMember [
	"CPython refuses a class-body _generate_next_value_ defined after an auto()
	it would have had to number.  The position came from the codegen's list of
	statement targets, which has no entry for a member bound through vars() or
	under an ``if'', so those were not checked and took the later generator."

	self assertAgreeAt: #('gnv_plain' 'gnv_after_vars_member' 'gnv_after_if_member'
		'gnv_after_mixin_vars_member' 'gnv_before_members' 'gnv_preset_auto')

]

{ #category : 'Grail-Tests' }
EnumMemberBodyOrderTestCase >> testIgnoreMarkersAndOrderCheck [
	"test_enum's Period (_ignore_ scaffolding, then OneDay = day_1), member() /
	nonmember() markers bound through vars(), and the _order_ check, which
	compares against the members in body order."

	self assertAgreeAt: #('ignore_loop_then_alias' 'ignore_loop_alias_identity'
		'member_nonmember_markers' 'order_check_sees_body_order')

]

{ #category : 'Grail-Tests' }
EnumMemberBodyOrderTestCase >> testMetaclassEntriesAndTheFunctionalApi [
	"A metaclass's own namespace entry comes after the body's names; the
	functional API, which has no class body, keeps its list's order."

	self assertAgreeAt: #('metaclass_extra_after_body' 'functional_api')

]
