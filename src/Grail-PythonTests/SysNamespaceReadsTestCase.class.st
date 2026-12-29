"Every name in sys's namespace can be read through vars(sys) (#3111).
getsizeof had an accessor and no dictionary entry, so vars(sys)['getsizeof'],
.get, .values() and .items() -- which run the accessor -- ended the program
with an error no except caught, and so did any walk over the loaded modules'
namespaces once it met sys.  audit, getrefcount and call_tracing, kept the
same way, answered a zero-argument call of their namespace value with the
function itself; the rows call all four with CPython's argument errors.

The test loads tests/python/sys_namespace_reads.py and compares every check
with CPython's answer."
Class {
	#name : 'SysNamespaceReadsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SysNamespaceReadsTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
SysNamespaceReadsTestCase >> fixtureModuleName [

	^ 'sys_namespace_reads'

]

{ #category : 'Grail-Fixture' }
SysNamespaceReadsTestCase >> fixturePath [

	^ 'tests/python/sys_namespace_reads.py'

]

{ #category : 'Grail-Fixture' }
SysNamespaceReadsTestCase >> fixtureResultsName [

	^ #'r'

]
