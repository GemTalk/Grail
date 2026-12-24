"How __import__ finds the package of a relative import, as CPython's
_calc___package__ and _sanity_check do: __package__ first, with a
DeprecationWarning when __spec__.parent disagrees; then __spec__.parent;
then globals['__name__'] with an ImportWarning, a KeyError when there is
none, and a KeyError before anything else with no globals at all.  A
package that is not a str is a TypeError, and an empty one an ImportError.

The test loads tests/python/import_package_calc.py and compares every check
with CPython's answer."
Class {
	#name : 'ImportPackageCalcTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportPackageCalcTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
ImportPackageCalcTestCase >> fixtureModuleName [

	^ 'import_package_calc'

]

{ #category : 'Grail-Fixture' }
ImportPackageCalcTestCase >> fixturePath [

	^ 'tests/python/import_package_calc.py'

]
