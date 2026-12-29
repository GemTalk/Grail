"A relative import with no package to resolve against raises CPython's
ImportError (#3508): ``from . import x'' in a top-level module, ``from ..
import x'' in pkg.mod.  They were resolved when the module was compiled, so
the first became ValueError: Empty module name and the second an ABSOLUTE
import of whatever top-level module had that name.

The test loads tests/python/relative_import_without_package.py and compares
every check with CPython's answer: the plain, named and star forms, in a
module body, a def, a method and a class body (directly and in a try), and
imports that do resolve.  The class-body rows are the IR arm's: a class body
holding such an import is built from text."
Class {
	#name : 'RelativeImportWithoutPackageTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RelativeImportWithoutPackageTestCase >> fixtureCheckCount [

	^ 12

]

{ #category : 'Grail-Fixture' }
RelativeImportWithoutPackageTestCase >> fixtureModuleName [

	^ 'relative_import_without_package'

]

{ #category : 'Grail-Fixture' }
RelativeImportWithoutPackageTestCase >> fixturePath [

	^ 'tests/python/relative_import_without_package.py'

]
