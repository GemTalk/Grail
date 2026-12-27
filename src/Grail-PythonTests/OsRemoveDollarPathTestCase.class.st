Class {
	#name : 'OsRemoveDollarPathTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests - os' }
OsRemoveDollarPathTestCase >> tearDown [

	importlib @env1:modules removeKey: #'os_remove_dollar_path' ifAbsent: [].
	self ___forgetCanonicalModule___: 'os_remove_dollar_path'.

]

{ #category : 'Grail-Tests - os' }
OsRemoveDollarPathTestCase >> testADestructiveCallActsOnThePathItWasGiven [
	"os.remove('a$b') used to delete ``a'' and return normally: the existence
	check, the removal, and the success report all went through a primitive that
	expands ``$''.  So the caller was told their file was gone while it was still
	there, and an unrelated one had been destroyed.

	Every check plants a DECOY at the expanded path, because without one the bug
	is invisible -- with nothing at ``a'', the primitive fails, the OSError sends
	the caller down a working fallback, and the whole thing looks like an
	ordinary missing-file error.  That is why it survived a full suite run.

	The fixture's invariants are written to hold under CPython too (it is
	self-running, so the fixture gate measures them there on every PR): CPython
	removes ``a$b'' and leaves the decoy.  Grail declined and left both until
	#2781, and now removes ``a$b'' through libc as CPython does.  What neither
	may do is return normally having removed nothing, or touch the decoy.

	The three CONTROLS are what keep the guard narrow.  ``~'' and ``*'' are not
	metacharacters to these primitives -- measured -- so files named ``a~b'' and
	``a*b'' must still be removable.  A guard that refused anything
	punctuation-looking would satisfy every safety check above and fail those."

	| mod |
	importlib @env1:modules removeKey: #'os_remove_dollar_path' ifAbsent: [].
	mod := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/os_remove_dollar_path.py')
		name: 'os_remove_dollar_path'.
	#( 'removing_a_dollar_path_never_destroys_the_expansion_target'
	   'removing_a_dollar_path_either_removes_it_or_raises'
	   'renaming_onto_a_dollar_path_never_destroys_the_expansion_target'
	   'removing_a_dollar_directory_never_destroys_the_expansion_target'
	   "Controls."
	   'an_ordinary_path_is_still_removed'
	   'a_tilde_path_is_still_removed'
	   'a_starred_path_is_still_removed' ) do: [:k |
		| answer |
		answer := (mod @env1:RESULTS) @env1:__getitem__: k.
		self assert: (answer = true)
			description: 'dollar-path check failed: ' , k , ' -> ' , answer printString]

]

{ #category : 'Grail-Tests - os' }
OsRemoveDollarPathTestCase >> testAMissingDollarPathIsNotFound [
	"Removing a ``$'' path that is not there raises what CPython raises:
	FileNotFoundError, naming the path as given.  Before #2781 Grail refused
	every such path with a message naming the expansion, since it could not
	address it.  It now reaches the path through libc, which does not expand
	it, so a missing file is simply missing."

	| err |
	err := nil.
	[(Python at: #os) ___instance___ @env1:remove: '/tmp/grail_no_such_dir_861/a$b']
		on: AbstractException
		do: [:ex | err := ex. ex return: nil].
	self deny: err isNil description: 'removing a missing path must raise'.
	self assert: (err isKindOf: (Python at: #FileNotFoundError))
		description: 'expected FileNotFoundError, got ' , err class name.
	"Its str, not its messageText: a Python OSError's messageText is the errno."
	self assert: ((err @env1:__str__) includesString: 'a$b')
		description: 'the message must name the path asked for: ' , (err @env1:__str__) printString

]
