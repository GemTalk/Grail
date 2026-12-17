Class {
	#name : 'SingleDispatchRegistryTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
SingleDispatchRegistryTestCase >> loadFixture [

	importlib @env1:modules removeKey: #'singledispatch_registry' ifAbsent: [].
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/singledispatch_registry.py'
		name: 'singledispatch_registry'

]

{ #category : 'Grail-Tests' }
SingleDispatchRegistryTestCase >> testAnObjectStoredByAnEarlierGrailIsConverted [

	"Before the default was registered for ``object'', a singledispatch function
	kept it apart, with the others in an unordered dictionary.  One committed then
	must still dispatch, register and publish its registry."

	| old g |
	g := functools_singledispatch @env1:___new___.
	old := IdentityKeyValueDictionary new.
	old at: Integer put: 'int'; at: Float put: 'float'.
	g dynamicInstVarAt: #default put: 'default'.
	g dynamicInstVarAt: #registry put: old.
	g dynamicInstVarAt: #dispatchCache put: (IdentityKeyValueDictionary new at: Integer put: 'stale'; yourself).
	g dynamicInstVarAt: #abcCacheToken put: 1.
	self assert: (g @env1:dispatch: Integer) equals: 'int'.
	self assert: (g @env1:dispatch: Unicode7) equals: 'default'.
	g @env1:register: Unicode7 _: 'str'.
	self assert: (g @env1:dispatch: Unicode7) equals: 'str'.
	self assert: (g @env1:___pyAttrLoad___: #registry) class equals: mappingproxy.
	self
		assert: ((g @env1:___pyAttrLoad___: #registry) @env1:values) asArray
		equals: #( 'default' 'float' 'int' 'str' ).
	self
		assert: (g dynamicInstanceVariables includes: #default)
		equals: false

]

{ #category : 'Grail-Tests' }
SingleDispatchRegistryTestCase >> testRegistryIsCPythons [

	"tests/python/singledispatch_registry.py: the default is registered for
	``object'', and ``registry'' is a read-only, live view in order of registration.
	Each check agrees with CPython 3.14."

	self
		assert: (self loadFixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '17 checks, 0 disagreeing [], keys match: True'

]
