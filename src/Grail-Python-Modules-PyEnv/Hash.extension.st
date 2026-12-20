Extension { #name : 'Hash' }

{ #category : 'Grail-Instance Creation' }
Hash class >> ___algorithmNamed___: aName [
	"The algorithm Symbol hashlib.new(aName) makes, or nil when there is none.

	CPython's OpenSSL lookup takes the SHA-1/SHA-2 and MD5 names in any case
	(``hashlib.new('SHA256').name'' is 'sha256') and the SHA-3 ones only as
	written.  Compared as Symbols, by identity: the kernel's string = is a
	collation, not equality."

	| sym |
	sym := aName @env0:asString @env0:asSymbol.
	(#(#md5 #sha1 #sha224 #sha256 #sha384 #sha512 #sha3_224 #sha3_256 #sha3_384 #sha3_512)
		@env0:includesIdentical: sym) ifTrue: [^ sym].
	sym := aName @env0:asString @env0:asLowercase @env0:asSymbol.
	(#(#md5 #sha1 #sha224 #sha256 #sha384 #sha512) @env0:includesIdentical: sym)
		ifTrue: [^ sym].
	^ nil

]

{ #category : 'Grail-Instance Creation' }
Hash class >> ___bytesToHash___: data [
	"data as the ByteArray a hash object takes in, or CPython's TypeError.

	Every object with the buffer protocol hashes: bytes, bytearray, memoryview,
	array.array (the last two through their own tobytes()).  A str is refused
	with its own message.  This used to send #asByteArray to anything, so a str
	hashed as its UTF-8 and an int raised a Smalltalk MessageNotUnderstood that
	no Python ``except'' catches and that ended the whole run (test_hmac's
	invalid-type checks: ``hmac.new(b'key', 1, 'sha256')'')."

	(data isKindOf: ByteArray) ifTrue: [^ data].
	(data isKindOf: CharacterCollection) ifTrue: [
		^ TypeError ___signal___: 'Strings must be encoded before hashing'].
	(data ___respondsTo___: #'tobytes') ifTrue: [
		| got |
		got := data @env1:tobytes.
		(got isKindOf: ByteArray) ifTrue: [^ got]].
	((data isKindOf: Number)
		or: [(data == nil) or: [(data == None)
		or: [(data isKindOf: Collection)
		or: [(data @env0:respondsTo: #asByteArray) not]]]]) ifTrue: [
			^ TypeError ___signal___: 'object supporting the buffer API required'].
	^ data @env0:asByteArray

]

{ #category : 'Grail-Instance Creation' }
Hash class >> algo: algoSym data: someBytes [
	"Construct a fresh Hash for ``algoSym``, optionally pre-seeded
	with ``someBytes`` (or nil for empty).  An algorithm hashlib does not
	have is CPython's ValueError here, at construction: it used to make a
	Hash that failed only when asked for its digest, so ``hmac.new(key,
	digestmod='unknown')'' succeeded."

	| h sym |
	sym := self ___algorithmNamed___: algoSym.
	sym == nil ifTrue: [
		^ ValueError ___signal___: 'unsupported hash type ' @env0:, algoSym @env0:asString].
	h := self @env0:new.
	h @env0:_initAlgo: sym
		data: (someBytes == nil ifTrue: [nil] ifFalse: [self ___bytesToHash___: someBytes]).
	^ h

]

{ #category : 'Grail-Hash Protocol' }
Hash >> _update: positional kw: kwargs [
	"Varargs forwarder so ``___pyAttrLoad___`` detects ``update`` as a
	callable forwarder (presence of ``_<name>:kw:``) rather than the
	synthesized-instVar pattern (presence of ``<name>:`` paired with
	unary ``<name>`` getter)."

	^ self update: (positional @env0:at: 1)

]

{ #category : 'Grail-Hash Protocol' }
Hash >> block_size [
	"Internal block size in bytes (matters for HMAC keys)."

	(self @env0:dynamicInstVarAt: #algo) == #md5 ifTrue: [^ 64].
	(self @env0:dynamicInstVarAt: #algo) == #sha1 ifTrue: [^ 64].
	(self @env0:dynamicInstVarAt: #algo) == #sha224 ifTrue: [^ 64].
	(self @env0:dynamicInstVarAt: #algo) == #sha256 ifTrue: [^ 64].
	(self @env0:dynamicInstVarAt: #algo) == #sha384 ifTrue: [^ 128].
	(self @env0:dynamicInstVarAt: #algo) == #sha512 ifTrue: [^ 128].
	(self @env0:dynamicInstVarAt: #algo) == #sha3_224 ifTrue: [^ 144].
	(self @env0:dynamicInstVarAt: #algo) == #sha3_256 ifTrue: [^ 136].
	(self @env0:dynamicInstVarAt: #algo) == #sha3_384 ifTrue: [^ 104].
	(self @env0:dynamicInstVarAt: #algo) == #sha3_512 ifTrue: [^ 72].
	^ 0

]

{ #category : 'Grail-Hash Protocol' }
Hash >> copy [
	"Return an independent clone of this Hash."

	| h |
	h := Hash @env0:new.
	h @env0:_initAlgo: (self @env0:dynamicInstVarAt: #algo) data: nil.
	"Copy buffer manually so the clone has its own ByteArray.  Use
	``@env1:update:`` so dispatch finds the env-1 method (env-0 has
	no ``update:`` on Hash)."
	((self @env0:dynamicInstVarAt: #buffer) @env0:size @env0:> 0) ifTrue: [
		h update: ((self @env0:dynamicInstVarAt: #buffer) @env0:copyFrom: 1 to: (self @env0:dynamicInstVarAt: #buffer) @env0:size)
	].
	^ h

]

{ #category : 'Grail-Hash Protocol' }
Hash >> digest [
	"Return the digest as a bytes object."

	^ self @env0:_digestBytes

]

{ #category : 'Grail-Hash Protocol' }
Hash >> digest_size [
	"Output size of ``digest()`` in bytes."

	(self @env0:dynamicInstVarAt: #algo) == #md5 ifTrue: [^ 16].
	(self @env0:dynamicInstVarAt: #algo) == #sha1 ifTrue: [^ 20].
	(self @env0:dynamicInstVarAt: #algo) == #sha224 ifTrue: [^ 28].
	(self @env0:dynamicInstVarAt: #algo) == #sha256 ifTrue: [^ 32].
	(self @env0:dynamicInstVarAt: #algo) == #sha384 ifTrue: [^ 48].
	(self @env0:dynamicInstVarAt: #algo) == #sha512 ifTrue: [^ 64].
	(self @env0:dynamicInstVarAt: #algo) == #sha3_224 ifTrue: [^ 28].
	(self @env0:dynamicInstVarAt: #algo) == #sha3_256 ifTrue: [^ 32].
	(self @env0:dynamicInstVarAt: #algo) == #sha3_384 ifTrue: [^ 48].
	(self @env0:dynamicInstVarAt: #algo) == #sha3_512 ifTrue: [^ 64].
	^ 0

]

{ #category : 'Grail-Hash Protocol' }
Hash >> hexdigest [
	"Return the digest as a lowercase hex string."

	| bytes hex tbl b |
	bytes := self @env0:_digestBytes.
	tbl := '0123456789abcdef'.
	hex := Unicode7 @env0:new: bytes @env0:size @env0:* 2.
	1 @env0:to: bytes @env0:size do: [:i |
		b := bytes @env0:at: i.
		hex @env0:at: i @env0:* 2 @env0:- 1
			put: (tbl @env0:at: (b @env0:bitShift: -4) @env0:+ 1).
		hex @env0:at: i @env0:* 2
			put: (tbl @env0:at: (b @env0:bitAnd: 15) @env0:+ 1)
	].
	^ hex

]

{ #category : 'Grail-Hash Protocol' }
Hash >> name [
	"Return the algorithm name (lowercase string, matching CPython)."

	^ (self @env0:dynamicInstVarAt: #algo) @env0:asString

]

{ #category : 'Grail-Hash Protocol' }
Hash >> update: data [
	"Append ``data'' -- any object with the buffer protocol -- to the buffer;
	anything else is CPython's TypeError (Hash class >> ___bytesToHash___:)."

	data ifNil: [^ None].
	self @env0:dynamicInstVarAt: #buffer
		put: ((self @env0:dynamicInstVarAt: #buffer) @env0:, (Hash ___bytesToHash___: data)).
	^ None

]
