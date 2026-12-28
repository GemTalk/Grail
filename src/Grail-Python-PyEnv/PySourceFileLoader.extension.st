Extension { #name : 'PySourceFileLoader' }

{ #category : 'Grail-Introspection' }
PySourceFileLoader class >> __module__ [
	"importlib.machinery, where the class is SourceFileLoader (#3041).
	CPython's reads _frozen_importlib_external, which Grail has not.  A
	Python subclass keeps the __module__ its class statement stored, as
	_socket.socket's do."

	^ 'importlib.machinery'

]

{ #category : 'Grail-Introspection' }
PySourceFileLoader class >> __name__ [
	"``SourceFileLoader'', the name importlib.machinery gives this class, not
	the implementation class's.  Only this class: a Python subclass sees its
	own name."

	^ self @env0:== PySourceFileLoader
		ifTrue: ['SourceFileLoader']
		ifFalse: [super __name__]

]

{ #category : 'Grail-Constructors' }
PySourceFileLoader class >> __new__ [
	^ self _new: #() kw: nil

]

{ #category : 'Grail-Constructors' }
PySourceFileLoader class >> __new__: fullname [
	^ self _new: { fullname } kw: nil

]

{ #category : 'Grail-Constructors' }
PySourceFileLoader class >> __new__: fullname _: path [
	"``SourceFileLoader(fullname, path)'', which pydoc.importfile,
	spec_from_file_location and a FileFinder call.  It makes this class, so a
	loader built for a module's file equals the one the import gave it."

	^ self _new: { fullname. path } kw: nil

]

{ #category : 'Grail-Introspection' }
PySourceFileLoader class >> __qualname__ [
	"See __name__."

	^ self @env0:== PySourceFileLoader
		ifTrue: ['SourceFileLoader']
		ifFalse: [super __qualname__]

]

{ #category : 'Grail-Constructors' }
PySourceFileLoader class >> _new: positional kw: kwargs [
	"Make the instance, then run __init__ on the arguments, as a Python
	subclass with an __init__ of its own expects."

	| inst |
	inst := self @env0:new.
	inst ___init__: (positional @env0:ifNil: [#()]) kw: kwargs.
	^ inst

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> ___afterLast___: aCharacter in: aString [
	"What follows the last aCharacter in aString, or all of it when there is
	none: a path's file name, a dotted name's last part.  A kernel String has
	no lastIndexOf:."

	| at |
	at := 0.
	1 to: aString @env0:size do: [:i | (aString @env0:at: i) == aCharacter ifTrue: [at := i]].
	^ aString @env0:copyFrom: at @env0:+ 1 to: aString @env0:size

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> ___checkName___: aName [
	"CPython raises ImportError when a loader is asked for a module it does not
	handle.  Callers rely on that being an ImportError specifically --
	linecache catches (ImportError, OSError) around the get_source call and
	moves on to its next strategy.  The message is _check_name's, with each
	name as str() gives it, and the error's ``name'' is the one asked for.

	A nil/None name means ''whatever you load'', which every CPython loader
	also tolerates."

	| own |
	(aName isNil or: [aName @env0:== None]) ifTrue: [^ self].
	own := self ___pyAttrLoad___: #'name'.
	(own isNil or: [own @env0:= aName]) ifTrue: [^ self].
	^ self ___signalImportError___: 'loader for ' @env0:, own __str__
			@env0:, ' cannot handle ' @env0:, aName __str__
		name: aName
		cause: nil

]

{ #category : 'Grail-Constructors' }
PySourceFileLoader >> ___init__: positional kw: kwargs [
	"FileLoader.__init__(self, fullname, path), bound as Python binds it and
	refused in CPython's words: a keyword that names no parameter, or one
	already given positionally, then too many positionals, then a missing
	one."

	| args prefix names values missing |
	args := positional @env0:ifNil: [#()].
	prefix := 'FileLoader.__init__() '.
	names := #('fullname' 'path').
	values := Array @env0:new: 2.
	1 @env0:to: (args @env0:size @env0:min: 2) do: [:i |
		values @env0:at: i put: (args @env0:at: i)].
	kwargs @env0:ifNotNil: [:kw |
		kw @env0:keysAndValuesDo: [:key :value |
			| index |
			index := names @env0:indexOf: key @env0:asString.
			index @env0:= 0 ifTrue: [
				^ TypeError ___signal___: prefix @env0:, 'got an unexpected keyword argument '
					@env0:, key @env0:asString @env0:printString].
			index @env0:<= args @env0:size ifTrue: [
				^ TypeError ___signal___: prefix @env0:, 'got multiple values for argument '
					@env0:, key @env0:asString @env0:printString].
			values @env0:at: index put: value]].
	args @env0:size @env0:> 2 ifTrue: [
		^ TypeError ___signal___: prefix @env0:, 'takes 3 positional arguments but '
			@env0:, (args @env0:size @env0:+ 1) @env0:printString @env0:, ' were given'].
	missing := (1 @env0:to: 2) @env0:select: [:i | (values @env0:at: i) @env0:isNil].
	missing @env0:isEmpty ifFalse: [
		^ TypeError ___signal___: prefix @env0:, (missing @env0:size @env0:= 1
			ifTrue: ['missing 1 required positional argument: '
				@env0:, (names @env0:at: missing @env0:first) @env0:printString]
			ifFalse: ['missing 2 required positional arguments: ''fullname'' and ''path'''])].
	^ self __init__: (values @env0:at: 1) _: (values @env0:at: 2)

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> ___signalImportError___: aMessage name: aName cause: aCause [
	"Raise ImportError(aMessage, name=aName), chained to aCause as ``raise
	... from aCause'' chains it when there is one: CPython's loaders give
	their ImportErrors the module's name, and get_source's the OSError
	get_data raised."

	| instance |
	instance := ImportError @env1:___new___.
	instance @env1:___args___: { aMessage }.
	(aName isNil or: [aName @env0:== None]) ifFalse: [
		instance @env0:dynamicInstVarAt: #'name' put: aName].
	aCause isNil ifFalse: [instance ___setCause___: aCause context: aCause].
	^ instance @env1:___signal___: aMessage

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> ___sourceLoaderFunction___: aName in: aClassName [
	"The function aName of importlib._bootstrap_external's class aClassName:
	SourceLoader, which is CPython's (get_code, source_to_code), or
	_SourceFileLoaderMethods, which are CPython's SourceFileLoader's own
	(path_stats, _cache_bytecode, set_data).  They run with this loader as
	self, so what they call -- get_filename, get_data, path_stats, set_data,
	source_to_code -- is a Python subclass's override where it has one, as
	in CPython, where those are inherited methods."

	| external |
	external := ((builtins instance)
			___import__: { 'importlib._bootstrap_external' } kw: nil)
		___pyAttrLoad___: #'_bootstrap_external'.
	^ (external ___pyAttrLoad___: aClassName) ___pyAttrLoad___: aName

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> ___sourceThroughGetData___: aName [
	"SourceLoader.get_source(fullname): the bytes get_data answers for
	get_filename's path, decoded by importlib.util.decode_source, and, when
	get_data raises OSError, ImportError('source not available through
	get_data()', name=fullname) chained to it.  A Python subclass reads its
	source here, so one that overrides get_data gets its own bytes back; so
	does a missing file, whose error this is."

	| path data importlibPkg |
	path := self get_filename: aName.
	data := [self get_data: path]
		@env0:on: OSError
		do: [:ex | ^ self ___signalImportError___: 'source not available through get_data()'
			name: aName
			cause: ex].
	importlibPkg := (builtins instance) ___import__: { 'importlib.util' } kw: nil.
	^ ((importlibPkg ___pyAttrLoad___: #'util') ___pyAttrLoad___: #'decode_source')
		___pyCallValue___: { data } kw: nil

]

{ #category : 'Grail-Introspection' }
PySourceFileLoader >> __dict__ [
	<grailSubclassInstanceDict>
	"``loader.__dict__'': the live view of the loader's attributes -- name and
	path, and whatever a subclass stores -- as vars() lists them.  CPython's
	loader is a Python class, so every instance carries one, and
	FileLoader.__eq__ compares two of them.  The pragma keeps it out of the
	class's own __dict__ and dir(), as for io.StringIO's."

	^ self ___grailInstanceDictView___

]

{ #category : 'Grail-Python Protocol' }
PySourceFileLoader >> __eq__: other [
	"CPython's FileLoader.__eq__: ``self.__class__ == other.__class__ and
	self.__dict__ == other.__dict__''.  A loader's attributes are its dynamic
	instVars -- name and path, and whatever a subclass stores -- so two
	loaders of one class for the same module and file are equal, and the
	specs that hold them are: pydoc.importfile's and the import's (#3041)."

	| mine theirs |
	(other @env0:class @env0:== self @env0:class) ifFalse: [^ false].
	mine := self @env0:dynamicInstanceVariables.
	theirs := other @env0:dynamicInstanceVariables.
	mine @env0:size @env0:= theirs @env0:size ifFalse: [^ false].
	mine @env0:do: [:sym |
		(theirs @env0:includes: sym) ifFalse: [^ false].
		((self @env0:dynamicInstVarAt: sym) ___cmpEq___: (other @env0:dynamicInstVarAt: sym))
			___isTruthy___ ifFalse: [^ false]].
	^ true

]

{ #category : 'Grail-Python Protocol' }
PySourceFileLoader >> __hash__ [
	"CPython's FileLoader.__hash__: ``hash(self.name) ^ hash(self.path)'',
	so equal loaders hash alike."

	| b |
	b := builtins @env0:___instance___.
	^ (b hash: (self ___pyAttrLoad___: #'name'))
		@env0:bitXor: (b hash: (self ___pyAttrLoad___: #'path'))

]

{ #category : 'Grail-Constructors' }
PySourceFileLoader >> __init__: fullname _: path [
	"FileLoader.__init__: the module's name and the file it loads from, as the
	attributes ``name'' and ``path''.  Stored through the attribute protocol,
	so a subclass's __setattr__ sees them, as CPython's ``self.name = ...''
	does."

	self ___pyAttrStore___: #'name' put: fullname.
	self ___pyAttrStore___: #'path' put: path.
	^ None

]

{ #category : 'Grail-String Representation' }
PySourceFileLoader >> __repr__ [
	"CPython's, which is object's: ``<module.SourceFileLoader object at
	0x...>''.  Not a shape naming the module and its path: a caller that
	reads the repr for the kind of loader reads the path too, and
	test_namespace_pkgs' check that a regular package's loader is no
	namespace loader (``'namespace' not in str(foo.__loader__).lower()'')
	found the word in the directory its fixtures live in.

	The class side answers __module__ and __qualname__, so object's repr
	names importlib.machinery.SourceFileLoader, and a subclass by its own
	name."

	^ self ___grailObjectRepr___

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> _cache_bytecode: sourcePath _: bytecodePath _: data [
	"CPython's SourceFileLoader._cache_bytecode: set_data, giving the .pyc
	the source file's mode with write permission
	(___sourceLoaderFunction___:in:)."

	^ (self ___sourceLoaderFunction___: #'_cache_bytecode' in: #'_SourceFileLoaderMethods')
		___pyCallValue___: { self. sourcePath. bytecodePath. data } kw: nil

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> _set_data: positional kw: kwargs [
	"``set_data(path, data, *, _mode=0o666)'' with a keyword, as
	_cache_bytecode calls it.  See set_data:_:."

	^ (self ___sourceLoaderFunction___: #'set_data' in: #'_SourceFileLoaderMethods')
		___pyCallValue___: { self } @env0:, (positional @env0:ifNil: [#()]) kw: kwargs

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> _source_to_code: positional kw: kwargs [
	"``source_to_code(data, path, *, _optimize=-1)'' with a keyword, as
	py_compile calls it.  See source_to_code:_:."

	^ (self ___sourceLoaderFunction___: #'source_to_code' in: #'SourceLoader')
		___pyCallValue___: { self } @env0:, (positional @env0:ifNil: [#()]) kw: kwargs

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> create_module: aSpec [
	"None: the default module, as CPython's _LoaderBasics.create_module
	answers."

	^ None

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> exec_module: aModule [
	"CPython's _LoaderBasics.exec_module: the module's code from get_code,
	run in the module's namespace.  Code from a subclass's get_code runs as
	well; None from it is ImportError."

	| moduleName code |
	moduleName := aModule ___pyAttrLoad___: #'__name__'.
	code := self get_code: moduleName.
	code @env0:== None ifTrue: [
		^ ImportError ___signal___: 'cannot load module ' @env0:, moduleName __repr__
			@env0:, ' when get_code() returns None'].
	(builtins instance) _exec: { code. aModule ___pyAttrLoad___: #'__dict__' } kw: nil.
	^ None

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> get_code: aName [
	"CPython''s SourceLoader.get_code(fullname) -- the module''s code object
	(___sourceLoaderFunction___:in:).  It is the .pyc''s when
	cache_from_source names one that path_stats says is current, and is
	otherwise compiled from the source by source_to_code, then written to
	that .pyc through _cache_bytecode unless sys.dont_write_bytecode, which
	Grail''s is, since its import writes none.  runpy runs a module by it
	(_get_module_details: code = loader.get_code(mod_name)), test_runpy''s
	test_library_module, test_package_imported_no_warning and
	test_submodule_imported_warning among them.

	A source file that is not there is CPython''s FileNotFoundError, which
	get_data raises once path_stats has failed, not get_source''s
	ImportError."

	^ (self ___sourceLoaderFunction___: #'get_code' in: #'SourceLoader')
		___pyCallValue___: { self. aName } kw: nil

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> get_data: aPath [
	"CPython's FileLoader.get_data(path): the file's bytes, read through
	io.open_code as CPython reads a source loader's.  OSError when it cannot
	be read."

	| file |
	file := (io instance) open_code: aPath.
	^ [file read] @env0:ensure: [file close]

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> get_filename [
	"get_filename() with no name: _check_name's default, the module this
	loader loads."

	^ self get_filename: nil

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> get_filename: aName [
	"CPython''s FileLoader.get_filename(fullname) -- the path this loader loads
	from."

	self ___checkName___: aName.
	^ self ___pyAttrLoad___: #'path'

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> get_resource_reader [
	"get_resource_reader() with no name: _check_name's default."

	^ self get_resource_reader: nil

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> get_resource_reader: aName [
	"CPython's FileLoader.get_resource_reader(fullname): an
	importlib.readers.FileReader over the directory of the file this loader
	loads.  importlib.resources.files() reads a module's resources through
	it; a loader without one leaves files() its CompatibilityFiles adapter,
	which finds no file at all."

	| readers |
	self ___checkName___: aName.
	readers := ((builtins @env0:___instance___)
			___import__: { 'importlib.readers' } kw: nil)
		___pyAttrLoad___: #'readers'.
	^ (readers ___pyAttrLoad___: #'FileReader') ___pyCallValue___: { self } kw: nil

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> get_source: aName [
	"CPython''s SourceLoader.get_source(fullname) -- the module''s source text.

	A file that is not there is CPython''s ImportError, chained to the
	FileNotFoundError get_data raised (___sourceThroughGetData___:), as the
	Python class that machinery.SourceFileLoader used to be gave it.  linecache
	catches (ImportError, OSError) around the call and moves on to its next
	strategy.  It answered None here, which linecache reads as ''give up''.

	The text is decoded as CPython decodes it (importlib.util.decode_source),
	and as the import decoded it (importlib class >> ___sourceStringForPath___:):
	by the encoding a PEP 263 declaration names, with a UTF-8 BOM dropped, and a
	file that cannot be decoded is a SyntaxError.  Then newlines are universal.
	It used to decode as UTF-8 only, so a BOM came back as three characters, a
	UTF-8 file with a BOM as Latin-1, and a CRLF file kept its carriage returns;
	get_code compiled that text.

	A Python subclass reads through its own get_data, as CPython's
	SourceLoader.get_source does (___sourceThroughGetData___:)."

	| path stream text cr lf |
	self @env0:class @env0:== PySourceFileLoader
		ifFalse: [^ self ___sourceThroughGetData___: aName].
	self ___checkName___: aName.
	path := self @env0:dynamicInstVarAt: #'path'.
	path isNil ifTrue: [^ None].
	stream := GsFile @env0:openReadOnServer: path.
	stream isNil ifTrue: [^ self ___sourceThroughGetData___: aName].
	stream @env0:close.
	text := importlib @env0:___sourceStringForPath___: path @env0:asString.
	cr := Character @env0:cr.
	(text @env0:includes: cr) ifFalse: [^ text].
	lf := Character @env0:lf.
	^ (text @env0:copyReplaceAll: (String @env0:with: cr with: lf) with: (String @env0:with: lf))
		@env0:copyReplacing: cr with: lf

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> is_package: aName [
	"CPython's is_package(fullname), _LoaderBasics': true when the file's base
	name, left of its last dot, is __init__ and the module's own last name is
	not.  So a package's __init__.py loaded as the module ``__init__'' (or
	``pkg.__init__'') is a plain module.  modulefinder loads a package's
	__init__.py that way, as the module __init__ of the package's directory,
	and while this answered from the file alone it was sent back to load the
	package, without end.  A nil or None name is the module this loader
	loads."

	| path file dot name |
	self ___checkName___: aName.
	path := self @env0:dynamicInstVarAt: #'path'.
	path isNil ifTrue: [^ false].
	file := self ___afterLast___: $/ in: path.
	dot := 0.
	1 to: file @env0:size do: [:i | (file @env0:at: i) == $. ifTrue: [dot := i]].
	((dot @env0:= 0 ifTrue: [file] ifFalse: [file @env0:copyFrom: 1 to: dot @env0:- 1])
		@env0:= '__init__') ifFalse: [^ false].
	name := (aName isNil or: [aName @env0:== None])
		ifTrue: [self ___pyAttrLoad___: #'name']
		ifFalse: [aName].
	name isNil ifTrue: [^ true].
	^ ((self ___afterLast___: $. in: name) @env0:= '__init__') == false

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> load_module: aName [
	"CPython's FileLoader.load_module(fullname), deprecated and kept in 3.14:
	importlib._bootstrap._load_module_shim, which runs the module through
	exec_module and answers it from sys.modules.  None means the module this
	loader loads."

	| name importlibPkg |
	self ___checkName___: aName.
	name := (aName isNil or: [aName @env0:== None])
		ifTrue: [self ___pyAttrLoad___: #'name']
		ifFalse: [aName].
	importlibPkg := (builtins instance) ___import__: { 'importlib._bootstrap' } kw: nil.
	^ ((importlibPkg ___pyAttrLoad___: #'_bootstrap') ___pyAttrLoad___: #'_load_module_shim')
		___pyCallValue___: { self. name } kw: nil

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> path_stats: aPath [
	"CPython's SourceFileLoader.path_stats(path): {'mtime': st_mtime,
	'size': st_size} from os.stat, which get_code compares with a .pyc's
	header and py_compile writes into one (___sourceLoaderFunction___:in:)."

	^ (self ___sourceLoaderFunction___: #'path_stats' in: #'_SourceFileLoaderMethods')
		___pyCallValue___: { self. aPath } kw: nil

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> set_data: aPath _: data [
	"CPython's SourceFileLoader.set_data(path, data): the bytes written to
	path atomically, with the directories it needs made first, and nothing
	written, silently, when the file system refuses
	(___sourceLoaderFunction___:in:)."

	^ (self ___sourceLoaderFunction___: #'set_data' in: #'_SourceFileLoaderMethods')
		___pyCallValue___: { self. aPath. data } kw: nil

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> source_to_code: data _: aPath [
	"CPython's SourceLoader.source_to_code(data, path): compile(data, path,
	'exec', dont_inherit=True, optimize=-1), the source given as bytes or
	text (___sourceLoaderFunction___:in:)."

	^ (self ___sourceLoaderFunction___: #'source_to_code' in: #'SourceLoader')
		___pyCallValue___: { self. data. aPath } kw: nil

]
