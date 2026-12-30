"A sys.path entry naming a directory whose name is not valid UTF-8 (#3314).

os.fsdecode spells such a name with surrogate escapes (PEP 383), so the entry
is a PyStrSurrogate, and CPython searches it like any other.  Grail's import
system dropped it (importlib >> ___sysPathRoots___ kept only Smalltalk
strings), and a GsFile primitive handed one looks for the WTF-8 of the
escapes, which is a different directory.  The importer now keeps the entry
and converts it only where a file is touched (importlib class >>
___fsPath___:).  A module's code carries its file as CPython's stderr writes
it (importlib class >> ___codeFilenameOf___:), and whatever finds a module
by a frame's filename compares through that spelling.  Python reads
co_filename back as the module's __file__ (importlib class >>
___pythonFilenameOf___:, #3553).

The test loads tests/python/import_from_an_undecodable_directory.py and
compares every check with CPython's answer.  macOS refuses such a name, so
there every row reads 'not run', as it does under CPython; Linux runs them."
Class {
	#name : 'ImportFromAnUndecodableDirectoryTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ImportFromAnUndecodableDirectoryTestCase >> fixtureCheckCount [

	^ 17

]

{ #category : 'Grail-Fixture' }
ImportFromAnUndecodableDirectoryTestCase >> fixtureModuleName [

	^ 'import_from_an_undecodable_directory'

]

{ #category : 'Grail-Fixture' }
ImportFromAnUndecodableDirectoryTestCase >> fixturePath [

	^ 'tests/python/import_from_an_undecodable_directory.py'

]

{ #category : 'Grail-Tests' }
ImportFromAnUndecodableDirectoryTestCase >> testAListingLeavesOutNamesThatDoNotDecode [
	"The primitive answers a name that is not ASCII as a Utf8, and one that is
	not UTF-8 as an ill-formed one, which raises when decoded.  Handed such a
	listing here because macOS will not make the file."

	self
		assert: (importlib ___decodedNames___: {
			'a.py'.
			Utf8 withBytes: #[97 255 46 112 121].
			'café.py' encodeAsUTF8 })
		equals: { 'a.py'. 'café.py' }

]
