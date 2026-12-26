"
File names that are not valid UTF-8, and bytes paths, through every os and
os.path function: a surrogate-escaped str (as os.listdir answers such a name)
and a bytes path reach the file they name, os.path keeps the surrogates, and
chmod, utime, symlink and readlink go through libc rather than the shell.
On macOS, which refuses such names, creating one is EILSEQ as in CPython.

Driven by tests/python/undecodable_file_names.py, whose EXPECTED table is
CPython 3.14's output and reads the same on macOS and Linux.
"
Class {
	#name : 'UndecodableFileNamesTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'testModule'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
UndecodableFileNamesTestCase >> ___fixturePath___ [
	^ importlib grailDir , '/tests/python/undecodable_file_names.py'

]

{ #category : 'Grail-Private' }
UndecodableFileNamesTestCase >> ___mismatchesIn___: aModule [
	^ (aModule @env1:___pyAttrLoad___: #mismatches)
		@env1:___pyCallValue___: #() kw: nil

]

{ #category : 'Grail-Setup' }
UndecodableFileNamesTestCase >> setUp [
	(importlib @env1:modules) removeKey: #'undecodable_file_names' ifAbsent: [].
	testModule := importlib
		loadModuleFromPath: self ___fixturePath___
		name: 'undecodable_file_names'.

]

{ #category : 'Grail-Setup' }
UndecodableFileNamesTestCase >> tearDown [
	(importlib @env1:modules) removeKey: #'undecodable_file_names' ifAbsent: [].
	testModule := nil

]

{ #category : 'Grail-Tests' }
UndecodableFileNamesTestCase >> testAFileWhosePathIsUtf8IsNoTerminal [
	"A text-mode open() and isatty() ask GrailIOBase ___isTerminal___: about
	the GsFile underneath, whose pathName is a Utf8 when the name is not valid
	UTF-8, and GsFile >> isTerminal cannot read a Utf8 pathName (#3100).  The
	fixture's rows reach that only where the filesystem accepts such a name,
	which macOS does not; a GsFile opened on a Utf8 holding a valid name has a
	Utf8 pathName just the same."

	| path file |
	path := '/tmp/grail_utf8_path_is_no_terminal_' , System myUserProfile userId asString , '.txt'.
	file := GsFile openOnServer: path encodeAsUTF8 mode: 'w'.
	self deny: file isNil.
	[self assert: (file pathName isKindOf: Utf8).
	self assert: (GrailIOBase @env1:___isTerminal___: file) == false.
	self
		assert: (GrailIOBase @env1:___isTerminal___: GsFile stdout)
		equals: GsFile stdout isTerminal == true]
		ensure: [
			file close.
			GsFile removeServerFile: path]

]

{ #category : 'Grail-Tests' }
UndecodableFileNamesTestCase >> testEveryRowMatchesCPython [
	| expected bad |
	expected := testModule @env1:___pyAttrLoad___: #EXPECTED.
	self assert: (expected @env1:__len__) >= 50.
	bad := self ___mismatchesIn___: testModule.
	self
		assert: (bad @env1:__len__) = 0
		description: (builtins @env1:instance @env1:repr: bad) asString

]
