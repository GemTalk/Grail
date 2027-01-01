"This process's environment, read and written through libc.

A variable's name and value are BYTES, coded as os.fsencode and os.fsdecode code
them.  Everything here acts on the process itself, so a child process inherits
it, and a setting made by other code of the process (GemStone's
gemEnvironmentVariable:put:, a C library) is seen.

os.environ is not that.  As in CPython it is a copy made once,
___posixEnviron___, which os.environ keeps in step by calling os.putenv itself:
os.putenv alone does not show in it, and os.reload_environ() reads the
environment again."
Class {
	#name : 'PyProcessEnvironment',
	#superclass : 'Object',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___addressAt___: aPointer [
	"The pointer aPointer points to, as a number: 0 for a null one."

	(aPointer == nil or: [aPointer isNull]) ifTrue: [^ 0].
	^ (CByteArray fromCPointer: aPointer numBytes: 8) uint64At: 0

]

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___blockAddress___ [
	"The address of the environment's array of ``name=value'' strings, or 0.  C
	calls it ``environ''.  On Darwin a function of libc answers where that
	variable is, and on Linux dlsym does, which is libc's own since glibc 2.34
	and libdl's before."

	| variable |
	variable := os @env1:___isDarwin
		ifTrue: [(CCallout library: (CLibrary named: os @env1:___libcName)
			name: '_NSGetEnviron' result: #'ptr' args: #()) callWith: #()]
		ifFalse: [
			#('libc.so.6' 'libdl.so.2') do: [:each |
				[^ self ___addressAt___: ((CCallout library: (CLibrary named: each)
					name: 'dlsym' result: #'ptr' args: #(#'ptr' #'const char*'))
						callWith: { nil. 'environ' })]
					on: Error do: [:ex | each = 'libc.so.6' ifFalse: [ex pass]]].
			nil].
	^ self ___addressAt___: variable

]

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___envBytesOf___: anObject [
	"anObject as the bytes the environment holds for it, as os.fsencode makes
	them: a str as UTF-8, a surrogate escape (PEP 383) as the byte it stands
	for, bytes as they are, and anything else its TypeError."

	^ (os @env1:instance) @env1:fsencode: anObject

]

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___envCall___: aName with: anArray [
	"Call libc's setenv or unsetenv, raising the OSError of its errno when it
	fails: an empty name is EINVAL, and so is unsetenv of a name holding '='.
	CPython leaves both to libc."

	| errno result |
	errno := Array new: 1.
	result := (self ___envCallouts___ at: aName) callWith: anArray errno: errno.
	result = -1 ifTrue: [^ (os @env1:instance) @env1:___signalErrno: (errno at: 1)].
	^ result

]

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___envCallouts___ [
	"libc's getenv, setenv and unsetenv.  A CCallout wraps per-process C state,
	so the table lives in SessionTemps, as os's descriptor callouts' does."

	^ SessionTemps current
		at: #'Grail_os_env_callouts'
		ifAbsentPut: [ | lib d |
			lib := CLibrary named: os @env1:___libcName.
			d := SymbolKeyValueDictionary new.
			d at: #getenv put: (CCallout library: lib name: 'getenv'
				result: #'ptr' args: #(#'ptr')).
			d at: #setenv put: (CCallout library: lib name: 'setenv'
				result: #'int32' args: #(#'ptr' #'ptr' #'int32')).
			d at: #unsetenv put: (CCallout library: lib name: 'unsetenv'
				result: #'int32' args: #(#'ptr')).
			d]

]

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___envCString___: someBytes [
	"someBytes, refused as CPython's path converter refuses a NUL in them, as
	the NUL-terminated string libc takes."

	(someBytes includes: 0) ifTrue: [
		^ ValueError @env1:___signal___: 'embedded null byte'].
	^ CByteArray withAll: someBytes nullTerminate: true

]

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___envNameOf___: someBytes [
	"The name some bytes spell, as os.environ's keys spell it."

	^ (os @env1:instance) @env1:fsdecode: someBytes

]

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___envRawGet___: aName [
	"The one read path: aName's value in this process's environment, or nil
	when it is unset.  aName is a str, a surrogate-escaped str or bytes.

	The environment holds bytes, and the value is decoded as CPython's
	os.environ decodes it, by os.fsdecode: UTF-8, with each byte that is not
	UTF-8 a surrogate escape.  Grail read it with gemEnvironmentVariable:,
	which decodes UTF-8 strictly, so a variable inherited from a shell whose
	value was not UTF-8 raised a Smalltalk ArgumentError that no Python
	``except'' sees, and the program ended (#3315).

	A name the environment cannot hold -- empty, or holding '=' or a NUL -- is
	unset, as CPython's os.environ answers KeyError for it.  getenv would have
	cut the name at the NUL and found a different variable."

	| bytes found |
	bytes := self ___envBytesOf___: aName.
	(bytes isEmpty or: [(bytes includes: 0) or: [bytes includes: 61]]) ifTrue: [^ nil].
	found := (self ___envCallouts___ at: #getenv)
		callWith: { CByteArray withAll: bytes nullTerminate: true }.
	(found == nil or: [found isNull]) ifTrue: [^ nil].
	^ self ___envNameOf___: found stringFromCharStar asByteArray

]

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___envRawPut___: aName value: aValue [
	"The one write path: setenv(3) of aName to aValue, each a str, a
	surrogate-escaped str or bytes, encoded as os.fsencode encodes them.  So a
	surrogate escape is stored as the byte it stands for, as CPython stores it;
	gemEnvironmentVariable:put: took only a Smalltalk String, which a lone
	surrogate cannot become, and raised NotImplementedError (#3315).

	Refused as CPython's os.putenv refuses: a NUL in either is ValueError, and
	so is a name holding '='; setenv's own failure is its OSError.

	setenv also holds what the primitive could not.  An empty value read back
	as unset through gemEnvironmentVariable:, and a long one (1024 characters
	on Darwin arm64) was refused, so both lived in a session overlay a child
	process never saw; setenv takes both."

	| nameBytes cName cValue |
	nameBytes := self ___envBytesOf___: aName.
	cName := self ___envCString___: nameBytes.
	cValue := self ___envCString___: (self ___envBytesOf___: aValue).
	(nameBytes includes: 61) ifTrue: [
		^ ValueError @env1:___signal___: 'illegal environment variable name'].
	self ___envCall___: #setenv with: { cName. cValue. 1 }.
	^ aValue

]

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___envRawRemove___: aName [
	"unsetenv(3) of aName, encoded as ___envRawPut___:value: encodes it.  A NUL
	is ValueError, and unsetenv's own failure its OSError, as in CPython."

	self ___envCall___: #unsetenv with: { self ___envCString___: (self ___envBytesOf___: aName) }

]

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___posixEnviron___ [
	"posix.environ: a dict of bytes to bytes, which os.environ and os.environb
	are views of (os.py).  CPython fills it when Python starts; here that is the
	first time this session needs it, or is about to change the environment.

	Per session: os.py is deployed, so the one it was built with is the
	environment of the session that installed Grail."

	^ SessionTemps current
		at: #'GrailPosixEnviron'
		ifAbsentPut: [self ___readBlock___]

]

{ #category : 'Grail-Environment Variables' }
PyProcessEnvironment class >> ___readBlock___ [
	"The whole environment, as a new dict of bytes to bytes: posix's
	_create_environ.  An entry without '=' is left out, and the first of two for
	one name counts, as in CPython (Modules/posixmodule.c, convertenviron)."

	| result where entry offset address |
	result := dict @env1:___new___.
	where := self ___blockAddress___.
	where = 0 ifTrue: [^ result].
	offset := 0.
	[address := (CByteArray fromCPointer: (CPointer forAddress: where + offset) numBytes: 8)
		uint64At: 0.
	 address = 0] whileFalse: [ | equals name |
		entry := (CPointer forAddress: address) stringFromCharStar asByteArray.
		equals := entry indexOf: 61.
		equals = 0 ifFalse: [
			name := entry copyFrom: 1 to: equals - 1.
			(result @env1:__contains__: name) ifFalse: [
				result @env1:__setitem__: name
					_: (entry copyFrom: equals + 1 to: entry size)]].
		offset := offset + 8].
	^ result

]
