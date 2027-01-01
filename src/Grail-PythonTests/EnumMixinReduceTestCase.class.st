Class {
	#name : 'EnumMixinReduceTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'testModule'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
EnumMixinReduceTestCase >> resultAt: key [
	^ (testModule @env1:___pyAttrLoad___: #r) @env1:__getitem__: key

]

{ #category : 'Grail-Setup' }
EnumMixinReduceTestCase >> setUp [
	"Reload tests/python/enum_mixin_reduce.py fresh each test."

	| mods |
	mods := importlib @env1:modules.
	mods removeKey: #'enum_mixin_reduce' ifAbsent: [].
	testModule := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/enum_mixin_reduce.py')
		name: 'enum_mixin_reduce'.

]

{ #category : 'Grail-Tests - Enum supplies __reduce_ex__' }
EnumMixinReduceTestCase >> testEnumsReduceExReplacesTheMixins [
	"EnumType puts Enum's __reduce_ex__ over one inherited from the data type, so
	the member pickles by its value."

	self assert: (self resultAt: 'ex_reduce_ex') asString
		equals: '(<enum ''NEIEx''>, (NamedIntEx(''the-y'', 2),))'.
	self assert: (self resultAt: 'ex_roundtrip').

]

{ #category : 'Grail-Tests - Lookup and the functional API stay apart' }
EnumMixinReduceTestCase >> testFunctionalApiStillRoutesThere [
	"A string first argument followed by something that could BE names -- a
	names string, a mapping -- is still the functional API."

	self assert: (self resultAt: 'functional') asString equals: 'a,b,c'.
	self assert: (self resultAt: 'functional_dict') asString equals: 'p=1,q=2'.

]

{ #category : 'Grail-Tests - Enum supplies __reduce_ex__' }
EnumMixinReduceTestCase >> testMemberRoundTripsByIdentity [
	self assert: (self resultAt: 'roundtrip').
	self assert: (self resultAt: 'roundtrip_class').

]

{ #category : 'Grail-Tests - Lookup and the functional API stay apart' }
EnumMixinReduceTestCase >> testMultiValueCallLooksTheTupleUp [
	"CPython packs several arguments into a tuple and looks that up.  No member
	of NEIEx is the tuple: its values are what NamedIntEx made of one."

	self assert: (self resultAt: 'ex_direct_call') asString
		equals: '(''the-y'', 2) is not a valid NEIEx'.

]

{ #category : 'Grail-Tests - Ordinary enums untouched' }
EnumMixinReduceTestCase >> testPlainEnumReduceExAndRoundTrip [
	self assert: (self resultAt: 'plain_reduce_ex') asString
		equals: '(<enum ''Plain''>, (2,))'.
	self assert: (self resultAt: 'plain_roundtrip_member').

]

{ #category : 'Grail-Tests - Enum supplies __reduce_ex__' }
EnumMixinReduceTestCase >> testPlainMixinInstanceStillUsesItsOwnReduce [
	"Only the MEMBER changes: an ordinary NamedInt is not an enum member and
	round-trips through the mixin's own __reduce__."

	self assert: (self resultAt: 'plain_roundtrip').

]

{ #category : 'Grail-Tests - Lookup and the functional API stay apart' }
EnumMixinReduceTestCase >> testPlainMultiValueMemberUnchanged [
	"Cardinal's value IS the tuple, so the packed lookup matches."

	self assert: (self resultAt: 'cardinal').
	self assert: (self resultAt: 'cardinal_tuple').

]

{ #category : 'Grail-Tests - Enum supplies __reduce_ex__' }
EnumMixinReduceTestCase >> testTheMixinKeepsReduceAndEnumSuppliesReduceEx [
	"Both halves of the MRO split, which is the whole point: __reduce__ is the
	mixin's, __reduce_ex__ -- the one pickle asks for -- is Enum's, and answers
	the member's VALUE."

	self assert: (self resultAt: 'member_reduce') asString
		equals: '(<enum ''NEI''>, (''the-y'', 2))'.
	self assert: (self resultAt: 'member_reduce_ex') asString
		equals: '(<enum ''NEI''>, (NamedInt(''the-y'', 2),))'.

]
