Class {
	#name : 'NumbersRegistrationTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
NumbersRegistrationTestCase >> testACheckDoesNotScanTheImage [
	"A check that is False asked Behavior >> subclasses of every numbers ABC, and
	each of those scans every class in the image: 16 ms, so 8 s for this loop.
	It takes about 4 ms now.  The limit leaves room for a busy machine."

	| ms |
	(builtins @env1:instance) @env1:___import__: { 'numbers' } kw: nil.
	ms := Time millisecondsElapsedTime: [
		500 timesRepeat: [self deny: (numbers_Number @env1:__instancecheck__: 'a')]].
	self assert: ms < 2000 description: ms printString , ' ms for 500 checks'

]

{ #category : 'Grail-Tests' }
NumbersRegistrationTestCase >> testRegistrationsCountAsInCPython [
	"tests/python/numbers_registration.py: a class is a virtual subclass of a
	numbers ABC when that ABC, or one below it, registered the class or one it
	inherits from (numbers_Number class >> ___hasRegistered___:).  Each check
	agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'numbers_registration' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/numbers_registration.py')
		name: 'numbers_registration'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '9 checks, 0 disagreeing [], keys match: True'

]
