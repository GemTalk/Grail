Extension { #name : 'ModuleSpec' }

{ #category : 'Python-Initialization' }
ModuleSpec class >> __new__: aName _: aLoader [
	"``ModuleSpec(name, loader)'' -- CPython's signature, whose origin and
	submodule_search_locations are keyword-only with None defaults."

	^ self @env0:name: aName loader: aLoader origin: nil submoduleSearchLocations: nil

]

{ #category : 'Python-Initialization' }
ModuleSpec class >> __new__: aName _: aLoader _: anOrigin [
	"``ModuleSpec(name, loader, origin)''.  Origin is keyword-only in CPython
	(``origin=''), but Grail dispatches a class call by ARITY, so the positional
	form has to exist for the facade in importlib/__init__.py -- which called it
	positionally before this class existed."

	^ self @env0:name: aName loader: aLoader origin: anOrigin submoduleSearchLocations: nil

]

{ #category : 'Python-Initialization' }
ModuleSpec class >> __new__: aName _: aLoader _: anOrigin _: locs [
	"``ModuleSpec(name, loader, origin, submodule_search_locations)''."

	^ self @env0:name: aName loader: aLoader origin: anOrigin submoduleSearchLocations: locs

]

{ #category : 'Python-Initialization' }
ModuleSpec class >> _new: positional kw: keywords [
	"``ModuleSpec(name, loader, *, origin=None, loader_state=None,
	is_package=None)'' -- CPython's signature -- for a call the fixed-arity
	forms above do not take: one with a keyword.  Those take positionals only,
	so every call naming origin, loader_state or is_package raised
	``ModuleSpec() takes no keyword arguments'' -- 62 of test_importlib's
	errors, most of test_spec's.

	Bound as a Python __init__ binds, and refused in its order and words: a
	keyword that names no parameter, or one already given positionally, then
	too many positionals, then a missing name or loader.  A true is_package
	gives an empty submodule_search_locations, as CPython's does, and
	has_location is false: CPython sets it from spec_from_file_location, not
	from origin, so a spec built by a call has none.  Grail's own loaders build
	theirs through the positional forms and keep it."

	| args prefix names values keywordOnly missing spec |
	args := positional @env0:ifNil: [#()].
	prefix := 'ModuleSpec.__init__() '.
	names := #('name' 'loader' 'origin' 'loader_state' 'is_package').
	values := Array @env0:new: names @env0:size.
	1 @env0:to: (args @env0:size @env0:min: 2) do: [:i |
		values @env0:at: i put: (args @env0:at: i)].
	keywordOnly := 0.
	keywords @env0:ifNotNil: [:kw |
		kw @env0:keysAndValuesDo: [:key :value |
			| index |
			index := names @env0:indexOf: key @env0:asString.
			index @env0:= 0 ifTrue: [
				^ TypeError ___signal___: prefix @env0:, 'got an unexpected keyword argument '
					@env0:, key @env0:asString @env0:printString].
			(index @env0:<= 2 and: [index @env0:<= args @env0:size]) ifTrue: [
				^ TypeError ___signal___: prefix @env0:, 'got multiple values for argument '
					@env0:, key @env0:asString @env0:printString].
			index @env0:> 2 ifTrue: [keywordOnly := keywordOnly @env0:+ 1].
			values @env0:at: index put: value]].
	args @env0:size @env0:> 2 ifTrue: [
		^ TypeError ___signal___: prefix @env0:, 'takes 3 positional arguments but '
			@env0:, (args @env0:size @env0:+ 1) @env0:printString
			@env0:, (keywordOnly @env0:= 0
				ifTrue: [' were given']
				ifFalse: [' positional arguments (and ' @env0:, keywordOnly @env0:printString
					@env0:, (keywordOnly @env0:= 1
						ifTrue: [' keyword-only argument']
						ifFalse: [' keyword-only arguments'])
					@env0:, ') were given'])].
	missing := (1 @env0:to: 2) @env0:select: [:i | (values @env0:at: i) @env0:isNil].
	missing @env0:isEmpty ifFalse: [
		^ TypeError ___signal___: prefix @env0:, (missing @env0:size @env0:= 1
			ifTrue: ['missing 1 required positional argument: '
				@env0:, (names @env0:at: missing @env0:first) @env0:printString]
			ifFalse: ['missing 2 required positional arguments: ''name'' and ''loader'''])].
	spec := self @env0:name: (values @env0:at: 1) loader: (values @env0:at: 2)
		origin: (values @env0:at: 3)
		submoduleSearchLocations: (((values @env0:at: 5) @env0:notNil
				and: [bool ___truthOf___: (values @env0:at: 5)])
			ifTrue: [list @env0:new]
			ifFalse: [nil]).
	(values @env0:at: 4) @env0:ifNotNil: [:state |
		spec @env0:dynamicInstVarAt: #'loader_state' put: state].
	spec @env0:dynamicInstVarAt: #'has_location' put: false.
	^ spec

]

{ #category : 'Grail-Python Protocol' }
ModuleSpec >> __repr__ [
	"CPython's: ``ModuleSpec(name='json', loader=<...>, origin='/path')'', each
	field by its Python repr, origin and submodule_search_locations only when
	they are not None, and the type's own name, so a subclass reports itself.
	pydoc and test output read it.  Grail wrote each field's Smalltalk
	printString -- a loader read ``a_Loader'' and a name with a quote in it
	doubled the quote -- and left submodule_search_locations out.

	EVERY SEND HERE IS ENV-QUALIFIED.  The method is compiled in env 1, where an
	unqualified kernel send is a MessageNotUnderstood that Python code cannot
	catch; three such sends once made repr() of every spec with an origin end
	the program."

	| repr out org locs |
	repr := [:value | ((builtins @env0:___instance___) @env1:repr: value) @env0:asString].
	org := self @env0:dynamicInstVarAt: #'origin'.
	locs := self @env0:dynamicInstVarAt: #'submodule_search_locations'.
	out := WriteStream @env0:on: String @env0:new.
	out @env0:nextPutAll: self ___pyTypeNameForError___ @env0:asString.
	out @env0:nextPutAll: '(name='.
	out @env0:nextPutAll: (repr @env0:value: (self @env0:dynamicInstVarAt: #'name')).
	out @env0:nextPutAll: ', loader='.
	out @env0:nextPutAll: (repr @env0:value: (self @env0:dynamicInstVarAt: #'loader')).
	(org @env0:isNil @env0:or: [org @env0:== None]) @env0:ifFalse: [
		out @env0:nextPutAll: ', origin='.
		out @env0:nextPutAll: (repr @env0:value: org)].
	(locs @env0:isNil @env0:or: [locs @env0:== None]) @env0:ifFalse: [
		out @env0:nextPutAll: ', submodule_search_locations='.
		out @env0:nextPutAll: (repr @env0:value: locs)].
	out @env0:nextPutAll: ')'.
	^ out @env0:contents

]
