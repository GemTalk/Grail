"A relative sys.path or __path__ entry is searched as CPython's FileFinder
searches it (#1254): '' and '.' are the current directory, any other relative
entry is joined to it, and what is found has absolute paths.  Grail used an
entry as spelled, so __file__, __cached__ and a package's __path__ were
relative -- and, committed with a deployed module, named nothing from another
directory -- and it did not search '' at all.  test_import's
test___cached__ and test_package___cached__ are two such reads.

The test loads tests/python/relative_sys_path_entry.py and compares every
check with CPython's answer: each spelling of an entry, packages and namespace
packages, a relative entry of a package's own __path__, the current directory
changing after the import or being deleted, find_spec, FileFinder and
PathFinder, an archive, and entries that are not strings."
Class {
	#name : 'RelativeSysPathEntryTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
RelativeSysPathEntryTestCase >> fixtureCheckCount [

	^ 15

]

{ #category : 'Grail-Fixture' }
RelativeSysPathEntryTestCase >> fixtureModuleName [

	^ 'relative_sys_path_entry'

]

{ #category : 'Grail-Fixture' }
RelativeSysPathEntryTestCase >> fixturePath [

	^ 'tests/python/relative_sys_path_entry.py'

]

{ #category : 'Grail-Tests' }
RelativeSysPathEntryTestCase >> testACommittedPathThatNamesNothingIsResolvedByName [
	"The other half of #1254: a dependency's hash was read through its committed
	__file__ alone, so one committed relative, or whose file has moved, read as
	changed and every module importing it was rebuilt in every session."

	| expected registry held mod |
	expected := importlib ___sourceHashNowOfPath___:
		(importlib @env1:___moduleNameToPath___: 'textwrap').
	self assert: expected notNil.
	registry := importlib ___canonicalModules___.
	held := registry at: 'textwrap' otherwise: nil.
	mod := module new.
	[registry at: 'textwrap' put: mod.
	#('nowhere/textwrap.py' '/nowhere/textwrap.py') do: [:committed |
		mod dynamicInstVarAt: #'__file__' put: committed.
		self
			assert: (importlib ___sourceHashNowOf___: 'textwrap') = expected
			description: committed]]
		ensure: [held isNil
			ifTrue: [registry removeKey: 'textwrap' ifAbsent: []]
			ifFalse: [registry at: 'textwrap' put: held]]

]
