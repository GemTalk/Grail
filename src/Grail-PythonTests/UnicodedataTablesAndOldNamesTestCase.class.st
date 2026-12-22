"unicodedata answers every property as CPython's does from its paged tables,
and ucd_3_2_0 has CPython's name() and lookup() (#2675).

Each property of each database, and normalize() in each form, is hashed
over a walk of the whole code space, so a wrong page or quick check shows as
one row; ucd_3_2_0's name() has no name for a
character unassigned in 3.2.0, and its lookup() finds every formal name but
no alias and no named sequence.  And lookup() reads a computed name as
CPython's does: only the code point's own hex, and TANGUT IDEOGRAPH-<hex>
although name() has none.

The test loads tests/python/unicodedata_tables_and_old_names.py and compares
every check with CPython's answer."
Class {
	#name : 'UnicodedataTablesAndOldNamesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
UnicodedataTablesAndOldNamesTestCase >> fixtureCheckCount [

	^ 37

]

{ #category : 'Grail-Fixture' }
UnicodedataTablesAndOldNamesTestCase >> fixtureModuleName [

	^ 'unicodedata_tables_and_old_names'

]

{ #category : 'Grail-Fixture' }
UnicodedataTablesAndOldNamesTestCase >> fixturePath [

	^ 'tests/python/unicodedata_tables_and_old_names.py'

]

{ #category : 'Grail-Fixture' }
UnicodedataTablesAndOldNamesTestCase >> fixtureResultsName [

	^ #'r'

]
