Class {
	#name : 'MethodMetadataOwnerTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
MethodMetadataOwnerTestCase >> loadFixture [

	importlib @env1:modules removeKey: #'method_metadata_owner' ifAbsent: [].
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/method_metadata_owner.py'
		name: 'method_metadata_owner'

]

{ #category : 'Grail-Tests' }
MethodMetadataOwnerTestCase >> testAMethodIsDescribedByTheClassThatDefinesIt [

	"tests/python/method_metadata_owner.py: an override without annotations,
	defaults, type parameters or a closure reports none, where it reported its
	base's.  Each check agrees with CPython 3.14.  Loaded twice, because the
	second load reuses the classes of the first."

	2 timesRepeat: [
		self
			assert: (self loadFixture @env1:___pyAttrLoad___: #SUMMARY) asString
			equals: '71 checks, 0 disagreeing [], keys match: True']

]
