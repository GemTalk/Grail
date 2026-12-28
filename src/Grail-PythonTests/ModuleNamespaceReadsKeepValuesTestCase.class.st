"Reading a module written in Smalltalk through its namespace -- vars(m),
m.__dict__ -- answers the value, as m.x does, and leaves m.x alone.  The
attribute read and the namespace read kept their own rules for a module's
unary methods, and the namespace read wrapped every value filed outside
'Grail-Accessors' (math.pi, os.environ, datetime.date, ...) as a function and
cached it where the attribute read looks first.  module >>
___isFunctionCategory___: is now the one list both read.

The test loads tests/python/module_namespace_reads_keep_values.py and compares every
check with CPython's answer."
Class {
	#name : 'ModuleNamespaceReadsKeepValuesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleNamespaceReadsKeepValuesTestCase >> fixtureCheckCount [

	^ 7

]

{ #category : 'Grail-Fixture' }
ModuleNamespaceReadsKeepValuesTestCase >> fixtureModuleName [

	^ 'module_namespace_reads_keep_values'

]

{ #category : 'Grail-Fixture' }
ModuleNamespaceReadsKeepValuesTestCase >> fixturePath [

	^ 'tests/python/module_namespace_reads_keep_values.py'

]
