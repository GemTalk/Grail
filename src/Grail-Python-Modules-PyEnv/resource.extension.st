Extension { #name : 'resource' }

{ #category : 'Grail-Private' }
resource >> ___call___: aName with: arguments ifInvalid: aBlock [
	"Call one of libc's functions, which answer -1 and set errno when they fail.
	aBlock takes the errno and answers the words of a ValueError, or nil for an
	OSError."

	| callouts errno |
	callouts := SessionTemps @env0:current
		@env0:at: #'Grail_resource_callouts'
		ifAbsentPut: [ | lib d |
			lib := CLibrary @env0:named: os ___libcName.
			d := SymbolKeyValueDictionary @env0:new.
			d @env0:at: #getrlimit put: (CCallout @env0:library: lib name: 'getrlimit'
				result: #'int32' args: #(#'int32' #'ptr')).
			d @env0:at: #setrlimit put: (CCallout @env0:library: lib name: 'setrlimit'
				result: #'int32' args: #(#'int32' #'ptr')).
			d @env0:at: #getrusage put: (CCallout @env0:library: lib name: 'getrusage'
				result: #'int32' args: #(#'int32' #'ptr')).
			os ___isDarwin ifFalse: [
				d @env0:at: #prlimit put: (CCallout @env0:library: lib name: 'prlimit'
					result: #'int32' args: #(#'int32' #'int32' #'ptr' #'ptr'))].
			d].
	errno := Array @env0:new: 1.
	((callouts @env0:at: aName) @env0:callWith: arguments errno: errno) @env0:= -1 ifTrue: [
		(aBlock @env0:value: (errno @env0:at: 1)) @env0:ifNotNil: [:words |
			^ ValueError ___signal___: words].
		^ (os instance) ___signalErrno: (errno @env0:at: 1)]

]

{ #category : 'Grail-Private' }
resource >> ___limitFrom___: anObject [
	"anObject as an rlim_t, which is unsigned.  -1 is infinity where that is all
	ones, which Linux's is and macOS's is not."

	| n |
	n := anObject ___asIndex___.
	n @env0:< 0 ifTrue: [
		(n @env0:= -1 and: [os ___isDarwin @env0:not]) ifTrue: [^ 16rFFFFFFFFFFFFFFFF].
		^ ValueError ___signal___: 'Cannot convert negative int'].
	n @env0:> 16rFFFFFFFFFFFFFFFF ifTrue: [
		^ OverflowError ___signal___: 'Python int too large to convert to C rlim_t'].
	^ n

]

{ #category : 'Grail-Private' }
resource >> ___limitsFrom___: anObject [
	"A struct rlimit of a sequence of two limits."

	| pair record |
	pair := tuple __new__: anObject.
	pair @env0:size @env0:= 2 ifFalse: [
		^ ValueError ___signal___: 'expected a tuple of 2 integers'].
	record := CByteArray @env0:gcMalloc: 16.
	record @env0:uint64At: 0 put: (self ___limitFrom___: (pair @env0:at: 1)).
	record @env0:uint64At: 8 put: (self ___limitFrom___: (pair @env0:at: 2)).
	^ record

]

{ #category : 'Grail-Private' }
resource >> ___limitsOf___: record [
	"(soft, hard) of a struct rlimit."

	^ tuple @env0:withAll: ((Array @env0:with: (record @env0:uint64At: 0) with: (record @env0:uint64At: 8))
		@env0:collect: [:n |
			n @env0:= 16rFFFFFFFFFFFFFFFF ifTrue: [-1] ifFalse: [n]])

]

{ #category : 'Grail-Private' }
resource >> ___one___: positional kw: kwargs in: aName [
	"The one argument of a function that takes exactly one, by position."

	self ___refuseKeywords___: kwargs in: aName.
	positional @env0:size @env0:= 1 ifFalse: [
		^ TypeError ___signal___: 'resource.' @env0:, aName @env0:, '() takes exactly one argument ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)'].
	^ positional @env0:at: 1

]

{ #category : 'Grail-Private' }
resource >> ___refuseKeywords___: kwargs in: aName [
	(kwargs == nil or: [kwargs @env0:isEmpty]) ifTrue: [^ self].
	^ TypeError ___signal___: 'resource.' @env0:, aName @env0:, '() takes no keyword arguments'

]

{ #category : 'Grail-Private' }
resource >> ___resource___: anObject [
	"anObject as the number of one of this system's limits."

	| n |
	n := (os instance) ___asCInt: anObject.
	(n @env0:between: 0 and: (os ___isDarwin ifTrue: [8] ifFalse: [15])) ifFalse: [
		^ ValueError ___signal___: 'invalid resource specified'].
	^ n

]

{ #category : 'Grail-Built-in Functions' }
resource >> _getpagesize: positional kw: kwargs [
	self ___refuseKeywords___: kwargs in: 'getpagesize'.
	positional @env0:isEmpty ifFalse: [
		^ TypeError ___signal___: 'resource.getpagesize() takes no arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)'].
	^ self getpagesize

]

{ #category : 'Grail-Built-in Functions' }
resource >> _getrlimit: positional kw: kwargs [
	^ self getrlimit: (self ___one___: positional kw: kwargs in: 'getrlimit')

]

{ #category : 'Grail-Built-in Functions' }
resource >> _getrusage: positional kw: kwargs [
	^ self getrusage: (self ___one___: positional kw: kwargs in: 'getrusage')

]

{ #category : 'Grail-Built-in Functions' }
resource >> _prlimit: positional kw: kwargs [
	self ___refuseKeywords___: kwargs in: 'prlimit'.
	positional @env0:size @env0:< 2 ifTrue: [
		^ TypeError ___signal___: 'prlimit expected at least 2 arguments, got '
			@env0:, positional @env0:size @env0:printString].
	positional @env0:size @env0:> 3 ifTrue: [
		^ TypeError ___signal___: 'prlimit expected at most 3 arguments, got '
			@env0:, positional @env0:size @env0:printString].
	^ self prlimit: (positional @env0:at: 1) _: (positional @env0:at: 2)
		_: (positional @env0:size @env0:= 3 ifTrue: [positional @env0:at: 3] ifFalse: [None])

]

{ #category : 'Grail-Built-in Functions' }
resource >> _setrlimit: positional kw: kwargs [
	self ___refuseKeywords___: kwargs in: 'setrlimit'.
	positional @env0:size @env0:= 2 ifFalse: [
		^ TypeError ___signal___: 'setrlimit expected 2 arguments, got '
			@env0:, positional @env0:size @env0:printString].
	^ self setrlimit: (positional @env0:at: 1) _: (positional @env0:at: 2)

]

{ #category : 'Grail-Built-in Functions' }
resource >> getpagesize [
	"getpagesize() -- the size of a page of memory, in bytes."

	^ (os instance) sysconf: 'SC_PAGESIZE'

]

{ #category : 'Grail-Built-in Functions' }
resource >> getrlimit: aResource [
	"getrlimit(resource) -- its (soft, hard) limits."

	| record |
	record := CByteArray @env0:gcMalloc: 16.
	self ___call___: #getrlimit with: { self ___resource___: aResource. record }
		ifInvalid: [:errno | nil].
	^ self ___limitsOf___: record

]

{ #category : 'Grail-Built-in Functions' }
resource >> getrusage: who [
	"getrusage(who) -- what this process, its children or this thread has used."

	| record values |
	"Two struct timeval and fourteen longs.  A timeval's second half is four bytes
	on macOS, with four of padding, and eight on Linux."
	record := CByteArray @env0:gcMalloc: 144.
	self ___call___: #getrusage with: { (os instance) ___asCInt: who. record }
		ifInvalid: [:errno | errno @env0:= 22 ifTrue: ['invalid who parameter'] ifFalse: [nil]].
	values := #(0 16) @env0:collect: [:at |
		(record @env0:int64At: at) @env0:asFloat
			@env0:+ ((record @env0:int32At: at @env0:+ 8) @env0:asFloat @env0:* 0.000001)].
	^ PyStructRusage
		@env0:___sequence___: values @env0:, ((32 @env0:to: 136 by: 8) @env0:collect: [:at | record @env0:int64At: at])
		named: nil

]

{ #category : 'Grail-Initialization' }
resource >> initialize [
	"The numbers are each system's own (sys/resource.h)."

	| names |
	names := os ___isDarwin
		ifTrue: [#(#'RLIMIT_CPU' 0 #'RLIMIT_FSIZE' 1 #'RLIMIT_DATA' 2 #'RLIMIT_STACK' 3
			#'RLIMIT_CORE' 4 #'RLIMIT_AS' 5 #'RLIMIT_RSS' 5 #'RLIMIT_MEMLOCK' 6
			#'RLIMIT_NPROC' 7 #'RLIMIT_NOFILE' 8 #'RLIM_INFINITY' 16r7FFFFFFFFFFFFFFF)]
		ifFalse: [#(#'RLIMIT_CPU' 0 #'RLIMIT_FSIZE' 1 #'RLIMIT_DATA' 2 #'RLIMIT_STACK' 3
			#'RLIMIT_CORE' 4 #'RLIMIT_RSS' 5 #'RLIMIT_NPROC' 6 #'RLIMIT_NOFILE' 7
			#'RLIMIT_OFILE' 7 #'RLIMIT_MEMLOCK' 8 #'RLIMIT_AS' 9 #'RLIMIT_SIGPENDING' 11
			#'RLIMIT_MSGQUEUE' 12 #'RLIMIT_NICE' 13 #'RLIMIT_RTPRIO' 14 #'RLIMIT_RTTIME' 15
			#'RLIM_INFINITY' -1 #'RUSAGE_THREAD' 1)].
	1 @env0:to: names @env0:size by: 2 do: [:i |
		self @env0:at: (names @env0:at: i) put: (names @env0:at: i @env0:+ 1)].
	os ___isDarwin ifTrue: [self ___markGlobalDeleted___: #prlimit].
	self @env0:at: #'RUSAGE_SELF' put: 0.
	self @env0:at: #'RUSAGE_CHILDREN' put: -1.
	self @env0:at: #error put: OSError.
	self @env0:at: #'struct_rusage' put: PyStructRusage

]

{ #category : 'Grail-Built-in Functions' }
resource >> prlimit: pid _: aResource _: limits [
	"prlimit(pid, resource[, limits]) -- the limits process pid had; only Linux."

	| n new old |
	n := (os instance) ___asCInt: pid.
	new := self ___resource___: aResource.
	old := CByteArray @env0:gcMalloc: 16.
	self ___call___: #prlimit
		with: { n. new. limits == None ifTrue: [nil] ifFalse: [self ___limitsFrom___: limits]. old }
		ifInvalid: [:errno |
			errno @env0:= 22 ifTrue: ['current limit exceeds maximum limit'] ifFalse: [nil]].
	^ self ___limitsOf___: old

]

{ #category : 'Grail-Built-in Functions' }
resource >> setrlimit: aResource _: limits [
	"setrlimit(resource, (soft, hard)) -- for this process, and the children it
	starts from now on."

	| n |
	n := self ___resource___: aResource.
	"Writing past RLIMIT_FSIZE sends SIGXFSZ, which ends a gem.  CPython ignores it
	from its start, so that the write raises OSError instead."
	n @env0:= 1 ifTrue: [PyProcessSpawner ___ignore___: 25].
	self ___call___: #setrlimit with: { n. self ___limitsFrom___: limits }
		ifInvalid: [:errno |
			errno @env0:= 22 ifTrue: ['current limit exceeds maximum limit'] ifFalse: [
				errno @env0:= 1 ifTrue: ['not allowed to raise maximum limit'] ifFalse: [nil]]].
	^ None

]
