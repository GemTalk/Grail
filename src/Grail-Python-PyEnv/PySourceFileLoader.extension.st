Extension { #name : 'PySourceFileLoader' }

{ #category : 'Grail-Import' }
PySourceFileLoader >> ___checkName___: aName [
	"CPython raises ImportError when a loader is asked for a module it does not
	handle.  Callers rely on that being an ImportError specifically --
	linecache catches (ImportError, OSError) around the get_source call and
	moves on to its next strategy.

	A nil/None name means ''whatever you load'', which every CPython loader
	also tolerates."

	| own |
	(aName isNil or: [aName @env0:== None]) ifTrue: [^ self].
	own := self @env0:dynamicInstVarAt: #'name'.
	(own isNil or: [own @env0:= aName]) ifTrue: [^ self].
	^ ImportError ___signal___: ('loader for ' @env0:, own @env0:printString
		@env0:, ' cannot handle ' @env0:, aName @env0:printString)

]

{ #category : 'Grail-String Representation' }
PySourceFileLoader >> __repr__ [
	"CPython's, which is object's: ``<module.SourceFileLoader object at
	0x...>''.  Not a shape naming the module and its path: a caller that
	reads the repr for the kind of loader reads the path too, and
	test_namespace_pkgs' check that a regular package's loader is no
	namespace loader (``'namespace' not in str(foo.__loader__).lower()'')
	found the word in the directory its fixtures live in.

	Spelled here, not left to ___grailObjectRepr___: this class has no
	Python __module__ or __qualname__, so that printed its Smalltalk name.
	The module is the one importlib.machinery's own loader classes report,
	where CPython's reads _frozen_importlib_external, which Grail has not."

	^ '<importlib.machinery.SourceFileLoader object at 0x'
		@env0:, (self ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase
		@env0:, '>'

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> get_code: aName [
	"CPython''s SourceLoader.get_code(fullname) -- the module''s code object,
	compiled from its source as source_to_code compiles it:
	compile(source, path, ''exec'', dont_inherit=True).  runpy runs a module by
	it (_get_module_details: code = loader.get_code(mod_name)), so run_module
	of a module whose spec carried this loader -- the stdlib''s own runpy, a
	package or submodule already imported -- raised AttributeError
	(test_runpy test_library_module, test_package_imported_no_warning,
	test_submodule_imported_warning).

	A source file that cannot be read is CPython''s FileNotFoundError from
	get_data, not get_source''s None: there is no code to answer."

	| path source |
	self ___checkName___: aName.
	path := self @env0:dynamicInstVarAt: #'path'.
	source := self get_source: aName.
	source @env0:== None ifTrue: [^ (os instance) ___signalErrno: 2 filename: path].
	^ (builtins instance) _compile: { source. path. 'exec'. 0. true } kw: nil

]

{ #category : 'Grail-Import' }
PySourceFileLoader >> get_filename: aName [
	"CPython''s FileLoader.get_filename(fullname) -- the path this loader loads
	from."

	self ___checkName___: aName.
	^ self @env0:dynamicInstVarAt: #'path'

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
	"CPython''s InspectLoader.get_source(fullname) -- the module''s source text,
	or None when it cannot be read.

	None (not an exception) is the documented answer for ''loader found the
	module but has no source for it'', and linecache depends on the
	distinction: it treats None as ''no luck, give up'' and an ImportError /
	OSError as ''try the next strategy''.  So a MISSING FILE answers None here
	rather than propagating the OSError -- the module was found, its source
	simply is not on disk any more.

	The text is decoded as CPython decodes it (importlib.util.decode_source),
	and as the import decoded it (importlib class >> ___sourceStringForPath___:):
	by the encoding a PEP 263 declaration names, with a UTF-8 BOM dropped, and a
	file that cannot be decoded is a SyntaxError.  Then newlines are universal.
	It used to decode as UTF-8 only, so a BOM came back as three characters, a
	UTF-8 file with a BOM as Latin-1, and a CRLF file kept its carriage returns;
	get_code compiled that text."

	| path stream text cr lf |
	self ___checkName___: aName.
	path := self @env0:dynamicInstVarAt: #'path'.
	path isNil ifTrue: [^ None].
	stream := GsFile @env0:openReadOnServer: path.
	stream isNil ifTrue: [^ None].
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
	"CPython''s is_package(fullname): true when the module is a package, which
	for a file loader means its source is the package''s __init__.py."

	| path |
	self ___checkName___: aName.
	path := self @env0:dynamicInstVarAt: #'path'.
	^ (path notNil and: [path @env0:endsWith: '__init__.py'])

]
