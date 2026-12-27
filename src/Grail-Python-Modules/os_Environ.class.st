"``os.environ' -- a LIVE read-through view of this gem's environment.

Every lookup calls libc's getenv at the moment it is asked, so a variable set
after this object was built is still seen, and ``os.environ[k] = v' really
does setenv (CPython semantics: the child processes of GsHostProcess inherit
it).  The environment holds BYTES, and names and values are coded as CPython
codes them, with os.fsencode and os.fsdecode (see ___envRawGet___:).

DEVIATION -- enumeration is partial.  GemStone exposes no way to READ BACK the
environment block: ``gemEnvironmentVariable:' answers one NAMED variable and
there is no ``environ'/``getenviron' primitive.  So ``keys()', ``items()',
``values()', ``__iter__' and ``__len__' can only report names this session
has already touched -- those probed at first access (a curated list of the
usual POSIX/toolchain names), plus any name later read or written through this
object.  A variable that is set in the process but has never been named here
is invisible to iteration while remaining perfectly visible to ``environ[k]',
``.get(k)' and ``k in environ'.

This is the one Grail surface where a missing kernel primitive is visible
directly in Python semantics rather than in performance or an error message;
a ``System class >> gemEnvironment' answering a Dictionary would close it and
let this class drop the probe list entirely."
Class {
	#name : 'os_Environ',
	#superclass : 'object',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Env Callouts' }
os_Environ class >> ___envBytesOf___: anObject [
	"anObject as the bytes the environment holds for it, as os.fsencode makes
	them: a str as UTF-8, a surrogate escape (PEP 383) as the byte it stands
	for, bytes as they are, and anything else its TypeError."

	^ (os @env1:instance) @env1:fsencode: anObject

]

{ #category : 'Grail-Env Callouts' }
os_Environ class >> ___envCall___: aName with: anArray [
	"Call libc's setenv or unsetenv, raising the OSError of its errno when it
	fails: an empty name is EINVAL, and so is unsetenv of a name holding '='.
	CPython leaves both to libc."

	| errno result |
	errno := Array new: 1.
	result := (self ___envCallouts___ at: aName) callWith: anArray errno: errno.
	result = -1 ifTrue: [^ (os @env1:instance) @env1:___signalErrno: (errno at: 1)].
	^ result

]

{ #category : 'Grail-Env Callouts' }
os_Environ class >> ___envCallouts___ [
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

{ #category : 'Grail-Env Callouts' }
os_Environ class >> ___envCString___: someBytes [
	"someBytes, refused as CPython's path converter refuses a NUL in them, as
	the NUL-terminated string libc takes."

	(someBytes includes: 0) ifTrue: [
		^ ValueError @env1:___signal___: 'embedded null byte'].
	^ CByteArray withAll: someBytes nullTerminate: true

]

{ #category : 'Grail-Env Callouts' }
os_Environ class >> ___envNameOf___: someBytes [
	"The name some bytes spell, as os.environ's keys spell it."

	^ (os @env1:instance) @env1:fsdecode: someBytes

]

{ #category : 'Grail-Env Callouts' }
os_Environ class >> ___envRawGet___: aName [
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

{ #category : 'Grail-Env Callouts' }
os_Environ class >> ___envRawPut___: aName value: aValue [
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

{ #category : 'Grail-Env Callouts' }
os_Environ class >> ___envRawRemove___: aName [
	"unsetenv(3) of aName, encoded as ___envRawPut___:value: encodes it.  A NUL
	is ValueError, and unsetenv's own failure its OSError, as in CPython."

	self ___envCall___: #unsetenv with: { self ___envCString___: (self ___envBytesOf___: aName) }

]

{ #category : 'Grail-Env0 Dictionary Protocol' }
os_Environ >> at: key [
	| v |
	v := os_Environ ___envRawGet___: key.
	v == nil ifTrue: [^ self error: 'key not found: ' , key asString].
	self @env1:___note___: key.
	^ v

]

{ #category : 'Grail-Env0 Dictionary Protocol' }
os_Environ >> at: key ifAbsent: aBlock [
	| v |
	v := os_Environ ___envRawGet___: key.
	v == nil ifTrue: [^ aBlock value].
	self @env1:___note___: key.
	^ v

]

{ #category : 'Grail-Env0 Dictionary Protocol' }
os_Environ >> at: key otherwise: default [
	| v |
	v := os_Environ ___envRawGet___: key.
	v == nil ifTrue: [^ default].
	self @env1:___note___: key.
	^ v

]

{ #category : 'Grail-Env0 Dictionary Protocol' }
os_Environ >> at: key put: value [
	os_Environ ___envRawPut___: key value: value.
	self @env1:___note___: key.
	^ value

]

{ #category : 'Grail-Env0 Dictionary Protocol' }
os_Environ >> includesKey: key [
	^ (os_Environ ___envRawGet___: key) ~~ nil

]
