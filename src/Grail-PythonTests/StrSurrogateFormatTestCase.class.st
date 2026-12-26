"str.format and str.format_map on a template holding a lone surrogate format
it as CPython does (#2975), where they used to raise NotImplementedError.  Only
the template's surrogates are swapped for placeholders; the arguments are
formatted as themselves, so a ``!r'' of a surrogate argument shows its own
escape.

The test loads tests/python/str_surrogate_format.py and compares every check
with CPython's answer."
Class {
	#name : 'StrSurrogateFormatTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StrSurrogateFormatTestCase >> fixtureCheckCount [

	^ 63

]

{ #category : 'Grail-Fixture' }
StrSurrogateFormatTestCase >> fixtureModuleName [

	^ 'str_surrogate_format'

]

{ #category : 'Grail-Fixture' }
StrSurrogateFormatTestCase >> fixturePath [

	^ 'tests/python/str_surrogate_format.py'

]
