"warnings starts with CPython's five default filters (#3409): a
DeprecationWarning blamed on __main__ is shown once, and a library's
DeprecationWarning, PendingDeprecationWarning, ImportWarning and
ResourceWarning are hidden.  Grail started with an empty list and showed them
all.  A filter is a tuple with None for an absent pattern, where Grail's were
Arrays holding nil, and the first default's module is the plain str
'__main__', which matches exactly rather than as a pattern.

The test loads tests/python/warnings_default_filters.py and compares every
check with CPython's answer."
Class {
	#name : 'WarningsDefaultFiltersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
WarningsDefaultFiltersTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
WarningsDefaultFiltersTestCase >> fixtureModuleName [

	^ 'warnings_default_filters'

]

{ #category : 'Grail-Fixture' }
WarningsDefaultFiltersTestCase >> fixturePath [

	^ 'tests/python/warnings_default_filters.py'

]
