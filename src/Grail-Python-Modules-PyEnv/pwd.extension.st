Extension { #name : 'pwd' }

{ #category : 'Grail-Private' }
pwd >> ___onlyArgument___: positional kw: kwargs in: aName [
	"The one argument of a function that takes exactly one, by position."

	self ___refuseKeywords___: kwargs in: aName.
	positional @env0:size @env0:= 1 ifFalse: [
		^ TypeError ___signal___: 'pwd.' @env0:, aName @env0:, '() takes exactly one argument ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)'].
	^ positional @env0:at: 1

]

{ #category : 'Grail-Private' }
pwd >> ___refuseKeywords___: kwargs in: aName [
	(kwargs == nil or: [kwargs @env0:isEmpty]) ifTrue: [^ self].
	^ TypeError ___signal___: 'pwd.' @env0:, aName @env0:, '() takes no keyword arguments'

]

{ #category : 'Grail-Built-in Functions' }
pwd >> _getpwall: positional kw: kwargs [
	self ___refuseKeywords___: kwargs in: 'getpwall'.
	positional @env0:isEmpty ifFalse: [
		^ TypeError ___signal___: 'pwd.getpwall() takes no arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)'].
	^ self getpwall

]

{ #category : 'Grail-Built-in Functions' }
pwd >> _getpwnam: positional kw: kwargs [
	^ self getpwnam: (self ___onlyArgument___: positional kw: kwargs in: 'getpwnam')

]

{ #category : 'Grail-Built-in Functions' }
pwd >> _getpwuid: positional kw: kwargs [
	^ self getpwuid: (self ___onlyArgument___: positional kw: kwargs in: 'getpwuid')

]

{ #category : 'Grail-Built-in Functions' }
pwd >> getpwall [
	"getpwall() -- a list of every user the database enumerates."

	^ PyAccountDatabase @env0:___users___

]

{ #category : 'Grail-Built-in Functions' }
pwd >> getpwnam: name [
	"getpwnam(name) -- the user of that name, or KeyError."

	| bytes |
	((name isKindOf: CharacterCollection) or: [(name isKindOf: PyStrSurrogate)
		or: [name isKindOf: AbstractPyStr]]) ifFalse: [
			^ TypeError ___signal___: 'getpwnam() argument must be str, not '
				@env0:, (TypeError @env0:___badArgumentNameOf___: name)].
	bytes := PyAccountDatabase @env0:___nameBytes___: name.
	^ (PyAccountDatabase @env0:___userNamed___: bytes)
		@env0:ifNil: [KeyError ___signal___: 'getpwnam(): name not found: ' @env0:, name __repr__]

]

{ #category : 'Grail-Built-in Functions' }
pwd >> getpwuid: uid [
	"getpwuid(uid) -- the user with that id, or KeyError, also for a number that
	is no uid_t."

	| id |
	id := [os instance ___ownerId___: uid named: 'uid']
		@env0:on: OverflowError do: [:ex | ex @env0:return: nil].
	id == nil ifTrue: [^ KeyError ___signal___: 'getpwuid(): uid not found'].
	^ (PyAccountDatabase @env0:___userNumbered___: id)
		@env0:ifNil: [KeyError ___signal___: 'getpwuid(): uid not found: '
			@env0:, (PyAccountDatabase @env0:___idFrom___: id) @env0:printString]

]

{ #category : 'Grail-Initialization' }
pwd >> initialize [
	self @env0:at: #struct_passwd put: PyStructPasswd

]
