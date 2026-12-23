"type(name, bases, ns) takes a namespace holding a '__dict__' entry, as
CPython's does (#3045).  A namespace copied from another class always holds
one, and type() raised AttributeError for it: test_unittest's test_result
builds its OldResult that way.

The test loads tests/python/type_namespace_dict_entry.py and compares every
check with CPython's answer.  testAnInstanceOfTheCopyKeepsItsDict pins the one
deliberate difference: the copied getset is left out, so an instance of the
copy has its dict where CPython raises TypeError."
Class {
	#name : 'TypeNamespaceDictEntryTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
TypeNamespaceDictEntryTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
TypeNamespaceDictEntryTestCase >> fixtureModuleName [

	^ 'type_namespace_dict_entry'

]

{ #category : 'Grail-Fixture' }
TypeNamespaceDictEntryTestCase >> fixturePath [

	^ 'tests/python/type_namespace_dict_entry.py'

]

{ #category : 'Grail-Tests' }
TypeNamespaceDictEntryTestCase >> testAnInstanceOfTheCopyKeepsItsDict [
	"A DELIBERATE difference from CPython (builtins >>
	___typeNamespaceStore___:named:in:).  The copied __dict__ getset is the
	source class's; CPython stores it, and an instance of the copy then raises
	TypeError for __dict__.  Grail keeps the copy's own getset, so the instance
	answers its dict -- had it stored the copied one, the instance would have
	answered the descriptor itself, and copy.copy of it failed."

	| mod |
	self ___forget___.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	self assert: ((mod @env1:___pyAttrLoad___: #'an_instance_of_the_copy_keeps_its_dict')
		@env1:___pyCallValue___: #() kw: nil) equals: true

]
