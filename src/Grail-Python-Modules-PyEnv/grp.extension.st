Extension { #name : 'grp' }

{ #category : 'Grail-Built-in Functions' }
grp >> _getgrall: positional kw: kwargs [
	(kwargs == nil or: [kwargs @env0:isEmpty]) ifFalse: [
		^ TypeError ___signal___: 'grp.getgrall() takes no keyword arguments'].
	positional @env0:isEmpty ifFalse: [
		^ TypeError ___signal___: 'grp.getgrall() takes no arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)'].
	^ self getgrall

]

{ #category : 'Grail-Built-in Functions' }
grp >> _getgrgid: positional kw: kwargs [
	^ self getgrgid: ((TypeError @env0:___argumentsOf___: positional keywords: kwargs
		named: #('id') positionalOnly: 0 required: 1 for: 'getgrgid') @env0:at: 1)

]

{ #category : 'Grail-Built-in Functions' }
grp >> _getgrnam: positional kw: kwargs [
	^ self getgrnam: ((TypeError @env0:___argumentsOf___: positional keywords: kwargs
		named: #('name') positionalOnly: 0 required: 1 for: 'getgrnam') @env0:at: 1)

]

{ #category : 'Grail-Built-in Functions' }
grp >> getgrall [
	"getgrall() -- a list of every group the database enumerates."

	^ PyAccountDatabase @env0:___groups___

]

{ #category : 'Grail-Built-in Functions' }
grp >> getgrgid: gid [
	"getgrgid(id) -- the group with that id, or KeyError."

	| id |
	id := os instance ___ownerId___: gid named: 'gid'.
	^ (PyAccountDatabase @env0:___groupNumbered___: id)
		@env0:ifNil: [KeyError ___signal___: 'getgrgid(): gid not found: '
			@env0:, (PyAccountDatabase @env0:___idFrom___: id) @env0:printString]

]

{ #category : 'Grail-Built-in Functions' }
grp >> getgrnam: name [
	"getgrnam(name) -- the group of that name, or KeyError."

	| bytes |
	((name isKindOf: CharacterCollection) or: [(name isKindOf: PyStrSurrogate)
		or: [name isKindOf: AbstractPyStr]]) ifFalse: [
			^ TypeError ___signal___: 'getgrnam() argument ''name'' must be str, not '
				@env0:, (TypeError @env0:___badArgumentNameOf___: name)].
	bytes := PyAccountDatabase @env0:___nameBytes___: name.
	^ (PyAccountDatabase @env0:___groupNamed___: bytes)
		@env0:ifNil: [KeyError ___signal___: 'getgrnam(): name not found: ' @env0:, name __repr__]

]

{ #category : 'Grail-Initialization' }
grp >> initialize [
	self @env0:at: #struct_group put: PyStructGroup

]
