Extension { #name : 'UnboundMethod' }

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> ___boolInheritsFromInt___: aSym family: family [
	"Is aSym a method bool inherits from int: one Boolean implements, being no
	Integer, that CPython's bool.__dict__ does not hold?  Those are int's
	methods to Python, read and called as int's (#3543)."

	(Boolean ___grailPythonDictNames___ @env0:includes: aSym @env0:asString)
		ifTrue: [^ false].
	^ self ___class___: Boolean holdsOwn: aSym family: family

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> ___builtinDataDescriptorOn___: aClass selector: aSym [
	"The getset or member descriptor CPython's __dict__ holds under aSym for
	the built-in type aClass -- ``float.real'', ``complex.imag'',
	``FileIO.closed'' (___builtinDataDescriptorSpecs___) -- or nil.  Grail
	implements each as a method, so a read off the class answered a method
	descriptor, or for FileIO a function: callable, and without the
	attribute's doc (test_descr test_qualname and test_descrdoc).

	Built once per class and session, so ``float.real is float.real'' and
	``float.__dict__['real'] is float.real''."

	| spec |
	(aClass @env0:isKindOf: Behavior) ifFalse: [^ nil].
	spec := self ___builtinDataDescriptorSpecs___
		@env0:detect: [:each | (each @env0:at: 2) == aSym
			and: [(each @env0:at: 1) == aClass @env0:name]]
		ifNone: [nil].
	spec == nil ifTrue: [^ nil].
	aClass ___grailIsPythonClass___ ifTrue: [^ nil].
	^ (spec @env0:at: 3) == #member
		ifTrue: [aClass ___grailMemberDescriptor___: aSym @env0:asString doc: (spec @env0:at: 4)]
		ifFalse: [aClass ___grailGetSetDescriptor___: aSym @env0:asString doc: (spec @env0:at: 4)]
]

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> ___builtinDataDescriptorRead___: aClass selector: aSym definedBy: aDefiner [
	"What a read of aSym off aClass answers when the name is a built-in's
	computed attribute and no Python class defines it (aDefiner, the class
	whose method the read found, is not one): the descriptor of the first
	class in aClass's MRO that has one, as CPython's lookup finds int's
	``real'' for bool and for a Python subclass of int.  nil otherwise.

	Every read of a method off a class asks, so the table's names are a set,
	built once per session: a scan of the table cost 0.85us of the 4-10us
	such a read takes, and a set lookup 0.03us."

	| mro names |
	names := SessionTemps @env0:current
		@env0:at: #'GrailBuiltinDataDescriptorNames' otherwise: nil.
	names == nil ifTrue: [
		names := IdentitySet @env0:new.
		self ___builtinDataDescriptorSpecs___ @env0:do: [:each |
			names @env0:add: (each @env0:at: 2)].
		SessionTemps @env0:current
			@env0:at: #'GrailBuiltinDataDescriptorNames' put: names].
	(names @env0:includes: aSym) ifFalse: [^ nil].
	aDefiner ___grailIsPythonClass___ ifTrue: [^ nil].
	mro := [aClass @env1:___pyAttrLoad___: #'__mro__']
		@env0:on: AbstractException do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: nil].
	mro == nil ifTrue: [^ self ___builtinDataDescriptorOn___: aClass selector: aSym].
	mro @env0:do: [:each | | descriptor |
		descriptor := self ___builtinDataDescriptorOn___: each selector: aSym.
		descriptor == nil ifFalse: [^ descriptor]].
	^ nil
]

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> ___builtinDataDescriptorSpecs___ [
	"CPython's built-in types whose attributes are computed rather than
	methods: each entry is (Smalltalk class name, attribute, kind, doc), where
	kind is #getset (a PyGetSetDef) or #member (a PyMemberDef, a struct
	field), and doc is CPython 3.14's (nil where CPython's is None).  Grail
	implements each as a unary method, which an instance read performs
	(___pythonValueAttrs___); a read off the CLASS answers the descriptor
	(___builtinDataDescriptorOn___:selector:).

	By class NAME, and ___builtinDataDescriptorOn___:selector: refuses a
	Python class, so a class statement that reuses one of these names does
	not reach it.  A subclass finds its base's entry through its MRO --
	``FileNotFoundError.errno'' is OSError's member, as in CPython -- so each
	attribute is listed once, under the type CPython's dict holds it in:
	UnicodeError's three subclasses each have their own, and UnicodeError
	none.

	The descriptor reaches the instance through its own store, so a member
	CPython lets one set (``OSError.errno.__set__(e, 7)'') sets, and one it
	does not (``range.start'') refuses with the instance's ``readonly
	attribute''.  The exceptions', range's, slice's and property's were
	method descriptors here, which pydoc and inspect call methods
	(test_pydoc TestDescriptions).

	The frame's four are the fields PyFrame answers with a method; its others,
	and a traceback's, are dynamic instVars with no method for a class read to
	find.  ``type(frame).f_locals'' is test_inspect's getset example and
	``timedelta.days'' its member one (test_excluding_predicates).  date's
	year, month and day are listed once, under PyDate, so ``datetime.year is
	date.year'' as in CPython, while time and datetime each have their own
	hour to fold."

	^ #(
		#(#Integer #real #getset 'the real part of a complex number')
		#(#Integer #imag #getset 'the imaginary part of a complex number')
		#(#Integer #numerator #getset 'the numerator of a rational number in lowest terms')
		#(#Integer #denominator #getset 'the denominator of a rational number in lowest terms')
		#(#Float #real #getset 'the real part of a complex number')
		#(#Float #imag #getset 'the imaginary part of a complex number')
		#(#complex #real #member 'the real part of a complex number')
		#(#complex #imag #member 'the imaginary part of a complex number')
		#(#FileIO #closed #getset 'True if the file is closed')
		#(#FileIO #closefd #getset 'True if the file descriptor will be closed by close().')
		#(#FileIO #mode #getset 'String giving the file mode')
		#(#FileIO #'_blksize' #getset 'Stat st_blksize if available')
		#(#FileIO #'_finalizing' #member nil)
		#(#PyFrame #'f_back' #getset nil)
		#(#PyFrame #'f_locals' #getset 'Return the mapping used by the frame to look up local variables.')
		#(#PyFrame #'f_lineno' #getset 'Return the current line number in the frame.')
		#(#PyFrame #'f_globals' #getset 'Return the global variables in the frame.')
		#(#PyTimedelta #days #member 'Number of days.')
		#(#PyTimedelta #seconds #member 'Number of seconds (>= 0 and less than 1 day).')
		#(#PyTimedelta #microseconds #member 'Number of microseconds (>= 0 and less than 1 second).')
		#(#PyDate #year #getset nil)
		#(#PyDate #month #getset nil)
		#(#PyDate #day #getset nil)
		#(#PyTime #hour #getset nil)
		#(#PyTime #minute #getset nil)
		#(#PyTime #second #getset nil)
		#(#PyTime #microsecond #getset nil)
		#(#PyTime #tzinfo #getset nil)
		#(#PyTime #fold #getset nil)
		#(#PyDateTime #hour #getset nil)
		#(#PyDateTime #minute #getset nil)
		#(#PyDateTime #second #getset nil)
		#(#PyDateTime #microsecond #getset nil)
		#(#PyDateTime #tzinfo #getset nil)
		#(#PyDateTime #fold #getset nil)
		#(#Interval #start #member nil)
		#(#Interval #stop #member nil)
		#(#Interval #step #member nil)
		#(#slice #start #member nil)
		#(#slice #stop #member nil)
		#(#slice #step #member nil)
		#(#PropertyDescriptor #fget #member nil)
		#(#PropertyDescriptor #fset #member nil)
		#(#PropertyDescriptor #fdel #member nil)
		#(#BaseException #args #getset nil)
		#(#BaseExceptionGroup #message #member 'exception message')
		#(#BaseExceptionGroup #exceptions #member 'nested exceptions')
		#(#StopIteration #value #member 'generator return value')
		#(#SystemExit #code #member 'exception code')
		#(#ImportError #name #member 'module name')
		#(#ImportError #path #member 'module path')
		#(#ImportError #'name_from' #member 'name imported from module')
		#(#OSError #errno #member 'POSIX exception code')
		#(#OSError #strerror #member 'exception strerror')
		#(#OSError #filename #member 'exception filename')
		#(#OSError #filename2 #member 'second exception filename')
		#(#NameError #name #member 'name')
		#(#AttributeError #name #member 'attribute name')
		#(#AttributeError #obj #member 'object')
		#(#UnicodeEncodeError #encoding #member 'exception encoding')
		#(#UnicodeEncodeError #object #member 'exception object')
		#(#UnicodeEncodeError #start #member 'exception start')
		#(#UnicodeEncodeError #end #member 'exception end')
		#(#UnicodeEncodeError #reason #member 'exception reason')
		#(#UnicodeDecodeError #encoding #member 'exception encoding')
		#(#UnicodeDecodeError #object #member 'exception object')
		#(#UnicodeDecodeError #start #member 'exception start')
		#(#UnicodeDecodeError #end #member 'exception end')
		#(#UnicodeDecodeError #reason #member 'exception reason')
		#(#UnicodeTranslateError #encoding #member 'exception encoding')
		#(#UnicodeTranslateError #object #member 'exception object')
		#(#UnicodeTranslateError #start #member 'exception start')
		#(#UnicodeTranslateError #end #member 'exception end')
		#(#UnicodeTranslateError #reason #member 'exception reason')
		#(#memoryview #obj #getset 'The underlying object of the memoryview.')
		#(#memoryview #nbytes #getset 'The amount of space in bytes that the array would use in
 a contiguous representation.')
		#(#memoryview #readonly #getset 'A bool indicating whether the memory is read only.')
		#(#memoryview #itemsize #getset 'The size in bytes of each element of the memoryview.')
		#(#memoryview #format #getset 'A string containing the format (in struct module style)
 for each element in the view.')
		#(#memoryview #ndim #getset 'An integer indicating how many dimensions of a multi-dimensional
 array the memory represents.')
		#(#memoryview #shape #getset 'A tuple of ndim integers giving the shape of the memory
 as an N-dimensional array.')
		#(#memoryview #strides #getset 'A tuple of ndim integers giving the size in bytes to access
 each element for each dimension of the array.')
		#(#memoryview #suboffsets #getset 'A tuple of integers used internally for PIL-style arrays.')
		#(#memoryview #'c_contiguous' #getset 'A bool indicating whether the memory is C contiguous.')
		#(#memoryview #'f_contiguous' #getset 'A bool indicating whether the memory is Fortran contiguous.')
		#(#memoryview #contiguous #getset 'A bool indicating whether the memory is contiguous.'))
]

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> ___class___: aClass holdsOwn: aSym family: family [
	"Does aClass's own env-1 dictionary hold the Python name aSym, in any
	spelling, as a method of its own?  One marked <grailStandsForObjects> does
	not count.

	Grail's int and str carry an __init__ that only accepts the constructor's
	argument, and int, float, list, tuple and others a __str__ that answers
	the repr.  CPython's types have neither: ``int.__init__ is
	object.__init__'' and ``list.__str__ is object.__str__'' are True, as is
	the same read off a Python class over them.  The methods stay, because
	instances still run them, and Rowan cannot remove a method from a -PyEnv
	package.  The mark makes the class read answer object's handle instead
	(___forClassReadMethod___:family:selector:, #3230)."

	| own |
	own := [:sel | | m |
		m := aClass @env0:compiledMethodAt: sel environmentId: 1 otherwise: nil.
		m @env0:notNil @env0:and: [(m @env0:pragmas @env0:anySatisfy: [:p |
			p @env0:keyword == #grailStandsForObjects]) @env0:not]].
	(own @env0:value: aSym) ifTrue: [^ true].
	^ (family @env0:detect: [:sel | own @env0:value: sel] ifNone: [nil]) @env0:notNil

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> ___definesNotDispatches___: aSelector in: aClass [
	"aClass's own env-1 dictionary holds aSelector: is it a method of aClass's,
	and not the dispatcher a store put over one it inherits?

	``Sub.f = x'' and ``sub.f = x'' compile a dispatcher on Sub, and it stays
	after ``del Sub.f''.  Taken for a def of Sub's, it made ``Sub.f'' a handle of
	Sub's own where CPython answers Base's function (#3765).

	A def keeps its place in the persistent dictionary under a dispatcher, which
	is a session method and has the method it stands over beside it, under
	___grailOrig_.  A class with several bases is left alone: the method may be
	the copy it was given from a base the superclass chain does not lead to
	(importlib class >> ___mergeSecondaryBases___:bases:resolved:)."

	| own bases |
	own := aClass @env0:persistentMethodDictForEnv: 1.
	(own ~~ nil and: [own @env0:includesKey: aSelector]) ifTrue: [^ true].
	(aClass @env0:includesSelector:
			('___grailOrig_' @env0:, aSelector @env0:asString) @env0:asSymbol
		environmentId: 1) ifFalse: [^ true].
	bases := importlib @env0:___basesRecordOf___: (aClass @env0:isMeta
		ifTrue: [aClass @env0:thisClass] ifFalse: [aClass]).
	^ bases ~~ nil and: [bases @env0:size @env0:> 1]

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> ___forClassRead___: aClass family: family selector: aSym [
	"What a read of a method name OFF THE CLASS answers: the interned
	UnboundMethod (___forClassReadMethod___:family:selector:) -- or, when the
	defining class declared the name a @property, the PROPERTY.

	Grail compiles @property declaratively into accessor methods, so no
	property object ever existed and ``C.foo'' answered the getter function.
	Instance reads never needed one; reads off the class do: ``@C.foo.getter''
	in a subclass, ``C.foo.__isabstractmethod__'', inspect, dataclasses
	(test_abc's test_abstractproperty_basics and
	test_descriptors_with_abstractmethod).  Built here, at the class read, so
	the instance path -- the hot one -- is untouched.

	Read THROUGH, as CPython reads a descriptor off its class: a property
	answers itself, and an @enum.property or @DynamicClassAttribute def's
	DynamicClassAttribute refuses with AttributeError unless it is abstract.
	Answering the descriptor made ``hasattr(C, 'spam')'' True and handed a
	class read a property (test_dynamicclassattribute test_abstract_virtual).

	A built-in's COMPUTED attribute -- ``float.real'', ``FileIO.closed'' -- is
	no method either: CPython's class holds a getset or member descriptor, and
	the read answers that (___builtinDataDescriptorRead___:selector:definedBy:).

	Nor is a built-in's __new__.  One whose instance side holds the varargs
	``___new__:kw:'' that a subclass's call runs, as itertools' types have, came
	here for it, and the call then ran it on any class at all
	(BoundMethod class >> ___clsFirstNewOf___:)."

	| handle descriptor |
	(aSym == #'__new__' and: [(aClass ___pythonClassDefines: #'__new__') not]) ifTrue: [ | type |
		type := aClass ___clsFirstTypeFor___: aClass.
		type == nil ifFalse: [^ BoundMethod ___clsFirstNewOf___: type]].
	handle := self ___forClassReadMethod___: aClass family: family selector: aSym.
	descriptor := self ___builtinDataDescriptorRead___: aClass selector: aSym
		definedBy: handle @env0:definingClass.
	descriptor == nil ifFalse: [^ descriptor].
	"A __slots__ name nearer than the definer is what the class holds (#2627)."
	descriptor := self ___slotDescriptorOn___: aClass selector: aSym
		below: handle @env0:definingClass.
	descriptor == nil ifFalse: [^ descriptor].
	^ handle ___grailPropertyOrSelf___ ___readOffClass___: aClass

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> ___forClassRead___: aClass selector: aSym [
	"``Cls.method'' as object >> ___pyAttrLoad___ reads it off a class; see
	___forClassRead___:family:selector:."

	^ self ___forClassRead___: aClass
		family: ((self definingClass: aClass selector: aSym)
			___selectorFamilyFor___: aSym string: aSym @env0:asString)
		selector: aSym

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> ___forClassReadMethod___: aClass family: family selector: aSym [
	"``Cls.method'' as object >> ___pyAttrLoad___ reads it off a class: the
	handle interned under the class that DEFINES the method, so an inherited
	read is the definer's own object, as CPython's is.

	CPython hands back the one function the defining class's __dict__ holds:
	``B.f is A.f'', ``P.__init__ is Protocol.__init__'' when neither defines
	__init__ -- the test typing's Protocol.__init_subclass__ makes before it
	installs the refusal that stops a protocol being instantiated -- and
	``A.__init__ is object.__init__'', which PEP 702's @deprecated asks to
	decide whether excess arguments are an error (test_warnings
	DeprecatedTests.test_class).  Interning per class READ THROUGH made every
	such comparison False.

	For a class a Python body defined, the definer is the nearest class up the
	chain whose own env-1 dictionary holds the name in any arity
	(definerOf:family:selector:).  Grail's own built-in types share methods
	down their Smalltalk chain while documenting them per type -- coroutine
	inherits generator's ``send'' and says ``into coroutine'' -- so theirs stay
	keyed by the class read through, except that a method nothing between the
	class and ``object'' defines, in any spelling, answers object's handle.
	A METACLASS's chain ends at object too, through Class and Behavior, but
	what it inherits there is type's: ``type(A).__init__'' is type.__init__."

	| inst cls |
	"bool inherits int's methods, so ``bool.bit_length'' IS ``int.bit_length''
	in CPython.  Boolean is no Integer and implements them itself, so the read
	answered a handle of bool's own.  Its __qualname__ read 'bool.bit_length'
	(#3125), and ``bool.bit_length(5)'' ran Boolean's forwarder on 5 and ended
	the program on an error no except catches (#3543).  Only a name bool's
	own dict holds stays bool's."
	(aClass == Boolean and: [self ___boolInheritsFromInt___: aSym family: family])
		ifTrue: [^ self ___forClassReadMethod___: Integer family: family selector: aSym].
	inst := self definingClass: aClass selector: aSym.
	aClass == object ifTrue: [^ inst].
	(aClass @env0:isKindOf: Behavior) ifFalse: [^ inst].
	aClass @env0:isMeta ifTrue: [^ inst].
	"...unless the Python class inherits it from a BUILTIN: then inst is
	already that builtin's handle (definingClass:selector: redirects it), where
	the definer can be a Smalltalk class further up -- CharacterCollection for
	``class N(str)'''s count -- and ``N.count is str.count'' must hold.  So
	the class answers what a read off that builtin answers, object's handle
	included: ``N.__setattr__ is object.__setattr__'' for ``class N(str)'',
	as ``str.__setattr__ is object.__setattr__'' (#3230)."
	(aClass @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
			environmentId: 1) == nil
		ifFalse: [ | owner |
			owner := inst @env0:definingClass.
			owner == aClass ifFalse: [
				^ self ___forClassReadMethod___: owner family: family selector: aSym].
			^ self definingClass: (self definerOf: aClass family: family
				selector: aSym)
			selector: aSym].
	"A method marked <grailStandsForObjects> is not the class's own for this
	walk: CPython's type has none of that name, and its read is object's
	(___class___:holdsOwn:family:)."
	cls := aClass.
	[cls @env0:notNil and: [cls ~~ object]] @env0:whileTrue: [
		(self ___class___: cls holdsOwn: aSym family: family) ifTrue: [^ inst].
		cls := cls @env0:superclass].
	cls == object ifFalse: [^ inst].
	^ self definingClass: object selector: aSym

]

{ #category : 'Grail-Error Messages' }
UnboundMethod class >> ___getOfNoneForNoneMessage [
	"wrap_descr_get's words for ``f.__get__(None)'' (Objects/typeobject.c:9716)."

	^ '__get__(None, None) is invalid'

]

{ #category : 'Grail-Dynamic Rebinding' }
UnboundMethod class >> ___grailForgetInterned___: aSelector [
	"Drop the interned handles for the Python name aSelector spells, of every
	class (___grailForgetInterned___:in:)."

	^ self ___grailForgetInterned___: aSelector in: object

]

{ #category : 'Grail-Dynamic Rebinding' }
UnboundMethod class >> ___grailForgetInterned___: aSelector in: aClass [
	"Drop the interned ``Cls.<name>'' handles for the Python name aSelector
	spells, of aClass and its subclasses, so the next read mints a handle
	stamped with the current pin generation.

	Called from BoundMethod class >> ___grailPinSelector___:in:, which is
	handed a SMALLTALK selector -- ``m'', ``m:'', ``m:_:'' or ``_m:kw:'' --
	while the intern is keyed by the PYTHON name.  Both spellings reduce to the
	same name, which is what this maps back.

	Eviction only makes the next lookup mint a fresh object; the handles already
	in the program's hands are untouched, and their older stamp is exactly what
	marks them as predating the change.

	A @staticmethod or @classmethod is pinned on the metaclass, and its handles
	are BoundMethod's (___internedFor___:selector:), by the class read through.

	NOT THE HANDLES OF OTHER CLASSES.  The pin is aClass's alone, and a store
	or delete on a class changes no function of its base's: CPython's
	``h = Base.f; Sub.f = 3; del Sub.f; Base.f is h'' holds (#3765)."

	| temps tbl s pyName idx reads changed |
	temps := SessionTemps @env0:current.
	tbl := temps @env0:at: #'GrailUnboundMethodCache' otherwise: nil.
	s := aSelector @env0:asString.
	(s @env0:endsWith: ':kw:')
		ifTrue: [pyName := (s @env0:copyFrom: 2 to: s @env0:size @env0:- 4) @env0:asSymbol]
		ifFalse: [
			idx := s @env0:indexOf: $:.
			pyName := ((idx @env0:= 0)
				ifTrue: [s]
				ifFalse: [s @env0:copyFrom: 1 to: idx @env0:- 1]) @env0:asSymbol].
	changed := [:cls | cls == aClass
		or: [(cls @env0:isKindOf: Behavior) and: [cls @env0:inheritsFrom: aClass]]].
	aClass @env0:isMeta ifTrue: [ | home |
		home := aClass @env0:thisClass.
		(temps @env0:at: #'GrailBoundMethodCache' otherwise: nil) @env0:ifNotNil: [:bound |
			bound @env0:keysAndValuesDo: [:cls :per |
				((per @env0:includesKey: pyName)
					and: [cls == home or: [(cls @env0:isKindOf: Behavior)
						and: [cls @env0:inheritsFrom: home]]])
							ifTrue: [per @env0:removeKey: pyName ifAbsent: [nil]]]]].
	tbl == nil ifFalse: [
		tbl @env0:keysAndValuesDo: [:cls :per |
			((per @env0:includesKey: pyName) and: [changed @env0:value: cls])
				ifTrue: [per @env0:removeKey: pyName ifAbsent: [nil]]]].
	"...and the ones remembered for a read off a built-in type (Behavior >>
	___grailBuiltinTypeRead___:), or ``dict.update'' would answer the dropped
	handle while a subclass's inherited read answers the new one."
	reads := temps @env0:at: #'GrailBuiltinTypeReads' otherwise: nil.
	reads == nil ifFalse: [
		reads @env0:keysAndValuesDo: [:cls :per |
			(per ~~ false and: [changed @env0:value: cls])
				ifTrue: [per @env0:removeKey: pyName ifAbsent: [nil]]]].
	^ self

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> ___slotDescriptorOn___: aClass selector: aSym below: aDefiner [
	"The member descriptor of aSym when a class from aClass up to, but not
	including, aDefiner names it in __slots__; nil otherwise.  aDefiner's own
	slot counts too when its method is one importlib ___mergeSecondaryBases___
	copied from a secondary base.

	CPython takes the first class of the MRO whose dict holds the name, and a
	__slots__ name puts a member descriptor in its class's dict.  So a slot
	below a base's property or method replaces it there, and ``Cls.name''
	answers the descriptor.  That is how an abstract property is often
	implemented -- test_pathlib's ReadableLocalPath has ``__slots__ =
	('info',)'' under _ReadablePath's abstract ``info'' -- and ABCMeta
	decides it by reading ``getattr(cls, 'info')''.  Grail answered the base's
	property, so the class stayed abstract and could not be instantiated
	(#2627).  Instance reads already ask the same question (object >>
	___grailPairEntry___:setter:).

	Up the Smalltalk superclass chain, which is the one a slot is inherited
	along, and only when aDefiner is on it.

	The merged copy is ReadableLocalPath's own shape.  Its other base,
	LexicalPath, has slots of its own, so it is the Smalltalk superclass and
	_ReadablePath's ``info'' is copied onto ReadableLocalPath itself.  A copy
	stands where the MRO has the base it came from, after the class's own
	dict, so the class's own slot is nearer."

	| c |
	(aClass == aDefiner or: [aClass @env0:inheritsFrom: aDefiner]) ifFalse: [^ nil].
	c := aClass.
	[c ~~ nil] @env0:whileTrue: [
		((c @env0:class @env0:includesSelector: #'___pyDeclaredSlotNames___' environmentId: 1)
			and: [c ___pyDeclaredSlotNames___ @env0:anySatisfy: [:n |
				n @env0:asString @env0:= aSym @env0:asString]])
			ifTrue: [
				^ (c ~~ aDefiner or: [aDefiner ___mergedMethodsHold___: aSym])
					ifTrue: [c ___grailMemberDescriptor___: aSym @env0:asString]
					ifFalse: [nil]].
		c == aDefiner ifTrue: [^ nil].
		c := c @env0:superclass].
	^ nil

]

{ #category : 'Grail-Introspection' }
UnboundMethod class >> ___writerOf___: aSelector family: family heldBy: aClass [
	"The class whose method aClass's own env-1 aSelector is: aClass, unless it is
	a copy importlib class >> ___mergeSecondaryBases___:bases:resolved: made of a
	method the superclass chain does not lead to.  That one is the base's:
	``M.f is B.f'' for ``class M(A, B)'' (#3817).

	A copy is filed 'Grail-MI-Inherited'.  Under a dispatcher, which is a session
	method filed as its own kind, it is a name that aClass's own body does not
	define."

	| meta cls mro |
	meta := aClass @env0:isMeta.
	cls := meta ifTrue: [aClass @env0:thisClass] ifFalse: [aClass].
	mro := importlib @env0:___storedMroOf___: cls.
	mro == nil ifTrue: [^ aClass].
	(aClass @env0:categoryOfSelector: aSelector environmentId: 1) == #'Grail-MI-Inherited'
		ifFalse: [
			((aClass @env0:includesSelector:
					('___grailOrig_' @env0:, aSelector @env0:asString) @env0:asSymbol
				environmentId: 1) not
				or: [(importlib @env0:___methodDefiner___:
						(importlib @env0:___pythonNameForSelector___: aSelector) from: cls) == cls])
							ifTrue: [^ aClass]].
	mro @env0:do: [:each | | held |
		(each ~~ cls and: [each @env0:isKindOf: Behavior]) ifTrue: [
			held := meta ifTrue: [each @env0:class] ifFalse: [each].
			(({ aSelector } @env0:, (family == nil ifTrue: [#()] ifFalse: [family]))
				@env0:anySatisfy: [:sel | sel @env0:notNil
					and: [(held @env0:includesSelector: sel environmentId: 1)
					and: [((held @env0:categoryOfSelector: sel environmentId: 1) == #'Grail-MI-Inherited') not
					and: [self ___definesNotDispatches___: sel in: held]]]])
						ifTrue: [^ held]]].
	^ aClass

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> definerOf: aClass family: family selector: aSym [
	"The nearest class up aClass's chain whose own env-1 dictionary holds the
	name in any arity, or aClass when none does -- whatever kind of class
	aClass is.  A dispatcher over an inherited method does not count
	(___definesNotDispatches___:in:), and a copy merged in from a secondary base
	is that base's (___writerOf___:family:heldBy:).  What EQUALITY keys on: ``S.__iter__ == dict.__iter__'' for
	``class S(dict, ...)'' names one method, defined on KeyValueDictionary,
	however each handle was read.  ___forClassRead___:family:selector: uses it
	for Python-defined classes when interning."

	| c |
	c := aClass.
	[c == nil] @env0:whileFalse: [ | md |
		md := c @env0:methodDictForEnv: 1.
		md @env0:notNil ifTrue: [
			((md @env0:includesKey: aSym)
				and: [self ___definesNotDispatches___: aSym in: c])
					ifTrue: [^ self ___writerOf___: aSym family: family heldBy: c].
			family @env0:notNil ifTrue: [
				family @env0:do: [:sel |
					(sel @env0:notNil and: [(md @env0:includesKey: sel)
						and: [self ___definesNotDispatches___: sel in: c]])
							ifTrue: [^ self ___writerOf___: sel family: family heldBy: c]]]].
		c := c @env0:superclass].
	^ aClass

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod class >> definingClass: aClass selector: aSym [
	"``Cls.method'' -- INTERNED per (class, selector), so repeated reads answer
	the same object.

	CPython stores a plain function in the class dictionary and hands back that
	very object, so ``Cls.meth is Cls.meth'' holds and code may compare methods
	with ``is'': functools.total_ordering's test pickles ``Cls.__lt__'' and
	asserts the round-trip is identical, and pickle can only save a callable by
	reference if the name resolves back to the same object.  Minting a fresh
	handle per read broke both.

	Bounded by construction: the key is a CLASS, and there are finitely many,
	all long-lived.  Contrast BoundMethod, which only interns module and class
	receivers -- an instance-bound method must NOT be cached, both because
	CPython's ``obj.meth is obj.meth'' is False and because keying on instances
	would retain every receiver ever asked for a method.

	Session-local (SessionTemps), like every other Grail handle cache: these
	are transient objects and the store must not be committed."

	| tbl per inst |
	tbl := SessionTemps @env0:current
		@env0:at: #'GrailUnboundMethodCache'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new].
	per := tbl @env0:at: aClass ifAbsentPut: [KeyValueDictionary @env0:new].
	inst := per @env0:at: aSym otherwise: nil.
	inst == nil ifFalse: [^ inst].
	inst := self @env0:new.
	inst @env0:_setClass: aClass selector: aSym.
	"A method a PYTHON class merely inherits from a BUILTIN is the builtin's
	own: CPython's ``Sub.count is tuple.count'' holds, because the class
	dictionary lookup finds tuple's descriptor.  Minted per class, the two were
	different handles, and pickle -- which saves ``Sub.count'' by its
	qualified name, tuple.count -- refused it as not the object that name
	resolves to (test_pickle's test_c_methods)."
	(inst ___pyInheritedBuiltinOwner___) @env0:ifNotNil: [:owner |
		inst := self definingClass: owner selector: aSym].
	per @env0:at: aSym put: inst.
	^ inst

]

{ #category : 'Grail-Annotations' }
UnboundMethod >> ___annotationsCacheName___ [
	"See BoundMethod >> ___annotationsCacheName___."

	^ selector @env0:asString

]

{ #category : 'Grail-Annotations' }
UnboundMethod >> ___annotationsCacheOwner___ [
	"The class this method's tables are read from -- see BoundMethod >>
	___annotationsCacheOwner___."

	^ self ___metadataClass___

]

{ #category : 'Grail-Annotations' }
UnboundMethod >> ___annotationsCacheToken___ [
	"This method's interned annotate function, or None -- see BoundMethod >>
	___annotationsCacheToken___."

	| cls |
	cls := self ___metadataClass___.
	cls == nil ifTrue: [^ nil].
	^ self ___internedAnnotateForClass___: cls

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___annotationsForClass___: aClass [
	"The dict computed by the first ___methodAnnotationsTable___ entry named by
	this handle's selector.  The entry is a PEP 649 annotate FUNCTION, called here
	with Format.VALUE.  Mirrors BoundMethod >> ___methodAnnotationsForClass___:name:.

	An EMPTY DICT when there is no entry, not nil: CPython's rule is that a
	function always has an __annotations__."

	| v |
	v := self ___tableEntryFor___: aClass table: #'___methodAnnotationsTable___'.
	v == nil ifTrue: [^ KeyValueDictionary @env0:new].
	^ v @env0:value: { 1 } value: nil

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___appliesTo___: anObject [
	"Is anObject's own type -- not what its __class__ claims -- this
	descriptor's type or a subtype of it, as PyObject_TypeCheck asks?"

	| functions owner |
	functions := builtins @env1:instance.
	"Behavior holds the methods of Python's type, and a C type is no subclass of
	it."
	owner := definingClass == Behavior
		ifTrue: [functions @env1:___pyAttrLoad___: #'type']
		ifFalse: [self __objclass__].
	^ (functions @env1:issubclass: (functions @env1:type: anObject) _: owner)
		___isTruthy___

]

{ #category : 'Grail-Python protocol' }
UnboundMethod >> ___call__: positional kw: kwargs [
	"``C.m.__call__(o, x)'' is ``C.m(o, x)''.

	A function read off a class had no __call__ to read, so ``hasattr(C.m,
	'__call__')'' was False.  mock decides from exactly that whether an autospec
	is callable, and asks it of a classmethod's and a bound method's __func__
	too, so ``patch.object(C, 'm', autospec=True)'' made a mock that refused
	every call: ``'NonCallableMagicMock' object is not callable''."

	^ self ___pyCallValue___: positional kw: kwargs

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___callBoundOn___: aReceiver positional: positional kw: kwargs [
	"``Cls.m(x, ...)'' run as ``x.m(...)'': the method x answers under this
	handle's name, called with the arguments after x."

	^ (aReceiver ___pyAttrLoad___: selector)
		___pyCallValue___: (positional @env0:copyFrom: 2 to: positional @env0:size)
		kw: kwargs

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___callDeferringClassChange___: positional kw: kwargs [
	"UNUSED: nothing defers a class change since ___pyObjectSetClassOf:to:
	makes a refused one from a forked process (#2878).  Kept because a
	-PyEnv method cannot be removed yet (rowan/needs-newer-rowan.txt).

	``Cls.__setattr__(o, '__class__', C)'', called with the class change it
	makes held back until the call returns (Object class >>
	___pyClassChangeOf:deferredDuring:).  Inside, o is self, and GemStone's
	changeClassTo: refuses an object that is self on the stack; here o is an
	argument.  So ``object.__setattr__(o, '__class__', C)'' changes o's class,
	as in CPython, where it stored an attribute named __class__ (#2878)."

	^ object
		___pyClassChangeOf: (positional @env0:at: 1)
		deferredDuring: [self value: positional value: kwargs]

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___callKeywordForm___: aMethod on: obj args: rest kw: kwargs [
	"Run aMethod, a def's keyword form (``_m: ___pos___ kw: ___kw___'', FunctionDefAst
	>> ___varargsForwarderSourceStripSelf___:stem:), on obj for a caller that has
	CHOSEN the class: ``super().m(a, b=b)'', ``Base.m(self, a, b=b)''.

	The form holds no body.  It checks the arguments and sends ``self m: a _: b'',
	which starts over at obj's own class, so from inside an override of the same
	arguments it called the override again, without end; one that takes other
	arguments answered with a TypeError of its own.  So match the keywords to the
	parameters here, which the form declares by name after its two arguments, and
	run the method itself, found where the form is.

	A call that does not fit goes to the form, whose check raises CPython's
	TypeError before it sends anything.  A positional-only parameter is declared
	under another name, so a keyword for one does not fit."

	| names n args name prefix spelling fixed |
	names := aMethod @env0:argsAndTemps.
	n := names @env0:size @env0:- 2.
	(kwargs == nil or: [kwargs @env0:isEmpty])
		ifTrue: [rest @env0:size @env0:= n ifTrue: [args := rest]]
		ifFalse: [
			rest @env0:size @env0:+ kwargs @env0:size @env0:= n ifTrue: [
				args := Array @env0:new: n.
				args @env0:replaceFrom: 1 to: rest @env0:size with: rest startingAt: 1.
				kwargs @env0:keysAndValuesDo: [:key :value | | i |
					i := (key @env0:isKindOf: CharacterCollection)
						ifTrue: [names @env0:indexOf:
							(NameAst @env0:___transportIdentifierFor___: key) @env0:asSymbol]
						ifFalse: [0].
					(args ~~ nil and: [i @env0:> (rest @env0:size @env0:+ 2)])
						ifTrue: [args @env0:at: i @env0:- 2 put: value]
						ifFalse: [args := nil]]]].
	args == nil ifFalse: [
		"A self-send dispatcher's original is kept under a prefix, and a method
		set aside under two, both forms alike."
		name := aMethod @env0:selector @env0:asString.
		prefix := #('___grailOrig____grailOrig_' '___grailOrig_')
			@env0:detect: [:each | name @env0:beginsWith: each] ifNone: [''].
		spelling := prefix @env0:, (name
			@env0:copyFrom: prefix @env0:size @env0:+ 2 to: name @env0:size @env0:- 4).
		1 @env0:to: n do: [:i |
			spelling := spelling @env0:, (i @env0:= 1 ifTrue: [':'] ifFalse: ['_:'])].
		fixed := aMethod @env0:inClass
			@env0:compiledMethodAt: spelling @env0:asSymbol environmentId: 1 otherwise: nil].
	fixed == nil ifTrue: [^ obj @env0:with: rest with: kwargs performMethod: aMethod].
	n @env0:= 0 ifTrue: [^ obj @env0:performMethod: fixed].
	n @env0:= 1 ifTrue: [^ obj @env0:with: (args @env0:at: 1) performMethod: fixed].
	n @env0:= 2 ifTrue: [
		^ obj @env0:with: (args @env0:at: 1) with: (args @env0:at: 2) performMethod: fixed].
	n @env0:= 3 ifTrue: [
		^ obj
			@env0:with: (args @env0:at: 1)
			with: (args @env0:at: 2)
			with: (args @env0:at: 3)
			performMethod: fixed].
	n @env0:= 4 ifTrue: [
		^ obj
			@env0:with: (args @env0:at: 1)
			with: (args @env0:at: 2)
			with: (args @env0:at: 3)
			with: (args @env0:at: 4)
			performMethod: fixed].
	^ self ___performMethod___: fixed on: obj args: args

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___callKeywordsBound___: obj rest: rest kw: kwargs [
	"value:value: found no method to take this call.  With keywords, that is a
	fixed-arity def with no ``_name:kw:'' companion to bind them -- which is
	every @classmethod, since ClassDefAst gives the companion to instance
	methods only.  Bind the keywords to their parameters by name and call
	again with positionals alone, which resolves the fixed form.

	The way in was ``Src.__dict__['three'].__func__(Dst, 1, 2, c=3)'', and the
	way typing.NamedTuple takes it: ``Dst.three(1, 2, c=3)'' for a
	classmethod the namedtuple class holds as an attribute (#1455).  Called
	on its own class the same classmethod already bound by name, through
	BoundMethod >> ___kwBoundArgsFor___:args:kw:; this is the same binding,
	with the same TypeErrors, for the unbound handle.

	The names come from ___methodSignatureTable___, which is bound-shaped --
	``self''/``cls'' left out -- and so lines up with ``rest''.  Anything that
	cannot be bound exactly (no table, a parameter that is not plain
	positional-or-keyword, the wrong total) is refused as
	___signalUnresolvedFor___:kw: says."

	^ self ___callKeywordsBound___: obj rest: rest kw: kwargs ifUnbindable: [
		self @env0:___signalUnresolvedFor___: obj kw: kwargs]

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___callKeywordsBound___: obj rest: rest kw: kwargs ifUnbindable: aBlock [
	"___callKeywordsBound___:rest:kw:, answering aBlock's value when the
	keywords cannot be bound exactly -- see there for what that means."

	| pyClass sig names n args code fname |
	(kwargs ~~ nil and: [kwargs @env0:isEmpty @env0:not]) ifTrue: [
		pyClass := definingClass @env0:isMeta
			ifTrue: [definingClass @env0:thisClass]
			ifFalse: [definingClass].
		sig := self ___signatureSpecForClass___: pyClass.
		n := rest @env0:size @env0:+ kwargs @env0:size.
		(sig ~~ nil and: [sig @env0:size @env0:= n
			and: [sig @env0:allSatisfy: [:p | (p @env0:at: 2) @env0:= 1]]]) ifTrue: [
			names := sig @env0:collect: [:p | (p @env0:at: 1) @env0:asString].
			"CPython names the function by its __qualname__ -- ``Src.three()''."
			code := self ___codeForClass___: pyClass.
			fname := ((code ~~ nil
					and: [(code @env0:dynamicInstVarAt: #'co_qualname') ~~ nil])
				ifTrue: [(code @env0:dynamicInstVarAt: #'co_qualname') @env0:asString]
				ifFalse: [selector @env0:asString]) @env0:, '()'.
			kwargs @env0:keysDo: [:k | | i |
				i := names @env0:indexOf: k @env0:asString.
				i @env0:= 0 ifTrue: [
					^ TypeError ___signal___: fname @env0:, ' got an unexpected keyword argument '''
						@env0:, k @env0:asString @env0:, ''''].
				i @env0:<= rest @env0:size ifTrue: [
					^ TypeError ___signal___: fname @env0:, ' got multiple values for argument '''
						@env0:, k @env0:asString @env0:, '''']].
			args := Array @env0:new: n @env0:+ 1.
			args @env0:at: 1 put: obj.
			1 @env0:to: n do: [:i |
				args @env0:at: i @env0:+ 1 put: (i @env0:<= rest @env0:size
					ifTrue: [rest @env0:at: i]
					ifFalse: [kwargs @env0:at: (names @env0:at: i)])].
			^ self value: args value: nil]].
	^ aBlock value

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___callPacked___: aMethod onForeign: obj rest: rest kw: kwargs [
	"value:value: resolved the packed ``_f:kw:'' form for a first argument
	that is not an instance of the method's class (and is not special: that
	is ___callPacked___:onSpecial:...).  CPython binds the parameter to it
	and runs, so ``C.m('s', a=1)'' answers ['s', 1].

	A keyword COMPANION re-sends the fixed form VIRTUALLY to its receiver, so
	with keywords the string reached its own class with ``m:'' and died there,
	an uncatchable MessageNotUnderstood.  Binding the keywords here instead
	resolves the fixed form, which takes any receiver.  A call the binding
	cannot place exactly, and one with no keywords at all, runs the companion
	as before: what reaches it then is a wrong argument count, and its prologue
	raises CPython's TypeError for that before it re-sends anything
	(``Base.find_class('a', 'b')'' -- missing 'n').  A packed method that holds
	the body runs as it did, but with its defaults found through its own class
	(___run:withDefaultOwner:)."

	(aMethod @env0:argsAndTemps @env0:first) == #'___pos___' ifTrue: [
		(kwargs ~~ nil and: [kwargs @env0:isEmpty @env0:not]) ifTrue: [
			^ self ___callKeywordsBound___: obj rest: rest kw: kwargs
				ifUnbindable: [obj @env0:with: rest with: kwargs performMethod: aMethod]].
		^ obj @env0:with: rest with: kwargs performMethod: aMethod].
	^ self
		___run: [obj @env0:with: rest with: kwargs performMethod: aMethod]
		withDefaultOwner: aMethod @env0:inClass

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___callPacked___: aMethod onSpecial: obj positional: positional kw: kwargs [
	"value:value: resolved the PACKED ``_f: positional kw: kwargs'' form for a
	SPECIAL first argument (SmallInteger, Character, Boolean, nil, SmallDouble),
	which performMethod: cannot take as the receiver of a method compiled for
	the class body.

	Three cases, by what the packed method is:

	  * the def is RECEIVERLESS (``def f(*a)'') -- the first argument is not
	    the receiver at all; ___callReceiverless___ runs it as before.
	  * a keyword COMPANION (FunctionDefAst >> printKwargsForwarderOn:..., the
	    one whose parameters are ``___pos___ kw: ___kw___'') holds no body: it
	    binds the keywords and re-sends the FIXED form virtually, which a
	    substituted special receiver cannot follow.  Bind the keywords here
	    instead and call again with positionals alone -- that resolves the
	    fixed form, which ___methodForSpecialReceiver___ already recompiles.
	  * otherwise the packed method IS the body: a def with a default or a
	    ``*args'' compiles to nothing else.  Recompile it against the
	    receiver's class, exactly as the fixed form is, and run it.

	The third is #1426: a class body calling its own helper with a default,
	``def make(flag, extra=3)'' then ``root = make(False)'' -- pygments'
	BatchLexer, and five lexer modules that import it.  CPython binds
	flag = False and runs; Grail raised ``descriptor 'make' for 'K' objects
	doesn't apply to a 'bool' object''.  A def that is not from a Python class
	body still refuses, as a builtin's descriptor does
	(___methodForSpecialReceiver___ answers nil for it)."

	| special |
	(self ___isReceiverlessFor___: definingClass)
		ifTrue: [^ self ___callReceiverless___: positional kw: kwargs orSignal: obj].
	(aMethod @env0:argsAndTemps @env0:first) == #'___pos___' ifTrue: [
		(kwargs ~~ nil and: [kwargs @env0:isEmpty @env0:not]) ifTrue: [
			^ self ___callKeywordsBound___: obj
				rest: (positional @env0:copyFrom: 2 to: positional @env0:size)
				kw: kwargs
				ifUnbindable: [self ___refuseCompanionCall___: aMethod onSpecial: obj positional: positional kw: kwargs]].
		^ self ___refuseCompanionCall___: aMethod onSpecial: obj positional: positional kw: nil].
	special := self ___methodForSpecialReceiver___: aMethod class: obj @env0:class.
	special == nil ifTrue: [^ self ___signalDescriptorMismatch___: obj].
	"Its defaults are found through the method's own class, not the receiver's
	-- see ___run:withDefaultOwner:."
	^ self
		___run: [obj
			@env0:with: (positional @env0:copyFrom: 2 to: positional @env0:size)
			with: kwargs
			performMethod: special]
		withDefaultOwner: aMethod @env0:inClass

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___callReceiverByKeyword___: kwargs [
	"``Cls.m(self=o, a=1)'', a call with keywords alone of a def in a Python
	class: the plain function, whose first parameter is one like any other
	(#2608).  Its argument is the receiver Grail's compiled method needs, so
	take it out of the keywords and make the call ``Cls.m(o, a=1)'' is.

	Without that keyword, or when the parameter is positional-only, the call
	is an error, reported as CPython does: a keyword no parameter takes first
	(Python/ceval.c, initialize_locals), then the parameters still missing."

	| name spec named positionalOnly rest |
	name := self ___receiverNameForClass___: self ___metadataClass___.
	spec := self __signature_spec__.
	(name == nil or: [(spec @env0:isKindOf: Array) @env0:not])
		ifTrue: [^ self @env0:___signalMissingReceiver___].
	name := name @env0:asString.
	named := [:kinds | (spec @env0:select: [:each | kinds @env0:includes: (each @env0:at: 2)])
		@env0:collect: [:each | (each @env0:at: 1) @env0:asString]].
	positionalOnly := named value: #(0).
	(positionalOnly @env0:isEmpty and: [kwargs @env0:includesKey: name]) ifTrue: [
		rest := kwargs @env1:copy.
		^ self
			value: { rest @env1:pop: name }
			value: (rest @env0:isEmpty ifTrue: [nil] ifFalse: [rest])].
	TypeError @env0:___grailCheckKeywords___: kwargs
		pos: #()
		names: (named value: #(1))
		skip: positionalOnly @env0:size
		accepted: ((spec @env0:anySatisfy: [:each | (each @env0:at: 2) @env0:= 4])
			ifTrue: [nil]
			ifFalse: [named value: #(1 3)])
		posonly: positionalOnly
		name: self __qualname__ @env0:asString.
	^ self @env0:___signalMissingParametersGiven___: kwargs

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___callReceiverless___: positional kw: kwargs orSignal: obj [
	"``Cls.f(*positional, **kwargs)'' as CPython runs it -- the plain function,
	every argument its own -- when the defining class published f as
	RECEIVERLESS: no declared parameter of f is the one Grail strips into the
	Smalltalk receiver (``def f()'', ``def f(*a)'', ``def f(*, x)'').

	value:value: comes here on its two COLD paths only: no positional argument
	at all, and a SPECIAL first argument (``M.f(1)'') that the packed
	``_f:kw:'' form cannot take as a receiver.  Every other call substitutes
	the first argument as the receiver, which for ``def f(*a)'' already gives
	CPython's answer, because the body puts the receiver back at a[0].

	The method is whichever form the class compiled.  ``def f()'' compiles to
	the unary ``f''; anything with a *vararg, a keyword-only parameter or a
	default compiles to the packed ``_f: positional kw: kwargs''.  This used to
	ask for the unary form only, so ``Cls.f()'' on ``def f(*a)'' raised the
	KERNEL's LookupError 2021 from compiledMethodAt:environmentId: -- a
	Smalltalk error no Python handler matches -- and dropped any kwargs.

	The packed form runs against ``UnboundMethod ___noReceiver___'', which a
	receiverless *vararg binding leaves out of the tuple, and is handed the
	positional Array whole, so its own prologue reports a wrong count or an
	unexpected keyword in CPython's words.

	Not receiverless: obj nil is the Python-2 ``unbound method'' refusal
	(``def m(self)'' called with nothing), and otherwise the descriptor
	mismatch value:value: would have raised."

	| method |
	(self ___isReceiverlessFor___: definingClass) ifTrue: [
		method := self
			@env0:_resolveMethodNargs: 0
			kwOk: (kwargs == nil or: [kwargs @env0:isEmpty])
			from: definingClass.
		method == nil ifFalse: [
			"The ORIGINAL when this handle predates a dispatcher or a rebinding,
			as value:value:'s other paths run it (___grailPinnedMethodFor___:
			receiver:).  A decorator that captured ``def h()'' and forwards its
			arguments -- ``f(*a, **k)'' with none -- reaches here; under
			GRAIL_DIRECT_CALLS the class-body store of its wrapper puts a
			dispatcher on ``h'', and running THAT against ___noReceiver___ sent
			the dispatcher's fall-through self-send ``___grailOrig_h'' to the
			receiver, an Array (no_positional_def's decorated row)."
			method := self ___grailPinnedMethodFor___: method receiver: obj.
			(method @env0:selector @env0:asString @env0:endsWith: ':kw:') ifTrue: [
				^ self
					___run: [UnboundMethod @env0:___noReceiver___
						@env0:with: positional with: kwargs performMethod: method]
					withDefaultOwner: method @env0:inClass].
			"Against ___noReceiver___ like the packed form: the def's opening
			___refuseReceiver___:... check takes any other receiver for an
			instance passed as an argument (issue #1434)."
			(kwargs == nil or: [kwargs @env0:isEmpty]) ifTrue: [
				^ UnboundMethod @env0:___noReceiver___ @env0:performMethod: method].
			kwargs @env0:keysDo: [:k |
				^ TypeError ___signal___:
					(definingClass @env1:__name__ @env0:asString @env0:, '.'
						@env0:, selector @env0:asString
						@env0:, '() got an unexpected keyword argument '''
						@env0:, k @env0:asString @env0:, '''')]]].
	obj == nil ifFalse: [^ self ___signalDescriptorMismatch___: obj].
	((kwargs == nil or: [kwargs @env0:isEmpty]) not
		and: [self ___isPythonClass___: self ___pyOwnerClass___])
			ifTrue: [^ self ___callReceiverByKeyword___: kwargs].
	^ self @env0:___signalMissingReceiver___

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___callUnresolved___: obj rest: rest kw: kwargs [
	"value:value: found no method to take this call.

	A BOXED NUMBER first.  ``int.bit_length(MyInt(5))'' resolves from
	AbstractPyInt, the base a Python int subclass is rooted at
	(_resolutionRootFor:), and a boxed base publishes only the part of the
	kernel class's protocol it implements against its ``value'' slot -- so
	bit_length, __add__ and float's is_integer raised AttributeError (#1613).
	Run the call on the number it boxes instead, which is what CPython's int
	and float methods operate on: ``int.__add__(MyInt(3), 1)'' is a plain 4.
	The retry cannot loop: the unboxed number is a kind of the kernel class.

	Otherwise bind keywords to parameters (___callKeywordsBound___:rest:kw:)."

	(self @env0:_boxedNumberRootFor: obj) @env0:ifNotNil: [:boxed |
		^ self value: ({ obj @env0:value } @env0:, rest) value: kwargs].
	^ self ___callKeywordsBound___: obj rest: rest kw: kwargs

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod >> ___canonicalBuiltinFor___: aClass [
	"The class the builtins module binds for aClass's Python type, when that
	is a different Smalltalk class.  Several kernel classes stand for one
	Python type -- a ``class N(str)'' is a Unicode32 subclass, while ``str''
	itself is Unicode7 -- and ``N.count is str.count'' holds in CPython, so the
	handle must be minted for the class ``str'' names."

	| bt canon |
	bt := [aClass ___pythonBuiltinTypeName___]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	bt @env0:isNil ifTrue: [^ aClass].
	canon := [((Python @env0:at: #builtins) @env0:___instance___)
			@env1:___pyAttrLoad___: bt @env0:asSymbol]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	"Not an inheritance test: Unicode32 and Unicode7 are siblings, not one
	below the other, yet both are str."
	(canon @env0:isKindOf: Behavior) ifTrue: [^ canon].
	^ aClass

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___classCellClosureFor___: aClass [
	"__closure__ for a method whose code lists no free variable: the class cell
	alone when the method asked for one, else None.  The code table is built
	once a session and stamps ('__class__') on such a method, so this is the
	path for a method no table describes."

	| owner cell |
	owner := self ___classCellOwnerFor___: aClass.
	owner == nil ifTrue: [^ ExecBlock @env0:___pyNone___].
	cell := [owner @env1:___dynamicClassAttr___: #'___grailClassCell___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	cell == nil ifTrue: [^ ExecBlock @env0:___pyNone___].
	^ tuple @env0:with: cell

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___classCellFor___: aClass [
	"The class cell this method closes over -- the object the metaclass was
	handed as ``__classcell__'' -- or a new empty cell when there is none to
	find, so __closure__ keeps one entry per co_freevars name."

	| owner cell |
	owner := self ___classCellOwnerFor___: aClass.
	owner == nil ifFalse: [
		cell := [owner @env1:___dynamicClassAttr___: #'___grailClassCell___']
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	^ cell ifNil: [PyCell @env0:reader: nil]

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___classCellOwnerFor___: aClass [
	"The class whose body gave THIS method a closure over the class cell, or nil.

	Per method, not per class: CPython closes a method over the cell only when
	that method asked for ``__class__'' (by name or through a zero-arg
	``super()''), so two methods of one class legitimately disagree.  The class
	that defines the method is also the one that owns the cell, and the only one
	asked: an override that does not read ``__class__'' has no closure, though
	the base method it replaces has one."

	| definer names |
	definer := importlib @env0:___methodDefiner___: selector from: aClass.
	definer == nil ifTrue: [^ nil].
	names := importlib @env0:___ownMethodTable___: #'___methodClassCellNames___' of: definer.
	^ (names ~~ nil and: [names @env0:includes: selector @env0:asSymbol])
		ifTrue: [definer]
		ifFalse: [nil]

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___codeForClass___: aClass [
	"This handle's selector in ___methodCodeTable___, or nil."

	^ self ___tableEntryFor___: aClass table: #'___methodCodeTable___'

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___codeTableClassFor___: aClass [
	"The class whose BODY the def is in, or nil.  It need not be the implementing
	class: ``class Purpose(_A, Enum)'' over a namedtuple ``_A'' gets __repr__
	onto Purpose itself, while its code is still _A's.  __qualname__ asks it
	whether that body's methods are named after their type
	(___namedByType___:)."

	^ importlib @env0:___methodDefiner___: selector from: aClass

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___docForClass___: aClass [
	"This handle's selector in ___methodDocTable___, or nil.  A builtin type's
	method -- ``str.split'' -- is in no such table, and has CPython's docstring
	in a generated one instead (Object >> ___builtinMethodDocstringFor:)."

	aClass == nil ifTrue: [^ nil].
	^ (self ___tableEntryFor___: aClass table: #'___methodDocTable___')
		ifNil: [aClass ___builtinMethodDocstringFor: selector @env0:asString]

]

{ #category : 'Grail-Error Messages' }
UnboundMethod >> ___doesNotApplyMessageFor: anObject [
	"descr_check's words (Objects/descrobject.c:80-90), naming anObject's type
	by its tp_name: 'type' for a class, whose Smalltalk class has no __name__."

	^ 'descriptor ''' @env0:, selector @env0:asString
		@env0:, ''' for ''' @env0:, self @env0:___descriptorTypeName___
		@env0:, ''' objects doesn''t apply to a '''
		@env0:, anObject ___pyTypeNameForError___ @env0:asString @env0:, ''' object'

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___findImplementorOf___: aSym family: family in: aClass [
	"The NEAREST class in aClass's chain defining aSym or any of its arity
	variants, in env 1; nil when none does.

	One walk, every spelling asked at each class.  It used to look for the
	unary spelling up the WHOLE chain first, and object defines a unary
	__init__ -- so for ``def __init__(self, x)'', compiled as the varargs
	``___init__:kw:'', every class's own __init__ reported object as its
	owner: ``A.__init__.__qualname__'' read 'object.__init__', and
	typing.no_type_check, which checks that qualname, skipped every
	constructor (test_typing test_respect_no_type_check)."

	| c |
	c := aClass.
	[c @env0:notNil] @env0:whileTrue: [
		(c @env0:includesSelector: aSym environmentId: 1) ifTrue: [^ c].
		family @env0:do: [:s |
			(s @env0:notNil and: [c @env0:includesSelector: s environmentId: 1])
				ifTrue: [^ c]].
		c := c @env0:superclass].
	^ nil

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod >> ___firstBuiltinAbove___: aClass upTo: found [
	"The first class above the Python classes at the bottom of aClass's chain
	that Python can name -- has a module -- on the way to found (found itself
	when none does).  The FIRST, so that a str subclass's inherited methods
	belong to str (Unicode7) and not to a kernel class further up that also
	happens to answer a module."

	| c |
	c := aClass.
	[c @env0:notNil and: [c @env0:~~ found]] @env0:whileTrue: [
		((self ___isPythonClass___: c) @env0:not
			and: [(self ___pyModuleStringOf___: c) @env0:notNil]) ifTrue: [
				^ self ___canonicalBuiltinFor___: c].
		c := c @env0:superclass].
	^ found

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___freeVariableCell___: aName of: aClass [
	"A cell over aName, a variable of the function enclosing aClass's body,
	read and written through the class's closure cell exactly as a method of
	aClass reads and writes it (___classCell___:of:, ___classCellSetter___:of:).
	An unbound binding reads as an empty cell: ___classCell___:of: raises
	NameError for it, and PyCell takes NameError for emptiness.

	The class statement stores a setter for every such variable, read or
	written (#2919), so ``cell_contents = x'' writes the binding.  A class
	compiled before that has a setter only for a name some method writes
	(``nonlocal v; v = ...''); for the others the cell is READ-ONLY, and the
	write answers PyCell's AttributeError rather than the NameError a setter
	lookup raises."

	| readSym setter |
	aClass == nil ifTrue: [^ PyCell @env0:reader: nil].
	readSym := ('___cell_' @env0:, aName @env0:, '___') @env0:asSymbol.
	setter := aClass ___grailOwnClassCell___:
		('___cellSetter_' @env0:, aName @env0:, '___') @env0:asSymbol of: aClass.
	^ PyCell
		@env0:reader: [aClass @env1:___classCell___: readSym of: aClass]
		setter: (setter == nil ifFalse: [[:v | setter @env0:value: v]])

]

{ #category : 'Grail-Descriptor' }
UnboundMethod >> ___grailDeclaredDescriptorClass___ [
	"The class of the descriptor this getter's def was declared as: the
	builtin property for ``@property'', DynamicClassAttribute for
	``@enum.property'' and ``@DynamicClassAttribute''.  Grail aliases those
	two, as types.py says."

	^ (definingClass ___grailDeclaresBuiltinProperty___: selector)
		ifTrue: [PropertyDescriptor]
		ifFalse: [DynamicClassAttribute]

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___grailDeletedOriginalNargs: nargs kwOk: kwOk [
	"The original of this handle's method when a ``del'' removed it and nothing
	else answers the name -- or nil.  ___grailPinnedMethodFor___:receiver:
	redirects a method that still RESOLVES, inherited from a base; with no base
	defining it there was nothing to redirect, so ``f = D.m; del D.m; f(x)''
	raised ``type object 'D' has no method 'm'''.  strawberry keeps each
	@strawberry.field resolver so, then deletes the class attribute, and its
	root query calls the resolver with None.

	Only a handle minted before the pin: one minted after the ``del'' names a
	method the class no longer has, as CPython's would."

	| m sel pinnedAt holder |
	m := self @env0:_resolveMethodNargs: nargs kwOk: kwOk
		from: definingClass prefix: '___grailOrig____grailOrig_'.
	m == nil ifTrue: [^ nil].
	"The shadow's selector names the original -- unless the shadow SHARES the
	original method, whose selector is the original's already (an IR method
	with no builder, importlib ___copyIRMethod___:..., P2.3b)."
	sel := m @env0:selector @env0:asString.
	((sel @env0:size @env0:> 13) and: [(sel @env0:copyFrom: 1 to: 13) @env0:= '___grailOrig_'])
		ifTrue: [sel := sel @env0:copyFrom: 14 to: sel @env0:size].
	sel := sel @env0:asSymbol.
	"The pin is recorded against the class that HOLDS the shadow, which for a
	shadow shared from the definer is not the method's inClass (P2.3b): the
	first class up from definingClass whose own dictionary has it."
	holder := BoundMethod ___grailShadowHolder___:
			('___grailOrig_' @env0:, sel @env0:asString) @env0:asSymbol
		from: definingClass.
	pinnedAt := BoundMethod ___grailPinnedAt___: sel in: (holder == nil ifTrue: [m @env0:inClass] ifFalse: [holder]).
	pinnedAt == nil ifTrue: [^ nil].
	(pinGeneration ~~ nil and: [pinGeneration @env0:>= pinnedAt
		and: [pinGeneration @env0:<= BoundMethod @env1:___grailPinGeneration___]])
			ifTrue: [^ nil].
	^ m

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___grailPinnedMethodFor___: aMethod receiver: obj [
	"The compiled method this handle should actually run -- aMethod, or the
	``___grailOrig_'' shadow when this handle was captured before the method was
	rebound or deleted.

	``captured = D.m'' then ``D.m = other'' must leave ``captured'' running D's
	original, the way CPython's captured plain function does.  Grail's
	UnboundMethod holds a definingClass and a SELECTOR and re-resolves, so
	anything that changes what the selector resolves to -- a self-send
	dispatcher installed over it, a ``del'' that removed it -- changed what the
	capture ran.  BoundMethod solved this with a pinned shadow and a generation
	stamp (PR #835); this is the same mechanism on the unbound handle, and
	``del D.m'' was a gap that fix left open.

	THE GENERATION IS WHAT MAKES IT SAFE.  After ``del D.m'', a FRESH ``D.m''
	must find the inherited method, and it names the very selector the capture
	does.  Only a handle minted before the pin redirects.  Interning would
	defeat that on its own -- there is one handle per (class, selector) -- so
	___grailPinSelector___: evicts the intern, and the handle minted afterwards
	carries the later stamp.

	Costs one class-variable read when nothing has ever been pinned, which for
	almost every program is forever."

	| pinnedAt shadow owner |
	"``object.__eq__(a, b)'' or ``object.__repr__(x)'' called explicitly runs
	object's default, not the virtual entry's dispatch to a setattr-installed
	method -- see object >> ___grailObjectDefaultFor___:."
	aMethod @env0:inClass == Object ifTrue: [ | default |
		default := self ___grailObjectDefaultFor___: aMethod.
		default == aMethod ifFalse: [^ default]].
	(BoundMethod ___grailPinnedAt___: aMethod @env0:selector) == nil ifTrue: [^ aMethod].
	shadow := ('___grailOrig_' @env0:, aMethod @env0:selector @env0:asString)
		@env0:asSymbol.
	"Resolved from the same root the method itself came from, so a shadow on an
	unrelated class carrying the same selector cannot be picked up -- and the
	stamp is compared with THAT class's pin, not the selector's latest on any
	class (see BoundMethod >> ___pinnedSelectorFor___:receiver:)."
	owner := BoundMethod ___grailShadowHolder___: shadow
		from: (self @env0:_resolutionRootFor: obj).
	owner == nil ifTrue: [^ aMethod].
	pinnedAt := BoundMethod ___grailPinnedAt___: aMethod @env0:selector in: owner.
	pinnedAt == nil ifTrue: [^ aMethod].
	"A stamp above this session's current generation was made by another
	session (BoundMethod class >> ___grailSessionPinHolder___): it predates
	every pin here as far as this session can know, so it redirects.

	A HANDLE MINTED AFTER THE PIN still runs the original when aMethod is a
	self-send dispatcher, which sits on the same class as its shadow (a
	``del'' leaves none: it sets the method aside).  A
	store on an instance changes later lookups on that instance, never what
	``A.f(obj)'' runs (#1226) -- see BoundMethod >>
	___pinnedSelectorFor___:receiver:, which makes the same call."
	(pinGeneration ~~ nil and: [pinGeneration @env0:>= pinnedAt
		and: [pinGeneration @env0:<= BoundMethod @env1:___grailPinGeneration___]])
			ifTrue: [ | home |
				home := aMethod @env0:inClass.
				"The dispatcher's class holds the shadow in its own dictionary;
				the shadow's inClass may be the definer (P2.3b)."
				(home ~~ nil and: [home @env0:includesSelector: shadow environmentId: 1])
					ifFalse: [^ aMethod].
				^ home @env0:compiledMethodAt: shadow environmentId: 1].
	^ owner
		@env0:compiledMethodAt:
			(BoundMethod ___grailOriginalAt___: shadow in: owner before: pinGeneration)
		environmentId: 1

]

{ #category : 'Grail-Descriptor' }
UnboundMethod >> ___grailPropertyOrSelf___ [
	"The property a declarative @property compiled to, when this handle is its
	getter; else the receiver.

	fget is the receiver, or the def behind it where that has a default (class
	side, ___packedPropertyGetterBehind___:in:); fset the ``___propSetter_name'' method when there is
	one (``name:'' is then a generated setter that stores through it, and for a
	read-only property one that only raises); fdel the ``___propDeleter_name''
	method when there is one.  A property made from an inherited one,
	``@Base.p.getter def p(self)'', compiles no ``name:'' (ClassDefAst >>
	___startsAnAccessorChain___:) and keeps the accessors of the base that it does
	not define.  Cached per (class, name) for the session, so
	``C.foo is C.foo'' as in CPython, and rebuilt when the getter is recompiled.

	A DynamicClassAttribute for a def declared with @enum.property or
	@DynamicClassAttribute, which compile to the same accessor pair: that is
	what CPython's class __dict__ holds for them, and it is no ``property''
	(___grailDeclaredDescriptorClass___).

	A getter importlib ___mergeSecondaryBases___ copied is the property of the
	base it came from: ``R.p is Q.p'' for ``class R(P, Q)''."

	| owner getter delSel cache per entry fget fset fdel prop holders |
	owner := definingClass.
	(owner @env0:isKindOf: Behavior) ifFalse: [^ self].
	owner @env0:isMeta ifTrue: [^ self].
	(owner @env0:categoryOfSelector: selector environmentId: 1) == #'Grail-MI-Inherited' ifTrue: [
		| origin handle |
		origin := (importlib @env0:___mroOf___: owner) @env0:detect: [:each |
			(each @env0:isKindOf: Behavior)
				and: [(each @env0:includesSelector: selector environmentId: 1)
				and: [(each @env0:categoryOfSelector: selector environmentId: 1)
					~~ #'Grail-MI-Inherited']]] ifNone: [^ self].
		handle := UnboundMethod definingClass: origin selector: selector.
		prop := handle ___grailPropertyOrSelf___.
		^ prop == handle ifTrue: [self] ifFalse: [prop]].
	(owner @env0:class @env0:includesSelector: #'___grailOwnPropertyNames___'
		environmentId: 1) ifFalse: [^ self].
	((owner @env1:___grailOwnPropertyNames___) @env0:includes: selector @env0:asSymbol)
		ifFalse: [^ self].
	getter := owner @env0:compiledMethodAt: selector environmentId: 1 otherwise: nil.
	getter == nil ifTrue: [^ self].
	cache := SessionTemps @env0:current
		@env0:at: #'GrailClassReadProperties'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new].
	per := cache @env0:at: owner ifAbsentPut: [IdentityKeyValueDictionary @env0:new].
	entry := per @env0:at: selector otherwise: nil.
	(entry ~~ nil and: [(entry @env0:at: 1) == getter]) ifTrue: [^ entry @env0:at: 2].
	"The classes whose accessors are the property's: owner alone, or its
	superclasses too."
	holders := (owner @env0:includesSelector: (selector @env0:asString @env0:, ':') @env0:asSymbol environmentId: 1)
		ifTrue: [{ owner }]
		ifFalse: [{ owner } @env0:, owner @env0:allSuperClasses].
	fset := nil.
	holders @env0:do: [:each |
		fset == nil ifTrue: [fset := UnboundMethod @env0:___propertySetterOf___: each name: selector]].
	fset == nil ifTrue: [fset := None].
	delSel := ('___propDeleter_' @env0:, selector @env0:asString) @env0:asSymbol.
	fdel := holders @env0:detect: [:each | each @env0:includesSelector: delSel environmentId: 1] ifNone: [nil].
	fdel := fdel == nil
		ifTrue: [None]
		ifFalse: [UnboundMethod definingClass: fdel selector: delSel].
	fget := UnboundMethod @env0:___packedPropertyGetterBehind___: getter in: owner.
	fget := fget == nil
		ifTrue: [self]
		ifFalse: [UnboundMethod definingClass: owner selector: fget].
	prop := self ___grailDeclaredDescriptorClass___ __new__: fget _: fset _: fdel.
	per @env0:at: selector put: (Array @env0:with: getter with: prop).
	^ prop

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___grailRebindDefaults___: value kw: isKw [
	"A method's defaults written in a shape its compiled prologue cannot carry:
	rebind its calls in this session, on the class that defines it (Behavior
	>> ___grailRebind___:code:receiverOffset:value:kw:initial:, #1714).  The
	caller still stores the value as an attribute, which is what the read
	answers.  False when the method cannot be rebound."

	| owner code |
	owner := self ___grailReboundOwner___.
	owner == nil ifTrue: [^ false].
	code := [self __code__] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	^ owner ___grailRebind___: self ___grailVarargsSelector___ code: code receiverOffset: 1
		value: value kw: isKw
		initial: [{ self __defaults__ . self __kwdefaults__ }]

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___grailReboundOwner___ [
	"The class that DEFINES this method's ``_name:kw:'' -- where a rebind goes,
	so that ``Sub.m'' for an inherited m rebinds the base's function, which in
	CPython is the same function object.  nil for a class-side method (a
	@classmethod or @staticmethod, whose defining class is a metaclass), which
	is not rebound."

	definingClass == nil ifTrue: [^ nil].
	definingClass @env0:isMeta ifTrue: [^ nil].
	^ definingClass @env0:whichClassIncludesSelector: self ___grailVarargsSelector___
		environmentId: 1

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___grailVarargsSelector___ [
	"``_name:kw:'', the entry point every call that could need a default
	reaches."

	^ ('_' @env0:, selector @env0:asString @env0:, ':kw:') @env0:asSymbol

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___hackcheck___: aClass [
	"Refuse aClass as the receiver of object's __setattr__, as object class's
	own helper does (Object class >> ___grailHackcheckSetattr___:).  Any other
	method of object takes a class: ``object.__repr__(int)'' is CPython's too.

	CPython's hackcheck guards __delattr__ as well, but it cannot be checked
	here yet: type has no __delattr__ of its own in Grail, so
	``type.__delattr__'' reads as this same handle, and
	``type.__delattr__(C, name)'' is how a metaclass deletes from a class
	(test_class testSetattrWrapperNameIntern).  It waits for type's own slot
	wrappers (#3169)."

	(selector @env0:asString @env0:= '__setattr__') ifFalse: [^ self].
	Object ___grailHackcheckSetattr___: aClass

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___internedAnnotateForClass___: cls [
	"The annotate function of this method on cls, interned for the session per
	(class, name) -- __annotate__ says why -- or None when nothing is annotated.
	Shares BoundMethod's memo, so ``C.m'' and ``C().m'' answer one object."

	| store perClass fn |
	store := SessionTemps @env0:current
		@env0:at: #'GrailMethodAnnotateCache'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new].
	perClass := store @env0:at: cls ifAbsentPut: [KeyValueDictionary @env0:new].
	fn := perClass @env0:at: selector @env0:asString otherwise: nil.
	fn == nil ifFalse: [^ fn].
	fn := self ___rawAnnotateForClass___: cls.
	"None for a def with no annotations, as CPython's function.__annotate__
	answers -- and what functools.update_wrapper and reprlib.recursive_repr
	copy onto a wrapper, which test_reprlib's test_assigned_attributes then
	compares by identity.  None is a singleton, so it needs no memo entry."
	fn == nil ifTrue: [^ None].
	perClass @env0:at: selector @env0:asString put: fn.
	^ fn

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___isBuiltinDictMethod___ [
	"Is this a method of dict itself -- not one a subclass of dict defines, nor
	one dict inherits from object?"

	^ definingClass == dict or: [definingClass == KeyValueDictionary]

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___isBuiltinStrMethod___ [
	"Is this a method of str itself -- a built-in str class's, not one a
	Python subclass of str defines?"

	^ (definingClass @env0:isBehavior and: [definingClass @env0:isSubclassOf: CharacterCollection])
		and: [(self ___isPythonClass___: definingClass) not]

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___isIntMethodBoolInherits___ [
	"Is this one of int's own methods that bool inherits -- not one of the
	names bool's dict holds itself (Boolean class >>
	___grailPythonDictNames___)?"

	(definingClass == Integer
		or: [definingClass == SmallInteger or: [definingClass == LargeInteger]])
			ifFalse: [^ false].
	^ (Boolean ___grailPythonDictNames___ @env0:includes:
		(selector @env0:asString @env0:copyUpTo: $:)) @env0:not

]

{ #category : 'Grail-Python Names' }
UnboundMethod >> ___isNativeOwner___: aClass [
	"Is aClass -- or, for a Smalltalk metaclass with no Python module, the class
	it belongs to -- one of Grail's stand-ins for a BUILT-IN type: Behavior,
	which holds what CPython keeps in type's dict, a class the builtins module
	names, or a kernel class with no Python name at all (CharacterCollection
	behind str)?  Not a Python class, and not a Smalltalk class standing in for
	a class of another module: EnumType's methods are enum's, written in Python
	in CPython, and datetime's are its own."

	| cls module |
	cls := aClass.
	cls == Behavior ifTrue: [^ true].
	(self ___isPythonClass___: cls) ifTrue: [^ false].
	module := self ___pyModuleStringOf___: cls.
	(module @env0:isNil and: [cls @env0:isMeta]) ifTrue: [
		cls := cls @env0:thisClass.
		(self ___isPythonClass___: cls) ifTrue: [^ false].
		module := self ___pyModuleStringOf___: cls].
	^ module @env0:isNil or: [module @env0:= 'builtins']

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod >> ___isPythonClass___: aClass [
	"Defined by a Python class statement (ClassDefAst's stamp), as opposed to a
	Smalltalk class standing in for a builtin."

	^ (aClass @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
		environmentId: 1) @env0:notNil

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___isReceiverlessFor___: aClass [
	"Did aClass publish this handle's selector as callable with no receiver?

	Read off the class-side ``___receiverlessMethods___'' the class emits, which
	lists only the zero-parameter defs that cannot be reading a captured
	receiver.  Absent table (a @staticmethod-only class, or one compiled before
	the table existed) answers false, so the behaviour degrades to the refusal
	that was there before rather than to a guess.

	Asked of the class that defines the method, so a subclass that inherits it
	inherits its callability with it, and an override that does take ``self'' does
	not."

	| definer names |
	definer := importlib @env0:___methodDefiner___: selector from: aClass.
	definer == nil ifTrue: [^ false].
	names := importlib @env0:___ownMethodTable___: #'___receiverlessMethods___' of: definer.
	^ names ~~ nil and: [names @env0:includes: selector @env0:asSymbol]

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___lacksAnnotations___ [
	"A built-in type's method read off the type -- ``object.__init__'',
	``str.join'' -- is a wrapper or method descriptor, which has neither
	__annotate__ nor __annotations__ in CPython; only a function does.  The
	split is the one type() reports (__class__, ___isBuiltinTypeMethod___).

	test_dataclasses test_slots_true_init_false checks that
	``@dataclass(slots=True, init=False)'' leaves ``F.__init__'' --
	object.__init__ -- without one."

	^ self @env0:___isBuiltinTypeMethod___

]

{ #category : 'Grail-Attribute Access' }
UnboundMethod >> ___lacksDict___ [
	"Has CPython's object for this callable no __dict__?  True of a built-in
	type's method read off the type, a descriptor, and of its __new__, a
	built-in function; a Python class's method is a function and has one
	(BoundMethod >> ___lacksDict___, #3623)."

	^ self @env0:___isBuiltinTypeMethod___

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___lookupChainFrom___: aClass [
	"The classes a search for this handle's class-side metadata visits, nearest
	first: see importlib >> ___methodLookupChainFor___:, which this delegates
	to."

	^ importlib @env0:___methodLookupChainFor___: aClass

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___memoizedAttr___: aKey compute: aBlock [
	"The value of a function attribute CPython fixes when the def runs --
	__name__, __qualname__, __type_params__ -- computed once per (class,
	selector) and then answered as the SAME object every time.

	Identity is the point.  functools.update_wrapper and reprlib's
	recursive_repr copy these onto a wrapper, and the test for that is
	``getattr(wrapper, name) is getattr(wrapped, name)'' (test_reprlib's
	test_assigned_attributes).  Each was rebuilt on every read -- a fresh
	string, a fresh empty tuple -- so the copy was equal and never identical.
	Keyed by the defining class and memoized per session, as __annotate__
	already is, because a handle itself is not guaranteed to be the same
	object on the next ``Cls.m''."

	| store perClass key v |
	definingClass == nil ifTrue: [^ aBlock value].
	store := SessionTemps @env0:current
		@env0:at: #'GrailMethodAttrCache'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new].
	perClass := store @env0:at: definingClass ifAbsentPut: [KeyValueDictionary @env0:new].
	key := aKey @env0:, ':' @env0:, selector @env0:asString.
	v := perClass @env0:at: key otherwise: nil.
	v == nil ifFalse: [^ v].
	v := aBlock value.
	perClass @env0:at: key put: v.
	^ v

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___metadataClass___ [
	"The class whose class-side metadata tables describe this handle.

	For a @classmethod / @staticmethod, definingClass is the METACLASS -- that is
	where Grail compiles a class-side method -- but ClassDefAst compiles
	___methodDocTable___ / ___methodAnnotationsTable___ / ___methodSignatureTable___
	onto the CLASS.  Walking up from the metaclass therefore finds nothing, which
	is why a class-side handle reported __doc__ None and __annotations__ {} while
	the identical instance-side handle reported both.

	Surfaced through ``@classmethod_friendly_decorator'' in test_functools'
	test_double_wrapped_methods: it does ``functools.wraps(func.__func__)'', and
	__func__ of a class-side handle is exactly one of these."

	^ (definingClass @env0:notNil and: [definingClass @env0:isMeta])
		ifTrue: [definingClass @env0:thisClass]
		ifFalse: [definingClass]

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___methodForSpecialReceiver___: aMethod class: aClass [
	"``aMethod'' in a form ``performMethod:'' will run with a SPECIAL receiver
	(SmallInteger, Character, Boolean, nil, SmallDouble), or nil when refusing is
	the right answer.

	Primitive 2027 rejects a special receiver for a method compiled against a
	non-special class, and its error text says exactly what to do about it:
	``Self is not a ram oop, METHOD NEEDS RECOMPILE''.  Compiling the SAME SOURCE
	against the receiver's own class produces a method the primitive accepts.
	Measured directly: a method compiled in an ordinary class dies with 2156 on
	``3 performMethod:'' the moment its body sends anything to self (``self * 10''
	survives -- arithmetic on a special is a special-send bytecode -- while
	``self class'' does not), and the same source compiled against SmallInteger
	runs.  So this is a recompile and not a workaround for one.

	``_compileMethod:symbolList:environmentId:'' ANSWERS the method without
	installing it -- verified with ``includesSelector:'' -- so SmallInteger's
	method dictionary is untouched and no other receiver's dispatch changes.
	That matters on a shared stone: installing, even transiently, would publish
	one class body's helper to every session sharing the class.

	GATED ON ``___pyDefinedClass___'', the marker ClassDefAst emits into every
	class it compiles and into nothing else, asked of the class that IMPLEMENTS
	the resolved selector.  CPython has two answers here and the marker is which:
	a method of a builtin type is a descriptor that type-checks, so
	``bytes.hex(1)'' raises TypeError; a ``def'' in a Python class body is a
	plain function that checks nothing, so ``_C.f(2)'' just binds x = 2.

	An IR-built method is not recompiled at all: its IR is generated again for
	the receiver's class (importlib ___irMethodFor___:on:).  One with no
	builder to generate from raises a TypeError naming its module and why
	(importlib ___irCopyRefused___:site:onto:): it keeps no Smalltalk text to
	compile since P2.3b, and a method compiled for its own class cannot run
	with a special receiver at all.

	Cached per (method, receiver class) in SessionTemps.  The GsNMethod object
	itself is the key, so an ``install.sh'' -- which replaces the method object --
	invalidates the entry by construction, with no generation check to get wrong.
	A nil COMPILE result is cached (a property of the source, and retrying it
	every call would be a compile per call); a nil SOURCE read is not, because
	that read faults transiently under concurrent shard workers -- the same
	distinction, and the same retry, as BaseException class >>
	___isGeneratedPythonMethod___:."

	| cache per home src compiled |
	home := [aMethod @env0:inClass]
		@env0:on: Error do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: nil].
	home == nil ifTrue: [^ nil].
	(home @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
		environmentId: 1) == nil ifTrue: [^ nil].
	cache := SessionTemps @env0:current
		@env0:at: #'GrailSpecialReceiverMethods' otherwise: nil.
	cache == nil ifTrue: [
		cache := IdentityKeyValueDictionary @env0:new.
		SessionTemps @env0:current
			@env0:at: #'GrailSpecialReceiverMethods' put: cache].
	per := cache @env0:at: aMethod
		ifAbsent: [
			| fresh |
			fresh := IdentityKeyValueDictionary @env0:new.
			cache @env0:at: aMethod put: fresh.
			fresh].
	(per @env0:includesKey: aClass) ifTrue: [^ per @env0:at: aClass].
	"An IR-built method is GENERATED for aClass from its IR builder (P2.2) --
	the same tree with aClass as its inClass, which is all the primitive asks
	of it -- under aMethod's own selector (a ``___grailOrig_'' shadow's too),
	and, like the compile below, installed nowhere.  A class statement in
	the def needs no helper on aClass: the method performs its helper
	generated for aClass (P2.3a).  nil -- no builder -- raises: an IR method
	keeps no text twin to compile instead (P2.3b), and is not cached, so a
	later call after a re-import can succeed."
	([BaseException @env0:___isIRPythonMethod___: aMethod]
		@env0:on: Error do: [:ex | ex @env0:return: false]) ifTrue: [
			compiled := [(Python @env0:at: #importlib)
					@env0:___irMethodFor___: aMethod on: aClass as: aMethod @env0:selector]
				@env0:on: Error do: [:ex |
					(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
					ex @env0:return: nil].
			compiled == nil ifTrue: [
				^ (Python @env0:at: #importlib)
					@env0:___irCopyRefused___: aMethod site: 'special' onto: aClass].
			(Python @env0:at: #importlib) @env0:___irCensusCopy___: 'special' route: 'regen'
				source: nil of: aMethod.
			per @env0:at: aClass put: compiled.
			self ___recordHome___: home ofRecompile: compiled.
			^ compiled].
	src := self ___methodSourceOrNil___: aMethod.
	(Python @env0:at: #importlib) @env0:___irCensusCopy___: 'special'
		route: (src == nil ifTrue: ['none'] ifFalse: ['text'])
		source: src of: aMethod.
	src == nil ifTrue: [^ nil].
	"CompileWarning is RESUMED, not ignored.  It is a Notification, so an
	``on: Error'' handler does not see it and its default action terminated the
	process: ``./grail'' printed nothing and exited 0 on the very test this was
	written for.  Generated Python bodies raise it routinely -- ``block temp
	___curPos___ shadows method temp'' -- and Class >> ___compileMethod:category:
	resumes it for the same reason on the ordinary compile path."
	compiled := [[aClass @env0:_compileMethod: src
		symbolList: (aClass ___grailRuntimeCompileDictionaries___:
			((Python @env0:at: #importlib) @env0:___copyScopeFor___: aMethod in: home))
		environmentId: 1]
		@env0:on: CompileWarning do: [:wx | wx @env0:resume]]
		@env0:on: Error do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: nil].
	"A compile FAILURE answers the error report rather than raising, so the
	result is class-checked instead of trusted."
	(compiled @env0:isKindOf: GsNMethod) ifFalse: [compiled := nil].
	per @env0:at: aClass put: compiled.
	compiled == nil ifFalse: [self ___recordHome___: home ofRecompile: compiled].
	^ compiled

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___methodSourceOrNil___: aMethod [
	"``aMethod sourceString'', or nil.  Retried once: the source string is read
	from the repository and a page read can fault under four concurrent shard
	workers, which is a property of the moment rather than of the method -- see
	BaseException class >> ___isGeneratedPythonMethod___: for the sightings that
	established that.  A double failure answers nil, which costs the caller a
	wrong TypeError rather than an uncatchable Smalltalk error."

	| s |
	"An IR-built method's sourceString is its Python, which no Smalltalk
	compile can take, and since P2.3b no text twin is kept for it: nil.
	(___methodForSpecialReceiver___:class: generates such a method from its
	IR and never asks; this guard keeps the Python out of the compiler.)"
	([BaseException @env0:___isIRPythonMethod___: aMethod] @env0:on: Error do: [:ex | ex @env0:return: false])
		ifTrue: [^ nil].
	s := [aMethod @env0:sourceString]
		@env0:on: Error do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: nil].
	s == nil ifTrue: [
		s := [aMethod @env0:sourceString]
			@env0:on: Error do: [:ex |
				(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
				ex @env0:return: nil]].
	(s @env0:isKindOf: CharacterCollection) ifFalse: [^ nil].
	s @env0:isEmpty ifTrue: [^ nil].
	^ s

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___namedByType___: aClass [
	"Has aClass -- the class that implements this method -- said its methods
	are named after its CURRENT __qualname__, as a stand-in for one of
	CPython's built-in types does (grail >> _methods_named_by_type:)?  Asked
	of the class's OWN holder, so a subclass's defs are not affected, and of
	the class rather than its metaclass for a @classmethod."

	| cls holder |
	(aClass @env0:isKindOf: Behavior) ifFalse: [^ false].
	cls := aClass @env0:isMeta ifTrue: [aClass @env0:thisClass] ifFalse: [aClass].
	(cls ___respondsTo___: #___dynInstVars___) ifFalse: [^ false].
	holder := [cls @env0:perform: #___dynInstVars___ env: 1]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	holder == nil ifTrue: [^ false].
	^ (holder @env0:dynamicInstVarAt: #'___methodsNamedByType___') == true

]

{ #category : 'Grail-Python Names' }
UnboundMethod >> ___nearestImplementor___ [
	"The nearest class in definingClass's own chain that defines the selector,
	in any spelling, or nil."

	^ self ___nearestImplementorOf___: selector
		family: (self ___selectorFamilyFor___: selector string: selector @env0:asString)
		in: definingClass

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod >> ___nearestImplementorOf___: aSym family: family in: aClass [
	"The NEAREST class in aClass's chain that defines aSym in ANY spelling.

	Not ___findImplementorOf___:family:in:, which asks the whole chain for the
	unary spelling before trying any other: a Python ``def __init__(self, x)''
	compiles as ``__init__:'', while object defines a unary ``__init__'', so
	that search walked past every Python __init__ to object's -- and a caller
	here that took its answer as the owner handed ``Reader.__init__'' out as
	``object.__init__''."

	| c |
	c := aClass.
	[c @env0:notNil] @env0:whileTrue: [
		((c @env0:compiledMethodAt: aSym environmentId: 1 otherwise: nil) @env0:notNil
			and: [UnboundMethod ___definesNotDispatches___: aSym in: c])
				ifTrue: [^ c].
		family @env0:do: [:sel |
			((c @env0:compiledMethodAt: sel environmentId: 1 otherwise: nil) @env0:notNil
				and: [UnboundMethod ___definesNotDispatches___: sel in: c])
					ifTrue: [^ c]].
		c := c @env0:superclass].
	^ nil

]

{ #category : 'Grail-Comparison' }
UnboundMethod >> ___ownerClass___ [
	"The class up definingClass's chain that defines this method in any arity
	-- what equality and hashing key on."

	^ self ___pythonDefinerFor___: (UnboundMethod
		definerOf: definingClass
		family: (importlib @env0:___pythonNameFamilyOf___: selector)
		selector: selector)

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___performMethod___: aMethod on: obj args: args [
	"Run aMethod with obj as receiver and five or more arguments -- the arity
	the kernel has no ``with:...performMethod:'' primitive for.

	A plain ``perform:'' is only the same thing when obj's own lookup reaches
	aMethod.  When it does not, the send went somewhere else entirely:

	  * a METHOD MOVED ONTO ANOTHER CLASS -- typing.NamedTuple setattr()s the
	    class body's methods onto the class collections.namedtuple built, so
	    ``Dst.five(1, 2, 3, 4, 5)'' sent ``five:_:_:_:_:'' to a class that never
	    compiled it.  A class receiver died with an uncatchable
	    MessageNotUnderstood (#1455); an instance receiver went round object's
	    held-attribute fallback, back here, until RecursionError.
	  * an OVERRIDE -- ``Base.m5(sub, ...)'' from inside Sub's m5 ran Sub's m5
	    again.
	  * a DISPATCHER on aMethod's own class, which is what answers the name of a
	    decorated def there: it calls the wrapper, and the wrapper was calling the
	    def, so ``@wrapped def m5(self, a, b, c, d, e)'' never returned.

	So the method is installed, once per session, under a selector private to
	this compiled method (its oop is in the name) and sent under that: a
	virtual send, but to a name only aMethod answers to.  On the class that
	owns it the method object is shared as is; onto an unrelated class it is
	recompiled from source, or generated from its IR, the self-send
	dispatcher's own route (importlib >> ___copySessionMethod___:from:to:prefix:).
	Session methods are transient and private to this session.  If the
	install fails the old send is kept, so nothing that worked before can
	stop working -- except the copier's TypeError for an IR method it cannot
	generate for the unrelated class (P2.3b), which names the module and the
	cause: the old send there is the uncatchable MessageNotUnderstood or the
	recursion above.  It is a Python exception, not an Error, so the handler
	below lets it through."

	| sel home target direct |
	sel := aMethod @env0:selector.
	home := aMethod @env0:inClass.
	((obj @env0:class @env0:whichClassIncludesSelector: sel environmentId: 1) == home
		and: [(home @env0:compiledMethodAt: sel environmentId: 1 otherwise: nil) == aMethod])
			ifTrue: [^ obj @env0:perform: sel env: 1 withArguments: args].
	direct := ('___grailDirect' @env0:, aMethod @env0:asOop @env0:printString @env0:, '_'
		@env0:, sel @env0:asString) @env0:asSymbol.
	target := (obj @env0:isKindOf: home) ifTrue: [home] ifFalse: [obj @env0:class].
	(target @env0:includesSelector: direct environmentId: 1) ifFalse: [
		[(obj @env0:isKindOf: home)
			ifTrue: [home ___installSessionMethod: aMethod as: direct]
			ifFalse: [(Python @env0:at: #importlib)
				@env0:___copySessionMethod___: sel
				from: home
				to: target
				prefix: '___grailDirect' @env0:, aMethod @env0:asOop @env0:printString @env0:, '_']]
			@env0:on: Error do: [:ex | ex @env0:return: nil]].
	(target @env0:includesSelector: direct environmentId: 1)
		ifFalse: [^ obj @env0:perform: sel env: 1 withArguments: args].
	^ obj @env0:perform: direct env: 1 withArguments: args

]

{ #category : 'Grail-Callable' }
UnboundMethod >> ___pyCallValue___: positional kw: kwargs [
	"Forward the Python ``f(args, **kw)'' call to this handle's own
	``value:value:'', which takes the receiver as the first positional.
	Overrides Object >> ___pyCallValue___:kw:, whose default is to raise
	``'UnboundMethod' object is not callable'' -- which is what an unbound
	handle reached through any ___pyCallValue___ call site used to do,
	despite implementing value:value: perfectly well.  Mirrors BoundMethod.

	Reached whenever ``Cls.m'' is called other than as a direct attribute
	call: ``f = Cls.m; f(inst, x)'', and -- the case that surfaced it -- a
	MethodBinding forwarding an instance read of a class attribute that a
	decorator had set to one of these."

	^ self value: positional value: kwargs

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___pyImplementingClass___ [
	"The class in definingClass's chain that defines the selector, or
	definingClass when none does.

	Searched on definingClass ITSELF and, when that is a class, on its metaclass
	too: a Python @classmethod / @staticmethod and the enum metaclass methods
	live on the class side, and a plain def on the instance side, while the
	UnboundMethod records only the name."

	| family found |
	definingClass @env0:isNil ifTrue: [^ nil].
	(definingClass @env0:isKindOf: Behavior) @env0:ifFalse: [^ definingClass].
	family := self ___selectorFamilyFor___: selector
		string: selector @env0:asString.
	"NEAREST definer, in any spelling -- see ___nearestImplementorOf___:.  The
	whole-chain unary search it replaces named object as the owner of every
	Python ``__init__(self, x)'', which compiles as ``__init__:''."
	found := self ___nearestImplementorOf___: selector family: family in: definingClass.
	found @env0:isNil ifTrue: [
		found := self ___nearestImplementorOf___: selector family: family
			in: definingClass @env0:class].
	^ found @env0:isNil
		ifTrue: [definingClass]
		ifFalse: [self ___pythonDefinerFor___: found]

]

{ #category : 'Grail-Instance Creation' }
UnboundMethod >> ___pyInheritedBuiltinOwner___ [
	"The builtin class this handle's method really belongs to, when definingClass
	is a PYTHON class that inherits it unchanged from that builtin; nil
	otherwise.

	Left alone: a method some Python class defines (the ordinary case), a
	class-side one (a classmethod is bound to the class it is read from, so
	``Sub.fromkeys'' is not ``dict.fromkeys'' in CPython either), and __new__,
	whose builtin spellings take the value where the Python-subclass one takes
	the class -- see UnboundMethod >> value:value:."

	| found owner |
	selector @env0:== #'__new__' ifTrue: [^ nil].
	(definingClass @env0:isKindOf: Behavior) ifFalse: [^ nil].
	definingClass @env0:isMeta ifTrue: [^ nil].
	(self ___isPythonClass___: definingClass) ifFalse: [^ nil].
	found := self ___nearestImplementorOf___: selector
		family: (self ___selectorFamilyFor___: selector string: selector @env0:asString)
		in: definingClass.
	(found @env0:isNil or: [self ___isPythonClass___: found]) ifTrue: [^ nil].
	owner := self ___firstBuiltinAbove___: definingClass upTo: found.
	(owner @env0:== definingClass or: [self ___isPythonClass___: owner]) ifTrue: [^ nil].
	^ owner

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___pyModuleStringOf___: aClass [
	"aClass's Python __module__ when it is a real STRING, else nil.

	Only a string counts.  A class that carries no __module__ does not
	necessarily raise for it -- the read can fall through to ___pyAttrLoad___'s
	method-wrap fallback and hand back a callable around an accessor -- and that
	is not a module name by any reading."

	| v |
	v := [aClass @env1:___pyAttrLoad___: #'__module__']
		@env0:on: AbstractException
		do: [:ex |
			BaseException @env0:___passStackOverflow___: ex.
			ex @env0:return: nil].
	^ (v @env0:isKindOf: CharacterCollection) ifTrue: [v] ifFalse: [nil]

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___pyNamedBuiltinBelow___: found [
	"The class Python names as the owner of a method implemented on the unnamed
	kernel class found: of the classes from definingClass up to (not including)
	found, the one NEAREST found that has a Python module and is not a Python
	class.  Nearest, so that ``Subclass.count'' on a list subclass reports list,
	as CPython does, rather than the subclass it was reached through.  found
	itself when no such class is on the way."

	| c best |
	(definingClass @env0:isKindOf: Behavior) ifFalse: [^ found].
	best := found.
	c := definingClass.
	[c @env0:notNil and: [c @env0:~~ found]] @env0:whileTrue: [
		((self ___pyModuleStringOf___: c) @env0:notNil
			and: [(c @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
				environmentId: 1) @env0:isNil])
					ifTrue: [best := c].
		c := c @env0:superclass].
	^ best

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___pyOwnerClass___ [
	"The class Python would name as this method's owner: the one that actually
	IMPLEMENTS the selector, not the one the method was reached through.

	definingClass is the RECEIVER of the attribute read.  ``Color.__contains__''
	on an enum records ``Color class'', although the method lives on
	``Enum class'' several steps up -- so ``Cls.m.__qualname__'' named the
	subclass rather than the definer.  That is not a cosmetic difference:
	pydoc's docroutine prints a `` from X'' provenance note whenever
	``imfunc.__qualname__'' disagrees with
	``homecls.__qualname__ + '.' + realname'', and inspect.classify_class_attrs
	independently gets the home class RIGHT (EnumType).  So the two disagreed
	and every inherited method was annotated `` from <module>.Color'', which
	CPython does not print because there the two agree.

	Both sides of the chain are searched, unary form first and then the seven
	arity variants, because a Python name maps to whichever spelling the
	definition took -- ``__contains__'' lives as ``__contains__:''.

	A Smalltalk METACLASS is kept when it can answer for itself and unwrapped to
	``thisClass'' when it cannot.  ``Enum class'' is a real Python object here:
	it answers __name__ and __qualname__ 'EnumType' and __module__ 'enum', which
	is exactly what CPython reports for the owner of these methods.  A generated
	``Color class'' answers none of that -- its name is the two-word ``Color
	class'' and its __module__ read falls through to a method-wrap fallback -- so
	for that one the class it belongs to is the better answer.  The test is
	whether it answers a STRING __module__, the same question __module__ below
	has to ask anyway, so the two cannot disagree about who the owner is."

	| found |
	found := self ___pyImplementingClass___.
	"A KERNEL implementation class that Python has no name for --
	CharacterCollection behind str, Set behind set -- is not the owner Python
	would report.  CPython's method descriptor belongs to the builtin type, so
	``str.index'' is 'str.index' in module builtins; here it read
	'CharacterCollection.index' in a module named 'CharacterCollection', and
	pickle, which saves such a method by its qualified name, looked for that
	module (test_pickle's test_c_methods).
	Asked with isMeta, and BEFORE the branch below: ``isKindOf: Metaclass3''
	answers true for an ordinary class as well as for a metaclass, so that
	branch also catches every nameless kernel class and hands it back
	unchanged."
	((found @env0:isKindOf: Behavior)
		and: [found @env0:isMeta @env0:not
		and: [(self ___pyModuleStringOf___: found) @env0:isNil]])
			ifTrue: [^ self ___pyNamedBuiltinBelow___: found].
	((found @env0:isKindOf: Metaclass3)
		and: [(self ___pyModuleStringOf___: found) @env0:isNil])
			ifTrue: [^ found @env0:thisClass].
	^ found

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___pythonDefinerFor___: found [
	"The class whose method Python says this is, given the class up
	definingClass's chain that implements it.

	They differ for bytearray, which inherits most of its methods from
	ByteArray, Python's bytes.  CPython's bytearray is no subclass of bytes and
	defines each of those itself, so ``bytearray.decode'' is ``<method 'decode'
	of 'bytearray' objects>'' and is not equal to bytes.decode, where Grail
	named bytes as its owner (#3544).  The same goes for what ByteArray
	inherits in turn from a kernel collection class, such as __lt__; only
	object's methods are shared in CPython too."

	(definingClass == bytearray or: [
		(definingClass @env0:isKindOf: Behavior)
			and: [definingClass @env0:inheritsFrom: bytearray]]) ifFalse: [^ found].
	found == Object ifTrue: [^ found].
	^ (found == ByteArray or: [ByteArray @env0:inheritsFrom: found])
		ifTrue: [bytearray]
		ifFalse: [found]

]

{ #category : 'Grail-Reflection' }
UnboundMethod >> ___pyTypeNameForError___ [
	"type(self).__name__ for ``'X' object has no attribute ...'' and the other
	messages that name a type: a built-in type's method is its descriptor type,
	``'method_descriptor' object has no attribute 'x''', where Object's version
	read the name of this class, 'function'."

	^ (self __class__ @env1:__name__) @env0:asString

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___rawAnnotateForClass___: aClass [
	"The annotate FUNCTION itself, where ___annotationsForClass___: answers the
	dict it computes."

	^ self ___tableEntryFor___: aClass table: #'___methodAnnotationsTable___'

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___rawDefaults___ [
	"``{ posValues . kwPairs }'' for this function, or nil when it has none.  The
	values are stored on the class whose body defines it."

	| found |
	found := importlib @env0:___methodTable___: #'___methodDefaultKeysTable___'
		entryFor: selector from: self ___metadataClass___.
	found == nil ifTrue: [^ nil].
	^ ExecBlock @env0:___pyDefaultsFromKeys___: (found @env0:at: 2) on: (found @env0:at: 1)

]

{ #category : 'Grail-Descriptor' }
UnboundMethod >> ___readOffClass___: aClass [
	"What reading this function off aClass answers: the function itself, as
	``function.__get__(None, cls)'' does.  A descriptor ___grailPropertyOrSelf___
	answers for a declarative def answers its own (AbstractPropertyDescriptor
	>> ___readOffClass___:)."

	^ self

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___receiverNameForClass___: aClass [
	"This handle's entry in ___methodReceiverTable___ -- the receiver parameter
	name ClassDefAst dropped from the signature spec, or nil for a @staticmethod
	(and for any class compiled before the table existed)."

	^ self ___tableEntryFor___: aClass table: #'___methodReceiverTable___'

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___recordHome___: aClass ofRecompile: aMethod [
	"Remember that aMethod, a recompile against a special receiver's class, is
	aClass's method: its own inClass is that special class, where no closure
	cell of aClass's body is stored (Object >> ___grailDefiningClassOf___:).
	Session-local, as the recompile cache beside it is."

	(SessionTemps @env0:current
		@env0:at: #'GrailSpecialReceiverHomes'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new])
			@env0:at: aMethod put: aClass

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___refuseCompanionCall___: aMethod onSpecial: obj positional: positional kw: kwargs [
	"Raise the error of a call that reached aMethod, a keyword companion, with
	arguments that do not fit the def, for a SPECIAL first argument.

	The companion's own prologue checks them and raises CPython's TypeError --
	``C.n() takes 1 positional argument but 2 were given'' for ``C.n(1, 2)''
	(#2650), or the keyword no parameter takes -- before it sends anything to
	the receiver, so it can run with this one.  The fixed form takes every
	call that fits, and never comes here."

	| special |
	special := self ___methodForSpecialReceiver___: aMethod class: obj @env0:class.
	special == nil ifFalse: [
		obj @env0:with: (positional @env0:copyFrom: 2 to: positional @env0:size)
			with: kwargs
			performMethod: special].
	^ self ___signalDescriptorMismatch___: obj

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___refusesForeignInstance___: anObject [
	"Does this method of a BUILT-IN type refuse anObject as its self, as
	CPython's descriptor checks refuse it (Objects/descrobject.c:80-90,
	descr_check; :556-562, wrapperdescr_call)?  Asked only for an instance of
	a Python class that does not derive from the type: that case ran the
	type's own method on an object it knew nothing about, which died inside it
	on a MessageNotUnderstood no Python code could catch -- ``list.sort(thing)''
	(test_descr test_specialized_method_calls_check_types, test_proxy_call).
	A special receiver has its own path below, and an instance of a subclass
	of the type is one of its own."

	"object's __setattr__ refuses a CLASS, as CPython's hackcheck does:
	``f = object.__setattr__; f(C, 'x', 1)'' raises ``can't apply this
	__setattr__ to type object''.  The direct call ``object.__setattr__(C,
	'x', 1)'' is object class's helper, which always checked; this is the same
	slot read off a class first (#3169)."
	definingClass == Object ifTrue: [
		(anObject @env0:isKindOf: Behavior) ifTrue: [self ___hackcheck___: anObject]].
	"A bytearray is a kind of ByteArray in Smalltalk, so it passed as one of
	bytes' own and ran bytes' method: ``bytes.decode(bytearray(b'a'))''
	answered 'a'.  Python's bytearray is no bytes -- issubclass says so too
	(builtins >> issubclass:_:) -- and bytes' methods refuse it as CPython's
	descriptors do (#3490).  One identity test for every other receiver."
	(anObject @env0:isKindOf: definingClass) ifTrue: [
		^ definingClass == ByteArray
			and: [(anObject @env0:isKindOf: bytearray)
			and: [self @env0:___isBuiltinTypeMethod___]]].
	(anObject @env0:isKindOf: PythonInstance)
		ifTrue: [^ self @env0:___isBuiltinTypeMethod___].
	"A CLASS is refused the same way, unless it is an instance of the type in
	Python's sense: ``type.mro(C)'', or a metaclass's method on its class.  A
	class is neither an instance of list nor a Python instance, so
	``list.append(C, 1)'' got past both checks above and ran list's method on
	the class, which died on its first instance-only send with a
	MessageNotUnderstood no Python code could catch (#3292).  Not for a
	dunder whose first argument IS a class (___isAboutItsClass___):
	``staticmethod.__new__(cls, f)'' is how a subclass's construction reaches
	its base's (abc's abstractstaticmethod), and ``set[int]'' runs set's
	__class_getitem__ on set."
	(anObject @env0:isKindOf: Behavior) ifTrue: [
		^ self @env0:___isBuiltinTypeMethod___
			and: [self @env0:___isAboutItsClass___ not
				and: [(self ___appliesTo___: anObject) not]]].
	"bytearray's methods refuse a bytes.  A bytes is no Python instance, so
	``bytearray.decode(b'a')'' got past the checks above, ran the method
	bytearray inherits from ByteArray and answered 'a' (#3544)."
	(definingClass == bytearray and: [anObject @env0:isKindOf: ByteArray])
		ifTrue: [^ self @env0:___isBuiltinTypeMethod___].
	"A SLOT WRAPPER of a built-in type checks any receiver, not only a Python
	instance's: ``str.__eq__(1, 1)'' is ``descriptor '__eq__' requires a 'str'
	object but received a 'int''', and so is ``__eq__ = str.__eq__'' in an int
	subclass (test_descr's test_wrong_class_slot_wrapper) -- where Grail answered
	the int's own comparison.  Python's isinstance decides, not the Smalltalk
	class: a bool is an int and every string class is a str."
	^ self ___refusesForeignSlotReceiver___: anObject

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___refusesForeignSlotReceiver___: anObject [
	"___refusesForeignInstance___: for a receiver that is no Python instance: a
	built-in slot wrapper refuses it unless isinstance(anObject, the type).

	So does a built-in type's method that is no slot wrapper: ``str.upper(b'x')''
	is ``descriptor 'upper' for 'str' objects doesn't apply to a 'bytes'
	object''.  It ran on the object instead, and ``float.hex('x')'' ended the
	process on a MessageNotUnderstood."

	| typ found |
	"Every string class is a str, and a wide string is not of the class that
	defines str's methods.  Asked first, since the rest takes 100 us."
	((anObject @env0:isKindOf: CharacterCollection)
		and: [definingClass @env0:isSubclassOf: CharacterCollection]) ifTrue: [^ false].
	"A Python class's own def is a function and checks nothing.  Told without
	reading the class's __module__, which a metaclass's __getattribute__ sees."
	(self ___isPythonClass___: definingClass) ifTrue: [
		found := self ___nearestImplementorOf___: selector
			family: (self ___selectorFamilyFor___: selector string: selector @env0:asString)
			in: definingClass.
		(found @env0:isNil or: [self ___isPythonClass___: found]) ifTrue: [^ false]].
	(self @env0:___isBuiltinTypeMethod___) ifFalse: [^ false].
	(self @env0:___isSlotWrapper___) ifFalse: [
		^ self @env0:___isAboutItsClass___ not
			and: [(self ___appliesTo___: anObject) not]].
	typ := (builtins @env0:___instance___) @env1:___pyAttrLoad___:
		self @env0:___descriptorTypeName___ @env0:asSymbol.
	(typ @env0:isKindOf: Behavior) ifFalse: [^ false].
	^ ((builtins @env0:___instance___) @env1:isinstance: anObject _: typ) @env0:not

]

{ #category : 'Grail-Error Messages' }
UnboundMethod >> ___requiresMessageFor: anObject [
	"wrapperdescr_call's words (Objects/descrobject.c:556-562), naming
	anObject's type by its tp_name, as ___doesNotApplyMessageFor: does."

	^ 'descriptor ''' @env0:, selector @env0:asString
		@env0:, ''' requires a ''' @env0:, self @env0:___descriptorTypeName___
		@env0:, ''' object but received a '''
		@env0:, anObject ___pyTypeNameForError___ @env0:asString @env0:, ''''

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___run: aBlock withDefaultOwner: aClass [
	"Run aBlock -- a class-body method performed on a receiver that is NOT an
	instance of its class -- with aClass as the place its parameter defaults
	are looked up.

	A class-body default is evaluated once, in the class body, and kept on the
	DEFINING class; the method finds it by walking up from its receiver
	(module >> ___classDefaultOwnedBy:at:).  With a receiver from elsewhere --
	``C.h('a')'', ``C.make(False)'', a receiverless def's ___noReceiver___ --
	the walk missed and the method fell back to evaluating the default
	expression inline, at call time and in the method's own scope.  That gave a
	FRESH mutable default per call where CPython shares one (``def h(x,
	y=[])'': CPython ['a'], ['a', 'b']; Grail ['a'], ['b']), and a NameError
	for a default naming a class-body variable: pygments'
	``def _make_begin_state(compound, _core_token=_core_token, ...)'', which
	BatchLexer's body calls with False (#1426).

	Object >> ___grailClassDefault___: consults aClass only when the walk from
	the receiver misses.  A default's key carries its defining class's name, so
	the fallback can find nothing but that class's own default; when it does not
	match, the inline expression runs as before.  Saved and restored, since such
	a call can make another."

	| st saved |
	st := SessionTemps @env0:current.
	saved := st @env0:at: #'GrailDefaultOwner' otherwise: nil.
	st @env0:at: #'GrailDefaultOwner' put: aClass.
	^ aBlock @env0:ensure: [st @env0:at: #'GrailDefaultOwner' put: saved]

]

{ #category : 'Grail-Comparison' }
UnboundMethod >> ___sharesOwner___: owner with: other [
	"Whether this method and other, both implemented by the class owner, are one
	method to Python too.

	Not when owner is a kernel class Python has no name for and the two were
	read through different built-ins: list and tuple inherit __lt__ from one
	such class, and ``list.__lt__ == tuple.__lt__'' was True (#3555).
	CPython's types each define their own, and object's are the ones they share.
	The built-in is the one ___pyOwnerClass___ names.  One class inheriting
	from the other is answered first, since naming a class is slow.

	__reduce_ex__ is object's in CPython, whatever class has it here."

	| theirs |
	(owner == Object or: [selector == #'__reduce_ex__']) ifTrue: [^ true].
	theirs := other @env0:definingClass.
	((definingClass @env0:isKindOf: Behavior) and: [theirs @env0:isKindOf: Behavior])
		ifFalse: [^ true].
	((definingClass @env0:inheritsFrom: theirs)
		or: [theirs @env0:inheritsFrom: definingClass]) ifTrue: [^ true].
	((owner @env0:isKindOf: Behavior) and: [owner @env0:isMeta @env0:not])
		ifFalse: [^ true].
	(self ___pyModuleStringOf___: owner) @env0:isNil ifFalse: [^ true].
	^ (self ___pyNamedBuiltinBelow___: owner)
		== (other ___pyNamedBuiltinBelow___: owner)

]

{ #category : 'Grail-Calling' }
UnboundMethod >> ___signalDescriptorMismatch___: obj [
	"CPython's refusal of a receiver of another type: a method descriptor's
	(descr_check) or a slot wrapper's (wrapperdescr_call).

	Its own method so that value:value: -- whose frame width decides how deep a
	recursion through an unbound call can go -- carries neither the string
	building nor a temp to hold the decision that reaches it."

	^ TypeError ___signal___: (self @env0:___isSlotWrapper___
		ifTrue: [self ___requiresMessageFor: obj]
		ifFalse: [self ___doesNotApplyMessageFor: obj])

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___signatureSpecForClass___: aClass [
	"This handle's selector in ___methodSignatureTable___, or nil."

	^ self ___tableEntryFor___: aClass table: #'___methodSignatureTable___'

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___tableEntryFor___: aClass table: aTableSelector [
	"What the class-side table aTableSelector records for this method as aClass
	has it, or nil (importlib >> ___methodTable___:entryFor:from:)."

	^ (importlib @env0:___methodTable___: aTableSelector entryFor: selector from: aClass)
		ifNotNil: [:found | found @env0:at: 2]

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> ___writeDefaultsThrough___: name value: value [
	"``Cls.m.__defaults__ = t'' / ``Cls.m.__kwdefaults__ = d'', written into
	the class-body default store the method's calls bind from -- the
	method-side twin of BoundMethod >> ___writeDefaultsThrough___:value:,
	which says why (#1228).  The keys come from the defining class's
	___methodDefaultKeysTable___, the same entry __defaults__ reads through.
	False for any other name, a method with no stored defaults (a
	@staticmethod's are inline), or a shape the store cannot carry."

	| sym isKw cls entry |
	sym := name @env0:asSymbol.
	isKw := sym == #'__kwdefaults__'.
	(isKw or: [sym == #'__defaults__']) ifFalse: [^ false].
	cls := self ___metadataClass___.
	cls == nil ifTrue: [^ false].
	"Once REBOUND, every later write goes to the rebound record -- see
	BoundMethod >> ___writeDefaultsThrough___:value:."
	(self ___grailReboundOwner___ ~~ nil and: [(self ___grailReboundOwner___
			___grailReboundRecordAt___: self ___grailVarargsSelector___) ~~ nil]) ifTrue: [
		self ___grailRebindDefaults___: value kw: isKw.
		^ false].
	"The store of the class that DEFINES the method: CPython has one function
	however it is reached, and an override without defaults has no entry, where
	its base's used to be found and overwritten."
	entry := importlib @env0:___methodTable___: #'___methodDefaultKeysTable___'
		entryFor: selector from: cls.
	(entry == nil or: [(module @env0:___writeDefaults: value entry: (entry @env0:at: 2) kw: isKw
		into: [:key :v |
			module @env0:___storeClassDefaultOwnedBy: (entry @env0:at: 1) at: key put: v]) @env0:not])
			ifTrue: [
				self ___grailRebindDefaults___: value kw: isKw.
				^ false].
	attrDict @env0:isNil ifFalse: [
		(attrDict @env1:__contains__: name @env0:asString) ifTrue: [
			attrDict @env1:__delitem__: name @env0:asString]].
	[self @env0:removeDynamicInstVar: sym]
		@env0:on: Error do: [:ex | ex @env0:return: nil].
	^ true

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __annotate__ [
	"PEP 649: the deferred annotations computation, which
	functools.update_wrapper COPIES (``__annotate__'' is in
	WRAPPER_ASSIGNMENTS; ``__annotations__'' is not).  Mirrors BoundMethod's,
	including the memoization -- check_wrapper asserts the wrapper and the
	wrapped share the very same object -- and None when nothing is annotated."

	| cls |
	self ___lacksAnnotations___ ifTrue: [
		^ AttributeError ___signal___: '''' @env0:, self ___pyTypeNameForError___
			@env0:, ''' object has no attribute ''__annotate__'''].
	cls := self ___metadataClass___.
	cls == nil ifTrue: [
		AttributeError ___signal___: 'method has no attribute ''__annotate__'''].
	^ self ___internedAnnotateForClass___: cls

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __annotations__ [
	"``Cls.m.__annotations__'' -- the parameter/return annotation dict (PEP 563
	source strings), read from the class-side table ClassDefAst compiles for a
	class with annotated methods.  Walks the superclass chain, so an inherited
	method reports the annotations from where it was defined.  Empty dict when
	there are none, matching CPython's ``a function always has one''.

	Needed by singledispatch's annotation form: ``@t.register'' with no
	argument infers the dispatch type from the first parameter's annotation,
	and for a class-body method the implementation reaches it as exactly one
	of these unbound handles.  Without this the read raised AttributeError,
	the inference reported ``no type annotation found'', and the registration
	was lost."

	"An ASSIGNED __annotate__ answers for the function: typing's _make_nmtuple
	writes ``nm_tpl.__new__.__annotate__ = annotate'', and get_type_hints of a
	NamedTuple's __new__ then read the (empty) compiled table instead
	(test_typing test_get_type_hints_classes)."
	^ BoundMethod @env0:___annotationsOf___: self
		ifNotAssigned: [
			self ___lacksAnnotations___ ifTrue: [
				^ AttributeError ___signal___: '''' @env0:, self ___pyTypeNameForError___
					@env0:, ''' object has no attribute ''__annotations__'''].
			"The same dict on every read this session (#2922)."
			BoundMethod @env0:___sessionAnnotationsOf___: self
				compute: [self ___annotationsForClass___: self ___metadataClass___]]

]

{ #category : 'Grail-Attribute Access' }
UnboundMethod >> __builtins__ [
	"``Cls.m.__builtins__'' -- the builtins namespace this method resolves its
	free names against.

	The unbound twin of BoundMethod >> __builtins__, and needed separately for
	the same reason __globals__ above it is: ``Cls.m'' answers an UnboundMethod
	and ``Cls().m'' a BoundMethod, and they are unrelated classes, so an
	attribute added to one is simply absent from the other.  This one was found
	by its own fixture -- tests/python/function_builtins_attr.py checks all three
	callable flavours separately for exactly that reason, and read AttributeError
	here while the other two passed.

	Read out of __globals__, as CPython does, so a module that binds its own
	``__builtins__'' is reported for the methods defined in it; the real builtins
	namespace when the globals cannot be identified or hold no such key.  Never
	an AttributeError -- see the BoundMethod twin."

	| view found |
	view := [self __globals__] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	view isNil ifFalse: [
		found := [view @env0:at: #'__builtins__' otherwise: nil]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		found isNil ifFalse: [^ found]].
	^ (Python @env0:at: #'PyModuleDict') @env0:___forModuleNamed___: 'builtins'

]

{ #category : 'Grail-Reflection' }
UnboundMethod >> __class__ [
	"``type(str.upper)'' (object >> ___pyMetaclass___ asks this): a built-in
	type's method read off the type is a METHOD DESCRIPTOR, or for a slot a
	SLOT WRAPPER -- types.MethodDescriptorType and types.WrapperDescriptorType,
	named 'method_descriptor' and 'wrapper_descriptor' (___isBuiltinTypeMethod___)
	-- and a Python class's is a function, types.FunctionType.  One with no code
	object is neither, and this class reports it, as 'function', as it always
	has.
	``__new__'' is the exception CPython makes: a built-in function.

	All of them used to answer 'function', so ``isinstance(str.join,
	types.MethodDescriptorType)'' was False (test_types
	test_method_descriptor_types, test_slot_wrapper_types)."

	| kind |
	self @env0:___isBuiltinTypeMethod___ ifFalse: [
		(self ___codeForClass___: self ___metadataClass___) == nil ifTrue: [^ self @env0:class].
		^ (BoundMethod ___callableTypeNamed___: 'function') ifNil: [self @env0:class]].
	kind := selector == #'__new__'
		ifTrue: ['builtin_function_or_method']
		ifFalse: [self @env0:___isSlotWrapper___
			ifTrue: ['wrapper_descriptor']
			ifFalse: ['method_descriptor']].
	^ (BoundMethod ___callableTypeNamed___: kind) ifNil: [self @env0:class]

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __closure__ [
	"``Cls.method.__closure__'' -- the tuple of cells the method closes over.

	Grail reports the ONE cell CPython's compiler creates implicitly: the class
	cell that ``__class__'' and zero-arg ``super()'' read.  It is the very
	object the metaclass was handed as ``__classcell__'', because test_super
	asserts identity between the two (test___classcell___expected_behaviour),
	which is why the cell is kept on the class rather than rebuilt here.

	None -- not an empty tuple -- for a method that closes over nothing, which
	is CPython's answer and the half that needs the record to be per method:
	``WithClassRef.g.__closure__'' is None while its sibling ``f'' is a
	one-tuple.

	A method of a class defined in a function also closes over that function's
	variables, and those cells follow, one per name, in co_freevars order
	(#2665): co_freevars and __closure__ have to agree, as CPython's own
	``f.__code__ = g.__code__'' check states.  Grail keeps such a variable on
	the class whose body wrote the def as a reader block (``___cell_<name>___''),
	plus a setter block (``___cellSetter_<name>___''), for every such name
	since #2919 and not only an assigned one, so the cell reads and writes
	what the method's own reads and writes do (___freeVariableCell___:of:)."

	| cls code names definer cells |
	cls := self ___metadataClass___.
	code := self ___codeForClass___: cls.
	names := code == nil
		ifTrue: [#()]
		ifFalse: [([code @env0:dynamicInstVarAt: #'___freevars___']
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]) ifNil: [#()]].
	names @env0:isEmpty ifTrue: [^ self ___classCellClosureFor___: cls].
	definer := self ___codeTableClassFor___: cls.
	cells := names @env0:collect: [:each |
		each @env0:asString @env0:= '__class__'
			ifTrue: [self ___classCellFor___: cls]
			ifFalse: [self ___freeVariableCell___: each @env0:asString of: definer]].
	"@env0: -- tuple's constructors are env-0 classmethods; an env-1 send is a
	MessageNotUnderstood on Metaclass3."
	^ tuple @env0:withAll: cells

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __code__ [
	"``Cls.method.__code__''.  Same story as the bound handle: the PyCode lives
	in the defining class's class-side ___methodCodeTable___, because a
	class-body def compiles to a Smalltalk method and cannot carry the def-time
	``___pyCode___:'' cascade a nested def's ExecBlock does.

	AttributeError when there is none, NOT None -- ``hasattr(x, '__code__')'' is
	the standard is-this-a-function probe (inspect, functools.wraps), so a
	value would make every handle claim to be one."

	^ (self ___codeForClass___: self ___metadataClass___)
		ifNil: [AttributeError @env0:___signalAttr___: #'__code__' on: self
			message: '''' @env0:, self ___pyTypeNameForError___
				@env0:, ''' object has no attribute ''__code__''']

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __defaults__ [
	"``Cls.method.__defaults__'' -- see BoundMethod >> __defaults__."

	^ ExecBlock @env0:___pyDefaultsTuple___:
		(self ___rawDefaults___ ifNotNil: [:r | r @env0:at: 1])

]

{ #category : 'Grail-Attribute Access' }
UnboundMethod >> __delattr__: name [
	"The other half of the same rule: an attribute with no setter has no
	deleter either, and test_funcattrs checks both directions for every name
	it covers.

	``del Cls.m.__dict__'' is a TYPE error, not an attribute one: a function's
	__dict__ exists and is writable, so what CPython refuses is the DELETION.
	The inherited path reported the attribute missing instead -- a different
	exception, and one that reads as though functions have no __dict__ at all.
	Same rule and same message as the closure case in ExecBlockAttrs."

	(self ___lacksDict___ and: [name @env0:asSymbol @env0:~~ #'__class__']) ifTrue: [
		^ BoundMethod @env0:___refuseAttribute___: name of: self ___pyTypeNameForError___].
	name @env0:asSymbol == #'__dict__' ifTrue: [
		TypeError ___signal___: 'cannot delete __dict__'].
	((BoundMethod @env0:___readOnlyFunctionAttrNames___) @env0:includes: name @env0:asSymbol)
		ifTrue: [
			AttributeError ___signal___:
				('attribute ''' @env0:, name @env0:asString
					@env0:, ''' of ''function'' objects is not writable')].
	"``del Cls.m.__defaults__'' sets None in CPython -- see BoundMethod >>
	__delattr__: (#1714)."
	((name @env0:asSymbol == #'__defaults__') or: [name @env0:asSymbol == #'__kwdefaults__'])
		ifTrue: [^ self __setattr__: name _: ExecBlock @env0:___pyNone___].
	"``del f.__annotate__'' is refused; ``del f.__annotations__'' is legal and
	never raises (function___annotate___set_impl and its sibling)."
	name @env0:asSymbol == #'__annotate__' ifTrue: [
		TypeError ___signal___: '__annotate__ cannot be deleted'].
	name @env0:asSymbol == #'__annotations__' ifTrue: [
		BoundMethod @env0:___deleteAnnotationsOf___: self.
		^ ExecBlock @env0:___pyNone___].
	attrDict @env0:isNil ifFalse: [
		(attrDict @env1:__contains__: name @env0:asString) ifTrue: [
			attrDict @env1:__delitem__: name @env0:asString.
			^ ExecBlock @env0:___pyNone___]].
	^ super @env1:__delattr__: name

]

{ #category : 'Grail-Attribute Access' }
UnboundMethod >> __dict__ [
	"``Cls.method.__dict__'' -- the LIVE user-attribute mapping of this
	handle, the same view PythonInstance answers over its own
	dynamic-instVar storage.

	SETTING an attribute on an unbound method already worked (``Cls.m.x = 1''
	lands in the interned handle's dynamic-instVar storage and reads back),
	but there was no __dict__ to see them THROUGH, and that is the spelling
	the decorators use: test_decorators' funcattrs is
	``func.__dict__.update(kwds)'', and MiscDecorators.author is
	``func.__dict__['author'] = name''.  Both raised AttributeError.

	IT HAD TO BE LIVE, not a snapshot, for the same reason ExecBlock's is:
	``update'' on a copy would absorb the merge and leave the method's real
	attributes untouched, so the decorator would appear to succeed and change
	nothing.  PyInstanceDict writes through to dynamic-instVar storage.

	Interning is what makes the storage stable enough to be worth exposing.
	``Cls.m is Cls.m'' holds (UnboundMethod class >> definingClass:selector:),
	so an attribute written through this view is still there on the next read
	of the same name -- which is exactly CPython, where the class dictionary
	holds one plain function object.

	A CLASS-BODY DECORATOR THAT RAISED WAS SILENTLY DROPPED, which is why this
	surfaced as a missing attribute rather than as the AttributeError itself:
	printMethodDecoratorsOn: applies decorators inside a handler that leaves
	the undecorated method in place if applying one fails.  So funcattrs died
	on ``func.__dict__'', the decorator was discarded, and the later
	``C.foo.abc'' was the first visible symptom.

	AFTER ``Cls.m.__dict__ = d'' it is ``d'' ITSELF, not a view: CPython's
	assignment installs the caller's mapping, and code checks it with ``is''.
	A live view could only ever have copied the entries across, which reads the
	same on the next line and diverges on the one after -- a write through the
	caller's own handle to ``d'' would no longer be visible on the function."

	attrDict @env0:isNil ifFalse: [^ attrDict].
	self ___lacksDict___ ifTrue: [
		^ AttributeError ___signal___: '''' @env0:, self ___pyTypeNameForError___
			@env0:, ''' object has no attribute ''__dict__'''].
	"Made ONCE and kept.  A fresh view per read is just as live, but it is a
	different object every time, and ``m.__dict__ is m.__dict__'' is false --
	which is not a nicety: identity is how CPython code checks that two handles
	share a namespace, and the handle is interned per (class, selector), so
	there is exactly one namespace to hold.

	A COMMITTED handle keeps its view in the session instead: reading
	``m.__dict__'' must not write to the database, and functools.update_wrapper
	reads it of whatever it wraps.  The first request of an application on a
	deployed Flask did, through importlib.metadata's method_cache."
	dictView @env0:isNil ifFalse: [^ dictView].
	self @env0:isCommitted ifTrue: [
		^ (SessionTemps @env0:current
				@env0:at: #'GrailMethodDictViews'
				ifAbsentPut: [IdentityKeyValueDictionary @env0:new])
			@env0:at: self ifAbsentPut: [PyInstanceDict @env0:on: self]].
	dictView := PyInstanceDict @env0:on: self.
	^ dictView

]

{ #category : 'Grail-Attribute Access' }
UnboundMethod >> __dir__ [
	"Object's listing, less __dict__ for a built-in type's method, which has
	none (___lacksDict___, #3623)."

	| names |
	names := super __dir__.
	self ___lacksDict___ ifFalse: [^ names].
	^ names @env0:reject: [:n |
		(n @env0:isKindOf: CharacterCollection) and: [n @env0:asString @env0:= '__dict__']]

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __doc__ [
	"``Cls.method.__doc__''.  Same story as the bound handle: the docstring
	lives in the defining class's class-side ___methodDocTable___, because a
	class-body def compiles to a Smalltalk method and cannot carry the
	def-time stamp a nested def does.  None when there is none, rather than
	Object's own __doc__."

	^ (self ___docForClass___: self ___metadataClass___)
		ifNil: [ExecBlock @env0:___pyNone___]

]

{ #category : 'Grail-Comparison' }
UnboundMethod >> __eq__: other [
	"CPython class-accessed functions compare equal when they name the same
	method: keyed on (definingClass, selector).  Makes ``C.m == C.m'' True
	and lets unbound handles compare by value (only Python-level
	__eq__/__hash__, not Smalltalk =/hash)."

	"...by the class that OWNS the method, not the one the handle was read
	through.  ``super(C, E).__reduce__'' names E's chain and ``E.__reduce__''
	is interned under object, which defines it (UnboundMethod class >>
	___forClassRead___:family:selector:); in CPython both are object's one function."

	| owner |
	(other isKindOf: UnboundMethod) ifFalse: [^ false].
	selector == (other @env0:selector) ifFalse: [^ false].
	definingClass == (other @env0:definingClass) ifTrue: [^ true].
	owner := self ___ownerClass___.
	owner == other ___ownerClass___ ifFalse: [^ false].
	^ self ___sharesOwner___: owner with: other

]

{ #category : 'Grail-Descriptor Protocol' }
UnboundMethod >> __get__: instance [
	"``f.__get__(obj)'' -- the owner is optional, as in CPython."

	^ self __get__: instance _: None

]

{ #category : 'Grail-Descriptor Protocol' }
UnboundMethod >> __get__: instance _: owner [
	"Function-descriptor binding.  In Python a plain function is a descriptor,
	so lifting one off a class and storing it in ANOTHER class body produces an
	ordinary method there:

	    test_repr_deep = mapping_tests.TestHashMappingProtocol.test_repr_deep

	is verbatim upstream in test_userdict, and CPython binds it on instance
	access.  Grail read back the stored UnboundMethod itself, so unittest called
	it with no arguments and got ``unbound method 'test_repr_deep' must be
	called with an instance as the first argument''.

	Binding is skipped for CLASS access (instance None), matching CPython's
	``function.__get__(None, owner) is function'': that is what keeps the
	right-hand side of the assignment above unbound in the first place, and a
	BoundMethod on the class would send the selector to the class object.

	THE RESULT RUNS THIS FUNCTION, NOT WHATEVER THE NAME RESOLVES TO.  It used
	to be a BoundMethod on (instance, selector), which RE-SENDS the selector:
	correct only while the instance's class reaches this very method under
	that name.  When the class overrides the name, the binding ran the
	override instead.  CPython's urllib.error does exactly that --

	    class HTTPError(URLError, urllib.response.addinfourl):
	        __super_init = urllib.response.addinfourl.__init__
	        def __init__(self, url, code, msg, hdrs, fp):
	            ...
	            self.__super_init(fp, hdrs, url, code)

	-- and the call re-entered HTTPError.__init__ with four arguments.  A
	MethodBinding carries the function itself and calls it with the instance
	prepended, which is value:value: below: a non-virtual performMethod: on
	definingClass.  It is also what an ordinary instance's class-attribute
	read already answers (object >> ___instanceClassAttrGet___:); this is the
	path an exception instance, among others, takes to the same place."

	"No owner either is wrap_descr_get's refusal (Objects/typeobject.c:9716),
	for a def and a built-in's descriptor alike."
	(instance == nil or: [instance == None]) ifTrue: [
		(owner == nil or: [owner == None]) ifTrue: [
			^ TypeError ___signal___: UnboundMethod ___getOfNoneForNoneMessage].
		^ self].
	"A built-in type's descriptor binds only an object of its type, as
	method_get checks it (Objects/descrobject.c, descr_check); a def binds
	anything.  ``set.add.__get__(0)'' answered a bound method of 0 (test_descr
	test_methods_in_c)."
	(self @env0:___isBuiltinTypeMethod___ and: [(self ___appliesTo___: instance) not])
		ifTrue: [^ TypeError ___signal___: (self ___doesNotApplyMessageFor: instance)].
	"A CLASS as the instance binds, as any object does: ``f.__get__(C, type(C))''
	is how a descriptor binds a function to its owner -- sqlalchemy's
	hybridmethod answers ``self.clslevel.__get__(owner, owner.__class__)'' for
	a class read (#1580).  Class ACCESS passes None, above."
	^ MethodBinding instance: instance callable: self

]

{ #category : 'Grail-Attribute Access' }
UnboundMethod >> __getattr__: name [
	"A miss falls through to the REPLACEMENT __dict__ when one has been
	installed.  Once ``Cls.m.__dict__ = d'' makes ``d'' the function's
	namespace, ``Cls.m.known_attr'' has to read out of ``d'' -- the dynamic
	instVars the ordinary path consults are no longer where the attributes
	are."

	attrDict @env0:isNil ifFalse: [
		(attrDict @env1:__contains__: name @env0:asString) ifTrue: [
			^ attrDict @env1:__getitem__: name @env0:asString]].
	^ super @env1:__getattr__: name

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __globals__ [
	"``Cls.m.__globals__'' -- the live namespace of the module that defined this
	method's class.

	The unbound twin of BoundMethod >> __globals__, and needed separately because
	the two are unrelated classes: ``Cls.m'' answers an UnboundMethod while
	``Cls().m'' answers a BoundMethod, and test_funcattrs reads __globals__
	through a def reached as neither.  Both resolve through ``__module__'' and
	PyModuleDict class >> ___forModuleNamed___:, so they cannot drift apart.

	THE VIEW, NOT A COPY: ``on:'' memoises one per module per session, which is
	what makes this the identical object ``globals()'' answers in that module.
	AttributeError rather than None when the module cannot be identified -- see
	the BoundMethod twin for why."

	| view |
	"A class made by exec() carries the namespace it was made in."
	((definingClass @env0:isKindOf: Behavior)
		and: [definingClass @env0:isMeta @env0:not]) ifTrue: [
			([definingClass @env1:___dynamicClassAttr___: #'___grailDoitGlobals___']
				@env0:on: AbstractException do: [:ex | ex @env0:return: nil])
				@env0:ifNotNil: [:g | ^ ((Python @env0:at: #builtins) @env0:___instance___) ___doitGlobalsCurrent___: g]].
	view := (Python @env0:at: #'PyModuleDict')
		@env0:___forModuleNamed___: ([self __module__]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]).
	view isNil ifTrue: [
		^ AttributeError @env0:___signalMissing___: '__globals__' on: self].
	^ view

]

{ #category : 'Grail-Comparison' }
UnboundMethod >> __hash__ [
	"Consistent with __eq__ (owning class identity + selector): list.__lt__ and
	tuple.__lt__, which one kernel class implements, hash alike and are not equal."

	^ (self ___ownerClass___ @env0:identityHash) @env0:bitXor: (selector @env0:hash)

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __kwdefaults__ [
	"``Cls.method.__kwdefaults__'' -- see BoundMethod >> __defaults__."

	^ ExecBlock @env0:___pyKwDefaultsDict___:
		(self ___rawDefaults___ ifNotNil: [:r | r @env0:at: 2])

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __module__ [
	"The defining class's module, as a STRING -- always.

	Only a real string counts on the way in.  A class that does not carry
	``__module__'' does not necessarily raise for it -- the attribute lookup can
	fall through to its method-wrap fallback and hand back a callable around an
	accessor -- and copying THAT into a wrapper is worse than not copying at all
	(functools.wraps produced ``wrapper.__module__ == <UnboundMethod object>'').

	This used to answer Smalltalk NIL for every other case, to let
	update_wrapper skip the name.  It does not skip: nil is not an
	AttributeError, so ``getattr'' hands it straight back and nil -- an object
	with no Python meaning at all -- escapes into Python code.  What that cost:
	pydoc's parentname does ``object.__module__ + '.' + name'', which received
	nil and raised ``UnboundLocalError: local variable referenced before
	assignment'' from deep inside docroutine, naming neither the attribute nor
	the class.  Every class pydoc was asked to document died there.

	Two things had to change together.  The metaclass unwrap above is what makes
	an answer AVAILABLE for the common case: definingClass is typically
	``Cls class'', which answers no __module__, while ``Cls'' answers its
	module.  And the last resort is the owner's Smalltalk name rather than nil,
	which is exactly what the sibling BoundMethod >> ___moduleOfClass___: has
	always done -- a best-effort string a caller can print, instead of a value
	whose every use is an error.

	Not for a built-in type's method, which is no function in CPython.  A
	method descriptor or slot wrapper -- ``str.upper'', ``object.__init__'',
	``C.__init__'' for a class that defines none -- has no __module__ at all, so
	the read raises AttributeError, and its ``__new__'', a builtin function
	bound to the type, answers None.  'builtins' made ``inspect.getmodule''
	answer the builtins module and ``functools.wraps'' copy 'builtins' onto a
	wrapper, where CPython answers None and leaves the wrapper's own."

	| owner v |
	definingClass == nil ifTrue: [^ selector @env0:asString].
	self @env0:___isBuiltinTypeMethod___ ifTrue: [
		selector == #'__new__' ifTrue: [^ None].
		^ AttributeError @env0:___signalMissing___: '__module__' on: self].
	owner := self ___pyOwnerClass___.
	v := self ___pyModuleStringOf___: owner.
	v @env0:isNil ifFalse: [^ v].
	^ owner @env0:name @env0:asString

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __name__ [
	"Python's ``func.__name__''.  ``selector'' holds the plain PYTHON
	attribute name here (the Smalltalk selector with its arity colons is
	rebuilt at call time by _resolveMethodNargs:kwOk:from:), so it is the name
	CPython would report for ``Cls.m''.

	Load-bearing for method decorators: functools.wraps copies __name__ /
	__qualname__ / __doc__ / __module__ off the function it is given, which
	for a class-body decorator IS one of these unbound handles.  Every one
	of those reads used to raise AttributeError, and update_wrapper silently
	skips a name it cannot read -- so the wrapper kept ITS own name and
	``@functools.wraps(fn)'' looked like it had done nothing.

	A PRIVATE method reports the name it was WRITTEN with -- see
	UnboundMethod class >> ___pyDisplayNameOf___:forClass:."

	^ self ___memoizedAttr___: '__name__' compute: [
		(UnboundMethod @env0:___pyDisplayNameOf___: selector forClass: definingClass)
			ifNil: [selector @env0:asString]]

]

{ #category : 'Grail-Comparison' }
UnboundMethod >> __ne__: other [
	^ (self __eq__: other) @env0:not

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __objclass__ [
	"CPython's ``method_descriptor.__objclass__'' -- the class that defines the
	method ``Cls.m'' was reached through.  Code uses it to ask whether a slot is
	still the inherited default; test_enum's NamedInt picks its str strategy
	that way:

	    base_str = int.__str__
	    if base_str.__objclass__ is object:
	        return base.__repr__(self)
	    return base_str(self)

	so a missing __objclass__ raised AttributeError before either branch could
	run.  Answering definingClass gives the object-inherited case for free: a
	selector found on Grail's ``object'' answers object, and ``is object'' is
	then True exactly when CPython says it should be."

	^ definingClass

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __qualname__ [
	"``Cls.m'' -- CPython's qualified name for a method reached off its class.

	A class-body def's is its code object's co_qualname, which ClassDefAst >>
	emitMethodCodeTableOn:className: fixes at compile time from where the def
	SITS: ``fn.<locals>.InFunc.m'', ``Outer.Inner.m''.  That is CPython's
	rule -- a function copies its code's co_qualname when the def runs -- so
	renaming the class afterwards, by a ``__qualname__ = ...'' in its body or
	a later ``C.__qualname__ = ...'', leaves its methods alone (#2331).  This
	used to be DERIVED, from the owning class's current __qualname__, so the
	method followed the rename -- or not, depending on whether it had been
	read before it.  Read through the same lookup as __code__, so the two
	agree, and an inherited or secondary-base method names the class whose
	body defines it.

	Anything without a code-table entry -- a kernel class's method -- and
	a method of a class standing in for a CPython built-in type under a name
	it was given after it was built (``array'', namedtuple's ``_NT''; see
	grail >> _methods_named_by_type:) still derives the name, from that
	class.  The prefix is
	the defining class's own __qualname__, not its Smalltalk name, falling
	back to the Smalltalk name for a class that answers no Python qualname --
	same shape as BoundMethod >> ___receiverQualname___, and for the same
	reason: this runs on kernel classes too."

	| qn owner code named src |
	definingClass == nil ifTrue: [^ self __name__].
	^ self ___memoizedAttr___: '__qualname__' compute: [
		owner := self ___pyOwnerClass___.
		"Named after its type: the implementing class says so, or the class
		whose body holds the def does (a namedtuple's __repr__ copied onto an
		Enum built over it)."
		named := (self ___namedByType___: owner) ifTrue: [owner] ifFalse: [nil].
		named == nil ifTrue: [
			src := [self ___codeTableClassFor___: self ___metadataClass___]
				@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
			src == nil ifFalse: [
				(self ___namedByType___: src) ifTrue: [named := src]]].
		code := named == nil
			ifTrue: [[self ___codeForClass___: self ___metadataClass___]
				@env0:on: AbstractException do: [:ex | ex @env0:return: nil]]
			ifFalse: [owner := named. nil].
		qn := code == nil
			ifTrue: [nil]
			ifFalse: [[code @env0:dynamicInstVarAt: #'co_qualname']
				@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
		(qn @env0:isKindOf: CharacterCollection)
			ifTrue: [qn]
			ifFalse: [
				"Read through ___pyAttrLoad___ rather than sent directly.  A
				Smalltalk METACLASS answers its Python name only on that path --
				the Behavior branch routes __name__/__qualname__ for a Metaclass3
				to ___grailPythonMetaclassName___, which is what makes ``Enum
				class'' answer 'EnumType'.  A bare ``owner __qualname__'' misses
				the branch entirely and came back with the two-word Smalltalk
				name, so ``Cls.m.__qualname__'' read 'Enum class.__contains__'
				where CPython has 'EnumType.__contains__'."
				qn := [(owner @env1:___pyAttrLoad___: #'__qualname__') @env0:asString]
					@env0:on: AbstractException
					do: [:ex | ex @env0:return: owner @env0:name @env0:asString].
				qn @env0:, '.' @env0:, self __name__ @env0:asString]]

]

{ #category : 'Grail-Serialization' }
UnboundMethod >> __reduce__ [
	"CPython's reduction for a built-in type's method read off a class
	(#3093): ``(getattr, (owner, name))'', where the owner is the type that
	defines it -- ``str.upper.__reduce__()'' is ``(getattr, (str, 'upper'))''
	and ``C.__init__.__reduce__()'' for a class that defines none is
	``(getattr, (object, '__init__'))''.  That is the owner __qualname__
	names (___pyOwnerClass___), as the class the builtins module binds for
	it (___canonicalBuiltinFor___:): ``str.upper'' is implemented on a
	kernel class that prints as str but is not builtins.str, and pickle
	refuses a class that is not the object its name finds.  ``__new__'' is
	found on the type's metaclass, and CPython binds it to the type, so the
	owner is that type: ``(getattr, (int, '__new__'))''.

	A Python class's function answers NotImplemented, as before: CPython
	refuses to reduce a function, and pickle.py's _grail_reduce saves one by
	reference instead.

	Grail answered NotImplemented for the built-in ones too, and copy.copy
	then built a blank instance of the reported type, so
	``copy.copy(str.upper)'' was a broken method_descriptor."

	| owner |
	self @env0:___isBuiltinTypeMethod___ ifFalse: [^ NotImplemented].
	owner := self ___pyOwnerClass___.
	(owner @env0:isKindOf: Behavior) ifFalse: [^ NotImplemented].
	owner @env0:isMeta ifTrue: [owner := owner @env0:thisClass].
	^ BoundMethod ___getattrReductionOf___: (self ___canonicalBuiltinFor___: owner) name: self __name__

]

{ #category : 'Grail-Printing' }
UnboundMethod >> __repr__ [
	"A method read through its CLASS rather than an instance.

	CPython has two forms and picks by where the method came from: a Python
	def is ``<function Cls.name at 0x...>'', while a method on a BUILT-IN type
	is a method descriptor and prints ``<method 'items' of 'dict' objects>''.
	Both used to print ``<function object at 0x...>'' here -- the right English
	word for the first, but with no name on it, and simply wrong for the second.

	A built-in is a method of one of CPython's built-in types
	(___isBuiltinTypeMethod___) -- Grail's own set and tuple as much as a
	kernel-backed int -- and a slot of one is a SLOT WRAPPER, ``<slot wrapper
	'__repr__' of 'object' objects>''.  The kernel-type test this used named
	set.add a function."

	| q |
	q := [(self __qualname__) @env0:asString]
		@env0:on: AbstractException do: [:ex | ex @env0:return: (self __name__) @env0:asString].
	self @env0:___isBuiltinTypeMethod___ ifTrue: [
		^ ((self @env0:___isSlotWrapper___ ifTrue: ['<slot wrapper '''] ifFalse: ['<method '''])
			@env0:, (self __name__) @env0:asString
			@env0:, ''' of ''' @env0:, self @env0:___descriptorTypeName___ @env0:, ''' objects>')
			@env0:asUnicodeString].
	^ ('<function ' @env0:, q @env0:, ' at 0x'
		@env0:, (self ___pyId___ @env0:printStringRadix: 16) @env0:asLowercase
		@env0:, '>') @env0:asUnicodeString

]

{ #category : 'Grail-Attribute Access' }
UnboundMethod >> __setattr__: name _: value [
	"``Cls.method.attr = v''.  An unbound handle is what Python calls a
	FUNCTION, so it takes the FUNCTION write rules -- the same ones a
	module-level def and a closure take.  They live as a classmethod on
	BoundMethod rather than as three copies; see
	___checkFunctionAttrWritable___ for which names are AttributeError
	(read-only, no setter at all) and which are TypeError (a setter that
	refuses the value's shape).

	Without them the handle accepted anything.  ``F.a.__dict__ = UserDict(...)''
	stored a dynamic instVar literally NAMED __dict__ and left the real
	attribute storage untouched: the write looked like it worked, the mapping
	it was meant to install was never consulted again, and the damage surfaced
	somewhere else as a missing attribute.  ``F.a.__name__ = 7'' was accepted
	just as quietly."

	(self ___lacksDict___ and: [name @env0:asSymbol @env0:~~ #'__class__']) ifTrue: [
		^ BoundMethod @env0:___refuseAttribute___: name of: self ___pyTypeNameForError___].
	BoundMethod @env0:___checkFunctionAttrWritable___: name writing: value.
	(self ___writeDefaultsThrough___: name value: value)
		ifTrue: [^ ExecBlock @env0:___pyNone___].
	"The PEP 649 pair: the setters' side effects, not a plain store (see
	BoundMethod class >> ___setAnnotate___:of:)."
	(name @env0:asSymbol == #'__annotate__') ifTrue: [
		BoundMethod @env0:___setAnnotate___: value of: self.
		^ ExecBlock @env0:___pyNone___].
	(name @env0:asSymbol == #'__annotations__') ifTrue: [
		BoundMethod @env0:___setAnnotations___: value of: self.
		^ ExecBlock @env0:___pyNone___].
	name @env0:asSymbol == #'__dict__' ifTrue: [
		"INSTALL it, rather than storing a dynamic instVar that happens to be
		spelled __dict__ -- which is what happened before, leaving the real
		attribute storage untouched and the new mapping never consulted."
		attrDict := value.
		^ ExecBlock @env0:___pyNone___].
	attrDict @env0:isNil ifFalse: [
		attrDict @env1:__setitem__: name @env0:asString _: value.
		^ ExecBlock @env0:___pyNone___].
	^ super @env1:__setattr__: name _: value

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __signature_spec__ [
	"``Cls.method'' -- UNBOUND, so every parameter including ``self'' is still
	to be supplied and the spec is reported whole.  The bound counterpart
	(BoundMethod) drops the first one.

	The table walk mirrors ___annotationsForClass___:, including the env-1
	probe: ___methodSignatureTable___ is compiled in environment 1.

	___methodSignatureTable___ is BOUND-shaped -- ClassDefAst drops the receiver,
	because that is what a bound access reports -- so the receiver is put back
	here from the companion ___methodReceiverTable___.  Its kind is 1
	(POSITIONAL_OR_KEYWORD), or 0 (POSITIONAL_ONLY) when a ``/'' follows it: one
	later in the list makes everything before it positional-only, the receiver
	included, and ``def only(self, /)'' has just the receiver before it, which
	only the code object counts.  As 1, ``def m(self, x,
	/)'' had a positional-or-keyword parameter before a positional-only one,
	which inspect's Signature refuses as a wrong parameter order (#2640).  It
	never carries a default, which is a two-element entry.  A @staticmethod
	has no entry and is unchanged."

	| spec cls receiver kind |
	cls := self ___metadataClass___.
	spec := self ___signatureSpecForClass___: cls.
	spec == nil ifTrue: [^ ExecBlock @env0:___pyNone___].
	receiver := self ___receiverNameForClass___: cls.
	receiver == nil ifTrue: [^ spec].
	kind := 1.
	((spec @env0:notEmpty and: [((spec @env0:at: 1) @env0:at: 2) @env0:= 0])
		or: [self __code__ co_posonlyargcount @env0:> 0])
			ifTrue: [kind := 0].
	^ (Array @env0:with: (Array @env0:with: receiver with: kind)) @env0:, spec

]

{ #category : 'Grail-Python Metadata' }
UnboundMethod >> __type_params__ [
	"PEP 695: ``Cls.method.__type_params__''.  A class-body def compiles to a
	Smalltalk method, so the parameter names ride the defining class's
	class-side ___methodTypeParamsTable___, as its doc and code do.  The empty
	tuple for a def that declares none, as in CPython."

	^ self ___memoizedAttr___: '__type_params__' compute: [ | found |
		found := importlib @env0:___methodTable___: #'___methodTypeParamsTable___'
			entryFor: selector from: self ___metadataClass___.
		found == nil ifTrue: [found := { nil. nil }].
		ExecBlock @env0:___pyTypeParamsForClass___: (found @env0:at: 1)
			name: selector table: (found @env0:at: 2)]

]

{ #category : 'Grail-Calling' }
UnboundMethod >> value: positional value: kwargs [
	"``Cls.method(instance, *args, **kwargs)'' — first positional is the
	receiver (Python ``self''); the rest are the actual args.  Resolve the
	closest-class form for the arity and run it NON-virtually via
	``performMethod:''.  A varargs (``_name:kw:'') parent takes ``self'' as
	the Smalltalk receiver and ``positional'' as the args after self, so it
	gets ``rest'' — same as a fixed-arity parent."

	| obj rest nargs kwOk method resolvedSel |
	(positional == nil or: [positional @env0:isEmpty]) ifTrue: [
		"``Cls.f()'' for a def that declares NO parameters.  Python 3 dropped
		unbound methods -- ``Cls.f'' is the plain function -- so this is an
		ordinary call and not the error below, which is the Python-2 rule.
		Grail refused it, which is what kept test_super's
		test_obscure_super_errors from reaching the ``super(): no arguments''
		such a def raises.

		Only the defs the DEFINING CLASS published as receiverless qualify; a
		zero-parameter def that closes over an enclosing method's ``self'' is
		deliberately not among them, because Grail compiles a captured receiver
		to the bare Smalltalk receiver and running it against a substitute would
		answer from the wrong object rather than raise.  See ClassDefAst >>
		emitReceiverlessMethodTableOn:className:."
		^ self ___callReceiverless___: #() kw: kwargs orSignal: nil
	].
	"A method of a Python class called before with this many arguments: the
	method that call ran (PyKnownCall class >> rememberUnbound:...).  No temp of
	its own, for this method's frame width (below)."
	rest := System @env0:__sessionStateAt: 29.
	(rest ~~ nil
		and: [(rest := rest @env0:at: 2) ~~ nil
		and: [(rest := rest @env0:at: self otherwise: nil) ~~ nil
		and: [positional @env0:class == Array
		and: [(nargs := positional @env0:size) @env0:<= 4
		and: [(method := rest @env0:at:
				((kwargs == nil or: [kwargs @env0:isEmpty]) ifTrue: [nargs] ifFalse: [5])) ~~ nil
		and: [(positional @env0:at: 1) @env0:isKindOf: definingClass]]]]]]) ifTrue: [
			method == (rest @env0:at: 6) ifTrue: [
				^ (positional @env0:at: 1)
					@env0:with: (positional @env0:copyFrom: 2 to: nargs)
					with: kwargs
					performMethod: method].
			nargs @env0:= 1 ifTrue: [^ (positional @env0:at: 1) @env0:performMethod: method].
			nargs @env0:= 2 ifTrue: [
				^ (positional @env0:at: 1) @env0:with: (positional @env0:at: 2) performMethod: method].
			nargs @env0:= 3 ifTrue: [
				^ (positional @env0:at: 1)
					@env0:with: (positional @env0:at: 2)
					with: (positional @env0:at: 3)
					performMethod: method].
			^ (positional @env0:at: 1)
				@env0:with: (positional @env0:at: 2)
				with: (positional @env0:at: 3)
				with: (positional @env0:at: 4)
				performMethod: method].
	"A receiver that answers this method itself and cannot run its compiled
	form -- a lone-surrogate str under str's methods -- takes the bound call.
	A send and no temp, for this method's frame width (below)."
	((positional @env0:at: 1) ___bindsUnboundCallOf___: self)
		ifTrue: [^ self ___callBoundOn___: (positional @env0:at: 1) positional: positional kw: kwargs].
	obj := (positional @env0:at: 1) ___unboundSelfFor: definingClass.
	(self ___refusesForeignInstance___: obj) ifTrue: [^ self ___signalDescriptorMismatch___: obj].
	rest := (positional @env0:size @env0:> 1)
		ifTrue: [positional @env0:copyFrom: 2 to: positional @env0:size]
		ifFalse: [#()].
	nargs := rest @env0:size.
	kwOk := kwargs == nil or: [kwargs @env0:isEmpty].
	method := self
		@env0:_resolveMethodNargs: nargs
		kwOk: kwOk
		from: (self @env0:_resolutionRootFor: obj).
	method ifNil: [method := self ___grailDeletedOriginalNargs: nargs kwOk: kwOk].
	method ifNil: [^ self ___callUnresolved___: obj rest: rest kw: kwargs].
	"A CAPTURE KEEPS MEANING THE FUNCTION IT CAPTURED, exactly as a BoundMethod
	does since PR #835.  Reassigns ``method'' rather than taking a temp: this
	method's frame WIDTH is load-bearing (see the comment further down, and
	[[pyattrload-frame-width-is-load-bearing]])."
	method := self ___grailPinnedMethodFor___: method receiver: obj.
	resolvedSel := method @env0:selector.
	"``Cls.method(x, ...)'' with a SPECIAL x (SmallInteger, Character,
	Boolean, nil, SmallDouble) that does not itself understand the resolved
	selector: performMethod: on a special receiver signals GemStone error 2156
	(``Self is not a ram oop, method needs recompile'').

	TWO DIFFERENT ANSWERS, because CPython gives two.  A method of a BUILTIN
	type is a DESCRIPTOR and type-checks its first argument, so ``bytes.hex(1)''
	raises TypeError and must keep doing so (test_bytes).  A ``def'' in a PYTHON
	CLASS BODY is a plain function that checks nothing, so ``_C.f(2)'' binds its
	first parameter to 2 and runs -- and Grail refusing it is what kept
	test_listcomps' test_inner_cell_shadows_outer_no_store failing in class
	scope, where the body calls a sibling def with an int.
	___methodForSpecialReceiver___:class: answers a runnable method for the
	second case and nil for the first, so nil falls through to the TypeError.

	A non-special receiver keeps the direct path, because an UnboundMethod is
	also how Grail invokes class-body helpers whose first positional is a plain
	function rather than an instance (fractions.py's
	``_operator_fallbacks(monomorphic, fallback)'')."
	(obj @env0:isSpecial
		@env0:and: [(obj @env0:class
			@env0:whichClassIncludesSelector: resolvedSel environmentId: 1) isNil])
		ifTrue: [
			"FIXED-ARITY FORMS ONLY.  The packed ``_name:kw:'' wrapper does not
			hold the body -- it checks the signature and then re-dispatches with
			``^ self name: a _: b …'', an ordinary VIRTUAL send, which for a
			substituted special receiver finds nothing in SmallInteger and dies
			with a DNU on the inner selector.  Recompiling the wrapper cannot fix
			that; the whole chain would have to be recompiled.  So the wrapper
			route keeps the TypeError, which also draws the arity line:
			_resolveMethodNargs:kwOk:from: builds a fixed selector for at most
			three arguments after self, and above that -- or with kwargs -- only
			the wrapper resolves.

			WRITTEN WITH NO NEW TEMP, and the error text moved to its own method
			for the same reason: this method's frame WIDTH is load-bearing.  A
			single added temp cost test_copy its deepest recursion -- 0 errors to
			1, three runs each side, and RecursionError is the whole failure --
			because ``copy.deepcopy'' reaches ``Cls.__deepcopy__(x, memo)'' through
			here on every level of the recursion.  See
			[[pyattrload-frame-width-is-load-bearing]] for the same lesson learnt
			one method over."
			(resolvedSel @env0:asString @env0:endsWith: ':kw:')
				ifTrue: [^ self ___callPacked___: method onSpecial: obj positional: positional kw: kwargs].
			method := self ___methodForSpecialReceiver___: method
				class: obj @env0:class.
			method == nil ifTrue: [
				^ self ___signalDescriptorMismatch___: obj]
	].
	(resolvedSel @env0:asString @env0:endsWith: ':kw:') ifTrue: [
		"An instance keeps the direct path, and the common call pays one
		isKindOf: for the others -- see ___callPacked___:onForeign:rest:kw: --
		and a look at what kind of packed form it is: one that only leads to the
		fixed form would find it on obj's class, not the one named.  No temp: see
		the frame-width note above."
		(obj @env0:isKindOf: method @env0:inClass) ifTrue: [
			(method @env0:argsAndTemps @env0:first) == #'___pos___'
				ifTrue: [^ self ___callKeywordForm___: method on: obj args: rest kw: kwargs].
			(obj @env0:isKindOf: PythonInstance) ifTrue: [
				PyKnownCall @env0:rememberUnbound: self of: definingClass on: obj count: nargs
					keywords: kwOk not method: method packed: true].
			^ obj @env0:with: rest with: kwargs performMethod: method].
		^ self ___callPacked___: method onForeign: obj rest: rest kw: kwargs
	].
	(obj @env0:isKindOf: PythonInstance) ifTrue: [
		PyKnownCall @env0:rememberUnbound: self of: definingClass on: obj count: nargs
			keywords: kwOk not method: method packed: false].
	nargs @env0:= 0 ifTrue: [^ obj @env0:performMethod: method].
	nargs @env0:= 1 ifTrue: [
		^ obj @env0:with: (rest @env0:at: 1) performMethod: method].
	nargs @env0:= 2 ifTrue: [
		^ obj @env0:with: (rest @env0:at: 1) with: (rest @env0:at: 2) performMethod: method].
	nargs @env0:= 3 ifTrue: [
		^ obj
			@env0:with: (rest @env0:at: 1)
			with: (rest @env0:at: 2)
			with: (rest @env0:at: 3)
			performMethod: method].
	nargs @env0:= 4 ifTrue: [
		^ obj
			@env0:with: (rest @env0:at: 1)
			with: (rest @env0:at: 2)
			with: (rest @env0:at: 3)
			with: (rest @env0:at: 4)
			performMethod: method].
	"5+ args: no performMethod primitive variant.  See there."
	^ self ___performMethod___: method on: obj args: rest

]
