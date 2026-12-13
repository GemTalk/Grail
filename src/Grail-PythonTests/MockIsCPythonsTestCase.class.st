Class {
	#name : 'MockIsCPythonsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests-Mock' }
MockIsCPythonsTestCase >> testMockIsCPythonsAndWhatItNeeds [
	"tests/python/mock_is_cpythons.py: Grail runs CPython 3.14's unittest.mock,
	which needed an instance of a Python class over a kernel base to be
	callable through its __call__, and iter() to accept a descriptor
	__next__; then a spec'd MagicMock, magic methods as child mocks, call
	recording and patch.object(wraps=).  Each check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'mock_is_cpythons' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/mock_is_cpythons.py')
		name: 'mock_is_cpythons'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '8 checks, 0 disagreeing [], keys match: True'

]
