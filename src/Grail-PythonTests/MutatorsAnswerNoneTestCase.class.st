Class {
	#name : 'MutatorsAnswerNoneTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
MutatorsAnswerNoneTestCase >> testMutatorsAnswerNone [
	"tests/python/mutators_answer_none.py: the methods that change a set or a
	dict in place answer None, and so do a store through globals() or an
	instance's __dict__, struct.pack_into, json.dump and a sequence iterator's
	__setstate__.  set.add answered the element, so the usual way to drop
	duplicates, ``not (x in seen or seen.add(x))'', kept nothing.  Each check
	agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'mutators_answer_none' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/mutators_answer_none.py')
		name: 'mutators_answer_none'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '16 checks, 0 disagreeing [], keys match: True'

]
