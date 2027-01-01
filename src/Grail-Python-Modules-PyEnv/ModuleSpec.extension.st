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

{ #category : 'Grail-Introspection' }
ModuleSpec >> ___grailIsPythonMadeInstance___ [
	"CPython's ModuleSpec is a class written in Python, so its instances have a
	__dict__.  The fields here are dynamic instVars, which that dict lists."

	^ true

]

{ #category : 'Grail-Python Protocol' }
ModuleSpec >> ___pyAttrStore___: aName put: aValue [
	"``cached'', ``has_location'' and ``_set_fileattr'' are CPython's two
	properties and the attribute behind one of them, so a store to any of
	them is routed as CPython's setters route it.

	``spec.cached = x'' stores ``_cached'', which the ``cached'' accessor
	answers before computing anything; stored under its own name it would
	shadow the accessor for good.  ``spec.has_location = x'' stores bool(x)
	as ``_set_fileattr'', which CPython's has_location answers.  Grail keeps
	``has_location'' as a field of its own (see the class comment), so both
	are written.  ``spec._set_fileattr = x'' is a plain store in CPython that
	has_location then answers as given, so it writes both, unconverted.
	``spec.loader = x'' is a plain store, written here because ``loader'' has
	an accessor (ModuleSpec >> loader) a store must not reach.  The size test
	keeps every other store at one compare."

	| n |
	(aName @env0:size @env0:between: 6 and: 13) ifFalse: [
		^ super ___pyAttrStore___: aName put: aValue].
	n := aName @env0:asString.
	n @env0:= 'loader' ifTrue: [
		self @env0:dynamicInstVarAt: #'loader' put: aValue.
		^ aValue].
	n @env0:= 'cached' ifTrue: [
		self @env0:dynamicInstVarAt: #'_cached' put: aValue.
		^ aValue].
	n @env0:= 'has_location' ifTrue: [
		| flag |
		flag := bool ___truthOf___: aValue.
		self @env0:dynamicInstVarAt: #'_set_fileattr' put: flag.
		self @env0:dynamicInstVarAt: #'has_location' put: flag.
		^ aValue].
	n @env0:= '_set_fileattr' ifTrue: [
		self @env0:dynamicInstVarAt: #'_set_fileattr' put: aValue.
		self @env0:dynamicInstVarAt: #'has_location' put: aValue.
		^ aValue].
	^ super ___pyAttrStore___: aName put: aValue

]

{ #category : 'Grail-Python Protocol' }
ModuleSpec >> __eq__: other [
	"CPython's: equal to ANY object whose name, loader, origin,
	submodule_search_locations, cached and has_location compare equal to
	this spec's, in that order, answering the first comparison that is false
	-- and NotImplemented when the other object lacks one of them, so
	Python then tries the reflected comparison and falls back to identity.
	test_spec compares a spec with a SimpleNamespace.  Grail had no __eq__,
	so a spec was equal only to itself."

	| b missing result |
	b := builtins @env0:___instance___.
	missing := Array @env0:new.
	result := true.
	#( #'name' #'loader' #'origin' #'submodule_search_locations' #'cached' #'has_location' )
		@env0:do: [:attr |
			| mine theirs |
			mine := self ___pyAttrLoad___: attr.
			theirs := b @env1:_getattr: { other. attr @env0:asString. missing } kw: nil.
			theirs @env0:== missing ifTrue: [^ NotImplemented].
			result := mine ___cmpEq___: theirs.
			result ___isTruthy___ ifFalse: [^ result]].
	^ result

]

{ #category : 'Grail-Python Protocol' }
ModuleSpec >> __hash__ [
	"Unhashable, as CPython's is: its ModuleSpec defines __eq__ and not
	__hash__, which makes __hash__ None.  An identity hash beside an
	attribute __eq__ would give two equal specs different hashes."

	^ TypeError ___signal___: 'unhashable type: '''
		@env0:, self ___pyTypeNameForError___ @env0:asString @env0:, ''''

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
	out @env0:nextPutAll: (repr @env0:value: self loader).
	(org @env0:isNil @env0:or: [org @env0:== None]) @env0:ifFalse: [
		out @env0:nextPutAll: ', origin='.
		out @env0:nextPutAll: (repr @env0:value: org)].
	(locs @env0:isNil @env0:or: [locs @env0:== None]) @env0:ifFalse: [
		out @env0:nextPutAll: ', submodule_search_locations='.
		out @env0:nextPutAll: (repr @env0:value: locs)].
	out @env0:nextPutAll: ')'.
	^ out @env0:contents

]

{ #category : 'Grail-Python Protocol' }
ModuleSpec >> cached [
	"CPython's ``cached'' property: the value stored, or, when none was,
	``origin'' is not None and ``_set_fileattr'' is true, the bytecode path
	_bootstrap_external._get_cached derives from the origin -- stored, as
	CPython stores it.  A spec Grail's machinery builds for a file already
	holds its path, stored when it was built: see the class comment.  The
	origin is read when the path is first computed, so a spec whose origin
	changed before that answers the new origin's path (test_spec's
	test_cached_sourceless)."

	| stored origin flag external |
	stored := self @env0:dynamicInstVarAt: #'_cached'.
	(stored @env0:notNil and: [stored @env0:~~ None]) ifTrue: [^ stored].
	origin := self @env0:dynamicInstVarAt: #'origin'.
	(origin @env0:isNil or: [origin @env0:== None]) ifTrue: [^ None].
	flag := self @env0:dynamicInstVarAt: #'_set_fileattr'.
	(flag @env0:notNil and: [flag ___isTruthy___]) ifFalse: [^ None].
	external := ((builtins @env0:___instance___)
			@env1:___import__: { 'importlib._bootstrap_external' } kw: nil)
		@env1:___pyAttrLoad___: #'_bootstrap_external'.
	stored := (external @env1:___pyAttrLoad___: #'_get_cached')
		@env1:___pyCallValue___: { origin } kw: nil.
	self @env0:dynamicInstVarAt: #'_cached' put: stored.
	^ stored

]

{ #category : 'Grail-Python Protocol' }
ModuleSpec >> loader [
	"The spec's loader.  A stored one is answered before this is reached: a
	load finds the dynamic instVar first, and falls through to this method
	only when it is nil.

	Nil is the loader ___stampBuiltinSpecOn___: leaves on a built-in module's
	spec, made before importlib._bootstrap, which defines BuiltinImporter,
	can be.  It answers BuiltinImporter, as CPython's ``sys.__spec__.loader''
	does (importlib class >> ___builtinImporter___), or None while that cannot
	be had."

	| stored |
	stored := self @env0:dynamicInstVarAt: #'loader'.
	stored @env0:isNil ifFalse: [^ stored].
	stored := importlib @env0:___builtinImporter___.
	stored @env0:isNil ifTrue: [^ None].
	^ stored

]
