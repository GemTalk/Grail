Class {
	#name : 'EnvLongValueTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests - os.environ' }
EnvLongValueTestCase >> ___cEnvAcceptsSize___: n name: aName [
	"Does gemEnvironmentVariable:put: take a value of n characters here?"

	| s |
	s := String new: n.
	1 to: n do: [:i | s at: i put: $a].
	^ [System gemEnvironmentVariable: aName put: s. true]
		on: Error
		do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: false]

]

{ #category : 'Grail-Tests - os.environ' }
EnvLongValueTestCase >> ___cEnvLimitOrNil___ [
	"The largest value THIS platform's C environment accepts, by binary
	search; nil when nothing up to the bound is refused.

	Probed rather than hardcoded because the cap is platform-specific and a
	constant was already wrong once: 1023 held on Darwin arm64 and CI failed
	on Linux x86_64, which accepts 1024."

	| name bound lo hi mid |
	name := 'GRAIL_ELV_LIMIT_PROBE'.
	bound := 65536.
	(self ___cEnvAcceptsSize___: bound name: name) ifTrue: [^ nil].
	(self ___cEnvAcceptsSize___: 1 name: name) ifFalse: [^ 0].
	lo := 1.
	hi := bound.
	"invariant: lo is accepted, hi is refused"
	[hi - lo > 1] whileTrue: [
		mid := (lo + hi) // 2.
		(self ___cEnvAcceptsSize___: mid name: name)
			ifTrue: [lo := mid]
			ifFalse: [hi := mid]].
	^ lo

]

{ #category : 'Grail-Tests - os.environ' }
EnvLongValueTestCase >> ___childSizeOf___: aName [
	"How many bytes a child shell process finds in the variable aName."

	^ (System performOnServer: 'printf %s "$' , aName , '" | wc -c') trimSeparators asNumber

]

{ #category : 'Grail-Tests - os.environ' }
EnvLongValueTestCase >> testLongEnvironmentValuesRoundTripThroughOsEnviron [
	"The Python-visible contract, from the fixture.

	CPython has no length limit on an environment value -- measured on CPython
	3.14: 100,000 characters round-trip through os.environ exactly, and only an
	embedded NUL raises -- so Grail must SUCCEED here rather than raise.  The
	fixture self-verifies under CPython, so every assertion below is CPython's
	behaviour and not Grail's opinion of it.

	This is the path test.test_urllib2_localnet's setUp actually took: it writes
	os.environ back, and on a machine with a long PATH that write raised an
	UNCATCHABLE Smalltalk error (OutOfRange 2061 from a user action), costing
	that module one failure locally that CI never saw."

	| mod results bad |
	importlib @env1:modules removeKey: #'env_long_value' ifAbsent: [].
	mod := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/env_long_value.py')
		name: 'env_long_value'.
	results := mod @env1:___pyAttrLoad___: #RESULTS.
	bad := OrderedCollection new.
	#('roundtrip_1' 'roundtrip_1023' 'roundtrip_1024' 'roundtrip_5000'
	  'roundtrip_100000'
	  'short_via_getenv' 'short_via_environ'
	  'long_via_getenv' 'long_in_contains' 'long_in_keys' 'long_in_copy'
	  'long_in_items' 'long_via_get'
	  'short_overwrites_long' 'short_overwrite_via_getenv'
	  'long_overwrites_short'
	  'delete_clears_long' 'delete_removes_from_contains'
	  'update_with_long' 'putenv_long_does_not_raise'
	  'setdefault_long' 'setdefault_long_reads' 'pop_long' 'pop_cleared'
	  'path_sized_roundtrip' 'path_restored') do: [:key |
		((results @env1:__getitem__: key) = true)
			ifFalse: [bad add: key]].
	self assert: bad isEmpty
		description: 'os.environ long-value checks failed: '
			, bad asArray printString

]

{ #category : 'Grail-Tests - os.environ' }
EnvLongValueTestCase >> testSetenvTakesWhatThePrimitiveRefuses [
	"THE CONTROL for writing through setenv(3).

	gemEnvironmentVariable:put: refuses a value past a platform-specific
	length -- measured, because a constant was wrong once: Darwin arm64 refuses
	1024 characters and Linux x86_64 accepts them.  os.environ used that
	primitive, and kept a refused value in a session overlay that no child
	process saw.  It writes through libc's setenv now, which has no such
	limit, so the same value goes to the real environment.

	Where nothing up to 64KB is refused, there is no limit to work around, and
	only the round trip is checked."

	| limit name tooLong raised |
	name := 'GRAIL_ELV_LIMIT_PROBE'.
	limit := self ___cEnvLimitOrNil___.
	limit isNil ifFalse: [
		self assert: limit > 0
			description: 'the primitive refused even one character'.
		tooLong := String new: limit + 1.
		1 to: limit + 1 do: [:i | tooLong at: i put: $a].
		raised := [System gemEnvironmentVariable: name put: tooLong. nil]
			on: Error
			do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: ex].
		self deny: raised isNil
			description: 'the binary search says ' , limit printString
				, ' is the limit, but ' , (limit + 1) printString , ' was accepted'].
	tooLong := String new: (limit ifNil: [65536]) + 1.
	1 to: tooLong size do: [:i | tooLong at: i put: $a].
	PyProcessEnvironment ___envRawPut___: name value: tooLong.
	[self assert: (PyProcessEnvironment ___envRawGet___: name) = tooLong
		description: 'setenv must take the value whole'.
	 self assert: (self ___childSizeOf___: name) = tooLong size
		description: 'a child process must see the value whole']
		ensure: [PyProcessEnvironment ___envRawRemove___: name]

]

{ #category : 'Grail-Tests - os.environ' }
EnvLongValueTestCase >> testValuesReachTheCEnvironmentAtAnyLength [
	"Every value goes to the REAL environment, where a child process inherits
	it, and the primitive reads back what setenv stored.

	Also pins the ordering trap the overlay had: write long, then short, and
	the long value must not come back."

	| name long |
	name := 'GRAIL_ELV_PATHS_PROBE'.
	[PyProcessEnvironment ___envRawPut___: name value: 'short value'.
	 self assert: (System gemEnvironmentVariable: name) = 'short value'
		description: 'a short value must reach the real environment'.

	 long := String new: 70000.
	 1 to: long size do: [:i | long at: i put: $b].
	 PyProcessEnvironment ___envRawPut___: name value: long.
	 self assert: (PyProcessEnvironment ___envRawGet___: name) = long
		description: 'the read path must answer the full value'.
	 self assert: (self ___childSizeOf___: name) = long size
		description: 'a child process must see the full value'.

	 PyProcessEnvironment ___envRawPut___: name value: 'short again'.
	 self assert: (PyProcessEnvironment ___envRawGet___: name) = 'short again'
		description: 'a short write must supersede a long one'.

	 PyProcessEnvironment ___envRawPut___: name value: ''.
	 self assert: (PyProcessEnvironment ___envRawGet___: name) = ''
		description: 'an empty value is set, not unset'.
	 self assert: (self ___childSizeOf___: name) = 0
		description: 'a child process must see the empty value'.

	 PyProcessEnvironment ___envRawRemove___: name.
	 self assert: (PyProcessEnvironment ___envRawGet___: name) isNil
		description: 'remove must unset the variable']
		ensure: [PyProcessEnvironment ___envRawRemove___: name]

]
