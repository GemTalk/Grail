"ClassDef(identifier name,
		 expr* bases,
		 keyword* keywords,
		 stmt* body,
		 expr* decorator_list,
		 type_param* type_params)"
Class {
	#name : 'ClassDefAst',
	#superclass : 'StatementAst',
	#instVars : [
		'name',
		'bases',
		'keywords',
		'body',
		'decorator_list',
		'type_params'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-Class Compilation' }
ClassDefAst class >> ___hasNoAccessorPair___: aName [
	"Is aName one whose class-body binding gets no accessor pair, and lives in
	the class's holder alone?

	``__name__'' and ``__qualname__'' (___isTypeNameAttr___:), and
	``__new__''.  Its pair would be ``__new__'' and ``__new__:'', which are not
	a getter and a setter but the allocator with no argument and with one
	(object >> ___mayDispatchToSetter___:).  Under ``__new__ = f'' in a body,
	the built-in's own __new__, called by f, sent ``__new__: value'' to the
	class and reached the setter, or ``__new__'' and got f back (#3763).  A
	call of the class finds f in the holder (object >>
	___allocateInstance___:kw:), as it finds one assigned later."

	^ aName asSymbol == #'__new__' or: [self ___isTypeNameAttr___: aName]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst class >> ___isProtocolDunderAttr___: aName [
	"Is aName a special METHOD name -- one Grail dispatches as a Smalltalk send
	(``=='' sends __eq__:, ``+'' sends __add__:) -- so that the class-side
	SETTER of its accessor pair has the protocol's own selector, and an
	unmarked send of it is the protocol acting on the CLASS OBJECT rather than
	a store?  See the pair emission in printSmalltalkOn:, which makes such a
	setter fall through to ``super'' unless a store is in progress.

	    class HTTPConnection(Mapping[str, Any], Generic[StateT]):
	        __eq__ = object.__eq__          -- starlette.requests

	A POSITIVE list, of CPython's slot methods and the protocols Grail sends.
	The pair itself stays: it is how math, the None-blocking rule, callable()
	and many more find a dunder a class body ASSIGNED."

	^ object @env1:___grailIsProtocolDunderName___: aName

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst class >> ___isTypeNameAttr___: aName [
	"Is aName ``__name__'' or ``__qualname__'', which a class body may bind but
	which the CLASS reads from type's data descriptors, never from its own
	namespace (#2838)?

	    class A:
	        __name__ = 42          # A.__name__ is 'A'; A().__name__ is 42
	        __qualname__ = 'Q'     # A.__qualname__ is 'Q'; not in A.__dict__

	So such a binding gets no accessor pair, which would answer for the name
	on the class side in place of type's: ``__name__'' goes into the class's
	holder, where an instance and ``A.__dict__'' find it, and ``__qualname__''
	becomes the class's qualified name, as type.__new__ takes it out of the
	namespace (object >> ___classBodyTypeNameStore___:put:).  A class-body
	read of either is the class's own binding, read where it lives
	(NameAst >> ___readsImplicitClassBodyName___)."

	^ aName asSymbol == #'__name__' or: [aName asSymbol == #'__qualname__']

]

{ #category : 'Grail-code generation' }
ClassDefAst class >> ___redirectedSourceOn___: aStream def: aDef to: aPrivateName [
	"The method source aStream holds for aDef, a property accessor, with its
	leading selector renamed to aPrivateName
	(___redirectedAccessorNameFor___:) and its position map as a comment.

	The class body's emit and a failed IR build's text (importlib class >>
	___irTextOfDef___:) both take an accessor's source from here, so both
	compile it under the same selector.

	The rename lengthens the selector, which moves every offset the map
	describes: the map is shifted by as much."

	| source renamed |
	source := aStream contents.
	renamed := self ___redirectUnarySelectorIn: source
		from: aDef ___mangledName___ asString
		to: aPrivateName.
	^ renamed , (aStream mapCommentShiftedBy: renamed size - source size)

]

{ #category : 'Grail-code generation' }
ClassDefAst class >> ___redirectUnarySelectorIn: sourceString from: oldName to: newName [
	"Rewrite the leading (unary) selector of a generated method source from
	oldName to newName, keeping the body verbatim.  Used to move a property
	deleter def off the plain name (which the getter owns) onto a private
	``___propDeleter_x'' selector.  A method compiled from ``def x(self)'' has
	no parameters after the stripped self, so its source begins with the bare
	selector token followed by whitespace/newline -- only that leading token is
	replaced.

	A deleter with a default -- ``def x(self, value=None)'' -- compiles in the
	VARARGS form, whose source begins ``_x: ...'' for the selector ``_x:kw:''.
	That keyword is renamed the same way, to ``____propDeleter_x:kw:''; left
	alone, the deleter compiled as the plain name's varargs form and ``del
	obj.x'' found no deleter (test_descr test_properties_plus).

	The same rewrite of the def's SELECTOR (___methodSourceSelector___) gives
	the selector the rewritten source compiles under: both begin with the same
	head, so the two tests below decide alike on either."

	| varargsOld |
	((sourceString size >= oldName size)
		and: [(sourceString copyFrom: 1 to: oldName size) = oldName])
		ifTrue: [
			^ newName , (sourceString copyFrom: oldName size + 1 to: sourceString size)].
	varargsOld := '_' , oldName , ':'.
	((sourceString size >= varargsOld size)
		and: [(sourceString copyFrom: 1 to: varargsOld size) = varargsOld])
		ifTrue: [
			^ '_' , newName , ':' , (sourceString copyFrom: varargsOld size + 1 to: sourceString size)].
	^ sourceString

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___addTargetNames___: aTarget to: names [
	"Add every NAME that assigning to aTarget would bind, as a Symbol.

	A store target is not always a bare name.  ``for t, ss in ...'',
	``with cm() as (a, b)'' and ``head, *tail = xs'' all bind more than one,
	and ``h.slot'' or ``d['k']'' bind none -- they mutate an object that is
	reached by an expression.  Recursive over the tuple / list / starred
	shapes for that reason, and silent on everything else.

	The parser already registers these names as writes by recursing the same
	way (setStoreCtx:), and ForAst's emitUnpackOn: already stores them one leaf
	at a time.  This is the third place that has to agree, and it did not:
	names bound by unpacking were stored on the class and then read as module
	globals."

	aTarget isNil ifTrue: [^ self].
	(aTarget isKindOf: NameAst) ifTrue: [
		names add: aTarget id asSymbol.
		^ self].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		aTarget elts ifNotNil: [:es |
			es do: [:e | self ___addTargetNames___: e to: names]].
		^ self].
	(aTarget isKindOf: StarredAst) ifTrue: [
		^ self ___addTargetNames___: aTarget value to: names].
	^ self

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___allFunctionDefs___ [
	"Every function def in the class body, whichever subclass the parser
	re-classed it into -- methodDefs holds only the plain instance methods, so
	a @staticmethod/@classmethod/@property __hash__ or __eq__ would be missed.
	Not one the body binds as a value (___classBodyValueBindings___): that
	one is a statement of the body, not a method of the class."

	| values |
	values := self ___classBodyValueBindings___.
	^ body body select: [:stmt |
		(stmt isKindOf: FunctionDefAst) and: [(values includes: stmt) not]]

]

{ #category : 'Grail-Annotations' }
ClassDefAst >> ___annotateQualname___ [
	"``<class qualname>.__annotate__'' -- ``C.__annotate__'',
	``f.<locals>.C.__annotate__'' -- as CPython names a class's generated
	annotate function.  The class's qualname by ___emitQualnameStoreOn___:'s
	rule: the lexical path, except where the enclosing function declares the
	name global."

	| prefix |
	prefix := (CallAst ___isGlobalDeclaredScope___: self)
		ifTrue: [nil]
		ifFalse: [CallAst ___qualnamePrefixBefore___: self].
	^ (prefix isNil
		ifTrue: [NameAst ___writtenSpellingOf___: name]
		ifFalse: [prefix , '.' , (NameAst ___writtenSpellingOf___: name)]) , '.__annotate__'

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___annotateScopeBoundNames___ [
	"The class-body names the annotate block may read from the class: every
	name the body binds anywhere -- it runs after the whole body -- and NOT one
	that only a bare annotation mentions (``bytes: int'' with no value and no
	other binding).  CPython has no such key in the class namespace, so the
	read goes to the enclosing scope; Grail has no accessor for it either, and
	sending one was an uncatchable doesNotUnderstand.

	This was nil, which NameAst reads as ``every name is bound''.  It is still
	every name NameAst's class-body branches consult, so nothing else that
	resolved through the class before stops doing so."

	| bound names bareOnly |
	bound := IdentitySet new.
	body body do: [:stmt |
		((stmt isKindOf: AnnAssignAst) and: [stmt value isNil])
			ifFalse: [bound addAll: stmt ___boundTargetNames___]].
	names := IdentitySet withAll: bound.
	{ CallAst classAttrNames. CallAst classFunctionNames. CallAst classStaticFunctionNames.
	  CallAst classNestedClassNames. CallAst classBodyConditionalNames }
		do: [:each | each isNil ifFalse: [names addAll: each]].
	bareOnly := IdentitySet new.
	body body do: [:stmt |
		((stmt isKindOf: AnnAssignAst) and: [stmt value isNil]) ifTrue: [
			stmt ___boundTargetNames___ do: [:nm |
				(bound includes: nm) ifFalse: [bareOnly add: nm]]]].
	bareOnly do: [:nm | names remove: nm ifAbsent: []].
	^ names

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___annotationScopeNames___ [
	"The names an annotation scope in this class body reads from the class
	namespace before anything else -- a method's annotations, a type
	parameter's scope, a bound, an alias's value: every name the body binds,
	conditionally or not, except one a bare annotation alone mentions and one
	the body declares ``nonlocal''.  CPython leaves that last one free, read
	through the enclosing function's cell, where a name the class binds is an
	implicit global of the scope (Python/symtable.c:731-751).

	Taken from the body alone, not from CallAst's class context: a nested
	generic class's bases are emitted while that class's context is current,
	not this one's."

	| names |
	names := IdentitySet new.
	body body do: [:stmt |
		((stmt isKindOf: AnnAssignAst) and: [stmt value isNil])
			ifFalse: [names addAll: stmt ___boundTargetNames___]].
	names addAll: self ___classBodyConditionalNames___.
	(body nonlocalNames ifNil: [#()])
		do: [:each | names remove: each asSymbol ifAbsent: []].
	^ names

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___assignedValueAstOf___: stmt [
	"The value expression of a simple assignment / annotated assignment, or nil
	for anything else.  Mirrors the two statement shapes
	___classBodyNonlocalTargetNames___ recognises."

	(stmt isKindOf: AssignAst) ifTrue: [^ stmt value].
	(stmt isKindOf: AnnAssignAst) ifTrue: [^ stmt value].
	^ nil

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___backingInstVarNames___ [
	"The NAMED instance variables the class this definition creates will
	have at run time, as an IdentitySet of Symbols — or nil when they
	cannot be known while the method sources are generated (the class
	object does not exist yet; ___subclass___: is a runtime send).

	Known exactly in one case, which is also the dominant one: a class
	that roots at PythonInstance — no bases, or ``object'' alone, the two
	spellings printSuperclassOn: answers PythonInstance for.  PythonInstance
	itself declares no named instVars (Phase B put instance attributes in
	dynamic-instVar storage), and such a class declares none of its own
	either: a __slots__ name is a position in the indexed part
	(docs/Instance_Attribute_Indexed_Slots.md).  Read PythonInstance rather
	than assuming empty, so adding a slot to it can never silently produce
	uncompilable method sources.

	nil for every other base: the Smalltalk root under it (dict, str,
	Exception, type, a class from another module) brings instVars this
	compile cannot enumerate -- and there a declared slot IS a named instVar
	-- and nil is the answer that keeps the outer block wrapper — see
	FunctionDefAst >> ___methodTempsSafeFor___:."

	| rootsAtPythonInstance root |
	rootsAtPythonInstance := bases isEmpty
		or: [bases size = 1
			and: [(bases first isKindOf: NameAst)
			and: [bases first id asString = 'object']]].
	rootsAtPythonInstance ifFalse: [^ nil].
	root := System myUserProfile symbolList objectNamed: #'PythonInstance'.
	root isNil ifTrue: [^ nil].
	^ IdentitySet withAll: (root allInstVarNames collect: [:each | each asSymbol])

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___bindsClassNameToModule___ [
	"True when the class NAME must be stored into the module instance
	rather than into a Smalltalk temp of the enclosing scope.

	Two ways that happens.  The class def sits directly at module scope
	(isModuleScopeClassDef), or -- the case this predicate exists for --
	the name is declared ``global'' in the nearest enclosing scope:

	    def f():
	        global C
	        class C: pass       # binds the MODULE's C

	The nested path assumes the parser declared <name> as a Smalltalk
	temp via declareWrite.  For a global-declared name it correctly does
	NOT, so the bare assignment emitted there named an UNDEFINED SYMBOL
	and the whole method failed to compile -- surfacing as ``Grail could
	not compile this method (codegen gap)'' rather than as anything
	pointing at ``global''.

	This is deliberately SEPARATE from isModuleScopeClassDef, which also
	gates the canonical-class registry.  A function-local class is minted
	fresh per execution and must not enter that registry no matter where
	its name is bound.

	In code an exec() compiled, the exec's globals take the module's place
	(#3798)."

	self isModuleScopeClassDef ifTrue: [^ true].
	CallAst moduleClassBeingCompiled ifNil: [
		^ self ___nameStoreRoutesToDoitGlobals___: name asSymbol].
	^ self ___nearestEnclosingScopeDeclaresGlobal___: name asSymbol

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___bindsSlotsAtRunTime___ [
	"Does a statement of this body other than a plain ``__slots__ = value'' (or
	``__slots__: T = value'') bind or delete __slots__?  One in an ``if'', a
	loop, a ``try'' or a ``with'', ``__slots__ += more'', ``x = __slots__ =
	value'', an unpack, a ``del'' (#3717).

	Which value the class ends up with, or whether it has one, is known only
	once the body has run.  So the compiler reads no slots (slotsValueAst) and
	infers none, and the class statement lays out whatever the body bound
	(object class >> ___grailValidateStatementSlots___:).

	A plain assignment to one name is not searched: its value could bind
	__slots__ only through a walrus, and this is asked several times of every
	class."

	body ifNil: [^ false].
	(self ___classBodyDeclaresElsewhere___: #'__slots__') ifTrue: [^ false].
	^ body body anySatisfy: [:stmt |
		(((stmt isKindOf: AssignAst)
			and: [stmt targets size = 1 and: [stmt targets first isKindOf: NameAst]])
			or: [(stmt isKindOf: AnnAssignAst) and: [stmt target isKindOf: NameAst]]) not
				and: [(self ___classBodyNamesIn___: stmt unbindingOnly: false)
					includes: #'__slots__']]

]

{ #category : 'Grail-Class Body' }
ClassDefAst >> ___boundTargetNames___ [
	"A ``class'' statement binds its own name.  Like ``def'' it contributes
	no classBodyAttributePairs: a nested class compiles to a real Smalltalk
	class, not to a class attribute of the enclosing one.

	Private-name mangled, like every other class-body binding."

	^ Array with: (self ___manglePrivate___: name) asSymbol

]

{ #category : 'Grail-other' }
ClassDefAst >> ___buildsIntoBlockTemp___ [
	"Is this class built in a block temp of its own and bound to its name only
	at the end?  True for a class whose name is a LOCAL of the enclosing def.

	CPython binds the class name once, after the body has run, the metaclass
	has built the class and every decorator has been applied (the STORE_NAME
	or STORE_FAST after the call to __build_class__).  If any of that raises,
	the name keeps whatever it held before: the previous value, or nothing.

	A module-scope class already worked that way, because its name is a module
	attribute and the class is built in a block temp first.  Inside a def the
	name IS a Smalltalk temp, and the emit used it as the build variable, so
	the half-built class was bound from the first line of the build onward:

	    def f():
	        L = 'prev'
	        try:
	            class L:
	                raise ValueError
	        except ValueError:
	            pass
	        return L        # CPython 'prev'; Grail text answered <class L>

	It also made a class-body read of the name see the class being built,
	where CPython reads the enclosing binding.  (#1696)

	Not for a module-scope class, whose binding is the module store and whose
	block is opened for that already.  Not for a class nested in another
	class body: its name is a class
	attribute, bound by the outer class's own emit, and that path already
	declares its own block temp.

	The IR arm's class helper (___irBuildClassHelper___:carrying:pre:on:)
	is built by the same walk, so it builds the same way: its own temp for
	the name is the BINDING, a carried copy of the enclosing local when the
	class reads it, and is assigned at the end like the def's temp would be."

	"A class at the TOP of source compiled with no module class -- the body
	of an exec -- is the third shape.  Its name is a bare variable of the
	doit's scope, assigned the same way, and builtins >> _exec:kw: reflects
	that scope back into the caller's globals even when the source raises
	(#1695), so it needs the same build-then-bind to leave the name alone:
	``exec('class E: raise ValueError', g)'' must not leave g['E'] bound."

	"A class nested in a class body that declares its name ``nonlocal'' is
	bound to the enclosing def's local too, not to the class (#2430), so it
	is the first shape again."

	"A DOIT's class built through IR (plan P5.4) always: its helper answers
	the class from that temp (___stBindName___), and the statement binds it,
	in the doit's scope or, for a name declared ``global'', its globals."

	| node |
	(ModuleAst ___irBuildingDoit___ and: [self ___isDoitScopeClassDef___]) ifTrue: [^ true].
	self ___bindsClassNameToModule___ ifTrue: [^ false].
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: ClassDefAst)
			and: [(node ___isClassBodyDeclaredBinding___: self) not]) ifTrue: [^ false].
		(node isKindOf: FunctionDefAst) ifTrue: [^ true].
		node := node parent].
	"Asked of the module class, not of ___bindsClassNameToModule___ above: that
	reads classBeingCompiled, which this class sets to ITSELF while its own
	body is emitted, so a module-scope class reaches this line mid-emit too."
	^ CallAst moduleClassBeingCompiled isNil

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___cellSetterAssignable___: aSymbol [
	"Can a setter cell assign aSymbol, a variable of the enclosing function,
	where this class statement stands?  Not when it names the enclosing
	method's receiver (``self''), and not when it is a Smalltalk reserved
	word spelled bare (no transport temp declared for it): neither is an
	assignable variable, and the setter's ``x := v'' would not compile.
	Asked only for a name no method assigns (___emitClosureCellStoresOn:
	className:saved:savedWrite:); a written name has its own transport."

	| ident |
	ident := self ___enclosingScopeIdentifierFor___: aSymbol.
	ident = 'self' ifTrue: [^ false].
	^ (NameAst isReservedSmalltalkIdentifier: ident asSymbol) not

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___classBlockNeedsTemps___ [
	"Whether the block that wraps the class emit has temps of its own to
	declare, beyond the class name.  ONE predicate for both the open and the
	close: an opened block that is not closed is a syntax error in the whole
	module, and the two used to be separate tests."

	^ self ___classBodyHelperTemps___ notEmpty
		or: [self ___classHeaderTemps___ notEmpty
		or: [self ___keepsExecutionRecord___]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyAliasesReadInOrder___ [
	"The alias names (``b'' of ``b = a'', a a sibling def) whose target is
	rebound by a later statement -- see ___classBodyName___:isReboundAfter:.
	The post-decorator re-pointing skips these.

	And those the body binds to something else after the alias: ``b = a'' and
	then ``def b'', or ``b = 3''.  Re-pointed, ``b'' would end as a."

	| names |
	names := IdentitySet new.
	body body doWithIndex: [:stmt :pos |
		((stmt isKindOf: AssignAst) and: [stmt value isKindOf: NameAst]) ifTrue: [ | moved |
			moved := self ___classBodyName___: stmt value id asSymbol isReboundAfter: pos.
			stmt targets do: [:t |
				((t isKindOf: NameAst)
					and: [moved or: [self ___classBodyName___: t ___mangledId___ asSymbol isReboundAfter: pos]])
						ifTrue: [names add: t ___mangledId___ asSymbol]]]].
	^ names

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyAttributePairsOf___: stmt [
	"stmt's classBodyAttributePairs, or none when stmt is emitted as a runtime
	statement because it binds a name the body declared ``global'' or
	``nonlocal'' (___isClassBodyDeclaredNameStatement___:).  Such a statement
	binds every one of its names where it runs -- the declared ones off the
	class, the rest through the definitional store -- so a pair for any of
	them would evaluate the value a second time.

	The ONE answer classBodyAttributes and the store-position scan of
	printSmalltalkRuntimeOn: both read: the Nth pair of a name must be the Nth
	position recorded for it."

	(self ___isClassBodyDeclaredNameStatement___: stmt) ifTrue: [^ #()].
	"...and so is one that binds ``_'' (___isClassBodyUnderscoreStatement___:)."
	(self ___isClassBodyUnderscoreStatement___: stmt) ifTrue: [^ #()].
	^ stmt classBodyAttributePairs

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyBindsAsDefinition___: aSymbol [
	"True when this class body binds aSymbol with a ``def'' -- a binding that
	compiles to a Smalltalk method other class-body expressions may name by
	SELECTOR, rather than to a value a delete can simply take away.

	Not for a nested ``class'': that is a value in the per-class holder, what
	an alias of it holds is the class itself, and the delete takes the entry
	away (object >> ___classBodyDefinitionalDelete___:).  It was counted here,
	so ``class N: ...'' followed by ``del N'' left N on the class -- though not
	``class __N'', because aSymbol is a name the parser has mangled and it was
	compared with the one the statement was written with."

	body ifNil: [^ false].
	^ body body anySatisfy: [:stmt |
		(stmt isKindOf: FunctionDefAst)
			and: [stmt name notNil
			and: [stmt ___mangledName___ asString = aSymbol asString]]]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___classBodyBindsHashConditionally___ [
	"True when a class-body ``if'' (at any depth of if/elif/else) binds
	__hash__ by def or by a non-None assignment in a branch that can run.  The
	branch an ``if TYPE_CHECKING:'' guards cannot -- it exists for type
	checkers -- so only its else is read; a def there is the stub that
	documents the hash, not the hash.  Any other test may go either way and
	the binding counts: an emitted unhashable __hash__ would overwrite it."

	| found walk |
	found := false.
	walk := nil.
	walk := [:suite |
		(suite notNil and: [suite body notNil]) ifTrue: [
			suite body do: [:stmt |
				(stmt isKindOf: IfAst) ifTrue: [
					(self ___isTypeCheckingTest___: stmt test)
						ifFalse: [walk value: stmt body].
					walk value: stmt orelse].
				((stmt isKindOf: FunctionDefAst)
					and: [stmt name asSymbol == #'__hash__']) ifTrue: [found := true].
				"``__hash__ = None'' does not count: under an if, as at top
				level, it opts out -- and absent, __eq__ opts out anyway."
				((stmt isKindOf: AssignAst)
					and: [(stmt targets anySatisfy: [:t |
						(t isKindOf: NameAst) and: [t id asSymbol == #'__hash__']])
					and: [((stmt value isKindOf: ConstantAst) and: [stmt value value isNil]) not]])
					ifTrue: [found := true]]]].
	body body do: [:stmt |
		(stmt isKindOf: IfAst) ifTrue: [
			(self ___isTypeCheckingTest___: stmt test)
				ifFalse: [walk value: stmt body].
			walk value: stmt orelse]].
	^ found

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyCanBindDynamically___ [
	"True when this class body can bind a name that NO statement in it names --
	that is, when it calls locals() or vars(), whose answer is a live
	ClassBodyLocals that ``locals()['x'] = 43'' writes through, or a bare
	eval() or exec() directly in the body, which runs with that same mapping as
	its locals (CallAst >> ___classBodyEvalExecCall___, #2341), so
	``exec('c = 3')'' followed by ``d = c + 1'' reads 3.

	It is what CallAst classBodyDynamicLocals carries, and through that what
	decides whether a class-body name read pays for a runtime probe of the
	class's own dynamically-bound names before resolving statically.  Grail's
	static resolution is exact for a body whose bindings are all statements, so
	the probe would be pure cost everywhere else.

	The evidence for locals() and vars() is the scope's MENTION set rather than
	a walk for the call, so it over-approximates: a nested method's own
	locals() call is accumulated outward into the class body's reads and trips
	this too.  That direction is deliberate.  Over-triggering costs one nil
	probe per class-body read and changes no answer; under-triggering would
	silently lose a binding.  eval and exec are far commoner in methods than
	locals() is, so for them the mention only gates a walk for a bare call
	whose scope is this body."

	| reads |
	body ifNil: [^ false].
	"A ``metaclass='' keyword, or a ``**splat'' that may carry one, can hand
	the body a namespace from __prepare__ that ALREADY holds names -- a
	``d['hello'] = 42'' before returning it -- and LOAD_NAME reads them
	(test_metaclass).  So its reads probe the namespace too
	(object >> ___classBodyNameRead___:).  A class whose metaclass is only
	inherited is not covered: nothing at compile time says a base has one."
	(keywords notNil and: [keywords anySatisfy: [:kw |
		kw name isNil or: [kw name asString = 'metaclass']]]) ifTrue: [^ true].
	reads := body reads.
	reads ifNil: [^ false].
	((reads includes: #'locals') or: [reads includes: #'vars']) ifTrue: [^ true].
	((reads includes: #'eval') or: [reads includes: #'exec']) ifFalse: [^ false].
	body ___descendantsDo___: [:n |
		((n isKindOf: CallAst)
			and: [(n function isKindOf: NameAst)
			and: [(#(#'eval' #'exec') includes: n function id asSymbol)
			and: [n arguments size = 1
			and: [n keywords isEmpty
			and: [n ___frameScope___ == self
			and: [n ___enclosingComprehensionTargetNames___ isEmpty]]]]]])
				ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyCanUnbindModule___ [
	"Can this class body leave ``__module__'' unbound -- a ``del __module__'',
	or ``except E as __module__'', whose cleanup deletes it?  Then the class
	build ends by putting it back from the globals' ``__name__'', as CPython's
	type.__new__ does for a namespace without one (#2354;
	object >> ___classBodyRestoreModule___:).

	Both forms declare a write of the name in the body's scope, which is the
	cheap test every other class gets; the walk then tells them from an
	ordinary ``__module__ = ...''.  It may reach into a nested scope, which
	only costs an unneeded restore."

	body isNil ifTrue: [^ false].
	(body writes notNil and: [body writes includes: #'__module__']) ifFalse: [^ false].
	^ body ___anyDescendantSatisfies___: [:n |
		((n isKindOf: ExceptHandlerAst) and: [n name notNil and: [n name asString = '__module__']])
			or: [(n isKindOf: NameAst)
				and: [(n ctx isKindOf: DelAst)
				and: [n id asString = '__module__']]]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyConditionalNames___ [
	"Every name bound inside a top-level class-body ``if'' (either branch,
	recursively) or inside a class-body ``try'' / ``for'' / ``while'' /
	``with'', or by an augmented assignment anywhere.  NameAst needs the set because such a name is usually in
	the per-class dynamic attr store rather than behind an accessor, and
	without it the read falls straight through to module scope.

	All of these are CONDITIONAL in the sense that matters here: whether the
	binding ran is a runtime fact (the branch may not be taken, the loop may
	not iterate, the try may raise before reaching the assignment)."

	| names collect collectStmt |
	names := IdentitySet new.
	collect := nil.
	collectStmt := nil.
	collectStmt := [:stmt |
		(stmt isKindOf: IfAst) ifTrue: [
			collect value: stmt body.
			collect value: stmt orelse].
		"A class-body loop binds its TARGET as well as whatever its body
		assigns -- ``for i in ...:'' leaves ``i'' on the class.  Collected
		through ___addTargetNames___:to:, so an UNPACKING target contributes
		every name it binds: ``for topic, symbols_ in d.items():'' bound both
		on the class and read back neither, because only a bare NameAst
		counted here.  The store side already unpacked correctly, which is what
		made the failure a NameError from a later statement rather than
		anything at the loop itself."
		(stmt isKindOf: ForAst) ifTrue: [
			self ___addTargetNames___: stmt target to: names.
			collect value: stmt body.
			collect value: stmt orelse].
		(stmt isKindOf: WhileAst) ifTrue: [
			collect value: stmt body.
			collect value: stmt orelse].
		"``with X() as c:'' binds c on the class exactly as a loop target does,
		and only the STORE side knew it: W.c read back fine from outside, while
		``c'' inside the with body -- or in any later class-body statement --
		fell through to module scope and raised NameError.  Every item, since
		``with A() as a, B() as b:'' binds both."
		(stmt isKindOf: WithAst) ifTrue: [
			stmt items ifNotNil: [:its |
				its do: [:item |
					self ___addTargetNames___: item optional_vars to: names]].
			collect value: stmt body].
		(stmt isKindOf: TryAst) ifTrue: [
			collect value: stmt body.
			collect value: stmt orelse.
			collect value: stmt finalbody.
			stmt handlers ifNotNil: [:hs |
				hs do: [:h |
					"``except E as e'' binds e for the handler's extent."
					h name ifNotNil: [:n | names add: n asSymbol].
					collect value: h body]]].
		"A ``match'' binds its captures on the class, and whatever its case
		bodies assign; which case ran is a runtime fact, so all of it is
		conditional.  Only the STORE side knew it (a capture goes through
		___classBodyDefinitionalStore___), and a later read emitted a bare
		identifier: ``class C: match 3: case m: pass'' followed by ``j = m''
		failed to compile, ``undefined symbol m''."
		(stmt isKindOf: MatchAst) ifTrue: [
			stmt ___capturedIds___ do: [:id | names add: id asSymbol].
			stmt cases do: [:case | collect value: case body]].
		"A ``type X = ...'' alias binds X as the assignment it carries does
		(TypeAliasAst >> printSmalltalkOn:), through the same definitional
		store, so it is collected as that assignment.  Without it ``type A =
		int'' followed by ``j = A'' failed to compile the same way."
		(stmt isKindOf: TypeAliasAst) ifTrue: [collectStmt value: stmt assign].
		"Under the name the def BINDS, as a nested class's is, since a read
		looks the set up by its mangled name: a private ``def __helper'' in a
		class-body ``if'' binds _K__helper (sortedcontainers' SortedDict)."
		(stmt isKindOf: FunctionDefAst) ifTrue: [
			names add: stmt ___mangledName___ asSymbol].
		(stmt isKindOf: ClassDefAst) ifTrue: [
			names add: (stmt ___manglePrivate___: stmt name) asSymbol].
		"Per TARGET rather than only when every target is a plain name: Python
		binds each name in each target, so ``a, b = pair'' inside a class-body
		loop binds both -- and the old all-or-nothing test collected NEITHER,
		nor did it collect ``x'' from ``x, h.slot = pair''."
		(stmt isKindOf: AssignAst) ifTrue: [
			stmt targets do: [:t | self ___addTargetNames___: t to: names]].
		"``n += 1'' binds n on the class too, from the global n if the class has
		none yet.  Without it a later read, a second ``n += 1'' included, still
		took the global (#3639)."
		(stmt isKindOf: AugAssignAst) ifTrue: [
			self ___addTargetNames___: stmt target to: names].
		((stmt isKindOf: AnnAssignAst)
			and: [(stmt target isKindOf: NameAst) and: [stmt value notNil]]) ifTrue: [
			names add: stmt target id asSymbol].
		"An IMPORT binds a name in the class namespace exactly as an assignment
		does, and both import forms already answer ___boundTargetNames___ for
		precisely this purpose.  Without this clause the STORE landed (see
		StatementAst >> printImportBindingOpenOn:name:) while the READ fell
		through to module scope, so

		    class C:
		        try:      from math import floor
		        except ImportError: value = -1
		        else:     value = floor(3.7)

		bound C.floor and then raised ``name 'floor' is not defined'' on the
		next line.  An import whose name is ALSO a module global read fine, so
		the gap looked like it affected only some imports -- ``import math''
		under a module that had already imported math was indistinguishable
		from working."
		((stmt isKindOf: ImportAst) or: [stmt isKindOf: ImportFromAst]) ifTrue: [
			stmt ___boundTargetNames___ do: [:n | names add: n asSymbol]]].
	collect := [:suite |
		(suite notNil and: [suite body notNil]) ifTrue: [
			suite body do: [:stmt | collectStmt value: stmt]]].
	"A top-level plain unpack is a runtime statement (#2365) but binds its
	names UNCONDITIONALLY, behind the accessors its pairs make, as ``x = v''
	does."
	body body do: [:stmt |
		((stmt isKindOf: IfAst)
			or: [(self ___isClassBodyRuntimeStatement___: stmt)
				and: [((stmt isKindOf: AssignAst) and: [stmt isPlainNameUnpack]) not]]) ifTrue: [
			collectStmt value: stmt]].
	"A WALRUS in the class body binds a class attribute too -- PEP 572 puts the
	binding in the scope containing the comprehension-free expression, and for
	``z = (n := 7) + n'' that scope is the class namespace, so CPython leaves
	both ``n'' and ``z'' in C.__dict__.  It belongs in THIS set rather than
	among the ordinary attributes because whether the binding ran is a runtime
	fact in exactly the sense above: the walrus may sit on the dead side of an
	``and'' / ``or'' / conditional expression and never evaluate.  The store
	side answers it through ___classBodyDefinitionalStore___ (see
	AbstractNode >> emitNameStoreOn:target:rhs:); without the name here the
	READ fell through to module scope and raised NameError one line later."
	names addAll: self ___classBodyWalrusNames___.
	"...but not a name the body declared ``global'' or ``nonlocal''.  Its every
	store goes to the module or the enclosing function (#2353), never to the
	class, so a read of it there has nothing to find: ``nonlocal v; for v in
	...'' wrote v and the next line's read of it raised NameError."
	(body globalNames ifNil: [#()]) do: [:n | names remove: n asSymbol ifAbsent: []].
	(body nonlocalNames ifNil: [#()]) do: [:n | names remove: n asSymbol ifAbsent: []].
	"A nested class the body DELETES is one too: whether the name is bound
	depends on where in the body the read stands.  Read as a plain nested class
	(``class N: ...'', ``del N'', ``seen = N'') it answered the store's nil,
	where CPython goes on to the enclosing scope."
	names addAll: (self ___nestedClassNames___ select: [:n |
		self ___classBodyDeletedNames___ includes: n]).
	^ names

]


{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyDeclaredNamesBoundBy___: stmt [
	"The names this class body declared ``global'' or ``nonlocal'' that stmt
	binds or deletes in the class body's own scope, at any depth, as Symbols:
	___classBodyDeclaredNamesIn___:unbindingOnly:'s, every binder counted."

	^ self ___classBodyDeclaredNamesIn___: stmt unbindingOnly: false

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyDeclaredNamesIn___: aNode unbindingOnly: unbindingOnly [
	"The names this class body declared ``global'' or ``nonlocal'' that aNode
	binds or deletes in the class body's own scope, at any depth, as Symbols.
	With unbindingOnly, only the ones it UNBINDS: a ``del'' and an ``except
	... as'' name, which PEP 3110 deletes when the handler ends.

	Every binder counts, because each one is a store of the name and the
	declaration decides where that store goes (#2353): an assignment or
	unpack target, an augmented one, a ``for'' target, a ``with ... as'' or
	walrus name (Store-context NameAsts), a ``del'' (Del-context), an
	``except ... as'' name, an import, a match capture.  A nested def,
	lambda, class or comprehension is a scope of its own and is not entered;
	a ``def'' or ``class'' of a declared name is not one of these statements
	(it compiles to a method or a nested class, not a store)."

	| declared |
	body isNil ifTrue: [^ IdentitySet new].
	declared := IdentitySet new.
	(body globalNames ifNil: [#()]) do: [:n | declared add: n asSymbol].
	(body nonlocalNames ifNil: [#()]) do: [:n | declared add: n asSymbol].
	declared isEmpty ifTrue: [^ IdentitySet new].
	^ (self ___classBodyNamesIn___: aNode unbindingOnly: unbindingOnly)
		select: [:n | declared includes: n]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyDeclaresElsewhere___: aSymbol [
	"True when this class body declared aSymbol ``global'' or ``nonlocal'' --
	either way the name belongs to an enclosing scope rather than to the class
	namespace."

	body ifNil: [^ false].
	(body globalNames notNil and: [body globalNames includes: aSymbol])
		ifTrue: [^ true].
	^ body nonlocalNames notNil and: [body nonlocalNames includes: aSymbol]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyDeclaresNonlocal___: aSymbol [
	"True when THIS class body declared aSymbol ``nonlocal''."

	body ifNil: [^ false].
	^ body nonlocalNames notNil and: [body nonlocalNames includes: aSymbol]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___classBodyDeclaresOuterBinding___ [
	"A ``global'' or ``nonlocal'' statement at the top level of the class body:
	the emit routes such a name to the module instance or to the enclosing
	method's temp (___emitNonlocalClassCellWrite___:on:), neither of which the
	helper can reach.  A ``nonlocal'' inside one of the body's METHODS needs no
	test here -- the parser strips the name from that method's variables, so it
	arrives as a capture and ___irClassCapturedNames___: sees it."

	| stmts |
	body isNil ifTrue: [^ false].
	stmts := body body.
	(stmts isKindOf: SequenceableCollection) ifFalse: [^ false].
	^ stmts anySatisfy: [:s |
		(s isKindOf: GlobalAst) or: [s isKindOf: NonlocalAst]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyDecoratorScopeWith___: classAttrs [
	"The names a class-body method decorator may read off the class: every def
	and every attribute the body binds.  The decorator pass in
	printSmalltalkRuntimeOn: builds the same set (decoratorScope) and says why."

	| scope |
	scope := IdentitySet new.
	self ___allFunctionDefs___ do: [:d | scope add: d ___mangledName___ asSymbol].
	classAttrs do: [:pair | scope add: pair key asSymbol].
	^ scope

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___classBodyDefines___: aSelector [
	"True when the class body has a ``def'' for aSelector.  Selects on
	FunctionDefAst, so it covers the re-classed forms too -- a @staticmethod /
	@classmethod / @property __hash__ or __eq__ is still that name in the class
	namespace, which is all CPython's rule asks about.  (``methodDefs'' is a
	temp of the emit method, not an instVar, so this cannot use it.)"

	^ self ___allFunctionDefs___ anySatisfy: [:d | d name asSymbol == aSelector]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyDefinesOrBindsDef___: aSelector [
	"___classBodyDefines___:, or a def of aSelector the body binds as a VALUE
	(___classBodyValueBindings___) that no later statement unbinds.  Such a
	def is no method of the class, but its name is in the namespace all the
	same, which is what CPython's __eq__ / __hash__ rule asks about: every
	def of a body that reads its locals() is one (#2840, #3035)."

	| values unbinds |
	(self ___classBodyDefines___: aSelector) ifTrue: [^ true].
	body isNil ifTrue: [^ false].
	values := self ___classBodyValueBindings___.
	values isEmpty ifTrue: [^ false].
	body body doWithIndex: [:stmt :pos |
		((stmt isKindOf: FunctionDefAst)
			and: [stmt name notNil
			and: [stmt name asSymbol == aSelector
			and: [values includes: stmt]]]) ifTrue: [
				unbinds isNil ifTrue: [unbinds := self ___classBodyUnbindPositions___].
				(unbinds at: stmt ___mangledName___ asSymbol otherwise: 0) > pos
					ifFalse: [^ true]]].
	^ false

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyDefSelfAliasNames___ [
	"The names a class body rebinds TO THEMSELVES where the name is already a
	def of that body -- ``plain = plain''.  Answer them as an IdentitySet.

	Deliberately separate from ___classBodyMethodAliases___, which excludes
	these: the delegating method that collection drives would be
	``plain ^ self plain'', an infinite recursion.  But excluding them there
	and nowhere else left them on the class-ATTRIBUTE path, where the stored
	receiver-less BoundMethod shadows the compiled method and mis-binds --
	see classBodyAttributes for the OffsetError that produced.

	CPython evaluates the right-hand side (the function the def bound moments
	ago) and binds it back under the same name, so the statement changes
	nothing; declaring no attribute for it is exact, not a shortcut.

	Every def kind counts -- @staticmethod and @classmethod bind a class-body
	name just as an instance def does, and a self-alias of one is the same
	no-op."

	| defNames result |
	defNames := IdentitySet new.
	self ___allFunctionDefs___ do: [:d | defNames add: d ___mangledName___ asSymbol].
	result := IdentitySet new.
	body body do: [:stmt |
		((stmt isKindOf: AssignAst)
			and: [(stmt value isKindOf: NameAst)
			and: [stmt targets allSatisfy: [:t | t isKindOf: NameAst]]]) ifTrue: [
				stmt targets do: [:t |
					((t id asSymbol == stmt value id asSymbol)
						and: [defNames includes: t id asSymbol])
						ifTrue: [result add: t id asSymbol]]]].
	^ result

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyDeletedNames___ [
	"Names this class body ``del''s, anywhere in it, as Symbols.

	A class-body ``del'' REMOVES the attribute's accessor pair rather than
	nilling its slot -- see object >> ___classBodyDefinitionalDelete___: for why
	nilling is the worse answer.  So an unconditional assignment emitted as a
	direct accessor send (``C x: v'') is only safe while that pair still
	exists, and ``class C: x = 1; del x; x = 2'' -- which CPython leaves with
	C.x == 2 -- died with a doesNotUnderstand on the setter.

	Position is deliberately IGNORED: any del of the name anywhere in the body
	routes every assignment of it through the definitional store, which asks at
	runtime which home the name has.  Over-approximating is free here (the
	store does the same work the accessor send would) and a position-sensitive
	version would have to model which branch ran.

	A name a later ``def'' takes is here too: the def drops what the name held
	(___defsTakingABoundName___), so a value of it has no pair either."

	| names walk |
	names := IdentitySet new.
	self ___defsTakingABoundName___ do: [:def | names add: def ___mangledName___ asSymbol].
	walk := nil.
	walk := [:stmt |
		(stmt isKindOf: DeleteAst) ifTrue: [
			stmt targets ifNotNil: [:ts |
				ts do: [:t | self ___addTargetNames___: t to: names]]].
		#(#body #orelse #finalbody) do: [:sel |
			| vars idx suite |
			vars := stmt class allInstVarNames.
			idx := vars indexOf: sel.
			idx > 0 ifTrue: [
				suite := stmt instVarAt: idx.
				suite ifNotNil: [
					(suite isKindOf: Array)
						ifTrue: [suite do: [:each | walk value: each]]
						ifFalse: [(suite respondsTo: #body)
							ifTrue: [suite body ifNotNil: [:b | b do: [:each | walk value: each]]]]]]].
		(stmt isKindOf: TryAst) ifTrue: [
			stmt handlers ifNotNil: [:hs |
				hs do: [:h | h body ifNotNil: [:hb |
					(hb respondsTo: #body)
						ifTrue: [hb body ifNotNil: [:b | b do: [:each | walk value: each]]]
						ifFalse: [hb do: [:each | walk value: each]]]]]]].
	body body do: [:stmt | walk value: stmt].
	^ names

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyGlobalTargetNames___: stmt [
	"The bare-NAME targets of stmt that this class body declared ``global'',
	as ___classBodyNonlocalTargetNames___ does for ``nonlocal'' -- and for the
	same reason: such a statement assigns the MODULE binding rather than a
	class attribute, so it needs an emit of its own rather than the structural
	class-attribute compile.

	No assignability guard is needed, unlike the nonlocal case: that one has to
	prove Grail HAS a temp for the name in the enclosing scope, whereas a
	module binding is reached through the module instance (or, in a doit, the
	scope handle) and is always writable."

	| targets globals |
	globals := (body notNil and: [body globalNames notNil])
		ifTrue: [body globalNames]
		ifFalse: [^ #()].
	globals isEmpty ifTrue: [^ #()].
	targets := (stmt isKindOf: AssignAst)
		ifTrue: [stmt targets]
		ifFalse: [(stmt isKindOf: AugAssignAst)
			ifTrue: [Array with: stmt target]
			ifFalse: [^ #()]].
	"Only a statement EVERY target of which is a declared bare name: one that
	also binds a class name (``g = y = v'') or unpacks (``g, y = v'') is a
	runtime statement instead (___isClassBodyDeclaredNameStatement___:),
	whose stores each find their own scope.  Emitted here, outside the
	class-body runtime class, ``y'' had no binding at all -- an undefined
	symbol that failed the whole module (#2353)."
	(targets allSatisfy: [:t |
		(t isKindOf: NameAst) and: [self ___classBodyDeclaresElsewhere___: t id asSymbol]])
			ifFalse: [^ #()].
	^ (targets select: [:t |
		(t isKindOf: NameAst) and: [globals includes: t id asSymbol]])

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___classBodyHelperTemps___ [
	"The codegen HELPER temps (``___t_N'') that this class body's own scope
	allocated -- the chained-comparison operand caches and their kin, handed
	out by BlockAst >> allocateTemp to whatever node asked, which walks up to
	the nearest enclosing BlockAst and for a class-body expression that is the
	class body itself.

	They are genuine Smalltalk locals and never Python names, so unlike the
	body's Python bindings (which are class ATTRIBUTES, reached through
	accessors) they must be declared as temps wherever the body's statements
	land.  ClassDefAst inlines those statements into the enclosing method, so
	the declaration goes on the block that wraps the whole class emit.

	SORTED, not in Set order: a Set's enumeration order is not stable across
	platforms, and generated source that differs between Linux and Darwin
	makes every downstream diff unreadable."

	| vars |
	body ifNil: [^ #()].
	vars := body variables.
	vars ifNil: [^ #()].
	^ (vars select: [:each | each asString beginsWith: '___t_'])
		asSortedCollection: [:a :b | a asString <= b asString]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyLocalsKeyOf___: aTarget [
	"The name ``del locals()[''f'']'' or ``del vars()[''f'']'' takes out of
	this class body's namespace, as a Symbol, when aTarget is such a
	subscript with a constant string key; else nil.  The key is the name as
	the namespace holds it, so it is not mangled."

	| call key |
	(aTarget isKindOf: SubscriptAst) ifFalse: [^ nil].
	call := aTarget value.
	((call isKindOf: CallAst)
		and: [(call function isKindOf: NameAst)
		and: [(#( #locals #vars ) includes: call function id asSymbol)
		and: [(call arguments isNil or: [call arguments isEmpty])
		and: [call keywords isNil or: [call keywords isEmpty]]]]]) ifFalse: [^ nil].
	key := aTarget slice.
	((key isKindOf: ConstantAst) and: [key value isKindOf: CharacterCollection])
		ifFalse: [^ nil].
	^ key value asSymbol

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyMethodAliases___ [
	"Class-body simple assignments that alias a SIBLING instance method --
	``__ne__ = __lt__ = __le__ = __gt__ = __ge__ = __eq__'' (test_heapq's
	CmpErr) or ``bar = foo''.  Answer an OrderedCollection of
	(aliasNameSymbol -> originalFunctionDefAst) in source order.

	Such an alias MUST become a real delegating method, not a class
	attribute: the class-attribute path stores a receiver-less BoundMethod
	that (1) is invisible to operator dispatch -- ``a < b'' sends #__lt__:,
	which resolves only to compiled methods, not to attributes -- and (2)
	mis-binds when read and called through an instance (OffsetError).
	Restricted to NON-varargs instance methods (the aliased selector arity
	must be known to emit the delegating header); @staticmethod /
	@classmethod and varargs defs are left on the class-attribute path."

	| defsByName aliases |
	defsByName := IdentityDictionary new.
	self instanceMethodDefs do: [:d |
		"A DECORATED def is not a plain method at runtime -- the decorator
		replaces it with an object, and ``b = a'' must bind THAT object, which is
		what CPython does because the decorator has already run by then.  A
		delegating method would call the undecorated compiled method instead, so
		``b'' answered an UnboundMethod where ``a'' answered a
		functools.cached_property.  Left on the class-attribute path, where the
		alias is re-pointed after the decorators run."
		(d compilesAsVarargs not and: [d applicableMethodDecorators isEmpty])
			ifTrue: [defsByName at: d ___mangledName___ asSymbol put: d]].
	aliases := OrderedCollection new.
	body body doWithIndex: [:stmt :pos |
		((stmt isKindOf: AssignAst)
			and: [(stmt value isKindOf: NameAst)
			and: [(stmt targets allSatisfy: [:t | t isKindOf: NameAst])
			and: [(self ___classBodyName___: stmt value id asSymbol isReboundAfter: pos) not]]]) ifTrue: [
				| origDef |
				origDef := defsByName at: stmt value id asSymbol ifAbsent: [nil].
				origDef ifNotNil: [
					stmt targets do: [:t |
						"skip a self-alias, a name that is itself a def (the real
						method wins), and one a later statement binds again (``b = a''
						and then ``@staticmethod def b'')"
						((t id asSymbol == stmt value id asSymbol)
							or: [(defsByName includesKey: t id asSymbol)
							or: [self ___classBodyName___: t ___mangledId___ asSymbol isReboundAfter: pos]]) ifFalse: [
								aliases add: t id asSymbol -> origDef]]]]].
	^ aliases

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyName___: aSymbol isReboundAfter: aPosition [
	"Does a class-body statement AFTER position aPosition bind aSymbol again?

	An alias ``b = a'' of a sibling def is compiled two ways that both assume
	``a'' ends the body meaning what it meant at the alias: as a delegating
	method (``b ^ self a''), or re-pointed after the decorators run, reading
	``a'' then.  Right for a DECORATED ``a'' -- by CPython's order the decorator
	had already run when the alias did -- and wrong when a LATER statement
	rebinds ``a'':

	    f = __repr__
	    __repr__ = recursive_repr()(__repr__)

	CPython's ``f'' is the original function; both of Grail's forms made it the
	wrapper (test_reprlib's test__wrapped__, ``X.f is X.__repr__.__wrapped__'').
	An alias whose target is rebound later is therefore left as an ordinary
	class attribute, evaluated where it stands."

	| rebound |
	rebound := false.
	body body doWithIndex: [:stmt :pos |
		(pos > aPosition and: [(stmt ___boundTargetNames___ includes: aSymbol)
			and: [((stmt isKindOf: AssignAst)
				and: [(stmt value isKindOf: NameAst) and: [stmt value id asSymbol == aSymbol]]) not]])
			ifTrue: [rebound := true]].
	^ rebound

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyNamesIn___: aNode unbindingOnly: unbindingOnly [
	"The names aNode binds or deletes in the class body's own scope, at any
	depth, as Symbols (as written, unmangled).  With unbindingOnly, only the
	ones it UNBINDS: a ``del'' and an ``except ... as'' name, which PEP 3110
	deletes when the handler ends.

	Every binder counts: an assignment or unpack target, an augmented one, a
	``for'' target, a ``with ... as'' or walrus name (Store-context NameAsts),
	a ``del'' (Del-context), an ``except ... as'' name, an import, a match
	capture.  A nested def, lambda, class or comprehension is a scope of its
	own and is not entered; nor is aNode itself when it is one, so a ``def''
	or ``class'' statement answers none (its own name is the caller's to
	add).  ___classBodyDeclaredNamesIn___:unbindingOnly: is this, narrowed to
	the names the body declared ``global'' or ``nonlocal''."

	| found walk |
	found := IdentitySet new.
	walk := nil.
	walk := [:node |
		(node isKindOf: NameAst)
			ifTrue: [
				((node ctx isKindOf: DelAst)
					or: [unbindingOnly not and: [node ctx isKindOf: StoreAst]])
						ifTrue: [found add: node id asSymbol]]
			ifFalse: [
				(node isKindOf: ExceptHandlerAst) ifTrue: [
					node name ifNotNil: [:n | found add: n asSymbol]].
				unbindingOnly ifFalse: [
					((node isKindOf: ImportAst) or: [node isKindOf: ImportFromAst]) ifTrue: [
						node ___boundTargetNames___ do: [:n | found add: n asSymbol]].
					(node isKindOf: MatchAst) ifTrue: [
						node ___capturedIds___ do: [:n | found add: n asSymbol]]].
				((node isKindOf: FunctionDefAst) or: [(node isKindOf: LambdaAst)
					or: [(node isKindOf: ClassDefAst) or: [(node isKindOf: ListCompAst)
					or: [(node isKindOf: SetCompAst) or: [(node isKindOf: DictCompAst)
					or: [node isKindOf: GeneratorExpAst]]]]]]) ifFalse: [
						2 to: node class instSize do: [:i |
							| v |
							v := node instVarAt: i.
							(v isKindOf: AbstractNode)
								ifTrue: [walk value: v]
								ifFalse: [
									((v isKindOf: SequenceableCollection)
										and: [(v isKindOf: CharacterCollection) not]) ifTrue: [
											v do: [:each |
												(each isKindOf: AbstractNode)
													ifTrue: [walk value: each]]]]]]]].
	walk value: aNode.
	^ found

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyNamesRebindBy___: stmt [
	"The names the top-level class-body statement stmt binds or deletes, as the
	class holds them (private ones mangled): the names of the defs and nested
	classes in it, at any depth of ``if'', loop, ``try'' and ``with'', and every
	name a store in it binds (___classBodyNamesIn___:unbindingOnly:).  What
	___methodAttributeAssigns___ asks to tell when a def's name stops naming
	the def, and ___defsTakingABoundName___ to tell what a def replaces."

	| names |
	((stmt isKindOf: FunctionDefAst) or: [stmt isKindOf: ClassDefAst])
		ifTrue: [^ stmt ___boundTargetNames___].
	names := (self ___classBodyNamesIn___: stmt unbindingOnly: false)
		collect: [:n | (stmt ___manglePrivate___: n) asSymbol].
	stmt ___descendantsDo___: [:node |
		(((node isKindOf: FunctionDefAst) or: [node isKindOf: ClassDefAst])
			and: [node ___frameScope___ == self])
				ifTrue: [names addAll: node ___boundTargetNames___]].
	^ names

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyNonlocalTargetNames___: stmt [
	"The bare-NAME targets of stmt that this class body declared ``nonlocal'',
	or an empty collection when there are none.

	Such a statement assigns the ENCLOSING function's binding rather than a
	class attribute, so it needs the enclosing-scope emit rather than the
	structural class-attribute compile -- see the third body pass in
	printSmalltalkRuntimeOn:.

	Handles the two forms that can carry a bare-name target: ``x = v'' and
	``x += v''.  An AugAssignAst is the one that made the gap visible, since it
	implements neither ___boundTargetNames___ nor classBodyAttributePairs and so
	is invisible to every other class-body scan; the plain-assign case was
	worse than invisible, binding a class attribute of the same name."

	| targets nonlocals |
	nonlocals := (body notNil and: [body nonlocalNames notNil])
		ifTrue: [body nonlocalNames]
		ifFalse: [^ #()].
	nonlocals isEmpty ifTrue: [^ #()].
	targets := (stmt isKindOf: AssignAst)
		ifTrue: [stmt targets]
		ifFalse: [(stmt isKindOf: AugAssignAst)
			ifTrue: [Array with: stmt target]
			ifFalse: [^ #()]].
	"Only when every target is a declared bare name, as
	___classBodyGlobalTargetNames___: says."
	(targets allSatisfy: [:t |
		(t isKindOf: NameAst) and: [self ___classBodyDeclaresElsewhere___: t id asSymbol]])
			ifFalse: [^ #()].
	^ (targets select: [:t |
		(t isKindOf: NameAst) and: [nonlocals includes: t id asSymbol]])

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyOrderedRuntimeStatements___ [
	"The class-body statements that must be emitted AT THEIR OWN SOURCE
	POSITION, interleaved with the attribute stores rather than in a pass after
	them, as (sourcePosition -> statement) associations in body order.
	printSmalltalkRuntimeOn: flushes them.

	Position matters for every one of them because each can change what a LATER
	attribute value reads -- which a trailing pass, running once every attribute
	has been computed, cannot do:

	  * a ``global''-declared assignment (``global g; g = 2; y = g'' must leave
	    y == 2; with a trailing pass it answered 1, which is how this regressed
	    test_listcomps' test_explicit_global once already)
	  * an assignment through a SUBSCRIPT (``locals()['x'] = 43; y = x'', and
	    ``d = {}; d['a'] = 1; k = d['a']'' -- both statements Grail dropped
	    entirely, leaving the write undone and no error anywhere), and every
	    other assignment the attribute pairs cannot express: through an
	    attribute, a chain with a target that is not a name, a starred or
	    mixed unpack, an augmented store through an attribute or subscript
	    (___isClassBodyRuntimeStatement___:, #2304, #2340)
	  * ``del x'', which unbinds a name a later attribute may read
	  * an assignment to a name the body declared ``nonlocal''.  It writes the
	    ENCLOSING function's binding, and a later attribute may read it:

	        def f():
	            y = 1
	            class C:
	                nonlocal y
	                y = 2
	                vals = [(x, y) for x in range(2)]

	    CPython gives vals == [(0, 2), (1, 2)].  With the write in a trailing
	    pass the comprehension still saw y == 1 and answered [(0, 1), (1, 1)]
	    (test_listcomps test_in_class_scope_with_nonlocal).
	  * an ``if'', and the try/for/while/with/augassign/bare-expression set
	    ___isClassBodyRuntimeStatement___: covers.  These ran in a trailing pass
	    until the loop that DEFINES a name met the attribute that READS it:

	        class Period(timedelta, Enum):
	            Period = vars()
	            for i in range(32):
	                Period['day_%d' % i] = i, 'day'
	            OneDay = day_1

	    ``OneDay = day_1'' was emitted before the loop it depends on, so the
	    name resolved through to the module and raised NameError (test_enum
	    TestSpecial.test_ignore).  The dynamic read was already in place and
	    correct -- what was wrong was WHEN it ran.
	  * ``f.attr = value'' on a sibling def (___methodAttributeAssigns___),
	    which a later statement reads back off the function: ``f.mark = 1;
	    seen = f.mark'' raised AttributeError while the store waited for the
	    body to finish (emitMethodAttributeAssign:on:).  It is a runtime
	    statement like any other attribute store; only its emit differs.
	  * ``Inner.x = 1'' on a nested class.  That one ran in a pass of its own
	    after the body, once the nested classes it mutates were built, so a
	    later ``seen = Inner.x'' read nothing.  A nested class is built at its
	    own position now (___isClassBodyNamespaceBinding___:), so the store
	    joins the others.

	CPython executes a class body top to bottom, once, so source order is not a
	refinement here but the algorithm."

	| result |
	result := OrderedCollection new.
	body ifNil: [^ result].
	body body doWithIndex: [:stmt :pos |
		((self ___classBodyGlobalTargetNames___: stmt) isEmpty not
			or: [(self ___classBodyNonlocalTargetNames___: stmt) isEmpty not
			or: [(self ___isClassBodyDeleteStatement___: stmt)
			or: [(stmt isKindOf: IfAst)
			or: [(self ___isClassBodyNamespaceBinding___: stmt)
			or: [(self ___isClassBodyRuntimeStatement___: stmt)
			or: [self ___isClassBodyDeclaredBinding___: stmt]]]]]])
				ifTrue: [result add: pos -> stmt]].
	^ result

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___classBodyOuterBindingUnreachableNames___: localNames [
	"The class-body ``global'' / ``nonlocal'' names the method-local class
	helper cannot reach, which is what the refusal is actually about.

	Reachable, and so NOT answered here:

	  * every ``global'' name -- a module binding, stored through the module
	    instance, which the helper names exactly as the enclosing scope would;
	  * ``__class__'' -- the class's own implicit cell
	    (___emitNonlocalClassCellWrite___:on:), needing nothing from the frame;
	  * any ``nonlocal'' name that is CARRIED, since the frame hands in a
	    setter block for it.

	What is left is a ``nonlocal'' name with no carried setter: the helper has
	no way to write the enclosing binding, and emitting the bare assignment
	would write its own seeded copy and silently drop the write."

	| carried bad |
	body ifNil: [^ #()].
	(body body isKindOf: SequenceableCollection) ifFalse: [^ #()].
	carried := self ___irCarriedCaptureNames___: localNames.
	bad := OrderedCollection new.
	body body do: [:st |
		(st isKindOf: NonlocalAst) ifTrue: [
			(st names ifNil: [#()]) do: [:n |
				(n asString = '__class__'
					or: [carried anySatisfy: [:c | c asString = n asString]])
					ifFalse: [bad add: n asSymbol]]]].
	^ bad

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodySeesItsLocals___ [
	"True when a statement of this body, in the body's own scope, calls
	locals(), a no-argument vars(), or a bare eval() or exec() -- one that runs
	with the body's namespace as its locals.  Each can unbind a name no
	statement names: ``exec(''del f'')'', ``ns = locals(); del ns[''f'']'',
	``locals().pop(''f'')'' (#2840).  So ___classBodyValueBindings___ binds
	every top-level def of such a body as a value, which those deletes take
	back as CPython's do, dunder and sunder defs included (#3035).

	Narrower than ___classBodyCanBindDynamically___ in two ways.  A metaclass
	keyword does not count: its __prepare__ namespace can hold names before the
	body runs, but nothing hands the body's defs to code that can delete them.
	And the call has to be the body's own: a method's locals() is in the
	scope's mention set too, and would make every def of a class with such a
	method a closure.  A comprehension's is not the body's either: CPython
	runs a class-body comprehension in a scope of its own.

	A call in a top-level def's or class's header -- ``def m(self,
	k=eval(''a''))'' -- does not count.  Deleting a def from there is no
	shape anyone writes, and a def built as a value evaluates its defaults
	outside the class namespace, so the eval would no longer see ``a''."

	| reads |
	body ifNil: [^ false].
	reads := body reads.
	reads ifNil: [^ false].
	(#(#'locals' #'vars' #'eval' #'exec') anySatisfy: [:n | reads includes: n])
		ifFalse: [^ false].
	body body do: [:stmt |
		((stmt isKindOf: FunctionDefAst) or: [stmt isKindOf: ClassDefAst]) ifFalse: [
			stmt ___descendantsDo___: [:n |
				((n isKindOf: CallAst)
					and: [(n function isKindOf: NameAst)
					and: [n ___frameScope___ == self
					and: [n ___enclosingComprehensionTargetNames___ isEmpty
					and: [| name |
						name := n function id asSymbol.
						(name == #'locals')
							or: [(name == #'vars' and: [n arguments isEmpty and: [n keywords isEmpty]])
							or: [(#(#'eval' #'exec') includes: name)
								and: [n arguments size = 1 and: [n keywords isEmpty]]]]]]]])
						ifTrue: [^ true]]]].
	^ false

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyUnbindPositions___ [
	"name -> the position of the LAST top-level statement of this body that
	unbinds the name, as Symbols mangled as the class holds them: a ``del''
	at any depth of ``if'', loop, ``try'' and ``with'' (and an ``except ...
	as'' name, which PEP 3110 deletes when the handler ends), and ``del
	locals()[''name'']'' or ``del vars()[''name'']'' with a constant key.
	What ___classBodyValueBindings___ asks to tell a def the body takes back.

	Only a ``del'' or a compound statement can unbind a name, so no other
	statement is walked."

	| result |
	result := IdentityKeyValueDictionary new.
	body isNil ifTrue: [^ result].
	body body doWithIndex: [:stmt :pos |
		((stmt isKindOf: DeleteAst)
			or: [(stmt isKindOf: IfAst) or: [(stmt isKindOf: ForAst)
			or: [(stmt isKindOf: WhileAst) or: [(stmt isKindOf: TryAst)
			or: [(stmt isKindOf: WithAst) or: [stmt isKindOf: MatchAst]]]]]]) ifTrue: [
				(self ___classBodyNamesIn___: stmt unbindingOnly: true) do: [:n |
					result at: (stmt ___manglePrivate___: n) asSymbol put: pos].
				stmt ___descendantsDo___: [:node |
					((node isKindOf: DeleteAst) and: [node ___frameScope___ == self]) ifTrue: [
						node deletedTargets do: [:t |
							(self ___classBodyLocalsKeyOf___: t) ifNotNil: [:k |
								result at: k put: pos]]]]]].
	^ result

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyValueBindings___ [
	"The top-level ``def'' and ``class'' statements of this body that bind
	their name as a VALUE, at their own position, rather than compiling to a
	method of the class or a nested class it holds for good (#2402, #2430):

	  * a ``def'' whose name a LATER statement of the body unbinds
	    (___classBodyUnbindPositions___): ``def f(self): ...; g = f; del f''.
	    Compiled to a method, it had no binding for the ``del'' to take, so the
	    statement was dropped and the class kept f.  A def AFTER the last
	    ``del'' of its name keeps the method: ``del f; def f'' ends with f.
	  * a ``def'' or ``class'' of a name the body declares ``global'' or
	    ``nonlocal''.  Its binding is the module's or the enclosing function's,
	    never the class's, and compiled to a method or nested class it bound
	    the class instead.
	  * every ``def'' of a body that calls locals(), vars(), eval() or exec()
	    in its own scope (___classBodySeesItsLocals___, #2840).  Such a body
	    can unbind a def no statement names -- ``exec(''del f'')'',
	    ``locals().pop(''f'')'' -- and only a value binding is there to take.
	    Dunder and sunder defs too: an enum finds its ``__new__'',
	    ``__init__'', ``_missing_'' and ``_generate_next_value_'' as values
	    as well as methods (#3035), so ``exec(''del __init__'')'' takes
	    __init__ away as it does in CPython.
	  * a ``def __qualname__'' (#3252).  type.__new__ makes the namespace's
	    ``__qualname__'' the class's qualified name and refuses anything but a
	    str; compiled to a method, the def bound nothing and the class was
	    built.  As a value it reaches the definitional store, which refuses it.
	  * a ``def _'' (#2613).  ``_'' is no Smalltalk identifier, so the parser
	    names the def ``___unused___'' or a numbered ``___unusedN___''
	    (PythonParser >> underscoreDefName), and compiled to a method of that
	    selector it left the class no attribute ``_''.  Built as a value it is
	    stored through the definitional store, which keeps it under ``_''.

	Such a statement is a RUNTIME statement of the walk, as a def in a
	class-body ``try'' is: the function or class is built where it stands and
	stored through the definitional store (FunctionDefAst >>
	printSmalltalkClassBodyRuntimeDefOn:, ___emitIRClassBodyRuntimeDefOn___:),
	or for a declared name through the module or the enclosing function
	(___isClassBodyDeclaredBinding___:).  So it is no def of the method tables
	(___allFunctionDefs___, ___compiledDefsOfKind___) and no nested class the
	class holds (___nestedClassNames___).

	A ``del'' of a nested class needs none of this: it is a value in the
	class's holder already, which the ``del'' takes away.

	Asked by the method tables and by every name read that crosses the class
	(AbstractNode >> ___headerLocalBeyondClass___:), so it is remembered on
	the node: the answer is the tree's alone.  Not in the session's compile
	context, which outlives the compile and would keep every class's tree."

	| result unbinds seesLocals |
	body isNil ifTrue: [^ IdentitySet new].
	(self dynamicInstVarAt: #'___classBodyValueBindings___') ifNotNil: [:known | ^ known].
	result := IdentitySet new.
	self dynamicInstVarAt: #'___classBodyValueBindings___' put: result.
	unbinds := nil.
	seesLocals := nil.
	body body doWithIndex: [:stmt :pos |
		(((stmt isKindOf: FunctionDefAst) or: [stmt isKindOf: ClassDefAst])
			and: [stmt name notNil]) ifTrue: [
				((self ___classBodyDeclaresElsewhere___: stmt name asSymbol)
					or: [(stmt isKindOf: FunctionDefAst)
						and: [(NameAst ___isUnderscoreBinding___: stmt name)
							or: [stmt name asString = '__qualname__']]])
					ifTrue: [result add: stmt]
					ifFalse: [
						(stmt isKindOf: FunctionDefAst) ifTrue: [
							seesLocals isNil ifTrue: [seesLocals := self ___classBodySeesItsLocals___].
							seesLocals
								ifTrue: [result add: stmt]
								ifFalse: [
									unbinds isNil ifTrue: [unbinds := self ___classBodyUnbindPositions___].
									(unbinds at: stmt ___mangledName___ asSymbol otherwise: 0) > pos
										ifTrue: [result add: stmt]]]]]].
	^ result

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classBodyWalrusNames___ [
	"Every name a walrus binds directly in this class body, as an IdentitySet.

	``Directly'' is the whole point: the walk stops at a nested def's,
	lambda's or class's body, because a walrus inside one of those binds
	in THAT scope and has an ordinary Smalltalk temp waiting for it.  It goes on
	into a def's decorators and defaults and a lambda's defaults, which the
	class body evaluates: ``g = lambda v=(w := label): v'' binds ``w'' here
	(#2345).  A walrus inside a COMPREHENSION in
	a class body is a SyntaxError in CPython and NamedExprAst raises it, so
	whether this collects the name is immaterial.

	Feeds the conditional-name read path and the early ___dynInstVars___ holder
	emit -- the two things a class-body binding with no accessor pair needs."

	| names |
	names := IdentitySet new.
	body ifNil: [^ names].
	self ___collectClassBodyWalrusNamesIn___: body body into: names.
	^ names

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___classCellIsRebindable___ [
	"Does anything inside this class rebind its ``__class__'' cell?

	True when the subtree contains a class body declaring ``nonlocal
	__class__'' -- the one construct that can make a method's ``__class__''
	differ from the class itself:

	    class Host:
	        def m(self):
	            class X:
	                nonlocal __class__
	                __class__ = 42     # Host's methods now read 42

	Answered by a SUBTREE WALK, before any method source is generated, because
	the answer has to be known when the FIRST method is emitted and the write
	that reveals it may sit in the last.  Over-approximates on purpose: it does
	not check that a FUNCTION separates the inner class body from this one (the
	condition under which the nonlocal actually targets THIS class's cell).  A
	false positive costs one extra send per ``__class__'' read in this class
	and changes no answer; a false negative would silently drop a binding.

	The corpus-wide cost is nil -- no module outside test_super contains the
	construct, so every other class emits exactly what it emitted before.

	Also true when a METHOD declares it, which is the OTHER construct that can
	move the cell:

	    class X:
	        def f(self):
	            nonlocal __class__
	            del __class__      # X's methods now read nothing at all

	A method reaches the same shared cell the nested class body does -- it
	writes or empties it for every method of the class, not just its own frame
	-- so the reads have to consult the cell for this shape too.  Only a def
	that DECLARES the name nonlocal counts: a bare ``__class__'' inside a method
	is an ordinary lexical read and is exactly the case this predicate exists to
	keep cheap."

	body ifNil: [^ false].
	^ body ___anyDescendantSatisfies___: [:n |
		((n isKindOf: ClassDefAst)
			and: [n ___classBodyDeclaresNonlocal___: #'__class__'])
		or: [(n isKindOf: FunctionDefAst)
			and: [n body notNil
			and: [n body nonlocalNames notNil
			and: [n body nonlocalNames includes: #'__class__']]]]]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___classHeaderTemps___ [
	"The temps the class HEADER is evaluated into -- see printClassHeaderOn:.

	The bases get one for the list as written whenever there is a base at all,
	and a second for the list after PEP 560 substitution when there is more than
	one.  A SOLE base is hoisted too, although the superclass is its only other
	reader: __prepare__ is handed the bases, and it can only be handed a value
	that was evaluated once, before the keywords.  Its substitution stays where
	it was, in ___subclass___ (see object >> ___grailPrepareBases___:).  Every
	keyword gets one, the metaclass included, because each keyword has more than
	one consumer or is consumed after the body when CPython evaluates it before."

	| temps |
	temps := OrderedCollection new.
	(bases notNil and: [bases notEmpty]) ifTrue: [temps add: '___hdrBases___'].
	(bases notNil and: [bases size > 1 or: [self ___hasStarredBase___]])
		ifTrue: [temps add: '___hdrResolved___'].
	keywords isNil ifFalse: [
		1 to: keywords size do: [:i | temps add: (self ___hdrKeywordTempAt___: i)]].
	self ___hasKeywordSplat___ ifTrue: [temps add: '___hdrKwAll___'].
	^ temps

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___closureCellSetterNames___ [
	"The enclosing-function variables this class statement stores a SETTER
	cell for: every one its methods read (CallAst classCapturedNames), then
	any one they only write -- each once.

	All of them and not only the written ones, so that
	``m.__closure__[i].cell_contents = v'' writes the binding for a name the
	methods only read, as CPython's does (#2919, ___emitClosureCellStoresOn:
	className:saved:savedWrite:)."

	| names |
	names := OrderedCollection new.
	(CallAst classCapturedNames ifNil: [#()]) do: [:cap |
		(names includes: cap asSymbol) ifFalse: [names add: cap asSymbol]].
	(CallAst classCapturedWriteNames ifNil: [#()]) do: [:cap |
		(names includes: cap asSymbol) ifFalse: [names add: cap asSymbol]].
	^ names

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___codeTableKeyFor___: aDef [
	"The ___methodCodeTable___ key for aDef: the selector its UnboundMethod
	looks itself up by.  A property's setter and deleter compile under their own
	selectors -- ``___propSetter_x'' / ``___propDeleter_x'' -- and keyed by the
	bare name instead, a setter's entry overwrote its getter's and was then never
	found: ``C.p.fset.__code__'' raised, so
	inspect.isfunction refused the def a setter's inner decorator receives
	(SQLAlchemy's ``@p.setter @util.deprecated(...)'', at sqlalchemy.orm
	import), and ``C.p.fget.__code__'' was the setter's."

	(self ___isRedirectedAccessor___: aDef)
		ifTrue: [^ self ___redirectedAccessorNameFor___: aDef].
	"The name as the class binds it, so a private def's is mangled: under the
	written ``__p'' its handle, whose selector is ``_C__p'', never found it, and
	``C._C__p.__code__'' raised."
	^ aDef ___mangledName___ asString

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___collectClassBodyWalrusNamesIn___: aNode into: names [
	"Depth-first walk of aNode collecting NamedExprAst name targets, stopping
	at every scope boundary.  Enumerates instance variables rather than knowing
	each AST class's shape, like ___anyDescendantSatisfies___:, so a new node
	type is covered without being taught here; ``parent'' is skipped because it
	points UP and following it would never terminate."

	aNode isNil ifTrue: [^ self].
	(aNode isKindOf: AbstractNode) ifFalse: [
		((aNode isKindOf: Collection) and: [(aNode isKindOf: CharacterCollection) not])
			ifTrue: [aNode do: [:each | self ___collectClassBodyWalrusNamesIn___: each into: names]].
		^ self].
	((aNode isKindOf: NamedExprAst) and: [aNode target isKindOf: NameAst])
		ifTrue: [names add: aNode target id asSymbol].
	"A def's, lambda's or nested class's BODY is its own scope; the rest of it
	-- decorators, defaults, bases, keywords -- is evaluated here.  (A walrus in
	an annotation is a SyntaxError.)"
	aNode class allInstVarNames doWithIndex: [:ivarName :i |
		| v |
		v := aNode instVarAt: i.
		(ivarName == #'parent'
			or: [(aNode ___functionBodyHolds___: v)
			or: [(aNode isKindOf: ClassDefAst) and: [v == aNode body]]]) ifFalse: [
				self ___collectClassBodyWalrusNamesIn___: v into: names]].

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___collectSelfAttrWrites___: aValue self: selfName into: names [
	"___inferredSlotNames___'s walk: reflective over each node's instance
	variables (skipping ``parent'', which walks back up), through collections
	-- the shape of FunctionDefAst >> ___irNodeContainsClassDef___: -- adding
	the mangled attribute of every AttributeAst in Store or Del context whose
	receiver is the NameAst selfName.  Stops at a nested def, lambda or class."

	aValue isNil ifTrue: [^ self].
	aValue isString ifTrue: [^ self].
	((aValue isKindOf: FunctionDefAst)
		or: [(aValue isKindOf: LambdaAst) or: [aValue isKindOf: ClassDefAst]]) ifTrue: [^ self].
	(aValue isKindOf: AttributeAst) ifTrue: [
		(((aValue ctx isKindOf: StoreAst) or: [aValue ctx isKindOf: DelAst])
			and: [(aValue value isKindOf: NameAst)
			and: [aValue value id asSymbol == selfName]]) ifTrue: [
				| sym |
				sym := aValue ___mangledAttr___ asSymbol.
				(names includes: sym) ifFalse: [names add: sym]].
		^ self ___collectSelfAttrWrites___: aValue value self: selfName into: names].
	(aValue isKindOf: AbstractNode) ifTrue: [
		aValue class allInstVarNames doWithIndex: [:nameSym :i |
			nameSym == #parent ifFalse: [
				self ___collectSelfAttrWrites___: (aValue instVarAt: i) self: selfName into: names]].
		^ self].
	(aValue isKindOf: Collection) ifTrue: [
		aValue do: [:each | self ___collectSelfAttrWrites___: each self: selfName into: names]].
	^ self

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___collectStaticAttributes___: aValue inFunction: inFunction into: names [
	"___staticAttributeNames___'s walk -- the reflective descent
	___collectSelfAttrWrites___:self:into: uses, skipping ``parent''."

	aValue isNil ifTrue: [^ self].
	aValue isString ifTrue: [^ self].
	(aValue isKindOf: ClassDefAst) ifTrue: [^ self].
	((aValue isKindOf: FunctionDefAst) or: [aValue isKindOf: LambdaAst]) ifTrue: [
		aValue class allInstVarNames doWithIndex: [:nameSym :i |
			nameSym == #parent ifFalse: [
				self ___collectStaticAttributes___: (aValue instVarAt: i) inFunction: true into: names]].
		^ self].
	(inFunction and: [(aValue isKindOf: AttributeAst)
		and: [(aValue ctx isKindOf: StoreAst)
		and: [(aValue value isKindOf: NameAst)
		and: [aValue value id asString = 'self']]]])
			ifTrue: [names add: aValue attr asString].
	(aValue isKindOf: AbstractNode) ifTrue: [
		aValue class allInstVarNames doWithIndex: [:nameSym :i |
			nameSym == #parent ifFalse: [
				self ___collectStaticAttributes___: (aValue instVarAt: i) inFunction: inFunction into: names]].
		^ self].
	(aValue isKindOf: Collection) ifTrue: [
		aValue do: [:each | self ___collectStaticAttributes___: each inFunction: inFunction into: names]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___compileClassSide___: aSource on: classVarName emitter: e [
	"``<cls> @env0:class ___compileMethod: '<aSource>' category: 'Grail-IR
	Text Sources'.''"

	e statement: [
		e send: #'___compileMethod:category:' env: nil
			to: [e send: #class env: 0 to: [e var: classVarName]]
			with: {[e string: aSource]. [e string: 'Grail-IR Text Sources']}]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___compiledDefsOfKind___: aDefClass [
	"This body's defs of one kind -- instance, class or static -- that compile
	as methods, in source order: not @typing.overload's stubs, and not a def a
	later one of the name replaces before anything has read it
	(___isReplacedUnread___:), and not one the body binds as a value
	(___classBodyValueBindings___)."

	| seen repeated values |
	seen := IdentitySet new.
	repeated := IdentitySet new.
	values := self ___classBodyValueBindings___.
	body body do: [:stmt |
		(stmt isKindOf: FunctionDefAst) ifTrue: [ | nm |
			nm := stmt ___mangledName___ asSymbol.
			(seen includes: nm) ifTrue: [repeated add: nm] ifFalse: [seen add: nm]]].
	^ body body select: [:stmt |
		(stmt isKindOf: aDefClass)
			and: [(values includes: stmt) not
			and: [stmt isOverloadStub not
			and: [((repeated includes: stmt ___mangledName___ asSymbol)
				and: [self ___isReplacedUnread___: stmt]) not]]]]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___declaresPropertyGetter___: aName before: aDef [
	"Is there a top-level ``@property def <aName>'' in this body before aDef?"

	body isNil ifTrue: [^ false].
	body body do: [:each |
		each == aDef ifTrue: [^ false].
		((each isKindOf: FunctionDefAst)
			and: [each ___mangledName___ asSymbol == aName
			and: [each ___propertyAccessorKind___ == #getter]]) ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___decoratedPropertyNames___ [
	"The names of this body's DECORATED properties: a @property whose getter,
	setter or deleter carries a decorator that replaces the function --

	    @property
	    @deprecated('x will go away soon')
	    def x(self): ...

	Grail compiles a @property as a getter/setter PAIR of methods, which
	___pyAttrLoad___ reads by performing the getter.  That reads the compiled
	body, so the decorator's result -- which the decorator loop does store,
	in the class holder -- was never reached: the DeprecationWarning above
	never fired (test_warnings DeprecatedTests.test_property).

	Such a property is built as what CPython builds, a property OBJECT over
	the decorated accessors, stored in the class holder where an attribute
	read or write finds it as a data descriptor.  For that to be found, the
	pair must not exist: no setter stub is synthesized, read-only or not, and
	the getter compiles as ``___propGetter_x'' (see
	___isRedirectedAccessor___:).

	Conservative by construction, because every property NOT listed keeps the
	pair it had: exactly one @property getter, at most one setter and one
	deleter, each with its property form OUTERMOST, all instance-side, no
	other def sharing the name, and at least one accessor
	carrying a wrapping decorator."

	| getters setters deleters wrapped excluded answer |
	getters := Dictionary new. setters := Dictionary new. deleters := Dictionary new.
	wrapped := IdentitySet new. excluded := IdentitySet new.
	self ___allFunctionDefs___ do: [:def | | n kind |
		n := def ___mangledName___ asSymbol.
		kind := def ___propertyAccessorKind___.
		(kind isNil or: [kind == #other
			or: [def ___decoratorBaseIsClassSide___]])
			ifTrue: [excluded add: n]
			ifFalse: [
				| tally |
				tally := kind == #getter ifTrue: [getters]
					ifFalse: [kind == #setter ifTrue: [setters] ifFalse: [deleters]].
				tally at: n put: (tally at: n ifAbsent: [0]) + 1.
				def ___wrapsPropertyAccessor___ ifTrue: [wrapped add: n]]].
	answer := IdentitySet new.
	wrapped do: [:n |
		((excluded includes: n) not
			and: [(getters at: n ifAbsent: [0]) = 1
			and: [(setters at: n ifAbsent: [0]) <= 1
			and: [(deleters at: n ifAbsent: [0]) <= 1]]])
				ifTrue: [answer add: n]].
	^ answer

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___decoratorScopeFor___: aDef base: aScope [
	"The class-body names aDef's decorators may resolve off the class: aScope,
	less aDef's OWN name unless an EARLIER statement of the body bound it.

	CPython evaluates a decorator before the def it decorates binds its name,
	so in

	    from pydantic import computed_field
	    class M(BaseModel):
	        @computed_field
	        @property
	        def computed_field(self): ...

	the decorator is the imported function.  Grail took it off the class --
	where, by then, ``computed_field'' was the property itself -- and raised
	``'property' object is not callable''.  That was swallowed until decorator
	errors started propagating, so the field was silently missing; FastAPI's
	test_openapi_separate_input_output_schemas has exactly this class.

	An earlier binding still counts -- ``@x.setter'' after ``def x'' names
	the getter's property, as it should.  A def that is not a top-level
	statement of the body (one under an ``if'') keeps aScope as it was."

	| own earlier |
	own := aDef ___mangledName___ asSymbol.
	(aScope includes: own) ifFalse: [^ aScope].
	earlier := false.
	((body ifNil: [nil]) ifNil: [#()] ifNotNil: [:b | b body ifNil: [#()]]) do: [:stmt |
		stmt == aDef ifTrue: [
			^ earlier
				ifTrue: [aScope]
				ifFalse: [(IdentitySet withAll: aScope) remove: own; yourself]].
		((stmt isKindOf: FunctionDefAst) and: [stmt ___mangledName___ asSymbol == own])
			ifTrue: [earlier := true].
		((stmt isKindOf: ClassDefAst) and: [stmt ___mangledName___ asSymbol == own])
			ifTrue: [earlier := true].
		((stmt isKindOf: AssignAst) and: [(stmt targets ifNil: [#()]) anySatisfy: [:t |
			(t isKindOf: NameAst) and: [t id asSymbol == own]]])
				ifTrue: [earlier := true].
		((stmt isKindOf: AnnAssignAst) and: [(stmt target isKindOf: NameAst)
			and: [stmt target id asSymbol == own]])
				ifTrue: [earlier := true]].
	^ aScope

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___decoratorStoresOver___: aDef decoratedProps: decoratedProps [
	"Will aDef's method decorators store their result over the compiled
	method?  The condition the method-decorator pass in printSmalltalkRuntimeOn:
	applies, for the non-marking branch: it has applicable decorators, it is
	not one accessor of a decorated property, it does not merely mark a
	property accessor, and no later statement rebinds its name."

	| decos |
	decos := aDef applicableMethodDecorators.
	decos isEmpty ifTrue: [^ false].
	(decoratedProps includes: aDef ___mangledName___ asSymbol) ifTrue: [^ false].
	(self ___isMarkedByCompiledAccessor___: aDef) ifTrue: [^ false].
	^ (self ___isRebindLaterInBody___: aDef) not

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___defsDecoratedAtTheirPosition___ [
	"The top-level defs whose method decorators are applied AT THE DEF, in the
	ordered flush of the class body -- CPython's order -- rather than in the
	decorator pass after it: every def whose decorators store their result over
	the compiled method.

	The pass after the body made a later statement read the UNDECORATED def:
	``getT = T.fget'' after ``@property def T'' (numpy's matrixlib), ``btag =
	b.tag'' after ``@tagging def b'', and a decorator's side effects ran after
	every statement below it (#1580).  What stays in that pass: a decorator that
	only MARKS a property accessor and a def a later statement rebinds
	(___isRebindLaterInBody___:).  A decorated property's accessors are applied
	at their defs as well, by their own emit, since they build one property
	object between them (___printDecoratedPropertyStep___:on:siblingNames:)."

	| result decoratedProps |
	result := IdentitySet new.
	body isNil ifTrue: [^ result].
	decoratedProps := self ___decoratedPropertyNames___.
	body body do: [:stmt |
		((stmt isKindOf: FunctionDefAst)
			and: [self ___decoratorStoresOver___: stmt decoratedProps: decoratedProps])
				ifTrue: [result add: stmt]].
	^ result

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___defsTakingABoundName___ [
	"The top-level defs of this body whose name an earlier statement may have
	bound, in source order:

	    class C:
	        handler = None
	        def handler(self): ...

	CPython's class dict has one entry for a name, so the def replaces whatever
	was there.  Grail compiles the def to a method before the body runs and
	stores a value in the class holder, which every read asks first, so the value
	stood for good and the def was never found.  At such a def the body drops
	what the name holds (object class >> ___classBodyDefTakesName___:).

	The earlier binding is anything that leaves a value: an assignment, an
	import, a nested class, a loop or ``with'' target, a def under an ``if'', a
	walrus, or a write through locals().  Also a @staticmethod or @classmethod
	def, which a read stores as its descriptor object
	(___classBodySiblingDescriptor___:wrapper:), and a def the body binds as
	a value (___classBodyValueBindings___), which a ``del'' takes back:
	``def f ...; del f; def f ...'' reads the first f between the two.

	Not a def whose decorators store their result: that replaces the value by
	itself, and the decorator may read it (``b = property(get)'' and then
	``@b.setter def b'').  Nor an accessor of a property this body declares.

	``__module__'' is bound before the first statement: every class body starts
	with CPython's own ``__module__ = __name__''.  So a ``def __module__'', or an
	``@property'' of it, takes that binding as it takes any other (#3252);
	without this, the module name stayed in the holder and the def never
	reached the class's ``__dict__''."

	| result bound dynamic decoratedProps values |
	result := OrderedCollection new.
	body isNil ifTrue: [^ result].
	bound := IdentitySet with: #'__module__'.
	dynamic := self ___classBodyCanBindDynamically___.
	decoratedProps := self ___decoratedPropertyNames___.
	values := self ___classBodyValueBindings___.
	body body do: [:stmt |
		((stmt isKindOf: FunctionDefAst) and: [(values includes: stmt) not])
			ifFalse: [bound addAll: (self ___classBodyNamesRebindBy___: stmt)]
			ifTrue: [ | nm |
				nm := stmt ___mangledName___ asSymbol.
				stmt isOverloadStub ifFalse: [
					((dynamic or: [bound includes: nm])
						and: [(decoratedProps includes: nm) not
						and: [(stmt applicableMethodDecorators isEmpty
							or: [self ___isMarkedByCompiledAccessor___: stmt])
						and: [(#( nil #getter ) includes: stmt ___propertyAccessorKind___)]]])
							ifTrue: [result add: stmt].
					((stmt isKindOf: StaticFunctionDefAst) or: [stmt isKindOf: ClassFunctionDefAst])
						ifTrue: [bound add: nm]]]].
	^ result

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___directlyEnclosingClassDef___ [
	"The class whose BODY this class statement sits in -- through any if /
	try / for / while / with -- or nil when the nearest enclosing scope is a
	function, a lambda or the module."

	| node |
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]) ifTrue: [^ nil].
		(node isKindOf: ClassDefAst) ifTrue: [^ node].
		node := node parent].
	^ nil

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___docString___ [
	"The class's docstring node -- the leading bare string-literal statement
	of the class body, which CPython lifts into ``__doc__''.  Answer that
	ConstantAst, or nil when the body doesn't open with one.  Mirrors
	FunctionDefAst>>___docString___ (which returns the string value; here the
	NODE is wanted so it rides the class-attribute value emit, escaping and
	all).  Used to stamp ``__doc__'' so a class no longer inherits object's
	docstring through Object>>__doc__."

	| stmts first inner |
	body isNil ifTrue: [^ nil].
	stmts := body body.
	(stmts isNil or: [stmts isEmpty]) ifTrue: [^ nil].
	first := stmts at: 1.
	(first isKindOf: ExprAst) ifFalse: [^ nil].
	inner := first value.
	(inner isKindOf: ConstantAst) ifFalse: [^ nil].
	"A NEW node holding the cleaned text (AbstractNode class >>
	___cleanDoc___:, as CPython 3.13's compiler cleans it): the tree keeps
	the literal, which ast.parse answers."
	^ inner ___isDocStringLiteral___
		ifTrue: [ConstantAst new
			value: (AbstractNode ___cleanDoc___: inner value);
			kind: inner kind;
			yourself]
		ifFalse: [nil]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___emitBuiltinsInstanceOn___: e [
	"``((Python @env0:at: #builtins) @env0:___instance___)'', the builtins
	module, which a doit's class build asks for its globals."

	e paren: [
		e send: #'___instance___' env: 0 to: [e paren: [
			e send: #'at:' env: 0 to: [e var: 'Python'] with: {[e plainSymbol: 'builtins']}]]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___emitCarriedNonlocalWriteBack___: targets on: e [
	"Push a class-body ``nonlocal x'' write out to the ENCLOSING frame when the
	class emit is travelling as a method-local class helper (cut 78).

	Nothing to do on the text path: there the statement was printed into the
	enclosing scope itself, so ``x := ...'' already wrote the right temp, the
	capture map is empty and every target falls through.

	Inside the helper it is not.  The helper declares a temp named for each
	carried name and seeds it from the reader block, so the printed statement
	writes the helper's COPY -- reads later in the same body then see the new
	value, which is right, but the enclosing binding never moves, which is not.
	Emitting the statement AND the push keeps both true; writing only through
	the setter would leave the copy stale for the rest of the body.

	``___irSetter_<i>___ value: x'' is the same one-argument block
	___emitCellSetterFor___:on: uses, for the same reason: an assignment target
	cannot be a block call, but handing the frame's own setter block in makes
	the write land where the reader reads."

	targets do: [:t |
		self ___emitCarriedNonlocalWriteBackOf___: t id from: t on: e]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitCarriedNonlocalWriteBackOf___: aName from: aNode on: e [
	"___emitCarriedNonlocalWriteBack___:on:'s push for one name, aName, which
	the class-body statement aNode -- a NameAst target, or a def or class the
	body binds as a value (___emitClassBodyValueBinding___:on:) -- has just
	written to the helper's copy."

	| map i |
	map := SessionTemps current at: #'___grailIRCaptureCells___' otherwise: nil.
	map ifNil: [^ self].
	"Not a name the statement already wrote through the class's setter
	cell (AbstractNode >> ___classBodyNonlocalBeyondClass___:, #2434): it
	is no carried capture of this class build, whatever the map -- an
	enclosing helper's, still current while a method of its class is
	compiled -- holds under that name."
	(aNode ___classBodyNonlocalBeyondClass___: aName) ifTrue: [^ self].
	i := map at: aName asString ifAbsent: [nil].
	i isNil ifTrue: [^ self].
	e newline.
	e statementWithoutNewline: [
		e send: #'value:' env: 0 to: [e var: '___irSetter_' , i printString , '___']
			with: {[e tempVar: aName asString]}]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitCellReaderFor___: aSymbol on: e [
	"The cell READER's body for captured name aSymbol.

	Normally the enclosing scope's identifier for it (the text's own answer,
	``[x]'', a block over the enclosing method's temp).  While a method-local
	class's emit is being generated as its helper (cut 78), the
	enclosing method's temp is not in scope there at all: the helper is handed
	the enclosing frame's own reader BLOCK as an argument, so the cell's body
	CALLS it -- ``[___irCell_1___ @env0:value]'' -- which keeps the read
	by-reference through one more level of indirection.  Only the reader has
	this route: the SETTER's identifier is an assignment TARGET
	(``x := ___cellSetVal___''), which no block call can be, which is why
	___irMethodLocalClassReason___: refuses a ``nonlocal'' below the class."

	| map |
	map := SessionTemps current at: #'___grailIRCaptureCells___' otherwise: nil.
	map ifNotNil: [
		(map at: aSymbol asString ifAbsent: [nil]) ifNotNil: [:i |
			^ e send: #value env: 0 to: [e var: '___irCell_' , i printString , '___']]].
	^ e var: (self ___enclosingScopeIdentifierFor___: aSymbol)

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitCellSetterFor___: aSymbol on: e [
	"The cell SETTER's body for captured name aSymbol, whose argument is
	``___cellSetVal___'' -- the twin of ___emitCellReaderFor___:on:, and for the
	same reason.

	Normally ``x := ___cellSetVal___'', an assignment to the enclosing method's
	own temp.  Inside a method-local class's helper that spelling
	COMPILES AND IS WRONG, which is what made this worth a cut rather than a
	one-line fix: the helper declares a temp of that name and seeds it from the
	reader block, so the assignment writes the helper's local COPY and the
	enclosing binding never moves.  The reader got away with an extra level of
	indirection (``[___irCell_1___ value]'') because a read is an expression;
	the comment here used to say a setter could not do the same because its
	identifier is an assignment TARGET, which no block call can be.

	True, and beside the point: the enclosing frame can hand in a ONE-ARGUMENT
	block that performs the assignment, exactly as it hands in a zero-argument
	block that performs the read.  So the setter's body becomes
	``___irSetter_1___ value: ___cellSetVal___'' and the write lands where the
	reader reads."

	| map |
	map := SessionTemps current at: #'___grailIRCaptureCells___' otherwise: nil.
	map ifNotNil: [
		(map at: aSymbol asString ifAbsent: [nil]) ifNotNil: [:i |
			^ e send: #'value:' env: 0 to: [e var: '___irSetter_' , i printString , '___']
				with: {[e var: '___cellSetVal___']}]].
	^ e assign: (self ___enclosingScopeIdentifierFor___: aSymbol) from: [e var: '___cellSetVal___']

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___emitClassAttrStore___: aName with: aValueBlock on: e [
	"A class-body store of attribute aName through its class-side setter, by
	the MARKED helper (see ___grailClassAttrSetterDiverts___ and, for a
	protocol dunder, ___isProtocolDunderAttr___:); aValueBlock emits the
	value.

	``__name__'', ``__qualname__'' and ``__new__'' have no setter to send to:
	they go through object >> ___classBodyTypeNameStore___:put: (#2838, #3763,
	see ClassDefAst class >> ___hasNoAccessorPair___:)."

	(self class ___hasNoAccessorPair___: aName) ifTrue: [
		^ e statement: [
			e send: #'___classBodyTypeNameStore___:put:' env: 1
				to: [e var: self ___stVarName___]
				with: {[e symbol: aName asString]. aValueBlock}]].
	e statement: [
		e send: #'___grailPerformClassAttrSetter___:on:with:' env: 0
			to: [e var: '___object___']
			with: {[e symbol: aName asString , ':']. [e var: self ___stVarName___]. aValueBlock}]

]

{ #category : 'Grail-Class Body' }
ClassDefAst >> ___emitClassBodyDeclaredClass___: aClassDef on: e [
	"A nested ``class'' of a name this body declared ``global'' or
	``nonlocal'' (#2430), for ___emitClassBodyValueBinding___:on:.

	The text builds it with its own emit, which binds the name itself: the
	module, for a ``global'' (___bindsClassNameToModule___), or the enclosing
	function's local once the class is complete (___buildsIntoBlockTemp___).
	An IR helper builds a nested class through a helper of its own, which
	answers the class into the block temp emitNestedClass:on: would open
	(___emitIRNestedClassWith___:); here the binding is made from that temp,
	to the helper's copy of the carried local.  A ``global'' one's helper
	binds the module itself, as the text does, unless the class is
	decorated: then the caller applies the decorators (#2387) and binds the
	result here."

	| var |
	(e isKindOf: ClassBuildTextEmitter) ifTrue: [
		e statementNode: aClassDef.
		^ e newline].
	var := aClassDef ___stVarName___.
	e openValueBlockLine: {var}.
	e statementNode: aClassDef.
	(self ___classBodyDeclaresNonlocal___: aClassDef name asSymbol)
		ifTrue: [
			e newline.
			e statementWithoutNewline: [
				e assign: aClassDef ___stBindName___ from: [e var: var]]]
		ifFalse: [
			aClassDef ___irCallerAppliesDecorators___ ifTrue: [
				e newline.
				e statementWithoutNewline: [
					e send: #'dynamicInstVarAt:put:' env: 0
						to: [aClassDef ___emitModuleStoreReceiverOn___: e]
						with: {[e symbol: (NameAst ___bindingKeyFor___: aClassDef name) asString]. [e var: var]}]]].
	e closeValueBlockLine

]

{ #category : 'Grail-Class Body' }
ClassDefAst >> ___emitClassBodyDeclaredDef___: aDef on: e [
	"A def of a name this body declared ``global'' or ``nonlocal'' (#2430), at
	the top of the body (___emitClassBodyValueBinding___:on:) or in a branch
	of a class-body ``if'' (emitClassBodyIfDef:on:): it goes out through its
	own emitter, outside the class-body runtime class, as a def nested in a
	function does, and binds the module (or a doit's globals) or the enclosing
	function's local -- never the class.  A def in a branch was built as a
	value and stored on the class instead, on IR, so ``global h; if 1: def
	h(): ...'' left h unbound (exec_global_bindings.py's class body)."

	| saved |
	saved := CallAst classBodyValueDefNode.
	CallAst classBodyValueDefNode: aDef.
	[e statementNode: aDef]
		ensure: [CallAst classBodyValueDefNode: saved].
	(self ___classBodyDeclaresNonlocal___: aDef name asSymbol) ifTrue: [
		self ___emitCarriedNonlocalWriteBackOf___: aDef ___boundTargetNames___ first
			from: aDef on: e]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitClassBodySource___: aSource key: irKey at: aPosition last: lastByKey classSide: classSideBool emitter: e [
	"Emit one class-body method source, aSource = { selector. source.
	def-or-nil } (see printSmalltalkRuntimeWith:), at aPosition = { side tag.
	index } of its collection.  irKey is its registration key: the selector,
	``class>>'' + it on the class side.

	  * No def registered irKey: the source compiles as text, as it always did.
	    So the text arm, which never registers, is byte-identical.
	  * Some def registered it, and a LATER source on this side carries the same
	    key (a def redefined in the class body; lastByKey names the last): this
	    source is not emitted at all.  Its method would only be replaced.
	  * It is the last source with the key, and it is the registered def's own
	    method: the IR install -- DIRECT, by id and check with no literal, for
	    an id that names its module (P4.6b: a module-scope class; P4.6c: a
	    method-local, nested or PEP 695 class; emitIRDirectInstallOn:...);
	    with the source as its literal for a doit's id (emitIRInstallOn:...).
	  * It is the last, and the registration is another def's (an earlier def
	    of the name, or the last one's IR build failed when it registered): the
	    text compile.  The registration is left unconsumed, so
	    importlib ___irForgetClassDefIds___: releases it with the map.

	THE LAST-SOURCE RULE (P4.6 D2).  CPython's class namespace keeps a name's
	last binding, and Grail installs every method after the body has run, so
	only the last source with a key ever decided what the class holds.  Before
	it, a redefined def's FIRST source found the registration the LAST def had
	overwritten and emitted that def's IR install with the first source as its
	literal; the second source then compiled from text over it -- the last def
	won, from text.  Now it is built once, through IR, with its own literal."

	| irEntry |
	irEntry := (importlib ___irClassDefIdsFor___: self) at: irKey ifAbsent: [nil].
	irEntry isNil ifFalse: [
		(lastByKey at: irKey ifAbsent: [aPosition]) = aPosition ifFalse: [
			importlib ___irCensusOn___ ifTrue: [
				importlib ___irCensusNote___: #'in:redefined-dropped'
					module: importlib ___irCensusModuleName___ def: name asString count: 1].
			^ self].
		(irEntry size >= 3 and: [(irEntry at: 3) == (aSource at: 3)]) ifTrue: [
			"A def of a class a DOIT defines carries its builder (plan P5.4).
			Only an IR class build can hold it as a literal: a class written as
			TEXT inside the doit's build -- in a method whose class body goes to
			the text transport (___irEmitClassBodyAsTextDo___:) -- compiles its
			defs from text, as it did before the doit's classes were IR."
			(irEntry size >= 4 and: [(irEntry at: 4) notNil]) ifTrue: [
				(e isKindOf: ClassBuildIREmitter) ifFalse: [
					self ___irNoteTextInstallOf___: aSource key: irKey classSide: classSideBool.
					^ self
						emitCompileMethodOn: self ___stVarName___
						source: (aSource at: 2)
						category: 'Grail-Class Methods'
						env: 1
						classSide: classSideBool
						emitter: e].
				self
					emitIRDoitInstallOn: self ___stVarName___
					id: (irEntry at: 1)
					builder: (irEntry at: 4)
					source: (aSource at: 2)
					category: 'Grail-Class Methods'
					classSide: classSideBool
					emitter: e.
				^ importlib ___irClassDefIdConsumed___: self name: irKey].
			(importlib ___irInstallsDirect___: (irEntry at: 1))
				ifTrue: [
					self
						emitIRDirectInstallOn: self ___stVarName___
						id: (irEntry at: 1)
						check: (aSource at: 3) ___irDefCheck___
						category: 'Grail-Class Methods'
						classSide: classSideBool
						emitter: e]
				ifFalse: [
					self
						emitIRInstallOn: self ___stVarName___
						id: (irEntry at: 1)
						source: (aSource at: 2)
						category: 'Grail-Class Methods'
						classSide: classSideBool
						emitter: e].
			^ importlib ___irClassDefIdConsumed___: self name: irKey]].
	self ___irNoteTextInstallOf___: aSource key: irKey classSide: classSideBool.
	^ self
		emitCompileMethodOn: self ___stVarName___
		source: (aSource at: 2)
		category: 'Grail-Class Methods'
		env: 1
		classSide: classSideBool
		emitter: e

]

{ #category : 'Grail-Class Body' }
ClassDefAst >> ___emitClassBodyValueBinding___: stmt on: e [
	"Emit a top-level def or class this body binds as a VALUE
	(___classBodyValueBindings___), at its own position in the flush.

	A def the body takes back with a later ``del'' (#2402) is built as a def
	in a class-body ``if'' is, into a block temp of its name, and stored on
	the class through the definitional store (emitClassBodyIfDef:on:), so the
	``del'' finds it there and an alias made before it holds the function.

	A def or class of a name the body declared ``global'' or ``nonlocal''
	(#2430) binds that name where the declaration sends it, as the plain
	declared assignment does: the module, or the enclosing function's local.
	So it goes out through its own emitter OUTSIDE the class-body runtime
	class, as a def or class nested in a function does -- the def's own emit
	routes a global name to the module (FunctionDefAst >>
	isModuleScopeNestedDefTarget) and assigns a nonlocal one to the enclosing
	local, which in a method-local class's IR helper is the helper's copy of
	the carried capture, pushed out through the frame's setter at once
	(___emitCarriedNonlocalWriteBackOf___:from:on:)."

	| nm saved |
	(self ___isClassBodyDeclaredBinding___: stmt) ifFalse: [
		^ self emitClassBodyIfDef: stmt on: e].
	nm := stmt name asSymbol.
	(stmt isKindOf: ClassDefAst) ifFalse: [^ self ___emitClassBodyDeclaredDef___: stmt on: e].
	self ___emitClassBodyDeclaredClass___: stmt on: e.
	(self ___classBodyDeclaresNonlocal___: nm) ifTrue: [
		self ___emitCarriedNonlocalWriteBackOf___: stmt ___boundTargetNames___ first
			from: stmt on: e]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___emitClosureCellStoresOn: e className: clsName saved: savedCapturedNames savedWrite: savedCapturedWriteNames [
	"Emit the per-class closure-cell stores.  Factored out because it runs
	TWICE per classdef: before the body, so a body-level call of a class-body
	def can read its cells; and before the metaclass hook, so a method that
	runs DURING class construction can.  Both call sites are in
	printSmalltalkRuntimeOn:.

	Not again after the decorators, onto what they answered (#2400): every
	cell reads its variable by reference, the class's own name included, so a
	decorator's result reaches the methods through the variable it is
	assigned to, and nothing has to be stored on it -- which a function, or
	anything else without a __dict__, could not take anyway."

	"READER CELLS: store every enclosing-function local the class's
	method bodies referenced (NameAst emitted ___classCell___ reads for
	them) onto the class's per-class dynamic attrs.
	Captured BY REFERENCE: stored as a zero-arg block ``[cap]'' closing over
	the enclosing method temp (Smalltalk blocks capture by reference), so a
	value assigned to ``cap'' AFTER this class def is still seen when a method
	body reads it (CPython closure-cell semantics -- test_list
	test_equal_operator_modifying_operand / test_count_index_remove_crashes /
	test_repr_mutate).  object>>___classCell___: evaluates the block on read."
	(CallAst classCapturedNames notNil and: [CallAst classCapturedNames notEmpty])
		ifTrue: [
			CallAst classCapturedNames do: [:cap |
				e statement: [
				e send: #'___grailStoreClassCell___:put:' env: 1 to: [e var: clsName] with: {
					[e symbol: '___cell_' , cap asString , '___'].
					[e block: [
				"The store's VALUE is `cap` read in THIS classdef's enclosing
				scope.  If that scope is a class METHOD where `cap` is itself a
				free variable (an enclosing-function local reached past an
				intervening class), the method cannot name the outer temp -- it
				must read its OWN closure cell, and the enclosing class must
				forward `cap` in turn.  Register `cap` on the enclosing class's
				captured set (savedCapturedNames) so its own classdef emits the
				next forward; the recursion terminates at the scope that binds
				`cap` as a real temp, where the bare name is emitted.  Otherwise
				`cap` is a reachable temp here (the single-level case): bare.

				The class's OWN name is one more captured variable: a method
				reads the enclosing binding, which the class statement assigns
				only once the class is complete and decorated
				(___buildsIntoBlockTemp___), and which a later statement may
				rebind -- ``class B(B)'' does -- so a cell holding the class
				answered the wrong object (#2426).  ``__class__'' and
				zero-argument super() read a cell of their own, keyed by the
				class statement (CallAst class >> localClassCellKey).

				Except where the name is no binding of the scope the statement
				stands in -- a class nested in a class body, whose name is an
				attribute of the outer class: there only super(C, obj) naming
				the class reaches this cell, and it reads the class variable,
				as it always has."
				(cap asString = name asString and: [self ___buildsIntoBlockTemp___ not])
					ifTrue: [e var: clsName]
					ifFalse: [
				"Asked as a HEADER asks it (AbstractNode >>
				 ___headerLocalBeyondClass___:): the store runs where the class
				 statement stands, so only a METHOD between here and the binding
				 hides the temp.  A class body, and a def in one of its compound
				 statements, are emitted inline, where the temp is in reach -- the
				 plain walk counted a class body as crossed, and a class nested in a
				 class-body ``if'' forwarded through the cell of whatever ``self''
				 is in the enclosing function, which is not that class: its methods
				 read NameError.
				 The scope function of a PEP 695 class in a class body stands in
				 such an ``if'' (PythonParser >> ___rewriteTypeParamStatement___)."
				((self ___headerLocalBeyondClass___: cap asSymbol)
					and: [savedCapturedNames notNil])
					ifTrue: [
						e classCell: cap.
						savedCapturedNames add: cap asSymbol]
					ifFalse: [self ___emitCellReaderFor___: cap asSymbol on: e]]]]}]]].
	"SETTER CELLS: for every enclosing-function local a method body uses,
	store a one-arg block that writes the binding BY REFERENCE, so a write
	reaches the enclosing scope (a method string-compiles with no lexical link
	to the outer temp, so it cannot assign it directly).  A method that
	ASSIGNS the name writes through it -- test_dict test_str_nonstr's
	Key3.__eq__ doing ``nonlocal eq_count; eq_count += 1'' -- and so does
	``m.__closure__[i].cell_contents = v'' (UnboundMethod >>
	___freeVariableCell___:of:), which CPython allows for a name the methods
	only READ.  So every captured name gets one, not just the assigned ones:
	without it that write raised ``readonly attribute'' (#2919).  Same
	enclosing-scope resolution as the reader above: bare temp at the binding
	scope, else forward through the enclosing method's own setter cell, which
	the enclosing class stores because it captures the name too.  Only a name
	a method assigns is registered there as WRITTEN, as before.

	Not for a name the methods only read whose binding cannot be assigned
	where the class statement stands -- the enclosing method's RECEIVER
	(``self'', a classmethod's ``cls''), which Smalltalk cannot rebind:
	the store would not compile (___cellSetterAssignable___:).  That cell
	stays read-only."
	(self ___closureCellSetterNames___) do: [:cap |
		(((self ___headerLocalBeyondClass___: cap asSymbol)
				and: [savedCapturedWriteNames notNil])
			or: [((CallAst classCapturedWriteNames ifNil: [#()]) includes: cap asSymbol)
			or: [self ___cellSetterAssignable___: cap asSymbol]]) ifTrue: [
		e statement: [
		e send: #'___grailStoreClassCell___:put:' env: 1 to: [e var: clsName] with: {
			[e symbol: '___cellSetter_' , cap asString , '___'].
			[e blockWithArgs: #('___cellSetVal___') temps: #() do: [
		((self ___headerLocalBeyondClass___: cap asSymbol)
			and: [savedCapturedWriteNames notNil])
			ifTrue: [
				e send: #'value:' env: nil
					to: [e paren: [
						e classCellSetter: cap]]
					with: {[e var: '___cellSetVal___']}.
				((CallAst classCapturedWriteNames ifNil: [#()]) includes: cap asSymbol)
					ifTrue: [savedCapturedWriteNames add: cap asSymbol]]
			ifFalse: [self ___emitCellSetterFor___: cap asSymbol on: e]]]}]]].

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___emitDefaultStoresFor___: def on: e className: aClassName [
	"One statement per defaulted parameter of def, evaluating its default and
	storing it on the class.  Two accessors rather than one, because
	kw_defaults pairs positionally with kwonlyargs while defaults right-aligns
	against the positional list -- see ___defaultedKeywordOnlyParams___.  A
	parameter name is unique within a def, so the two share one key namespace
	without colliding."

	(def ___defaultedPositionalParams___ asArray
		, def ___defaultedKeywordOnlyParams___ asArray) do: [:pair |
		e statement: [
			e send: #'___grailClassDefaultPut___:compute:' env: 0 to: [e var: self ___stVarName___] with: {
				[e symbol: (def ___classDefaultKeyFor___: (pair at: 1) className: aClassName)].
				[e block: [e expressionNode: (pair at: 2)]]}]]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___emitDefiningModuleRecordOn___: e [
	"``<cls> @env1:___grailRecordDefiningModule___: <module>.'' for a class whose
	methods read their module on the instance this statement runs in
	(___recordsDefiningModule___, #2586): the module instance the code the
	statement stands in reads its own module's names on -- ``self'' in a
	module-level def or one nested in it, the module instance a function-local
	class's method reads in one of those, the session's instance of the module
	class in a method of a module-level class -- so a local class's methods read
	the globals a nested def written beside it reads.

	Emitted where the class exists and nothing has been installed on it yet,
	in the context the statement stands in: the class compile context is the
	enclosing code's here (printSmalltalkRuntimeWith: has restored it), which
	is what ___emitModuleStoreReceiverOn___: decides by."

	self ___recordsDefiningModule___ ifFalse: [^ self].
	e statement: [
		e send: #'___grailRecordDefiningModule___:' env: 1
			to: [e var: self ___stVarName___]
			with: {[self ___emitModuleStoreReceiverOn___: e]}]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___emitDefinitionalStore___: aName with: aValueBlock on: e [
	"``<cls> @env1:___classBodyDefinitionalStore___: #'<aName>' put: <value>.''
	-- a class-body ``if'' branch's binding, which cannot know at emit time
	whether the name has an accessor pair or lives in the holder (see
	emitClassBodyIfBranch:on:)."

	e statement: [
		e send: #'___classBodyDefinitionalStore___:put:' env: 1 to: [e var: self ___stVarName___]
			with: {[e symbol: aName]. aValueBlock}]

]

{ #category : 'Grail-Annotations' }
ClassDefAst >> ___emitExecutionRecordExpressionOn___: e [
	"The record of which annotations ran: the build block's temp
	(___executionRecordExpression___)."

	^ e var: self ___executionRecordExpression___

]

{ #category : 'Grail-Annotations' }
ClassDefAst >> ___emitExecutionRecordOf___: anAnnotation on: e [

	(self ___recordsExecutionOf___: anAnnotation) ifTrue: [
		self ___emitRecordingExecutionOf___: anAnnotation on: e]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___emitFirstLinenoStoreElsewhere___: firstLine on: e [
	"``__firstlineno__ = firstLine'' for a class body that declared the name
	``global'' or ``nonlocal'' (#3162).

	CPython's compiler stores __firstlineno__ as an ordinary name at the top of
	the class body, so the declaration sends the store to the module or the
	enclosing function, and the class gets no entry:

	    def outer():
	        __firstlineno__ = 1
	        class C:
	            nonlocal __firstlineno__
	        return '__firstlineno__' in C.__dict__, __firstlineno__   # (False, 3)

	inspect.getsource(C) then raises OSError, as test_inspect's
	test_getsource_on_class_without_firstlineno asserts.  The store is
	___emitImplicitStoreElsewhere___:value:on:'s, as for __module__ and
	__qualname__."

	self ___emitImplicitStoreElsewhere___: #'__firstlineno__'
		value: (ConstantAst new value: firstLine; kind: nil; yourself)
		on: e

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___emitHeaderMetaclassOn___: e [
	"The header's ``metaclass'' value, read from the temp printClassHeaderOn:
	evaluated it into, or from the header's one dict when a ``**splat'' may
	carry it (___hasKeywordSplat___) -- nil when there is none."

	self ___hasKeywordSplat___ ifTrue: [
		^ e paren: [
			e send: #'___classKeyword___:in:' env: 0
				to: [self ___emitImportlibOn___: e]
				with: {[e string: 'metaclass']. [e var: '___hdrKwAll___']}]].
	^ self ___headerMetaclassKeyword___
		ifNil: [e nilLiteral]
		ifNotNil: [:kw | e var: (self ___hdrTempForKeyword___: kw)]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___emitHolderInitOn___: e [
	"``<cls> ___dynInstVars___ == nil ifTrue: [<cls> ___dynInstVars___:
	(GrailClassAttrHolder @env0:new)].'' -- create the per-class attribute
	holder only when ABSENT (see the call sites for why that matters)."

	| clsVar |
	clsVar := [e var: self ___stVarName___].
	e
		ifTrue: [e send: #'==' env: nil to: [e send: #'___dynInstVars___' env: nil to: clsVar]
			with: {[e nilLiteral]}]
		inline: [e send: #'___dynInstVars___:' env: nil to: clsVar with: {[e paren: [
			e send: #new env: 0 to: [e var: 'GrailClassAttrHolder']]]}]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___emitImplicitStoreElsewhere___: aSymbol value: aValueAst on: e [
	"``aSymbol = aValueAst'' for one of the names CPython's class body binds
	before its first statement -- ``__module__'', ``__qualname__'',
	``__firstlineno__'' -- when the body declared it ``global'' or
	``nonlocal'' (#3162, #3333).  The compiler stores each as an ordinary name,
	so the declaration sends the store to the module or the enclosing function,
	and the class namespace never holds it.

	A synthesized assignment, emitted as the body loop emits a written one of a
	declared name (the flush in printSmalltalkRuntimeWith:): through the
	statement's own emit, with no class-body runtime class, and for a nonlocal
	only where the name is an assignable temp, followed by the write-back the
	IR class helper needs.  Built here and never put in the body, because
	ast.parse answers this tree.  Positioned at the class statement, as the IR
	path stamps every node it emits."

	| target stmt nonlocal savedRuntimeClass |
	target := NameAst with: aSymbol.
	target ctx: StoreAst basicNew.
	stmt := AssignAst new
		targets: (OrderedCollection with: target);
		value: aValueAst;
		yourself.
	stmt setParent: body.
	stmt setPositionFrom: self.
	target setPositionFrom: self.
	aValueAst setPositionFrom: self.
	nonlocal := self ___classBodyDeclaresNonlocal___: aSymbol.
	(nonlocal and: [(self ___nonlocalTargetIsAssignableHere___: aSymbol) not])
		ifTrue: [^ self].
	savedRuntimeClass := CallAst classBodyRuntimeClass.
	CallAst classBodyRuntimeClass: nil.
	[e statementNode: stmt.
	 nonlocal ifTrue: [self ___emitCarriedNonlocalWriteBack___: stmt targets on: e]]
		ensure: [CallAst classBodyRuntimeClass: savedRuntimeClass].
	e newline

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___emitImportlibOn___: e [
	"``(Python @env0:at: #importlib)'', the importlib module the class header
	asks to resolve and choose its bases."

	e paren: [e send: #'at:' env: 0 to: [e var: 'Python'] with: {[e plainSymbol: 'importlib']}]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitIRCallerDecorationOf___: aCall values: decoValues toModule: toModule toCell: toCell on: aBuilder [
	"The rest of a DECORATED method-local class statement, after the helper
	send aCall: the decorators applied HERE, in the enclosing frame, bottom-up,
	each at its own line; then the binding (#2387).

	CPython applies a class decorator from the frame the class statement runs
	in, after the class body's frame has returned.  Applied in the helper --
	which IS that class-body frame -- ``sys._getframe(1)'' in the decorator was
	a frame named for the class, the enclosing def reported its ``class'' line
	while the decorator ran, and a traceback through a raising decorator had one
	frame too many.  So the helper answers the UNDECORATED class
	(ClassBuildIREmitter >> leavesDecoratorsToCaller), and this method makes
	what followed the decorators in the walk:

	    ___irClassDecorated___ := d1 value: {d2 value: {self ___irClassDef_<n>_C___: ...} value: nil} value: nil.
	    C := ___irClassDecorated___

	The decorators' VALUES are evaluated before the helper's arguments
	(___emitIRStatementOn___:), and a receiver is evaluated before its
	arguments, so the one expression keeps CPython's order: every decorator,
	the bases and keywords, the class, then the applications, innermost first.
	The binding comes last, so a decorator that raises leaves the name as it
	was (#1696), and a ``global''-declared name is bound in the module by the
	same store the walk makes.

	No closure cell is stored on the decorated object (#2400): the helper
	stored the class's cells on the class it built, each reading its variable
	-- the class's own name included -- by reference, so a method reading the
	name sees what the binding below assigns."

	| clsLeaf |
	clsLeaf := self ___irTempLeaf___: #'___irClassDecorated___' on: aBuilder.
	aBuilder add: (aBuilder
		assign: clsLeaf
		from: (self ___irApplyDecorators___: decoValues to: aCall on: aBuilder)).
	"What follows the decorators is the class statement's own machinery, at
	the ``class'' line with no map entry, as the helper send is."
	aBuilder at: self beginPosition.
	toModule
		ifTrue: [
			aBuilder add: (aBuilder
				send: #'dynamicInstVarAt:put:'
				to: (self ___emitIRModuleReceiverOn___: aBuilder)
				with: { aBuilder obj: (NameAst ___bindingKeyFor___: name). aBuilder var: clsLeaf }
				env: 0)]
		ifFalse: [
			toCell
				ifTrue: [
					"A ``nonlocal'' name past a method-local class (#2332)."
					aBuilder add: (self
						___emitIRClassCellStoreOf___: (self ___manglePrivate___: name) asSymbol
						from: (aBuilder var: clsLeaf) on: aBuilder)]
				ifFalse: [
					aBuilder add: (aBuilder
						assign: (aBuilder leafFor: (self ___manglePrivate___: name) asSymbol)
						from: (aBuilder var: clsLeaf))]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitIRClassBodyRuntimeClassOn___: aBuilder [
	"A class a class-body loop, ``try'' or ``with'' binds, in a method-local
	class helper built through IR (plan P3.7): built into a block temp of its
	name by a helper of its own (___emitIRNestedClassWith___:, through the
	helper's class build emitter) and stored on the enclosing class through
	the definitional store -- emitClassBodyIfBranch:on:'s nested-class shape,
	with the runtime class cleared as the text clears it."

	| e outer saved |
	e := aBuilder classBuildEmitter.
	outer := self ___directlyEnclosingClassDef___.
	saved := CallAst classBodyRuntimeClass.
	CallAst classBodyRuntimeClass: nil.
	[e openValueBlockLine: {self ___stVarName___}.
	e statementNode: self.
	e newline.
	outer ___emitDefinitionalStore___: (self ___manglePrivate___: name) asString
		with: [e var: self ___stVarName___] on: e.
	e closeValueBlockLine]
		ensure: [CallAst classBodyRuntimeClass: saved].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitIRDoitClassStatementOn___: aBuilder [
	"A class statement of a DOIT -- at the top of exec'd or eval'd code, or in
	a compound statement there -- built through IR (plan P5.4).  The module
	class statement's shape (___emitIRModuleClassStatementOn___:) without its
	module: the header evaluated here, in the doit's frame, in CPython's
	__build_class__ order (every decorator, then the bases and keywords); the
	build in a helper of its own, which is CPython's class-body frame; then the
	decorators applied here, innermost first; then the binding, in the doit's
	scope, as the text's ``C := ...'' binds it:

	    C := d1 value: {d2 value: {self ___irClassDef_<n>_C___: {bases. keywords}} value: nil} value: nil

	THE HELPER IS FILED NOWHERE.  The doit is an anonymous method of
	UndefinedObject, which nothing may be installed on, so the send is
	recorded and every generation of the doit performs the helper generated
	for it (PyMethodIRBuilder >> generatedDoitMethod).

	Its body is the method-local helper's walk (___irBuildClassHelper___:
	carrying:pre:on:), in that helper's emit context, so the class's defs are
	registered and built NOW, while the doit's names are leaves
	(PyMethodIRBuilder >> leafFor:), and installed when the class exists
	(importlib ___irInstallDoitDef:builder:on:or:category:globals:).

	A NAME the doit binds and a decorator that raises leave the binding as it
	was: it is made last, as CPython's STORE_NAME after __build_class__."

	| preNodes preValues decoValues sel hb call leaf toGlobals needsBuildClass |
	self isModuleLevelClassDef
		ifTrue: [aBuilder at: self beginPosition]
		ifFalse: [aBuilder atNode: self].
	"A name the doit declares ``global'' binds the exec's globals, past any
	separate locals, as an assignment to it does (#3793).  Asked before the
	helper's build walks into the class's own scope, as the method-local
	class statement asks its routing question."
	toGlobals := self ___nameStoreRoutesToDoitGlobals___: name asSymbol.
	preNodes := self ___irHelperPreNodes___.
	preValues := OrderedCollection new.
	decoValues := OrderedCollection new.
	needsBuildClass := self ___builtinsAreOverridden___.
	self ___irHeaderNodesDo___: [:n | | v |
		(needsBuildClass and: [(self ___irIsDecoratorNode___: n) not]) ifTrue: [
			needsBuildClass := false.
			self ___emitIRRequireBuildClassOn___: aBuilder].
		v := n ___emitIRValueOn___: aBuilder.
		(self ___irIsDecoratorNode___: n)
			ifTrue: [decoValues add: v]
			ifFalse: [preValues add: v]].
	needsBuildClass ifTrue: [self ___emitIRRequireBuildClassOn___: aBuilder].
	sel := self ___irHelperSelector___: #() pre: preNodes notEmpty.
	hb := self ___irBuildClassHelper___: sel carrying: #() pre: preNodes on: aBuilder.
	aBuilder ___irNoteClassHelper___: sel source: hb classSide: false.
	aBuilder at: self beginPosition.
	call := aBuilder ___irNoteClassHelperSend___:
		(aBuilder
			send: sel
			to: aBuilder selfNode
			with: (preNodes isEmpty
				ifTrue: [#()]
				ifFalse: [{ aBuilder arrayOf: preValues asArray }])
			env: 1)
		selector: sel.
	call := self ___irApplyDecorators___: decoValues to: call on: aBuilder.
	aBuilder at: self beginPosition.
	toGlobals ifTrue: [
		aBuilder add: (self ___emitIRDoitGlobalStoreOf___: name asSymbol from: call on: aBuilder).
		^ self].
	leaf := aBuilder leafFor: name asSymbol.
	leaf isNil ifTrue: [
		^ Error signal: 'IR doit class ' , name asString , ': its name is no name of the doit'].
	aBuilder add: (aBuilder assign: leaf from: call).
	^ self

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitIRModuleClassStatementOn___: aBuilder [
	"A MODULE-LEVEL class statement as a statement of an IR helper of the
	module body's seam -- at the top of the body (P4.4b), or nested in a
	module-level if, try, with, loop or match case (P4.4c), where it is one
	statement of its enclosing statement's helper and runs each time control
	reaches it: in a loop, every iteration mints a new class (importlib >>
	___canonicalSubclassOf:..., which reuses no identity within one body
	run).  The text's inline class build, with the build
	itself -- mint, body, metaclass, __init_subclass__, class keywords -- in a
	helper method of its own, ``___irClassDef_<n>_<C>___'', which is CPython's
	class-body frame (#2348), and the rest here:

	    ___irModuleClass___ := ___importlib___ ___canonicalClassProbe___: 'mod' name: 'C'.
	    ___irModuleClass___ == nil ifTrue: [
	        ___irModuleClass___ := d1 value: {d2 value: {self ___irClassDef_<n>_C___: {bases. keywords}} value: nil} value: nil.
	        ___irModuleClass___ ___grailEndClassBuild___.
	        ___importlib___ ___canonicalClassRegister___: 'mod' name: 'C' value: ___irModuleClass___].
	    ___importlib___ ___resetClassAttrOverlay___: ___irModuleClass___.
	    [___irModuleClass___ ___grailSeedTransientClassAttrs___.]
	    self dynamicInstVarAt: #C put: ___irModuleClass___

	THE PROBE COMES FIRST, and the header is evaluated only inside its guard
	(decision D1): a warm import that binds a committed class evaluates
	nothing of the statement and builds nothing, as the text's inline build
	does -- re-running a decorator such as @dataclass on the reused class
	would corrupt it.  On a miss the header is evaluated in CPython's
	__build_class__ order, in the module frame: every decorator top to bottom
	(the receivers of the applications), then the bases and keywords (the
	helper's argument), then the class, then the applications, innermost
	first, each stamped at its decorator's line (#2387, P4.4p).

	The end-of-build mark and the register follow the decorators, as in the
	text: the register records the DECORATED object a warm probe binds.  The
	overlay reset and the binding run on both paths, after the guard.  The
	binding is the statement's (decision D2): the helper answers the class.

	The text arm (GRAIL_IR_CODEGEN=0) keeps the inline build, unchanged."

	| clsLeaf importlibNode modName sel src preNodes preValues decoValues call |
	clsLeaf := self ___irTempLeaf___: #'___irModuleClass___' on: aBuilder.
	modName := self ___enclosingModuleName___.
	importlibNode := [aBuilder globalNamed: #'___importlib___'].
	"The probe, the guard and what follows the decorators are the statement's
	machinery: at the ``class'' line with no map entry, as a method-local
	class's helper send is (___emitIRStatementOn___:).

	A class NESTED in a compound statement (P4.4c) gets an entry, the class's
	own extent, armed by the first of those sends: the line of a step point
	is the smallest mapped range holding its offset, and without one of its
	own the class keyword's offset falls in the enclosing if's, match's or
	try's range, so the ``<module>'' frame read that statement's first line
	while the class body ran, where CPython reads the ``class'' line.  At the
	top of the body nothing encloses the class, and it needs none."
	self isModuleLevelClassDef
		ifTrue: [aBuilder at: self beginPosition]
		ifFalse: [aBuilder atNode: self].
	aBuilder add: (aBuilder
		assign: clsLeaf
		from: (aBuilder
			send: #'___canonicalClassProbe___:name:'
			to: importlibNode value
			with: { aBuilder obj: modName. aBuilder obj: name asString }
			env: 0)).
	aBuilder
		if: (aBuilder send: #'==' to: (aBuilder var: clsLeaf) with: { aBuilder nilLit } env: 0)
		then: [
			preNodes := self ___irHelperPreNodes___.
			preValues := OrderedCollection new.
			decoValues := OrderedCollection new.
			self ___irHeaderNodesDo___: [:n | | v |
				v := n ___emitIRValueOn___: aBuilder.
				(self ___irIsDecoratorNode___: n)
					ifTrue: [decoValues add: v]
					ifFalse: [preValues add: v]].
			sel := self ___irModuleHelperSelector___.
			src := self ___irBuildClassHelper___: sel carrying: #() pre: preNodes
				on: aBuilder nested: false module: true.
			aBuilder ___irNoteClassHelper___: sel source: src classSide: false.
			aBuilder at: self beginPosition.
			call := aBuilder ___irNoteClassHelperSend___:
				(aBuilder
					send: sel
					to: aBuilder selfNode
					with: (preNodes isEmpty
						ifTrue: [#()]
						ifFalse: [{ aBuilder arrayOf: preValues asArray }])
					env: 1)
				selector: sel.
			aBuilder add: (aBuilder
				assign: clsLeaf
				from: (self ___irApplyDecorators___: decoValues to: call on: aBuilder)).
			aBuilder at: self beginPosition.
			aBuilder add: (aBuilder
				send: #'___grailEndClassBuild___' to: (aBuilder var: clsLeaf) with: #() env: 1).
			aBuilder add: (aBuilder
				send: #'___canonicalClassRegister___:name:value:'
				to: importlibNode value
				with: { aBuilder obj: modName. aBuilder obj: name asString. aBuilder var: clsLeaf }
				env: 0)].
	aBuilder at: self beginPosition.
	aBuilder add: (aBuilder
		send: #'___resetClassAttrOverlay___:'
		to: importlibNode value
		with: { aBuilder var: clsLeaf }
		env: 0).
	self transientValueAst notNil ifTrue: [
		aBuilder add: (aBuilder
			send: #'___grailSeedTransientClassAttrs___' to: (aBuilder var: clsLeaf) with: #() env: 1)].
	aBuilder add: (aBuilder
		send: #'dynamicInstVarAt:put:'
		to: (self ___emitIRModuleReceiverOn___: aBuilder)
		with: { aBuilder obj: (NameAst ___bindingKeyFor___: name). aBuilder var: clsLeaf }
		env: 0).
	^ self

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitIRNestedCallerDecorationOf___: aCall values: decoValues with: e [
	"___emitIRCallerDecorationOf___:..., for a decorated class nested in the
	body of a class whose helper is being built through the emitter e: the
	nested class's decorators are applied HERE, in the OUTER class's helper --
	its class-body frame, which is where CPython applies them -- and not in
	the nested class's own helper (#2387).  The class's own variable is the
	outer helper's block temp emitNestedClass:on: opened for it, which the
	enclosing emit binds.  No closure cell is stored on the decorated object
	(#2400): the nested helper stored them on the class it built."

	e statement: [
		e assign: self ___stVarName___ from: [
			self ___irApplyDecoratorsFrom___: 1 values: decoValues to: aCall with: e]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitIRNestedClassWith___: e [
	"Build this class -- nested DIRECTLY in the body of a class whose helper is
	being built through IR, the emitter e (plan P3.4) -- through a helper of
	its OWN, and leave it in the block temp emitNestedClass:on: opened for it
	(___stVarName___).

	A helper of its own, not the build inline in the outer helper, because the
	helper IS the class-body frame: CPython runs a nested class body in a frame
	named for the nested class, between the outer class's frame and whatever
	the body calls.  Built inline -- as the text builds it, in the outer build
	-- an error in the nested body was reported under the OUTER class's name,
	one frame short (cut 114's XFAIL, tests/python/class_body_traceback.py).

	The helper is shaped like a method-local class's
	(___irBuildClassHelper___:carrying:pre:on:nested:), with two differences:

	  * its HEADER -- decorators, bases, keywords -- is evaluated HERE, in the
	    outer class body, in CPython's __build_class__ order, through the
	    outer emitter (expressionNode:), so a name in it is a class-body read
	    of the OUTER class, which is where CPython evaluates it -- and the
	    decorators are APPLIED here too, in the outer class's frame, as
	    CPython applies them (#2387);
	  * it carries the OUTER helper's captures, handed straight through
	    (its ``___irCaptured___'' and ``___irSetters___'' arguments): a class
	    body does not see an enclosing class body's names, so what the nested
	    body reads beyond its own namespace is the enclosing function's, which
	    is exactly what the outer helper carries, in the same order.

	The helper is filed with the outer one's (PyMethodIRBuilder >>
	___irNoteClassHelper___:source:classSide:), on the class the enclosing
	method runs on, and a copy of the method onto another class generates it
	there the same way (___irGenerateHelper___:for:, recursively)."

	| builder carriedNames preNodes preValues decoValues sel hb args call needsBuildClass |
	builder := e builder.
	carriedNames := e carried.
	"The decorators stay here, where they are applied (#2387,
	___emitIRNestedCallerDecorationOf___:values:cells:with:); the bases and
	keywords go to the helper."
	preNodes := self ___irHelperPreNodes___.
	preValues := OrderedCollection new.
	decoValues := OrderedCollection new.
	needsBuildClass := self ___builtinsAreOverridden___.
	self ___irHeaderNodesDo___: [:n | | v |
		(needsBuildClass and: [(self ___irIsDecoratorNode___: n) not]) ifTrue: [
			needsBuildClass := false.
			self ___emitRequireBuildClassWith___: e].
		v := e valueOf: [e expressionNode: n].
		(self ___irIsDecoratorNode___: n)
			ifTrue: [decoValues add: v]
			ifFalse: [preValues add: v]].
	needsBuildClass ifTrue: [self ___emitRequireBuildClassWith___: e].
	sel := self ___irHelperSelector___: carriedNames pre: preNodes notEmpty.
	hb := self ___irBuildClassHelper___: sel carrying: carriedNames pre: preNodes
		on: builder nested: true.
	builder ___irNoteClassHelper___: sel source: hb classSide: self ___irRunsWithClassReceiver___.
	args := carriedNames isEmpty
		ifTrue: [#()]
		ifFalse: [{ builder localVar: #'___irCaptured___'. builder localVar: #'___irSetters___' }].
	preNodes isEmpty ifFalse: [args := args , { builder arrayOf: preValues asArray }].
	"At the ``class'' line, with no map entry, as the method-local class's send
	(___emitIRStatementOn___:): the outer frame reports that line while the
	nested body runs."
	builder at: self beginPosition.
	call := builder ___irNoteClassHelperSend___:
		(builder send: sel to: builder selfNode with: args env: 1)
		selector: sel.
	decoValues isEmpty ifFalse: [
		^ self ___emitIRNestedCallerDecorationOf___: call values: decoValues with: e].
	e statement: [e assign: self ___stVarName___ from: [e node: call]]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitIRRequireBuildClassOn___: aBuilder [
	"``NameError ___requireBuildClass___'', as the text's class statement
	writes it under a ``__builtins__'' override (printSmalltalkOn:): CPython's
	LOAD_BUILD_CLASS, which looks ``__build_class__'' up in the code's
	builtins and raises when they lack it.  Asked after the decorators and
	before the bases, as LOAD_BUILD_CLASS stands in CPython's code."

	aBuilder add: (aBuilder
		send: #'___requireBuildClass___'
		to: (aBuilder globalNamed: #NameError)
		with: #()
		env: 0)

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitIRStatementOn___: aBuilder [
	"``<C> := self ___irClassDef_<n>_<C>___:'' -- the class statement as a
	send of a helper method of its own, which is CPython's class-body frame
	(___irBuildClassHelper___:carrying:pre:on:).  A decorated class's helper
	answers it undecorated, and the decorators are applied here, in the
	enclosing frame (#2387, ___emitIRCallerDecorationOf___:...).

	The helper is BUILT HERE, through IR, while the compile context is exactly
	the one the class is emitted under.  Where it is INSTALLED is the builder's
	decision (___irNoteClassHelper___:source:): on the target class now for an
	ordinary build, and once per class at regeneration time for a SHARED
	build, whose targetClass at this point is importlib's stand-in rather than
	any class the method will run on.  A build failure raises, which the
	seam's handler turns into a fallback to the whole method's text.

	There is no compiled-text helper any more (plan P3.7c): a class the IR
	helper cannot build refuses its enclosing def
	(___irMethodLocalClassReason___:), so the def is compiled from text,
	class and all, as on the text arm."

	| sel src carried args routesToModule routesToCell helperReason preNodes preValues decoValues call needsBuildClass |
	"A class a class-body loop, ``try'' or ``with'' binds (plan P3.7): built as
	the class-body ``if'' builds one, and stored on the class."
	self ___inClassBodyRuntimeScope___
		ifTrue: [^ self ___emitIRClassBodyRuntimeClassOn___: aBuilder].
	"A class of MODULE scope, built by the module body's seam: at the top of
	the body (P4.4b), or nested in a module-level if, try, with, loop or
	match case (P4.4c).  The statement holds the canonical-class guard and
	the binding; the class's body is its helper's.  isModuleScopeClassDef
	answers false inside a def, a lambda or a class body, whose classes are
	method-local (P3) or the enclosing helper's."
	self isModuleScopeClassDef
		ifTrue: [^ self ___emitIRModuleClassStatementOn___: aBuilder].
	"A class of a DOIT's own scope (plan P5.4): the same shape, with no
	module to probe or register in."
	self ___isDoitScopeClassDef___
		ifTrue: [^ self ___emitIRDoitClassStatementOn___: aBuilder].
	"ASK THE ROUTING QUESTION FIRST.  ___irBuildClassHelper___:carrying:pre:on:
	below WALKS THE CLASS BODY, into the class's own scope, and the answer
	differs on the two sides of that call: eligibility asked it before and got
	``module'', this emit asked it after and got ``local'', so the method
	assigned a temp while every read of the name went to the module instance
	-- NameError under the flag, correct on text."
	routesToModule := self ___nameStoreRoutesToModule___: (self ___manglePrivate___: name) asSymbol.
	"``nonlocal C; class C: ...'' in a method of a function-local class binds
	the function's C through the class's setter cell (#2332).  Asked here for
	the same reason; the module route wins."
	routesToCell := routesToModule not
		and: [self ___nameStoreRoutesToClassCell___: (self ___manglePrivate___: name) asSymbol].
	"In a def of a DOIT, the doit's own names are its globals, not captures
	(PyMethodIRBuilder >> localNameSetPastDoitScope, plan P5.4)."
	carried := self ___irCarriedCaptureNames___: (aBuilder localNameSetPastDoitScope).
	"Eligibility refused every class the IR helper cannot build
	(___irMethodLocalClassReason___:), so a reason HERE means the two drifted
	apart -- some compile-context state differs between eligibility and this
	emit.  It raises, which is a counted fallback of the whole def to text
	(and a SystemError under GRAIL_IR_STRICT), never a silent text build."
	helperReason := self ___irClassHelperReason___: aBuilder localNameSetPastDoitScope.
	helperReason isNil ifFalse: [
		Error signal: 'IR class helper for ' , name asString
			, ' refused at emit after eligibility admitted it: ' , helperReason].
	"THE HEADER IS EVALUATED HERE, in the enclosing frame and before the helper
	is built, in CPython's __build_class__ order: decorators, bases, keywords.
	Before the build, for the reason the routing question above is asked first
	-- the build walks into the class's own scope -- and it is the ENCLOSING
	scope these expressions read.  The bases and keywords go to the helper; the
	decorators stay here, where they are applied (#2387, below)."
	preNodes := self ___irHelperPreNodes___.
	preValues := OrderedCollection new.
	decoValues := OrderedCollection new.
	needsBuildClass := self ___builtinsAreOverridden___.
	self ___irHeaderNodesDo___: [:n | | v |
		(needsBuildClass and: [(self ___irIsDecoratorNode___: n) not]) ifTrue: [
			needsBuildClass := false.
			self ___emitIRRequireBuildClassOn___: aBuilder].
		v := n ___emitIRValueOn___: aBuilder.
		(self ___irIsDecoratorNode___: n)
			ifTrue: [decoValues add: v]
			ifFalse: [preValues add: v]].
	needsBuildClass ifTrue: [self ___emitIRRequireBuildClassOn___: aBuilder].
	preValues := preValues asArray.
	sel := self ___irHelperSelector___: carried pre: preNodes notEmpty.
	src := self ___irBuildClassHelper___: sel carrying: carried pre: preNodes on: aBuilder.
	aBuilder ___irNoteClassHelper___: sel source: src
		classSide: self ___irRunsWithClassReceiver___.
	"THE ARGUMENT ARRAY IS BUILT BEFORE THE STAMP.  Each captured read stamps
	the builder itself, so a stamp set before them would be overwritten by the
	LAST one and the send would inherit that read's position (cut 73's rule)."
	args := carried isEmpty
		ifTrue: [#()]
		ifFalse: [
			"``[x]'' and ``[:v | x := v]'' per carried name: see
			___irCarriedReaderBlockFor___:on: and ___irCarriedSetterBlockFor___:on:.
			A setter per carried name rather than per written name: the write
			set is a side effect OF generating the class emit and so is not
			known until after the helper's selector and arity have been fixed,
			while the carried list is a static property of the tree.  An unused
			setter block costs one block object and nothing else."
			{ aBuilder arrayOf: (carried collect: [:c |
					self ___irCarriedReaderBlockFor___: c on: aBuilder]).
			  aBuilder arrayOf: (carried collect: [:c |
					self ___irCarriedSetterBlockFor___: c on: aBuilder]) }].
	preNodes isEmpty ifFalse: [args := args , { aBuilder arrayOf: preValues }].
	"``atNode:'': the class's OFFSET, so the enclosing frame reports the
	``class'' line while the body runs, AND its extent as a position-map
	entry.  The entry is what a class nested in a compound statement of the
	def -- an if, loop, try, with or match case -- needs (#2420): a step
	point's line is read from the smallest mapped range holding its offset,
	and without a range of its own the class keyword's offset fell in the
	enclosing statement's, so the def's frame read that statement's first
	line, where CPython reads the ``class'' line.  It is the entry
	___emitIRModuleClassStatementOn___: arms for a module-level class nested
	the same way (P4.4c).

	At the top of the body too, where nothing encloses the class: the extent
	is the span CPython gives this frame's entry in a traceback through the
	class build -- the ``class'' line through the end of the suite, measured
	on 3.14 for a raising body, a raising metaclass and a raising
	__init_subclass__ alike, with a statement after the class and with the
	class last in the def.  This used to stamp the offset alone, for fear
	the extent ran one line past the suite; it does not, and the traceback
	showed the ``class'' line by itself."
	aBuilder atNode: self.
	"THE SEND IS RECORDED with its helper (___irNoteClassHelperSend___:selector:),
	and is never made: each generation of this method performs the helper's
	METHOD instead, so the class is built whatever receiver the method runs on
	(PyMethodIRBuilder >> ___irPerformingHelpers___:do:)."
	call := aBuilder ___irNoteClassHelperSend___:
		(aBuilder send: sel to: aBuilder selfNode with: args env: 1)
		selector: sel.
	decoValues isEmpty ifFalse: [
		^ self ___emitIRCallerDecorationOf___: call values: decoValues
			toModule: routesToModule toCell: routesToCell on: aBuilder].
	"``global C; class C: ...'' binds the MODULE's C, not a temp of the
	enclosing scope -- the same rule and the same store the assignment, the
	for-target and the import alias all route through.  Only the binding
	differs; the helper send above is unchanged, which is what makes this the
	same cut as those."
	routesToModule
		ifTrue: [
			"THE CALL IS THE WHOLE STATEMENT, with no store around it.  The
			helper's own text already binds the module -- the class emit routes
			its binding through the same rule the assignment does, so the
			generated block ends in ``<mod> ___instance___ dynamicInstVarAt:
			#C put: C'' -- and its ``^ C'' then answers the method temp that
			store BYPASSED, which is nil.  Assigning that answer to the module
			overwrote the class with nil, and the next read of the name raised
			NameError (test_global test_class_def, flag-on only).  The text
			path emits no outer store here either; this is the same shape."
			aBuilder add: call.
			^ self].
	routesToCell ifTrue: [
		aBuilder add: (self
			___emitIRClassCellStoreOf___: (self ___manglePrivate___: name) asSymbol
			from: call on: aBuilder).
		^ self].
	aBuilder add: (aBuilder
		assign: (aBuilder leafFor: (self ___manglePrivate___: name) asSymbol)
		from: call).
	^ self

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___emitModuleNameValueWith___: e [
	"The value CPython's class body binds ``__module__'' to before its first
	statement: the globals' ``__name__''.

	__module__ is the defining module's dotted NAME STRING (CPython
	semantics), emitted as a compile-time literal via the enclosing
	ModuleAst.  Never the module instance — see
	___enclosingModuleName___ for the reachability rationale.

	EXCEPT IN A DOIT, where the literal was always '__main__' and so
	ignored the globals exec() was handed (GemTalk/Grail#1170).  CPython's
	class body opens with ``__module__ = __name__'', a run-time read of
	the globals, so a doit's class reads its ``__name__'' when it runs.
	Still a string, so the reachability constraint holds.

	And in a module that REBINDS ``__name__'' at top level, which reads it
	too (___readsRebindableModuleName___)."

	self ___readsModuleNameAtRunTime___ ifTrue: [
		^ e paren: [
			e send: #'___doitModuleName___:' env: nil
				to: [self ___emitBuiltinsInstanceOn___: e]
				with: {[e var: '___pyGlobals___']}]].
	self ___readsRebindableModuleName___ ifTrue: [
		^ e paren: [
			e send: #'___moduleAttrLoad___:' env: 1 to: [e var: 'self']
				with: {[e symbol: '__name__']}]].
	^ e string: self ___enclosingModuleName___

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___emitNonlocalClassCellWrite___: stmt on: e [
	"Emit ``nonlocal __class__; __class__ = v'' as a write to the ENCLOSING
	class's cell.

	CPython's ``__class__'' is a closure cell that every method of the class
	shares, so the write is visible to all of them -- not a local rebinding.
	Grail has no assignable ``__class__'' temp (___nonlocalTargetIsAssignableHere___
	refuses it for exactly that reason), so the write goes to the cell the class
	carries and the reads are compiled to consult it: see
	___classCellIsRebindable___, which is what turns those reads on for this
	class and only this class.

	Silently drops the write when there is NO enclosing class -- a class body at
	module scope, or one nested directly in another class body.  There is no
	cell to write in either case, and dropping is what happened before."

	| valueAst read |
	valueAst := self ___assignedValueAstOf___: stmt.
	valueAst ifNil: [^ self].
	read := CallAst ___enclosingClassRead___.
	read ifNil: [
		"``(nil).'' -- the statement the text has always written here, from when
		the guard could only run after the open paren had been written."
		^ e statement: [e paren: [e nilLiteral]]].
	e statement: [
		e send: #'___grailSetClassCell___:' env: 1
			to: [e paren: [CallAst ___emitEnclosingClassRead___: read on: e]]
			with: {[e parenthesizedNode: valueAst]}]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___emitQualnameStoreOn___: e [
	"``__qualname__'' when this class is nested: the dotted path CPython gives
	it, read off the lexical scope stack -- ``Outer.Inner'', ``fn.<locals>.C'',
	``Outer.meth.<locals>.C''.  object class >> __qualname__ looks for exactly
	this holder entry and falls back to the bare name, so a top-level class needs
	no store and gets none (the prefix is nil).

	Stamped BEFORE THE BODY RUNS, where CPython's compiler puts its
	``__qualname__ = ...'' store: at the top of the class body.  It used to go
	out after the body, just ahead of the class decorators, and that was too
	late for everything the body runs -- a METHOD decorator is applied at its
	def, and the function it is handed (UnboundMethod >> __qualname__) builds
	its name from this class's qualname.  Read before the stamp, that was the
	bare ``C'', so ``def f(): class C: @d def m'' handed d a function named
	``C.m'' where CPython's is ``f.<locals>.C.m'' (#2291) -- and the answer is
	memoized per (class, selector), so ``C.m.__qualname__'' read afterwards
	kept the short name too (``Inner.im'' for ``f.<locals>.C.Inner.im'', in
	a class nested in that one).

	This replaced a store the PARENT emitted after each nested class's emit,
	built from the parent's own runtime ``__qualname__''.  Three things were
	wrong with that and are right here: it ran BEFORE the parent's own qualname
	was stamped, so a doubly-nested class read the short answer; it selected
	direct ClassDefAst children only, so a class under a class-body ``if'' got
	nothing; and it had to guard on the target still being a class, because it
	ran after the nested DECORATORS and ``@member'' on a nested enum class
	returns a marker with no holder.  Stamped here it precedes the class
	decorators too, which is also where CPython stamps it -- a decorator that
	returns something else never receives the qualname in CPython either.  A
	``__qualname__ = ...'' in the body runs later and so still overrides it."
	"A class whose name the enclosing function declares ``global'' binds at
	module level and so has the BARE qualname -- CallAst ___qualnameFor___:name:
	applies that rule for a def, and the prefix walk alone does not.
	``def f(): global Bad; class Bad: ...'' reported ``f.<locals>.Bad'', so
	pickle refused it as a local object (test_pickle's test_evil_* tests)."
	"A ``class _'' is named ``_'' (#2854).  ``_'' is no Smalltalk identifier, so
	the parser renames it to ``___unused___'' or a numbered ``___unusedN___''
	(PythonParser >> underscoreDefName), and the GemStone class is named that:
	``class _: pass; _.__name__'' answered '___unused___'.  The GemStone name
	stays, because it also keys the canonical class registry and two ``class
	_'' statements in one module need two keys; the class carries ``_'' as
	type() carries the name it was asked for, under ___name___ and
	___qualname___, which object class >> __name__ and __qualname__ read
	first.  Then even a top-level one gets a qualname store."

	"A body that declares ``__qualname__'' global or nonlocal sends CPython's
	store to that binding (___emitImplicitStoreElsewhere___:value:on:,
	#3333), and type.__new__, finding no ``__qualname__'' in the namespace,
	gives the class its bare name -- so no holder entry, unless ``class _''
	needs its written name there."

	| prefix underscore written qualname |
	underscore := NameAst ___isUnderscoreBinding___: name.
	written := NameAst ___writtenSpellingOf___: name.
	prefix := (CallAst ___isGlobalDeclaredScope___: self)
		ifTrue: [nil]
		ifFalse: [CallAst ___qualnamePrefixBefore___: self].
	qualname := prefix isNil ifTrue: [written] ifFalse: [prefix , '.' , written].
	underscore ifTrue: [
		e statement: [
			e send: #'___classHolderAttrStore___:put:' env: 1 to: [e var: self ___stVarName___]
				with: {[e symbol: '___name___']. [e string: written]}]].
	(self ___classBodyDeclaresElsewhere___: #'__qualname__') ifTrue: [
		self ___emitImplicitStoreElsewhere___: #'__qualname__'
			value: (ConstantAst new value: qualname; kind: nil; yourself)
			on: e.
		prefix := nil].
	(prefix notNil or: [underscore]) ifTrue: [
		e statement: [
			e send: #'___classHolderAttrStore___:put:' env: 1 to: [e var: self ___stVarName___]
				with: {[e symbol: '___qualname___'].
					[e string: (prefix isNil ifTrue: [written] ifFalse: [qualname])]}]]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitRequireBuildClassWith___: e [
	"___emitIRRequireBuildClassOn___: through a class build emitter, for a
	class nested in a class body whose helper is being built."

	e statement: [e send: #'___requireBuildClass___' env: 0 to: [e var: 'NameError']]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___emitRuntimeAllocationOn___: src initSelector: initSelector ownNew: aBoolean [
	"The part of the instantiation method that allocates through the runtime
	allocator, which calls whatever __new__ the class has: a def, or an
	attribute assigned to it.  Every class takes it but a direct subclass of
	str, bytes, bytearray, tuple or dict with no __new__ of its own
	(emitInstantiationMethodFor:initSelector:emitter:).  aBoolean says whether
	the class has a Python __new__ of its own, a def or an assigned one."

	| lf |
	lf := Character lf asString.
	"Route through the runtime allocator so a class-body (or
	inherited) ``def __new__(cls, ...)`` runs with the class
	as receiver before __init__ -- see object class >>
	___allocateInstance___:kw: (vendored fractions.py's
	Fraction.__new__ carries ALL of its construction)."
	src nextPutAll: 'instance := self @env1:___allocateInstance___: ___pos___ kw: ___kw___.'; nextPutAll: lf.
	"Watched for __del__ here too, before the checks below can
	answer it: the allocator watches what it makes itself, but
	not what a class's own __new__ makes some other way --
	``dict.__new__(cls)'' in the pure-Python OrderedDict.  The
	watch is idempotent (Object >> ___grailWatchForDel___, #2755)."
	src nextPutAll: 'instance @env1:___grailWatchForDel___.'; nextPutAll: lf.
	"A CLASS came back -- this is a metaclass called directly,
	``Meta(name, bases, ns)'', which is how six.add_metaclass
	builds (#1411) -- and its __init__ cannot be reached by
	the sends below: they go to the CLASS, whose own chain is
	the Smalltalk metaclass's and ends at object's no-op, not
	to the Python metaclass that built it.  See
	object class >> ___grailInitBuiltClass___:pos:kw:."
	src nextPutAll: '(instance @env0:isBehavior) ifTrue: [^ self @env1:___grailInitBuiltClass___: instance pos: ___pos___ kw: ___kw___].'; nextPutAll: lf.
	"__new__ answered something that is not an instance of this
	class: CPython hands it back without __init__ (#1425).  See
	object >> ___grailNewResultSkipsInit___:."
	src nextPutAll: '(self @env1:___grailNewResultSkipsInit___: instance) ifTrue: [^ instance].'; nextPutAll: lf.
	"A subclass of a built-in COLLECTION (list, ...) with no
	__init__ of its own inherits population from the built-in
	__init__.  Detected at RUNTIME (isKindOf) so DYNAMIC bases --
	``class T(self.type2test)'' (list_tests test_getitemoverwriteiter)
	-- work too, unlike the static firstBaseIsX paths above.
	``new:'' says whether the class defined its own __new__;
	CPython then makes the inherited __init__ lenient about the
	args __new__ already consumed (test_keywords_in_subclass's
	subclass_with_new)."
	initSelector isNil ifTrue: [
		src
			nextPutAll: 'instance @env1:___pyBuiltinSubclassInit___: ___pos___ kw: ___kw___ new: ';
			nextPutAll: (aBoolean ifTrue: ['true'] ifFalse: ['false']);
			nextPutAll: '.'; nextPutAll: lf]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitTable___: aSelector entries: entries category: aCategory emitter: e [
	"Compile the class-side accessor aSelector answering a KeyValueDictionary
	filled by entries -- each `` @env0:at: <key> put: <value>;'' -- under
	GemStone's 5M-byte limit on a string literal.

	Every per-method table a class carries (docs, code objects, signatures,
	default keys, receivers, annotations, type parameters) was ONE accessor
	whose source is ONE literal in the class-build text, with an entry per
	method.  A class with thousands of methods -- idna's generated UTS46Tests
	has 6,329 -- made that literal millions of characters, and the limit is in
	STORAGE bytes: one character above U+FFFF anywhere in the class, escaped
	or not, makes the whole build text four bytes a character.  The import then failed with an
	uncatchable ``string literal too big'' CompileError.

	A table that fits is the single accessor every class used to get, and
	still does.  One that does not is split into chunk accessors
	``<stem>_N___:'' that each fill the table they are handed, and aSelector
	threads a fresh one through them, so every reader asks the selector it
	always asked.  (The IR text twin's ___irTextSources___ table was split the
	same way until P2.3b deleted it.)"

	^ self ___emitTable___: aSelector entries: entries map: nil category: aCategory emitter: e

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___emitTable___: aSelector entries: entries map: aMapStream category: aCategory emitter: e [
	"___emitTable___:entries:category:emitter:, which this is with aMapStream
	nil, for a table whose entries are translated Python that runs later: the
	method annotations, whose annotate blocks evaluate a method's annotations
	when they are read.

	aMapStream is the PrettyWriteStream every entry was written on, and each
	entry is { text. first map index. last map index. offset in aMapStream }
	(___methodAnnotationsTableEntriesFor___:on:).  Every accessor that holds
	entries is marked as Python and ends with the position map of the entries it
	holds, each moved from where it was written to where it lands
	(___writeTableEntries___:on:map:).

	WHY.  An annotate block's home is the accessor that built it, which has long
	returned by the time the block runs.  Unmarked and unmapped, the traceback
	walk took that home for Grail's runtime and pushed no frame for the block.
	The home was then left pending, so every frame above it was skipped too: an
	error in a method's annotations lost its ``__annotate__'' frame and every
	caller up to the handler, on the text arm only (#3134).  With the marker the
	block is a Python frame, which ___nestedFrameNameFor___:line:block: names
	``__annotate__''.  With the map, the send in flight resolves to its
	annotation's own line and columns, as a nested def's does from its home.

	The chunks are measured with each entry's map, which is part of the
	literal."

	| chunks src stem main segments |
	chunks := self ___literalChunks___: entries spelledBy: [:each |
		aMapStream isNil
			ifTrue: [each]
			ifFalse: [(each at: 1) , (aMapStream mapCommentSegments: { { each at: 2. each at: 3. 0 } })]].
	chunks size <= 1 ifTrue: [
		src := WriteStream on: String new.
		src nextPutAll: aSelector; lf.
		aMapStream notNil ifTrue: [self ___emitPythonPragmaOn___: src].
		src nextPutAll: '	^ ((KeyValueDictionary @env0:new)'.
		segments := self ___writeTableEntries___: entries on: src map: aMapStream.
		src nextPutAll: ' @env0:yourself)'.
		aMapStream notNil ifTrue: [src nextPutAll: (aMapStream mapCommentSegments: segments)].
		^ self
			emitCompileMethodOn: self ___stVarName___
			source: src contents
			category: aCategory
			env: 1
			classSide: true
			emitter: e].
	stem := aSelector copyFrom: 1 to: aSelector size - 3.
	1 to: chunks size do: [:i |
		src := WriteStream on: String new.
		src nextPutAll: stem , '_' , i printString , '___: ___d___'; lf.
		aMapStream notNil ifTrue: [self ___emitPythonPragmaOn___: src].
		src nextPutAll: '	^ ___d___'.
		segments := self ___writeTableEntries___: (chunks at: i) on: src map: aMapStream.
		src nextPutAll: ' @env0:yourself'.
		aMapStream notNil ifTrue: [src nextPutAll: (aMapStream mapCommentSegments: segments)].
		self
			emitCompileMethodOn: self ___stVarName___
			source: src contents
			category: aCategory
			env: 1
			classSide: true
			emitter: e].
	main := WriteStream on: String new.
	main nextPutAll: aSelector; lf; nextPutAll: '	^ '.
	main nextPutAll: ((1 to: chunks size) inject: '(KeyValueDictionary @env0:new)'
		into: [:acc :i | '(self ' , stem , '_' , i printString , '___: ' , acc , ')']).
	self
		emitCompileMethodOn: self ___stVarName___
		source: main contents
		category: aCategory
		env: 1
		classSide: true
		emitter: e

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___enclosingModuleName___ [
	"The dotted Python name of the module this class definition textually
	lives in, read from the enclosing ModuleAst (loadModuleFromPath: stamps
	``moduleAst name:'' before codegen).  '__main__' when there is no named
	module (plain eval) — CPython's default for exec'd code.  Used to emit
	``Cls.__module__'' as a compile-time NAME STRING (CPython semantics:
	__module__ IS a string).  Storing the module INSTANCE (the old emit)
	made every committed class drag its defining session's module instance
	— and that instance's entire globals graph — into any commit that
	reached the class: exactly the ephemeron/commit-conflict shape the
	session-state refactor removed, resurfacing through class reachability.

	A DOIT's ``__module__'' does not come from here: its ModuleAst carries the
	parser's default '__main__', so the stamp reads ``__name__'' at run time
	instead (___readsModuleNameAtRunTime___, GemTalk/Grail#1170).  The
	canonical-class registry keys still do."

	| node |
	node := self.
	[node notNil] whileTrue: [
		(node isKindOf: ModuleAst) ifTrue: [
			^ node name ifNil: ['__main__'] ifNotNil: [:n | n asString]].
		node := node parent].
	^ '__main__'

]

{ #category : 'Grail-other' }
ClassDefAst >> ___enclosingScopeIdentifierFor___: aSymbol [
	"How to NAME aSymbol in the scope this class definition sits in -- used by
	the closure-cell stores, whose reader block and setter block both run in
	that scope rather than inside the class.

	Not simply the transport identifier.  ``self'' is reserved AND is usually
	the Smalltalk RECEIVER of the enclosing method, which has no ``_self'' temp
	at all -- so blindly mangling a captured ``self'' emitted an undeclared
	variable and cost the whole enclosing method (test_super's
	test_mixed_staticmethod_hierarchy, whose method-local @staticmethod closes
	over the test's own ``self'' to call assertFalse).  The transport temp
	exists only where NameAst's reserved-name rename would read it, so the
	answer comes from that same predicate, asked from a probe node planted in
	the enclosing scope."

	| probe |
	probe := NameAst with: aSymbol.
	probe setParent: self parent.
	"The receiver of the method this statement stands in, under whatever
	name the method gives it -- a classmethod's ``cls'' is Smalltalk ``self''
	there, and spelled bare it was an undeclared variable that cost the
	whole method (#2585)."
	(probe ___readsReceiverOfEnclosingMethod___: aSymbol pastClass: true)
		ifTrue: [^ 'self'].
	(NameAst isReservedSmalltalkIdentifier: aSymbol) ifFalse: [^ aSymbol asString].
	^ (probe ___enclosingFuncDeclaresReservedParam___: aSymbol)
		ifTrue: [NameAst ___transportIdentifierFor___: aSymbol]
		ifFalse: [aSymbol asString]

]

{ #category : 'Grail-Annotations' }
ClassDefAst >> ___executionRecordExpression___ [
	"The set of the numbers of the annotations that ran: a temp of the block
	the class is built in, which the annotate function closes over -- CPython's
	``__conditional_annotations__'' cell, which is not in the class __dict__
	either."

	^ '___executedAnnotations___'

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___forwardCapturesBeyondClassTo: savedCapturedNames writes: savedCapturedWriteNames [
	"Register on the ENCLOSING class's captured sets every name this class
	statement's captured sets hold that the statement reads from beyond that
	class -- as ___emitClosureCellStoresOn:className:saved:savedWrite: does
	for each cell it stores, without storing anything.

	For the names the class's DECORATORS read, which register while the
	decorators are emitted, inside this class's window and after both cell
	emits.  A decorator is evaluated where the class statement stands, so a
	name from beyond the enclosing method's class is a cell of THAT class
	(AbstractNode >> ___headerLocalBeyondClass___:, FunctionDefAst >>
	___printDecoratorNameWith___:name:).  The cell emit made after the decorators
	used to forward them, and went with #2400."

	savedCapturedNames isNil ifFalse: [
		(CallAst classCapturedNames ifNil: [#()]) do: [:cap |
			(self ___headerLocalBeyondClass___: cap asSymbol)
				ifTrue: [savedCapturedNames add: cap asSymbol]]].
	savedCapturedWriteNames isNil ifFalse: [
		(CallAst classCapturedWriteNames ifNil: [#()]) do: [:cap |
			(self ___headerLocalBeyondClass___: cap asSymbol)
				ifTrue: [savedCapturedWriteNames add: cap asSymbol]]]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___hasKeywordSplat___ [
	"``class C(**kwds)'' -- a header with a keyword whose NAME is known only at
	run time.  Its keywords are then gathered into one dict when the header is
	evaluated (``___hdrKwAll___'', importlib class >> ___classKeywordsFrom___:)
	and every consumer reads that: ``metaclass'' and ``boundary'' may be among
	a splat's keys, so neither can be split off by name at compile time.  A
	splat carrying ``metaclass'' used to reach __init_subclass__ as a keyword
	and the class was built by type (test_metaclass)."

	^ keywords notNil and: [keywords anySatisfy: [:kw | kw name isNil]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___hasOnlyConstantDefaults___: aDef [
	"Are aDef's parameter defaults all literals, so that leaving the def out
	skips no evaluation the program could notice?"

	| args |
	args := aDef args.
	args isNil ifTrue: [^ true].
	^ ((args defaults ifNil: [#()]) , (args kw_defaults ifNil: [#()]))
		allSatisfy: [:each | each isNil or: [each isKindOf: ConstantAst]]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___hasStarredBase___ [
	"``class C(*bases)'' -- a header whose base list is known only at run time.
	Such a statement takes the multiple-base path (runtime storage-base choice,
	resolve, merge) whatever the written count: the sole-base path reads its one
	base as written, and a starred expression is a list, not a class."

	^ bases notNil and: [bases anySatisfy: [:b | b isKindOf: StarredAst]]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___hdrKeywordTempAt___: anIndex [
	"The temp the header evaluation stores the anIndex'th keyword's value in.
	By POSITION, not by name: a ``**splat'' has no name, and two splats would
	otherwise collide."

	^ '___hdrKw' , anIndex printString , '___'

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___hdrTempForKeyword___: aKeyword [
	"The header temp holding aKeyword's value.  By identity, because the
	keyword nodes are what the consumers hold."

	1 to: keywords size do: [:i |
		(keywords at: i) == aKeyword ifTrue: [^ self ___hdrKeywordTempAt___: i]].
	^ self error: 'class keyword is not in this header'

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___headerMetaclassKeyword___ [
	"The header's ``metaclass='' keyword node, or nil."

	keywords isNil ifTrue: [^ nil].
	^ keywords detect: [:kw | kw name notNil and: [kw name asString = 'metaclass']]
		ifNone: [nil]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___inferredSlotNames___ [
	"The attribute names this class's own instance methods assign through
	``self'' -- ``self.x = v'', ``self.x += v'', ``self.a, self.b = t'',
	``self.x: T = v'', ``del self.x'', ``for self.i in ...'', ``with ... as
	self.f'' -- as an ordered, de-duplicated OrderedCollection of Symbols
	(first-assignment order), when GRAIL_INFERRED_SLOTS is on; empty otherwise.
	These become positions beside the declared __slots__ (see the caller),
	accessed by SEND rather than by instVar bytecode -- and EMPTY for a class
	that declares __slots__ at all, see the body.

	The walk is over the method bodies' AttributeAst nodes in Store / Del
	context whose receiver is the class's self parameter -- the same
	receiver test the __slots__ direct path applies at emit time: the
	parameter must be spelled ``self'' (selfParameterName; a class whose
	methods call it something else infers nothing), and a nested def /
	lambda / class is not descended into, because its ``self'' is a captured
	closure variable that the emit sites also refuse.  Private names are
	mangled through ___mangledAttr___ so the inferred name matches what the
	emit sites compare against.

	Not inferred, deliberately: dunder and sunder names (``self.__dict__ =
	...'' and ``self.__class__ = ...'' have their own paths; ``_value_'' /
	``_name_'' are the Enum protocol's, read by the enum runtime straight
	from dynamic-instVar storage); a name that is a
	@property / @x.setter / @x.deleter of THIS body (a data
	descriptor must keep winning over the instance store); and every name
	when the body defines __setattr__, __getattribute__ or __delattr__, whose
	``self.x = v'' must keep reaching the hook.  A SUBCLASS defining any of
	those over an inferring parent is handled at run time by the accessor
	installer's forwarders (object class >> ___grailInstallInferredSlots___:)."

	| names selfName props hooks |
	((importlib ___inferredSlotsEnabledForSource___: CallAst sourcePath)
		or: [importlib ___attrAccessorsEnabled___])
		ifFalse: [^ OrderedCollection new].
	"A class that DECLARES __slots__ infers nothing: the author enumerated
	its instance attributes, and CPython gives a name outside that list no
	storage (strict) or the per-instance __dict__ (a ``__dict__'' member).
	Inferring the other self-assigned names would give each a position and
	a pair whose setter is a raw store, so ``self.other = v'' in a strict
	class SUCCEEDED where CPython raises AttributeError (the flag-on
	MethodLocalSlotsTestCase failure).  Any __slots__ assignment counts,
	recognized literal or not, and in a block of the body too (#3717)."
	(self slotsValueAst notNil or: [self ___bindsSlotsAtRunTime___])
		ifTrue: [^ OrderedCollection new].
	selfName := self selfParameterName.
	selfName == #self ifFalse: [^ OrderedCollection new].
	hooks := #('__setattr__' '__getattribute__' '__delattr__').
	(self instanceMethodDefs anySatisfy: [:def | hooks includes: def name asString])
		ifTrue: [^ OrderedCollection new].
	props := self ___propertyNamesForSlots___.
	names := OrderedCollection new.
	self instanceMethodDefs do: [:def |
		self ___collectSelfAttrWrites___: def body self: selfName into: names].
	^ names reject: [:n |
		| str |
		str := n asString.
		(props includes: n)
			or: [(str size > 2
				and: [str first = $_ and: [str last = $_]])]]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irApplyDecorators___: decoValues to: anInnerNode on: aBuilder [
	"``d1 value: {d2 value: {anInnerNode} value: nil} value: nil'' -- the class
	decorators whose VALUES are the nodes decoValues (in source order, the
	outermost first) applied to anInnerNode bottom-up, as the walk applies them
	(printSmalltalkRuntimeWith:), each application stamped at its decorator's
	own node (#1406, #1518) -- built on aBuilder in the class statement's
	enclosing frame (#2387).  Each send is built after its receiver and its
	argument, so the stamp is the last one set before it."

	| node |
	node := anInnerNode.
	decoValues size to: 1 by: -1 do: [:i |
		| arr nilArg deco |
		arr := aBuilder arrayOf: { node }.
		nilArg := aBuilder nilLit.
		deco := self ___decoratorNodeAt___: i.
		(self ___irMapsDecoratorNode___: deco)
			ifTrue: [aBuilder atNode: deco]
			ifFalse: [aBuilder at: self beginPosition].
		node := aBuilder send: #'value:value:' to: (decoValues at: i) with: { arr. nilArg } env: 1].
	^ node

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irApplyDecoratorsFrom___: anIndex values: decoValues to: anInnerNode with: e [
	"Push onto e the application of the class decorators anIndex to the last
	-- their VALUES are the nodes decoValues -- to anInnerNode, bottom-up, each
	built under e's mapDecorator:of:do: as the walk's own loop builds it
	(printSmalltalkRuntimeWith:), so the stamping, and the machinery's position
	after each, are the walk's (#2387)."

	anIndex > decoValues size ifTrue: [^ e node: anInnerNode].
	^ e mapDecorator: (self ___decoratorNodeAt___: anIndex) of: self do: [
		e send: #'value:value:' env: nil
			to: [e node: (decoValues at: anIndex)]
			with: {
				[e braceArray: {[
					self ___irApplyDecoratorsFrom___: anIndex + 1 values: decoValues
						to: anInnerNode with: e]}].
				[e nilLiteral]}]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irBuildClassHelper___: aSelector carrying: carriedNames pre: preNodes on: aBuilder [
	"The method-local class helper BUILT THROUGH IR (P3.2): a PyMethodIRBuilder
	holding the class build, made by the walk the text arm prints the class
	with (printSmalltalkRuntimeWith:) through a ClassBuildIREmitter.  It is
	the only helper since plan P3.7c deleted the compiled-text one.
	Answered unbuilt-for-a-class: the enclosing builder files it
	(PyMethodIRBuilder >> ___irNoteClassHelper___:source:classSide:) on the
	class the enclosing method is installed on, or once per class for a
	shared build.

	THE HELPER IS ITS OWN METHOD, with cut 76's helper selector shape,
	because it is CPython's class-body frame: BaseException >>
	___classBodyHelperClassNameFor___: names that frame for the class, and
	ClassBodyTracebackTestCase pins it.

	ITS ARGUMENTS, in order:
	  * ``___irCaptured___'' and ``___irSetters___'' -- the reader and setter
	    blocks of the carried captures (cut 78);
	  * ``___irPre___'' -- the VALUES of the class's bases and keywords,
	    which the CALLER evaluated in the enclosing frame in CPython's
	    __build_class__ order, after the decorators (___irHelperPreNodes___).  Each is
	    unpacked into a temp ``___irPre_<k>___'' and the emitter reads that
	    temp wherever the class build names the node.

	THE PROLOGUE, built directly: the class's binding temp, the capture cells
	and their seeded identifiers, the body's codegen helper temps.  It never
	declares ``___curPos___'', as an IR method derives its positions from its
	step points (ClassBuildIREmitter >> curPos:).

	THE SOURCE attached is the class statement's own slice, decorators
	included, as a def's IR method attaches the def's, so a step point
	resolves to a Python line through the position map.  The class-build
	machinery is deliberately NOT stamped (ClassBuildIREmitter's class
	comment).

	A DECORATED class's helper answers it UNDECORATED: the decorators are
	evaluated and applied by the caller, in the enclosing frame, as CPython
	applies them (#2387, ___emitIRCallerDecorationOf___:...), so
	``___irPre___'' holds only the bases and keywords (___irHelperPreNodes___)."

	^ self ___irBuildClassHelper___: aSelector carrying: carriedNames pre: preNodes
		on: aBuilder nested: false

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irBuildClassHelper___: aSelector carrying: carriedNames pre: preNodes on: aBuilder nested: isNested [
	"___irBuildClassHelper___:carrying:pre:on:, for a method-local class
	(isNested false) or for a class NESTED in the body of one whose helper is
	being built through IR (isNested true, plan P3.4, sent from
	ClassBuildIREmitter >> statementNode:).  A nested class's helper is built
	inside the OUTER class's build, so the emit context its walk needs -- the
	carried captures' cells, the suppressed class-method seam -- is already in
	place (___irHelperEmitContext___:curPos:do:), and it carries the outer
	helper's captures unchanged; it is counted on a census row of its own,
	so the method-local helper count stays what it was."

	^ self ___irBuildClassHelper___: aSelector carrying: carriedNames pre: preNodes
		on: aBuilder nested: isNested module: false

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irBuildClassHelper___: aSelector carrying: carriedNames pre: preNodes on: aBuilder nested: isNested module: isModule [
	"___irBuildClassHelper___:carrying:pre:on:nested:, or, when isModule is
	true, the helper of a MODULE-LEVEL class statement (P4.4b), built for the
	statement helper of the module body's seam whose builder is aBuilder
	(___emitIRModuleClassStatementOn___:).

	A module-level class's helper carries nothing and leaves to its caller,
	beside the decorators, everything the walk makes only for a module-scope
	class: the canonical probe and guard, the end-of-build mark, the register,
	the overlay reset and the binding (ClassBuildIREmitter >>
	leavesModuleStatementToCaller).  Its emit context is the module body's,
	NOT the method-local helper's: the class-method seam stays on, so the
	class's defs are registered for their IR build and installed through
	___irInstallDef:, exactly as the text arm's class build installs them
	(___irModuleHelperEmitContextDo___:)."

	| hb e module moduleSrc begin end bindName firstLine restOffset savedValueDefNode |
	hb := PyMethodIRBuilder class: aBuilder targetClass selector: aSelector env: 1.
	"A helper built inside a SHARED build -- a method-local class's def, a
	rebuild from source (P2.1), the rebuild of an enclosing statement that
	makes a method-local class's memo again (P4.6c, importlib
	___irRebuildMemoIdsFor___:...) -- is shared too.  Its target class is a
	stand-in, or a committed module class that must not be written, so a class
	nested in its body files its own helper where the helper is generated, not
	on the target class now (PyMethodIRBuilder >> ___irNoteClassHelper___:
	source:classSide:).  Generating it files them either way
	(___installDeferredClassHelpersOn___:)."
	aBuilder defersInstVars ifTrue: [hb deferInstVars].
	module := self module.
	moduleSrc := module source.
	"From the FIRST DECORATOR, not the ``class'' keyword: a decorator's
	application is stamped at the decorator's node (ClassBuildIREmitter >>
	mapDecorator:of:do:), and a node before the slice is clamped onto its
	first character, where two decorators' entries collide."
	begin := self beginPosition.
	firstLine := self beginLine.
	(decorator_list ifNil: [#()]) do: [:d |
		(d beginPosition notNil and: [begin isNil or: [d beginPosition < begin]])
			ifTrue: [begin := d beginPosition. firstLine := d beginLine]].
	end := (self endPosition ifNil: [moduleSrc size]) min: moduleSrc size.
	(moduleSrc notNil and: [begin notNil and: [begin >= 1 and: [begin <= end]]])
		ifTrue: [
			| slice |
			slice := moduleSrc copyFrom: begin to: end.
			slice last == Character lf ifFalse: [slice lf].
			"The trailer's first character, where the machinery is stamped
			(ClassBuildIREmitter >> restAt:)."
			restOffset := begin + slice size.
			"A DOIT's module has no path: its file is the compile's (plan P5.4)."
			slice add: '# line '; add: firstLine asString; add: ' file ';
				add: (module path ifNil: [AbstractNode ___sourceFilename___]) asString; lf.
			hb sourceString: slice fileName: (CallAst sourcePath ifNil: ['<grail>']) line: firstLine.
			hb sourceBase: begin].
	carriedNames isEmpty ifFalse: [
		hb argNamed: #'___irCaptured___'.
		hb argNamed: #'___irSetters___'].
	preNodes isEmpty ifFalse: [hb argNamed: #'___irPre___'].
	bindName := self ___stBindName___.
	(carriedNames anySatisfy: [:c |
		(self ___enclosingScopeIdentifierFor___: c asSymbol) = bindName])
			ifFalse: [hb tempNamed: bindName asSymbol].
	carriedNames doWithIndex: [:c :i |
		| ident |
		hb tempNamed: ('___irCell_' , i printString , '___') asSymbol.
		hb tempNamed: ('___irSetter_' , i printString , '___') asSymbol.
		ident := self ___enclosingScopeIdentifierFor___: c asSymbol.
		hb tempNamed: ident asSymbol.
		"A capture spelled like a Smalltalk pseudo-variable is the enclosing
		def's transport temp (``_super''), which a def's own builder registers
		under the PYTHON name (FunctionDefAst >> ___irLeafNameFor___:), so a
		read of ``super'' in a lambda or comprehension finds its leaf; the
		helper registers it under both (plan P3.7b: ``class super:'' in a def,
		read by its method-local class's body).  Not ``self'', ``nil'',
		``true'' or ``false'', which the class build emitter's ``var:'' reads
		as the receiver and the literals."
		(ident ~= c asString
			and: [(#(#'self' #'nil' #'true' #'false') includes: c asSymbol) not])
				ifTrue: [hb localNamed: c asSymbol sharing: ident asSymbol]].
	self ___classBodyHelperTemps___ do: [:t | hb tempNamed: t asString asSymbol].
	preNodes doWithIndex: [:n :k | hb tempNamed: ('___irPre_' , k printString , '___') asSymbol].
	"The capture prologue (cut 78): the cell, the setter, and the
	identifier seeded from the cell for the reads the build makes eagerly."
	carriedNames doWithIndex: [:c :i |
		| cell |
		cell := hb leafFor: ('___irCell_' , i printString , '___') asSymbol.
		hb add: (hb assign: cell from: (hb
			send: #at: to: (hb localVar: #'___irCaptured___') with: { hb obj: i } env: 0)).
		hb add: (hb assign: (hb leafFor: ('___irSetter_' , i printString , '___') asSymbol)
			from: (hb send: #at: to: (hb localVar: #'___irSetters___') with: { hb obj: i } env: 0)).
		hb add: (hb
			assign: (hb leafFor: (self ___enclosingScopeIdentifierFor___: c asSymbol) asSymbol)
			from: (hb send: #value to: (hb var: cell) with: #() env: 0))].
	preNodes doWithIndex: [:n :k |
		hb add: (hb assign: (hb leafFor: ('___irPre_' , k printString , '___') asSymbol)
			from: (hb send: #at: to: (hb localVar: #'___irPre___') with: { hb obj: k } env: 0))].
	e := ClassBuildIREmitter on: hb.
	e carried: carriedNames.
	"A decorated class's decorators are applied by this helper's CALLER, which
	evaluated them (#2387): the helper answers the undecorated class."
	e leavesDecoratorsToCaller: (isModule or: [self ___irCallerAppliesDecorators___]).
	e leavesModuleStatementToCaller: isModule.
	"...and every READ of a carried name goes through its reader block, not
	the seeded copy (plan P3.5, #2292): a lambda, a generator expression, a
	def built as a value or the annotate block runs after the class statement,
	and an eager read can follow a call that rebinds the enclosing variable.
	The copy is kept for a class-body ``nonlocal'' store, whose write-back
	reads it.  Not for a capture spelled like the variable the class is built
	in, which the build reads as the class under construction.

	The class's own NAME is such a capture too when the class is built in a
	block temp of its own (___buildsIntoBlockTemp___): the copy is the binding
	the helper assigns and answers once the class is complete, but a read of
	the name -- a lambda or comprehension in the body, run after the class
	statement -- is the enclosing variable's, which a later statement may
	rebind (#2426)."
	carriedNames doWithIndex: [:c :i |
		| ident |
		ident := self ___enclosingScopeIdentifierFor___: c asSymbol.
		ident = self ___stVarName___ ifFalse: [
			e carriedLeaf: (hb leafFor: ident asSymbol)
				cell: (hb leafFor: ('___irCell_' , i printString , '___') asSymbol)
				setter: (hb leafFor: ('___irSetter_' , i printString , '___') asSymbol)]].
	restOffset ifNotNil: [e restAt: restOffset].
	preNodes doWithIndex: [:n :k |
		e pre: n at: (hb leafFor: ('___irPre_' , k printString , '___') asSymbol)].
	importlib ___irCensusOn___ ifTrue: [
		importlib ___irCensusNote___: (isModule
				ifTrue: [#'th:irModuleHelper']
				ifFalse: [isNested ifTrue: [#'th:irNestedHelper'] ifFalse: [#'th:irHelper']])
			module: importlib ___irCensusModuleName___ def: name asString count: 1].
	"A class built inside a def a helper builds as a VALUE (plan P3.5: a class
	in a generic method's body, ``class Host: def m[T](self): class Nested:
	...'') is not part of that def's window: its body's reads are its own
	class-body reads, which ___readsAsClassBodyValue___ stands down for while
	classBodyValueDefNode is set.  The text reaches them by branches the IR
	read does not have, so the window is closed for this build."
	savedValueDefNode := CallAst classBodyValueDefNode.
	CallAst classBodyValueDefNode: nil.
	[isModule
		ifTrue: [self ___irModuleHelperEmitContextDo___: [self printSmalltalkRuntimeWith: e]]
		ifFalse: [
			isNested
				ifTrue: [self ___irNestedHelperEmitContextDo___: [self printSmalltalkRuntimeWith: e]]
				ifFalse: [
					self ___irHelperEmitContext___: carriedNames do: [
						self printSmalltalkRuntimeWith: e]]]]
		ensure: [CallAst classBodyValueDefNode: savedValueDefNode].
	e assertDepth: 0.
	hb add: (hb return: (hb localVar: bindName asSymbol)).
	^ hb

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irCallerAppliesDecorators___ [
	"Does the caller of this class's IR helper apply its decorators (#2387)?
	For every decorated class: CPython applies a class decorator from the frame
	the class statement runs in.  An undecorated class's helper is built as it
	always was, closure cells and binding included."

	^ decorator_list notNil and: [decorator_list notEmpty]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irCaptureBeyondClassNames___: localNames [
	"Carried captures that the text would forward through an intervening
	class's cell rather than read from a temp -- see ___irUncarriedCaptureNames___:."

	^ (self ___irCarriedCaptureNames___: localNames) select: [:c |
		[(self ___enclosingFunctionLocalBeyondClass___: c asSymbol)
			and: [(self ___irReachesThroughHelperCopy___: c asSymbol) not]]
			on: Error do: [:ex | ex return: true]]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irCarriedCaptureNames___: localNames [
	"The captured enclosing locals the helper CARRIES, sorted: ALL of them
	(cut 78).  Each arrives as the enclosing frame's own zero-argument READER
	BLOCK, so the class's cell reads what the enclosing binding holds AT READ
	TIME -- CPython's cell semantics, and the text's, including a rebinding
	after the class statement and a loop variable.

	Sorted so the argument order is stable across builds and platforms; the
	order is what the helper's ``___irCell_<i>___ := ___irCaptured___ at: i''
	prologue and the IR send's array agree on.

	The enclosing def is only needed for its existence: at MODULE scope there
	is no frame to capture from and nothing is carried.  It comes from the
	PARENT CHAIN, not CallAst functionBeingCompiled -- the seam asks
	___irEligible___ BEFORE ___installIRMethodOn___: sets that static, so at
	eligibility time it is nil (or, worse, some outer def), and the two moments
	must agree or the helper's arity will not match the send's."

	self ___irEnclosingFunctionDef___ isNil ifTrue: [^ #()].
	^ (self ___irClassCapturedNames___: localNames)
		asSortedCollection: [:a :b | a asString <= b asString]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irCarriedReaderBlockFor___: aName on: aBuilder [
	"``[x]'' for the carried capture aName -- a REAL block over the enclosing
	method's temp, which is what makes the class's cell read by reference.  The
	read is ``var: leafFor:'', not ``localVar:'': bare, with no unbound guard,
	because that is what the text's ``[x]'' compiles to.  The helper's argument
	(___emitIRStatementOn___:)."

	^ aBuilder inBlockDo: [
		| leaf |
		leaf := aBuilder leafFor: aName asSymbol.
		"Built inside a method-local class helper -- in a def it builds as a
		value (plan P3.5) -- a name the helper carries is read through the
		helper's own reader block, not its copy."
		aBuilder add: ((aBuilder classBuildEmitter notNil
				ifTrue: [aBuilder classBuildEmitter readOfCarriedLeaf: leaf])
			ifNil: [aBuilder var: leaf])]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irCarriedSetterBlockFor___: aName on: aBuilder [
	"``[:v | x := v]'' for the carried capture aName, the write half of
	___irCarriedReaderBlockFor___:on:, over the SAME leaf."

	^ aBuilder blockWithArg: #'___cellSetVal___' do: [:vLeaf |
		| leaf outerSetter |
		leaf := aBuilder leafFor: aName asSymbol.
		aBuilder add: (aBuilder assign: leaf from: (aBuilder var: vLeaf)).
		"...and a write to a name the enclosing helper carries goes out
		through that helper's own setter too."
		outerSetter := aBuilder classBuildEmitter notNil
			ifTrue: [aBuilder classBuildEmitter setterForCarriedLeaf: leaf].
		outerSetter ifNotNil: [
			aBuilder add: (aBuilder send: #'value:' to: (aBuilder var: outerSetter)
				with: { aBuilder var: vLeaf } env: 0)]]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irCellStore___: aKey of: aLeaf value: aNode on: aBuilder [
	"``<aLeaf> ___grailStoreClassCell___: #'<aKey>' put: <aNode>'' -- a closure-cell
	store, as ___emitClosureCellStoresOn:className:saved:savedWrite: writes it."

	^ aBuilder
		send: #'___grailStoreClassCell___:put:'
		to: (aBuilder var: aLeaf)
		with: { aBuilder obj: aKey asSymbol. aNode }
		env: 1

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassAnnotationLocalReads___: localNames [
	"The enclosing def's locals that a class-body annotation names: one at the
	top of the body, in a branch of a class-body statement, or in the body of
	a class nested in it -- every annotation the class build evaluates (an
	annotation inside a def's body never is).  A nested class's helper carries
	this class's captures, so its annotations count here too (plan P3.5)."

	| out |
	out := Set new.
	body isNil ifTrue: [^ out].
	body ___descendantsDo___: [:n |
		((n isKindOf: AnnAssignAst) and: [n ___isSimpleAnnotation___
			and: [(self ___irIsInsideAFunctionScope___: n) not]])
				ifTrue: [n annotation ___irReadLocalNamesInto___: out locals: localNames]].
	^ out

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassBodyBoundNames___ [
	"Every name a statement of this class body binds, under the name the body
	binds it as (mangled for a private one) and as written -- the names a
	class-body call must not name (___irClassBodyValueReason___:bound:)."

	| names |
	names := IdentitySet new.
	body isNil ifTrue: [^ names].
	body body do: [:stmt |
		(stmt respondsTo: #'___boundTargetNames___') ifTrue: [
			stmt ___boundTargetNames___ do: [:n | names add: n asSymbol]].
		(stmt isKindOf: FunctionDefAst) ifTrue: [names add: stmt name asSymbol].
		(stmt isKindOf: ClassDefAst) ifTrue: [names add: stmt name asSymbol]].
	^ names

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassBodyDeclaresNonlocalBelow___: aNode [
	"Is there a ``nonlocal'' statement anywhere in this class's subtree?  A
	``global'' does not qualify: it routes the name to the module instance,
	which the helper reaches as well as the enclosing method does."

	aNode isNil ifTrue: [^ false].
	aNode isString ifTrue: [^ false].
	(aNode isKindOf: NonlocalAst) ifTrue: [^ true].
	(aNode isKindOf: SequenceableCollection) ifTrue: [
		^ aNode anySatisfy: [:e | self ___irClassBodyDeclaresNonlocalBelow___: e]].
	(aNode isKindOf: AbstractNode) ifFalse: [^ false].
	aNode class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			(self ___irClassBodyDeclaresNonlocalBelow___: (aNode instVarAt: i))
				ifTrue: [^ true]]].
	^ false

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassBodyIfBranchReason___: aStmt bound: boundNames [
	"___irClassBodyIfReason___:bound: for one statement of a branch."

	(aStmt isKindOf: PassAst) ifTrue: [^ nil].
	(aStmt isKindOf: IfAst) ifTrue: [^ self ___irClassBodyIfReason___: aStmt bound: boundNames].
	"A def in a branch is built as a VALUE (emitClassBodyIfDef:on:,
	ClassBuildIREmitter >> statementNode:, plan P3.5): the nested-def IR
	emitter's closure, stored on the class.  So is the type-parameter scope
	function the parser wraps in an ``if'' for a PEP 695 method, class or
	alias in the body (PythonParser >> ___rewriteTypeParamStatement___),
	whose reads of the class namespace go through the class variable (NameAst
	>> ___emitIRAnnotationScopeClassRead___:on:).  A def the parser re-classed
	(@staticmethod / @classmethod) and one whose decorator reads its own name
	are built the same way (plan P3.7, ___irClassBodyValueDefReason___:bound:)."
	(aStmt isKindOf: FunctionDefAst) ifTrue: [
		^ (self ___irClassBodyValueDefReason___: aStmt bound: boundNames) ifNotNil: [:r |
			((CallAst ___isTypeParamScope___: aStmt) ifTrue: ['typeParams:'] ifFalse: ['if:def:']) , r]].
	"A class in a branch: emitClassBodyIfBranch:on: builds it with the nested
	class's own helper inside a value block and stores it through the
	definitional store (plan P3.7)."
	(aStmt isKindOf: ClassDefAst) ifTrue: [
		^ (self ___irNestedClassReason___: aStmt bound: boundNames) ifNotNil: [:r |
			'if:class:' , (r asString copyFrom: 'irHelper:nestedClass:' size + 1 to: r size)]].
	((aStmt isKindOf: AssignAst)
		and: [aStmt targets allSatisfy: [:t | t isKindOf: NameAst]]) ifTrue: [
			"``__slots__'' (and ``__renamed__'' / ``__transient__'') in a branch
			is a definitional store like any other; what the walk reads of it
			statically it reads through either emitter (plan P3.7)."
			^ (self ___irClassBodyValueReason___: aStmt value bound: boundNames)
				ifNotNil: [:r | 'if:assign:' , r]].
	((aStmt isKindOf: AnnAssignAst) and: [aStmt target isKindOf: NameAst]) ifTrue: [
		(self ___irClassHelperAnnotationReason___: aStmt bound: boundNames)
			ifNotNil: [:r | ^ 'if:' , (r asString copyFrom: 'irHelper:' size + 1 to: r size)].
		^ nil].
	((self ___isClassBodyRuntimeStatement___: aStmt)
		or: [(aStmt isKindOf: AssignAst) or: [aStmt isKindOf: DeleteAst]])
			ifTrue: [^ self ___irClassBodyRuntimeReason___: aStmt bound: boundNames].
	"An ``import'' in a branch takes the runtime emit, its names stored on the
	class (StatementAst >> ___emitIRImportStoreOf___:from:on:, plan P3.7)."
	((aStmt isKindOf: ImportAst) or: [aStmt isKindOf: ImportFromAst])
		ifTrue: [^ self ___irClassBodyRuntimeReason___: aStmt bound: boundNames].
	"A ``global'' or ``nonlocal'' declaration emits nothing on either path."
	((aStmt isKindOf: GlobalAst) or: [aStmt isKindOf: NonlocalAst]) ifTrue: [^ nil].
	"A constant expression is not evaluated; anything else in a branch is not
	the branch emit's."
	((aStmt isKindOf: ExprAst) and: [aStmt value isKindOf: ConstantAst]) ifTrue: [^ nil].
	^ 'if:' , aStmt class name asString

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassBodyIfReason___: anIf bound: boundNames [
	"Why the class-body ``if'' anIf refuses the class (and so its def), as the
	tail of a census row, or nil when the IR backend builds it (plan P3.4).

	The walk builds it through the emitter (emitClassBodyIf:on:): the test is a
	class-body value, and each branch statement takes one of
	emitClassBodyIfBranch:on:'s forms -- a nested ``if'', a NAME = value
	binding through the definitional store, an annotated name (its value
	stored, its run recorded), or a runtime statement emitted by its own
	emitter (___irClassBodyRuntimeReason___:bound:).  Refused: a def or a
	class in a branch, which the walk builds as a VALUE in a block of its own
	(emitClassBodyIfDef:on:), and any statement the branch emit does not
	handle (it would be dropped on every path)."

	(self ___irClassBodyValueReason___: anIf test bound: boundNames)
		ifNotNil: [:r | ^ 'if:test:' , r].
	{ anIf body. anIf orelse } do: [:suite |
		((suite isKindOf: SuiteAst) and: [suite body notNil]) ifTrue: [
			suite body do: [:st |
				(self ___irClassBodyIfBranchReason___: st bound: boundNames)
					ifNotNil: [:r | ^ r]]]].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassBodyRuntimeReason___: aStmt bound: boundNames [
	"Why the class-body RUNTIME statement aStmt -- one the walk emits through
	its own emitter (ClassBuildIREmitter >> statementNode:) -- refuses the class
	(and so its def), as the tail of a census row, or nil when the IR backend
	builds it (plan P3.4).

	The statement's own IR emitter builds it, as in a def, on the helper's
	builder: a name it READS is a class-body value read (NameAst >>
	___emitClassBodyValueWith___:), and a bare name it BINDS -- an assignment,
	a ``for'' target, an ``except ... as'' or ``with ... as'' name, an
	augmented assignment, a ``del'', an import, a ``match'' capture, an
	annotated name -- goes to the class's definitional store, as the text's
	class-body branches send it (AbstractNode >>
	___emitIRClassBodyRuntimeStoreOf___:from:on:).

	Admitted inside it: expression statements, assignments (one target: a
	name, an attribute, a subscript or a nest of them; or a chain of them),
	augmented assignments, ``del'', ``if'', ``for'', ``while'', ``try'' (and
	``except*''), ``with'', ``raise'', ``assert'', ``match'', imports,
	``pass'', ``break'' and ``continue'', an annotation of a name, an
	attribute or a subscript; and (plan P3.7) a def or a class, built as the
	class-body ``if'' builds one -- a value def or a nested class's helper,
	stored through the definitional store (FunctionDefAst >>
	___emitIRClassBodyRuntimeDefOn___:, ClassDefAst >>
	___emitIRClassBodyRuntimeClassOn___:), judged as that one is and not
	walked into.  Every expression in it is admitted as a class-body value is
	(___irClassBodyValueReason___:bound:).  Refused, each under its own row: an
	async statement and the scope declarations."

	^ self ___irClassBodyRuntimeReasonIn___: aStmt bound: boundNames

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassBodyRuntimeReasonIn___: aNode bound: boundNames [
	"___irClassBodyRuntimeReason___:bound:'s walk: aNode and its subtree, but
	not into a def or class it builds as a value (judged whole) or an
	expression (judged by ___irClassBodyValueReason___:bound:, which walks
	it).  ``parent'' points up and is skipped."

	| reason ivars |
	(aNode isKindOf: FunctionDefAst) ifTrue: [
		^ (self ___irClassBodyValueDefReason___: aNode bound: boundNames)
			ifNotNil: [:r | 'runtime:def:' , r]].
	(aNode isKindOf: ClassDefAst) ifTrue: [
		^ (self ___irNestedClassReason___: aNode bound: boundNames) ifNotNil: [:r |
			'runtime:class:' , (r asString copyFrom: 'irHelper:nestedClass:' size + 1 to: r size)]].
	(aNode isKindOf: StatementAst) ifTrue: [
		(self ___irClassBodyRuntimeStatementShapeReason___: aNode) ifNotNil: [:r | ^ r]].
	((aNode isKindOf: ExpressionAst) and: [(aNode parent isKindOf: ExpressionAst) not]) ifTrue: [
		^ (self ___irClassBodyValueReason___: aNode bound: boundNames)
			ifNotNil: [:r | 'runtime:' , r]].
	ivars := aNode class allInstVarNames.
	1 to: ivars size do: [:i |
		| v |
		(ivars at: i) == #'parent' ifFalse: [
			v := aNode instVarAt: i.
			(v isKindOf: AbstractNode)
				ifTrue: [
					reason := self ___irClassBodyRuntimeReasonIn___: v bound: boundNames.
					reason ifNotNil: [^ reason]]
				ifFalse: [
					((v isKindOf: Collection) and: [(v isKindOf: CharacterCollection) not]) ifTrue: [
						v do: [:e |
							(e isKindOf: AbstractNode) ifTrue: [
								reason := self ___irClassBodyRuntimeReasonIn___: e bound: boundNames.
								reason ifNotNil: [^ reason]]]]]]].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassBodyRuntimeStatementShapeReason___: aStmt [
	"___irClassBodyRuntimeReason___:bound:'s test of one statement's KIND (its
	expressions are tested apart, a def or class is judged whole), or nil."

	(((aStmt isKindOf: AsyncForAst) or: [aStmt isKindOf: AsyncWithAst]))
		ifTrue: [^ 'runtime:async'].
	"A chain stores each target from one evaluation (AssignAst >>
	___emitIRChainOn___:): a name through the definitional store (plan P3.7),
	an attribute, a subscript or an unpack through its own store, as in a def
	(#2340)."
	(aStmt isKindOf: AssignAst) ifTrue: [^ nil].
	"An annotated name stores its value through the definitional store and
	records that it ran, through the class build emitter (AnnAssignAst >>
	___emitIRStatementOn___:, plan P3.7)."
	(aStmt isKindOf: AnnAssignAst) ifTrue: [^ nil].
	((aStmt isKindOf: ImportFromAst) and: [aStmt wasStarImport]) ifTrue: [^ 'runtime:importStar'].
	"A relative import found at run time has only the text's emit (ImportFromAst
	>> ___resolvesAtRunTime___, #3508)."
	((aStmt isKindOf: ImportFromAst) and: [aStmt ___resolvesAtRunTime___])
		ifTrue: [^ 'runtime:importAtRunTime'].
	((aStmt isKindOf: ExprAst) or: [(aStmt isKindOf: AugAssignAst)
		or: [(aStmt isKindOf: DeleteAst) or: [(aStmt isKindOf: IfAst)
		or: [(aStmt isKindOf: ForAst) or: [(aStmt isKindOf: WhileAst)
		or: [(aStmt isKindOf: TryAst) or: [(aStmt isKindOf: WithAst)
		or: [(aStmt isKindOf: RaiseAst) or: [(aStmt isKindOf: AssertAst)
		or: [(aStmt isKindOf: PassAst) or: [(aStmt isKindOf: BreakAst)
		or: [(aStmt isKindOf: ContinueAst) or: [(aStmt isKindOf: MatchAst)
		or: [(aStmt isKindOf: ImportAst)
		or: [aStmt isKindOf: ImportFromAst]]]]]]]]]]]]]]]) ifTrue: [^ nil].
	^ 'runtime:' , aStmt class name asString

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassBodyValueDefReason___: aDef bound: boundNames [
	"Why a def the class build makes as a VALUE -- one in a class-body ``if''
	(emitClassBodyIfDef:on:) or in a loop, ``try'' or ``with''
	(FunctionDefAst >> ___emitIRClassBodyRuntimeDefOn___:) -- refuses the class
	(and so its def), as the tail of a census row, or nil when the IR
	backend builds it (ClassBuildIREmitter >> ___valueDef___:).

	Its decorators are class-body values.  A def the parser re-classed
	(@staticmethod / @classmethod) is built as any def, with that decorator
	applied at its own place in the chain (#2987, FunctionDefAst >>
	___decoratorRealisedByReclass___:); one whose decorator reads
	its own name (``@x.setter def x'') evaluates its decorators first
	(FunctionDefAst >> ___emitIRDecoratedFunctionValueOn___:), both plan P3.7."

	(aDef decorator_list ifNil: [#()]) do: [:deco |
		((deco isKindOf: Symbol) or: [deco isKindOf: ConstantAst]) ifFalse: [
			(self ___irClassBodyValueReason___: deco bound: boundNames)
				ifNotNil: [:r | ^ 'decorator:' , r]]].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassBodyValueReason___: anExpr bound: boundNames [
	"Why the class-body VALUE expression anExpr -- an attribute's value, a
	method's default -- refuses the class (and so its def), as the tail of a
	census row, or nil when the IR backend builds it (plan P3.3).

	The backend builds a class-body expression with the expression's own IR
	emitters, as a def's body is built, and a NAME through the class-body read
	both helpers share (NameAst >> ___emitClassBodyValueWith___:).  What it
	admits is what that holds for:

	  * the plain expression shapes -- names, constants, attribute and
	    subscript loads, calls, operators, comparisons, the conditional
	    expression, tuple / list / set / dict displays and their splats;
	  * a nested FUNCTION SCOPE -- a lambda, a list / set / dict
	    comprehension, a generator expression (P3.3c).  Its own emitter builds
	    it as it does in a def, and its names are read as a def's are: the
	    text stands down from the class-body read inside one
	    (NameAst >> ___inNestedScopeWithinClassBody___), because CPython
	    skips the class namespace there -- except in a comprehension's first
	    iterable, which is evaluated in the class body and is a class-body
	    read on both paths;
	  * a WALRUS, wherever it is (plan P4.4f): one whose scope is the class
	    body (``x = (y := 1)'', in a default, a decorator, a header, a
	    runtime statement) binds the class namespace through the definitional
	    store (NamedExprAst >> ___emitIRClassBodyStoreOf___:in:on:), as the
	    text does, and one whose scope is a LAMBDA of the body (plan P3.7b)
	    binds the lambda's own frame.  One in a comprehension of the body is
	    CPython's SyntaxError, which the parser raises first;
	  * NOT an await or an f-string; but a ``yield'' whose scope is a LAMBDA
	    of the body (plan P3.7b): it suspends the lambda's own frame, which
	    the lambda's IR emitter builds as it does in a def;
	  * ``__class__'', ``__classdict__'' and ``super'' (plan P3.7b), whose
	    reads have branches of their own, which NameAst >> ___emitIRValueOn___:
	    asks in the text's order: ``__class__'' in the body is the enclosing
	    class's cell or a NameError (___emitClassBodyClassCellWith___:, P3.3c),
	    and in a lambda or generator expression the class's own cell, as is
	    ``__classdict__'' (___emitClassBodyOwnCellWith___:, P3.5); a
	    zero-argument ``super()'' in a lambda is the class's own super proxy
	    (CallAst >> ___emitClassBodyLambdaSuperProxyWith___:lambda:, #2342),
	    and ``super'' as a value the builtin's read, or an enclosing def's own
	    ``super'' (a capture the helper carries under both its names,
	    ___irBuildClassHelper___:carrying:pre:on:nested:);
	  * every frame call (plan P3.7b): in a lambda, the lambda's own frame
	    (#2326); a bare ``eval'' or ``exec'' in the body or a comprehension of
	    it (#2341); ``locals()'' and zero-argument ``vars()'' in the body
	    itself (P3.6), which both helpers write through CallAst >>
	    ___emitClassBodyLocalsWith___: while every class-body name read asks
	    the class first for a name a write through it bound (NameAst >>
	    ___emitClassBodyDynamicReadWith___:); ``dir()'' in the body, over that
	    same namespace; ``locals()'', ``vars()'' or ``dir()'' in a
	    comprehension of the body, the comprehension's own targets (CallAst >>
	    ___emitIRScopeNamespaceOn___:); ``globals()'', the module's live view;
	    and the forms with arguments, ordinary calls;
	  * a call of a name the class body binds: a sibling def is called as an
	    UnboundMethod of the class under construction, by the text and by the
	    IR backend alike (CallAst >> ___readsAsClassBodySiblingCall___, plan
	    P3.5), and any other binding is read as a class-body value."

	| allowed reason nodes |
	allowed := { AttributeAst. BinOpAst. BoolOpAst. CallAst. CompareAst. ConstantAst.
		DictAst. IfExpAst. ListAst. NameAst. NotAst. SetAst. SliceAst. StarredAst.
		SubscriptAst. TupleAst. UnaryOpAst.
		LambdaAst. ListCompAst. SetCompAst. DictCompAst. GeneratorExpAst.
		TypeAliasValueAst }.
	reason := nil.
	nodes := OrderedCollection with: anExpr.
	anExpr ___descendantsDo___: [:n | nodes add: n].
	nodes do: [:n |
		reason isNil ifTrue: [
			((n isKindOf: ExpressionAst)
				and: [(allowed anySatisfy: [:c | n isKindOf: c]) not]) ifTrue: [
					"A walrus is built wherever its scope is (plan P4.4f).  A yield
					in a LAMBDA of the body is the lambda's own (plan P3.7b); one
					whose scope is the class body is not."
					((n isKindOf: NamedExprAst)
						or: [((n isKindOf: YieldAst) or: [n isKindOf: YieldFromAst])
							and: [n ___frameScope___ isKindOf: LambdaAst]]) ifFalse: [
					reason := ((n isKindOf: YieldAst) or: [(n isKindOf: YieldFromAst)
								or: [n isKindOf: AwaitAst]])
						ifTrue: [#yield]
						ifFalse: [((n isKindOf: JoinedStrAst) or: [n isKindOf: TemplateStrAst])
							ifTrue: [#fstring]
							ifFalse: [#valueShape]]]]]].
	^ reason

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassCapturedNames___: localNames [
	"The ENCLOSING def's locals this class statement reads -- the names the text
	emit would turn into ``<cls> ___pyAttrStore___: #'___cell_<n>___' put: [n]''
	closure cells, plus any the base expressions read.

	The body half comes from the PARSER's own sets, the same ones
	CallAst>>___freeVariableNamesFor___: uses: ``reads'' is the class scope's
	mention set accumulated outward at popScope (so a name only a deeper
	method mentions is still free here), ``variables'' its own bindings and
	``globalNames'' the names it declared global.  Intersecting with the
	enclosing def's locals is what separates a free variable from a module
	global or a builtin.  The BASES are evaluated in the enclosing scope, so
	they are walked as ordinary loads -- and so, for exactly the same reason,
	are the DECORATORS and the class KEYWORDS (cut 82).  All three are
	expressions the emit evaluates AROUND the class rather than inside it, in
	the scope the class statement sits in, and the text says so itself: the
	bases print under ``CallAst inBasesEmit'' and the decorators, the
	``boundary='' value and the metaclass under ``CallAst inDecoratorEmit'',
	two flags that exist to suppress the same class-cell branch for the same
	reason."

	| free reads own globals raw boundInside recv |
	free := Set new.
	"The enclosing method's RECEIVER is not a capture the helper has to carry.
	The text names it Smalltalk ``self'' everywhere in the class emit, cell
	store included (``R ___pyAttrStore___: #'___cell_self___' put: [self]''),
	and the helper is installed on the same class -- so ``self'' means the same
	object there and the text compiles unchanged.  Measured on a class whose
	method reads the enclosing ``self'' past a differently-named receiver."
	recv := CallAst classBeingCompiled notNil
		ifTrue: [CallAst selfParameterName ifNotNil: [:r | r asString]]
		ifFalse: [nil].
	(bases ifNil: [#()]) do: [:b | b ___irReadLocalNamesInto___: free locals: localNames].
	(decorator_list ifNil: [#()]) do: [:d |
		d ___irReadLocalNamesInto___: free locals: localNames].
	"A class keyword's VALUE is the expression; its name is a compile-time
	string (or nil for a ``**splat'', whose value is still an expression)."
	(keywords ifNil: [#()]) do: [:kw |
		kw value ifNotNil: [:v | v ___irReadLocalNamesInto___: free locals: localNames]].
	body ifNotNil: [:b |
		reads := b reads ifNil: [#()].
		own := b variables ifNil: [#()].
		globals := b globalNames ifNil: [#()].
		reads do: [:n |
			((own includes: n) not
				and: [(globals includes: n) not
					and: [(localNames includes: n asString)
						and: [n asString ~= recv]]])
				ifTrue: [free add: n asString]].
		"THE PARSER'S SET HAS ONE HOLE: an f-string replacement field is parsed
		by a CHILD parser, so a name mentioned only inside one never reaches
		the enclosing scope's ``reads''.  typing.NewType.__mro_entries__ is
		exactly that -- ``superclass_name'' read only from an f-string in a
		nested __init_subclass__ -- and it compiled the helper against an
		undefined symbol (a safe fallback, but a fallback, not a refusal).  So
		a SECOND, syntactic pass: every load in the subtree that names an
		enclosing local and is not bound by any scope inside the class.  It
		over-approximates in the safe direction (a name bound by one body
		method and free in another is treated as bound), and cannot
		under-approximate the f-string case, which is what it is for."
		raw := Set new.
		b ___irReadLocalNamesInto___: raw locals: localNames.
		boundInside := Set new.
		"The class body's OWN bindings are deliberately NOT subtracted here.
		Python skips class scope when a method resolves a free variable, so a
		name a class-body def happens to bind does not shadow the enclosing
		local for a read inside another method:
		test.test_scope's testFreeVarInMethod has a local ``method_and_var''
		AND a method of that name, and the method-body read of it is a genuine
		capture -- which pass one, which does subtract them, cannot see.
		Subtracting only the INNER scopes' bindings over-approximates for a
		read at class-body level (where the class binding really would win),
		and that direction only costs coverage."
		self ___irCollectInnerBindingsOf___: b into: boundInside.
		raw do: [:n |
			((boundInside includes: n asString) or: [n asString = recv])
				ifFalse: [free add: n asString]]].
	"A METHOD's annotations read an enclosing local through the class's cell,
	and neither pass sees all of them: the first drops a name the class body
	binds too, and the second never walks an annotation (FunctionDefAst's read
	walk covers its defaults, decorators and body).  An annotation itself
	reads such a name from the class and the module, but a lambda inside one
	is a scope that does not see the class, so it reaches the enclosing
	binding: ``def f(): T = 1; class C: T = 2; def m(self, a: (lambda: T)())''
	stored a cell over a ``T'' the helper did not carry, an undefined symbol
	in its text, and the class did not compile."
	(self ___irMethodAnnotationLocalReads___: localNames) do: [:n |
		n asString = recv ifFalse: [free add: n asString]].
	"A class-body ANNOTATION is the same hole: AnnAssignAst's read walk skips
	the annotation, and the parser's set need not have it.  PEP 649 evaluates
	it when __annotate__ runs, so it must reach the enclosing binding as it is
	then -- through the carried reader block, which the IR helper's annotate
	block reads (ClassBuildIREmitter >> carriedLeaf:cell:setter:, plan P3.5)."
	(self ___irClassAnnotationLocalReads___: localNames) do: [:n |
		n asString = recv ifFalse: [free add: n asString]].
	^ free

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassHelperAnnotationReason___: anAnnAssign bound: boundNames [
	"Why the class-body annotated assignment anAnnAssign refuses the class
	(and so its def), as a census row, or nil when the IR backend builds it (plan
	P3.3b).

	The build does two things with ``x: T = v'': it stores v as the attribute
	x, the same class-body value an ``x = v'' stores, and it puts T in the
	class's PEP 649 annotate block, which the walk builds inline in the helper
	and whose names are class-body reads (AnnAssignAst >>
	___emitAnnotateEntryOn___:).  So both are admitted exactly as a
	class-body value is (___irClassBodyValueReason___:bound:).  The block is
	evaluated lazily, and an annotation naming an ENCLOSING local has already
	sent the whole enclosing def to text (classDef:deferredAnnotationRead), so
	the class-body read never meets one here.

	Refused:
	  * a target that is not a simple name (``obj.a: T'', ``(x): T''): an
	    attribute or subscript target is a class-body RUNTIME statement, which
	    the backend does not emit yet, and a parenthesised name is not one of
	    the class's annotated names;
	  * a ``__renamed__'' or ``__transient__'' value, as for ``='';
	  * an annotation or value the backend does not build."

	| target |
	target := anAnnAssign target.
	"A parenthesised name, ``(x): T = v'', binds x and records no annotation;
	the walk does that through either emitter (plan P3.7), as it does a
	``__renamed__'' or ``__transient__'' value."
	(target isKindOf: NameAst) ifFalse: [^ #'irHelper:annotation:target'].
	(anAnnAssign annotation isKindOf: ConstantAst) ifFalse: [
		(self ___irClassBodyValueReason___: anAnnAssign annotation bound: boundNames)
			ifNotNil: [:r | ^ ('irHelper:annotation:' , r) asSymbol]].
	(anAnnAssign value notNil and: [(anAnnAssign value isKindOf: ConstantAst) not]) ifTrue: [
		(self ___irClassBodyValueReason___: anAnnAssign value bound: boundNames)
			ifNotNil: [:r | ^ ('irHelper:annotation:value:' , r) asSymbol]].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassHelperBodyReason___ [
	"___irClassHelperReason___:'s judgement of the class BODY, as a census
	row, or nil when the IR backend builds it -- for a method-local class, and
	for a class nested in its body (___irNestedClassReason___:bound:), whose
	body is judged the same way.

	A body that calls locals() or vars() (classBodyDynamicLocals) needs nothing
	of its own (plan P3.6): every class-body read it makes is the shared one,
	which writes the probe (NameAst >> ___emitClassBodyDynamicReadWith___:)."

	| stmts bound |
	stmts := body isNil ifTrue: [#()] ifFalse: [body body].
	(stmts isKindOf: SequenceableCollection) ifFalse: [^ #'irHelper:controlFlow'].
	bound := self ___irClassBodyBoundNames___.
	stmts do: [:s |
		(s isKindOf: PassAst) ifFalse: [
			"A statement CPython runs for its effect (P3.4): the walk emits it
			through the statement's own emitter (statementNode:) or the
			class-body ``if'' (emitClassBodyIf:on:)."
			(self ___irClassHelperStatementReason___: s bound: bound) ifNotNil: [:r |
				r == #runtime ifFalse: [^ r]].
			(s isKindOf: FunctionDefAst)
				ifTrue: [
					(self ___irClassHelperDefReason___: s bound: bound) ifNotNil: [:r | ^ r]]
				ifFalse: [
					(s isKindOf: ClassDefAst) ifTrue: [
						(self ___irNestedClassReason___: s bound: bound) ifNotNil: [:r | ^ r]].
					((s isKindOf: AnnAssignAst) and: [s target isKindOf: NameAst]) ifTrue: [
						(self ___irClassHelperAnnotationReason___: s bound: bound)
							ifNotNil: [:r | ^ r]].
					((s isKindOf: AssignAst)
						and: [s targets allSatisfy: [:t | t isKindOf: NameAst]]) ifTrue: [
						(s value isKindOf: ConstantAst) ifFalse: [
							"A ``__renamed__'' or ``__transient__'' value is an
							ordinary class-body value: the walk reads the
							declaration statically (renamedNamePairs,
							transientValueAst) through either emitter (plan P3.7)."
							(self ___irClassBodyValueReason___: s value bound: bound)
								ifNotNil: [:r | ^ ('irHelper:assign:' , r) asSymbol]]]]]].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassHelperDefReason___: aDef bound: boundNames [
	"Why a def in the class body refuses the class (and so its def), or nil.
	A def's own body is a method SOURCE either way (a string literal the build
	compiles at run time), and so are its annotations (the annotations table
	is a compiled class-side method).  What the build evaluates FOR it in the
	class body is its decorators and its defaults.  Defaults are class-body
	values (___irClassBodyValueReason___:bound:).

	DECORATORS (P3.3c) are admitted on the same terms.  The walk applies them
	through the emitter already -- at the def or in the pass after the body
	(printMethodDecoratorsOn:decorators:className:siblingNames: and its
	marking and property-accessor siblings) -- and a name in a decorator
	expression is read by the description both helpers share (NameAst >>
	___emitMethodDecoratorValueWith___:).  A bare-name decorator (the parser
	records it as a Symbol) is written by printDecoratorReceiverWith:deco:
	through the emitter too.  An expression decorator is refused for what a
	class-body value is refused for -- a lambda or comprehension, a walrus,
	``__class__'' / ``super'', a frame call, a call of a name the body binds
	-- under ``methodDecorator:<reason>''."

	(aDef decorator_list ifNil: [#()]) do: [:deco |
		((deco isKindOf: Symbol) or: [deco isKindOf: ConstantAst]) ifFalse: [
			(self ___irClassBodyValueReason___: deco bound: boundNames)
				ifNotNil: [:r | ^ ('irHelper:methodDecorator:' , r) asSymbol]]].
	(aDef ___defaultedPositionalParams___ asArray , aDef ___defaultedKeywordOnlyParams___ asArray)
		do: [:pair |
			((pair at: 2) isKindOf: ConstantAst) ifFalse: [
				(self ___irClassBodyValueReason___: (pair at: 2) bound: boundNames)
					ifNotNil: [:r | ^ ('irHelper:methodDefault:' , r) asSymbol]]].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassHelperReason___: localNames [
	"Why this method-local class's helper cannot be BUILT THROUGH IR, as the
	tail of a census row, or nil when it can.  A class with a reason refuses
	its enclosing def (___irMethodLocalClassReason___:, ``classDef:irHelper:
	<reason>''), so the def is compiled from text, class and all.

	Until plan P3.7c such a class was compiled into a helper method of its
	own from the class emit's TEXT (``th:text:<reason>''), the per-class
	fallback while the IR backend grew.  Each step of plan P3 removed rows,
	and when the census read zero on both corpora, every tests/python fixture
	with a method-local class and the P3.7 inventories, the text helper and
	its switch (GRAIL_IR_CLASS_HELPER) were deleted.  What is left here is a
	shape no corpus writes, refused rather than built wrong.

	The IR backend is the SAME emitter walk as the text (ClassBuildIREmitter).
	P3.2 admitted a DECLARATIVE body whose every class-body expression is a
	constant.  P3.3 admits class-body VALUE expressions -- the class-body
	namespace in IR (___irClassBodyValueReason___:bound:):

	  * ``pass'', the docstring and any other bare constant (``...''), which
	    the build does not evaluate;
	  * ``NAME = <value>'' and ``a = b = <value>'', every target a name;
	  * defs with no decorator (annotations included: they are compiled
	    method sources), and defaults that are class-body values
	    (___irClassHelperDefReason___:bound:).

	P3.3b admits class-body ANNOTATIONS and ``__slots__'':

	  * ``x: T'' and ``x: T = <value>'', a simple name target, whose
	    annotation and value are class-body values (___irClassBodyValueReason___:
	    bound:).  The walk builds the PEP 649 annotate block INLINE in the
	    helper (AbstractNode >> ___emitAnnotateBlockWith___:), still inside
	    the body-emit window, so each annotation's names are read through the
	    same class-body read as an attribute's value, with every name the body
	    binds (___annotateScopeBoundNames___) -- lazily, when the block runs.
	    Under ``from __future__ import annotations'' the walk writes the
	    unparsed strings instead, and nothing is evaluated;
	  * ``__slots__ = <value>'' (and ``__slots__: T = <value>''): the build
	    reads the slot names statically (slotNames) and stores the value as an
	    ordinary class-body value, which is all the backend has to build.

	P3.3c admits METHOD DECORATORS (___irClassHelperDefReason___:bound:): the
	walk applies them through the emitter, and a decorator expression's names
	are read by NameAst >> ___emitMethodDecoratorValueWith___:, the
	description the text shares.

	P3.3c also admits a LAMBDA, a COMPREHENSION and a GENERATOR EXPRESSION in
	any of those values (___irClassBodyValueReason___:bound:): a scope of its
	own, built by its own emitter, whose names skip the class namespace on
	both paths.

	P3.4 admits STATEMENTS CPython runs for their effect
	(___irClassHelperStatementReason___:bound:): a bare expression, a store
	through a subscript, an annotated attribute or subscript, ``f.attr = v''
	on a sibling def, the class-body ``if'', and ``for'', ``while'', ``try'',
	``with'', augmented assignment, ``del'', ``raise'' and ``assert'', each
	built by its own IR emitter with the names it binds stored on the class.
	And a NESTED CLASS, built by a helper of its own
	(___irNestedClassReason___:bound:, ___emitIRNestedClassWith___:).

	P3.5 admits the ``global'' and ``nonlocal'' declarations, ``__class__''
	and ``__classdict__'' read from a lambda in a value, a call of a sibling
	def, a def in a class-body ``if'' (built as a value by the nested-def
	emitter, ClassBuildIREmitter >> statementNode:) and so PEP 695 generic
	methods, classes and aliases in the body (their type-parameter scope is
	such a def), and ``type'' aliases.

	P3.7a admits the class-body statements that bind names the text helper
	already built: an ``import'' (in the body, whose attribute value the
	import statement builds through IR, or in an ``if'' or ``try''), ``match'',
	``except*'', a plain unpack, a chain of names and an annotated name in a
	loop or ``try'', a parenthesised annotation target, ``__renamed__'' /
	``__transient__'' / ``__slots__'' values (in a branch too), a re-classed
	or setter def and a class in a class-body ``if'', and a def or class in a
	loop, ``try'' or ``with'' (built as the ``if'' builds one), and a ``del''
	of a def name, which the walk drops on both paths.

	P3.6 admits ``locals()'' and zero-argument ``vars()'' in the body itself:
	both helpers write the call (CallAst >> ___emitClassBodyLocalsWith___:)
	and, in a body that makes one, the probe every class-body read asks
	first (NameAst >> ___emitClassBodyDynamicReadWith___:).

	P3.7b admits the shapes that read a frame or a class cell
	(___irClassBodyValueReason___:bound:): ``dir()'' and ``globals()'' in the
	body, ``locals()'' / ``vars()'' / ``dir()'' in a comprehension of it, a
	walrus or ``yield'' in a lambda of it, ``super'' as a value, and
	``__class__'' / ``__classdict__'' wherever a class-body value can be --
	an attribute, a default, a decorator, an annotation, a runtime
	statement.

	#2368 (#2304 / #2340) admits every class-body store the attribute pairs
	cannot express (a chain with a subscript target, a starred unpack, an
	attribute store, an augmented store through an attribute or subscript),
	each run at its place as a runtime statement.

	The class's decorators, bases and keywords are not class-body expressions:
	the caller evaluates them in the enclosing frame (___irHeaderNodes___), so
	they need only be IR-eligible there.

	A refusal by the backend itself, for a shape admitted here, is an
	invariant failure, not a row: it raises, and the enclosing method falls
	back to text as for any IR emit error."

	"Built under a class body's runtime statements: printSmalltalkOn: writes
	those differently, and they do not reach a method-local helper (measured
	for P3.7c: a class in a def in a class-body loop, ``try'' or ``if'' is
	built with no runtime class set).  A class in a doit under replaced
	builtins is built: its statement asks for ``__build_class__'' as the
	text's does (___emitIRRequireBuildClassOn___:), and every builtin read in
	it and its methods takes the slow path the doit's own reads take."
	CallAst classBodyRuntimeClass notNil ifTrue: [^ #'irHelper:classBodyRuntime'].
	self ___irClassHelperBodyReason___ ifNotNil: [:r | ^ r].
	self ___irHeaderNodesDo___: [:n |
		(n ___irEligibleValueLocals___: localNames) ifFalse: [^ #'irHelper:header']].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irClassHelperStatementReason___: aStmt bound: boundNames [
	"How the class-body statement aStmt stands with the IR helper (plan P3.4):
	nil for a DECLARATIVE statement, which ___irClassHelperReason___:
	judges itself (a def, a nested class, a NAME = value or annotated-name
	binding, a constant expression); #runtime for a statement CPython runs for
	its effect that the IR backend builds; otherwise the census row that refuses
	the class (and so its def).

	The walk emits a runtime statement in one of three ways, each through the
	emitter: a class-body ``if'' (emitClassBodyIf:on:), a ``f.attr = v'' on a
	sibling def (emitMethodAttributeAssign:on:), and every other one through
	the statement's own emitter (ClassBuildIREmitter >> statementNode:), under
	the class-body runtime class when it can bind a name.  That covers every
	assignment the attribute pairs cannot express -- through an attribute or
	a subscript, a mixed chain, a starred or mixed unpack, an augmented store
	through an attribute or subscript (#2304, #2340) -- which the walk used
	to drop, and which stayed text then so the IR helper did not drop it too."

	| reason |
	"A def or class the body binds as a VALUE (#2402, #2430): a runtime
	statement, built where it stands as one in a class-body ``try'' is
	(___emitClassBodyValueBinding___:on:), and judged as one."
	(self ___classBodyValueBindings___ includes: aStmt) ifTrue: [
		reason := self ___irClassBodyRuntimeReason___: aStmt bound: boundNames.
		reason isNil ifTrue: [^ #runtime].
		^ (((self ___isClassBodyDeclaredBinding___: aStmt)
				ifTrue: ['irHelper:declared:'] ifFalse: ['irHelper:valueBinding:'])
			, reason) asSymbol].
	((aStmt isKindOf: FunctionDefAst) or: [aStmt isKindOf: ClassDefAst]) ifTrue: [^ nil].
	((aStmt isKindOf: ExprAst) and: [aStmt value isKindOf: ConstantAst]) ifTrue: [^ nil].
	"A statement storing a name the body declares ``global'' or ``nonlocal''
	(plan P3.5): a pending statement the walk builds with its own emitter
	OUTSIDE the class-body runtime class, so the store goes to the module or
	to the helper's copy of the carried capture (then out through its setter),
	as the text's does."
	((self ___classBodyNonlocalTargetNames___: aStmt) isEmpty not
		or: [(self ___classBodyGlobalTargetNames___: aStmt) isEmpty not]) ifTrue: [
			"Its name targets are the declared names, not class-body reads:
			only the value is judged (``__class__ = 42'' under ``global'' or
			``nonlocal __class__'', test_super)."
			reason := (((aStmt isKindOf: AssignAst) or: [aStmt isKindOf: AugAssignAst])
					and: [(aStmt isKindOf: AssignAst)
						ifTrue: [aStmt targets allSatisfy: [:tg | tg isKindOf: NameAst]]
						ifFalse: [aStmt target isKindOf: NameAst]])
				ifTrue: [(self ___irClassBodyValueReason___: aStmt value bound: boundNames)
					ifNotNil: [:r | 'runtime:' , r]]
				ifFalse: [self ___irClassBodyRuntimeReason___: aStmt bound: boundNames].
			^ reason isNil ifTrue: [#runtime] ifFalse: [('irHelper:declared:' , reason) asSymbol]].
	"Any other statement binding a declared name -- an import, an unpack, a
	loop, an ``if'' -- is a runtime statement the walk emits verbatim
	(___isClassBodyDeclaredNameStatement___:, #2353), judged as one."
	(self ___isClassBodyDeclaredNameStatement___: aStmt) ifTrue: [
		reason := self ___irClassBodyRuntimeReason___: aStmt bound: boundNames.
		^ reason isNil ifTrue: [#runtime] ifFalse: [('irHelper:declared:' , reason) asSymbol]].
	"...and so is one binding ``_'' (___isClassBodyUnderscoreStatement___:)."
	(self ___isClassBodyUnderscoreStatement___: aStmt) ifTrue: [
		reason := self ___irClassBodyRuntimeReason___: aStmt bound: boundNames.
		^ reason isNil ifTrue: [#runtime] ifFalse: [('irHelper:underscore:' , reason) asSymbol]].
	((aStmt isKindOf: AssignAst)
		and: [aStmt targets allSatisfy: [:t | t isKindOf: NameAst]]) ifTrue: [
			"A global- or nonlocal-declared target is refused below with its
			declaration."
			^ nil].
	((aStmt isKindOf: AnnAssignAst) and: [aStmt target isKindOf: NameAst]) ifTrue: [^ nil].
	"A ``global'' or ``nonlocal'' DECLARATION emits nothing (plan P3.5).  The
	statements that store a declared name are pending statements, built by
	their own emitter OUTSIDE the class-body runtime class: a ``global'' one
	stores the module binding, a ``nonlocal'' one the helper's copy of the
	carried capture, which ___emitCarriedNonlocalWriteBack___:on: then pushes
	out through the setter block (``__class__'' writes the enclosing class's
	cell instead, ___emitNonlocalClassCellWrite___:on:).  A name the helper
	cannot reach refuses the whole def (classDef:outerBinding)."
	((aStmt isKindOf: GlobalAst) or: [aStmt isKindOf: NonlocalAst]) ifTrue: [^ nil].
	"A ``type X = V'' alias (plan P3.5): the walk builds it as the assignment
	the parser gave it, under the class-body runtime class, so X is stored on
	the class; V is a lazy thunk whose names read the class namespace through
	the annotation-scope read (NameAst >> ___emitIRAnnotationScopeClassRead___:
	on:)."
	(aStmt isKindOf: TypeAliasAst) ifTrue: [
		reason := self ___irClassBodyValueReason___:
				(aStmt assign isNil ifTrue: [aStmt value] ifFalse: [aStmt assign value])
			bound: boundNames.
		^ reason isNil ifTrue: [#runtime] ifFalse: [('irHelper:typeAlias:' , reason) asSymbol]].
	"An ``import'' binds through its attribute pairs, whose values the import
	statement builds through IR too (RawSmalltalkAst >> ___emitIRValueOn___:,
	plan P3.7).  A star import cannot stand in a class body.  Nor can a value
	the import statement cannot build, which RawSmalltalkAst asks the same
	way: a relative import found at run time (ImportFromAst >>
	___resolvesAtRunTime___, #3508).  Admitted, it raised in the build and
	the module's text fallback named the class as an undefined symbol."
	((aStmt isKindOf: ImportAst) or: [aStmt isKindOf: ImportFromAst]) ifTrue: [
		((aStmt isKindOf: ImportFromAst) and: [aStmt wasStarImport])
			ifTrue: [^ #'irHelper:import:star'].
		^ (aStmt ___irImportValueEligibleFor___: nil)
			ifTrue: [nil]
			ifFalse: [#'irHelper:import:value']].
	(aStmt isKindOf: IfAst) ifTrue: [
		reason := self ___irClassBodyIfReason___: aStmt bound: boundNames.
		^ reason isNil ifTrue: [#runtime] ifFalse: [('irHelper:' , reason) asSymbol]].
	((self ___methodAttributeAssigns___) includesIdentical: aStmt) ifTrue: [
		(self ___irClassBodyValueReason___: aStmt value bound: boundNames)
			ifNotNil: [:r | ^ ('irHelper:assignTarget:' , r) asSymbol].
		^ #runtime].
	(aStmt isKindOf: ExprAst) ifTrue: [
		(self ___irClassBodyValueReason___: aStmt value bound: boundNames)
			ifNotNil: [:r | ^ ('irHelper:expression:' , r) asSymbol].
		^ #runtime].
	((self ___isClassBodyDeleteStatement___: aStmt)
		or: [self ___isClassBodyRuntimeStatement___: aStmt]) ifTrue: [
			reason := self ___irClassBodyRuntimeReason___: aStmt bound: boundNames.
			reason isNil ifTrue: [^ #runtime].
			^ ((aStmt isKindOf: AnnAssignAst)
				ifTrue: ['irHelper:annotation:target:' , reason]
				ifFalse: [(aStmt isKindOf: AssignAst)
					ifTrue: ['irHelper:assignTarget:' , reason]
					ifFalse: ['irHelper:controlFlow:' , reason]]) asSymbol].
	"A name assignment, ``a = v'' or ``a = b = v'': its value is a class-body
	value like any other.  Every other assignment is a runtime statement,
	above -- a plain unpack too, since #2365."
	(aStmt isKindOf: AssignAst) ifTrue: [
		reason := self ___irClassBodyValueReason___: aStmt value bound: boundNames.
		^ reason isNil ifTrue: [nil] ifFalse: [('irHelper:assign:' , reason) asSymbol]].
	"A ``del'' of a name the body binds with a def or a nested class: the walk
	emits nothing for it on either path (___isClassBodyDeleteStatement___:,
	the Flask NullSession decision), so the IR helper builds it as the same
	no-op (plan P3.7)."
	(aStmt isKindOf: DeleteAst) ifTrue: [^ nil].
	^ ('irHelper:controlFlow:' , aStmt class name asString) asSymbol

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irCollectInnerBindingsIn___: aValue into: aSet [
	"___irCollectInnerBindingsOf___:into: walking through collections."

	aValue isNil ifTrue: [^ self].
	aValue isString ifTrue: [^ self].
	(aValue isKindOf: AbstractNode) ifTrue: [
		^ self ___irCollectInnerBindingsOf___: aValue into: aSet].
	(aValue isKindOf: SequenceableCollection) ifTrue: [
		aValue do: [:each | self ___irCollectInnerBindingsIn___: each into: aSet]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irCollectInnerBindingsOf___: aNode into: aSet [
	"Every name bound by a scope INSIDE this class body -- a def's parameters
	and its body variables, a lambda's parameters, a nested class's body
	variables -- so the conservative capture pass can subtract them."

	(aNode isKindOf: FunctionDefAst) ifTrue: [
		[aNode allParameterNames do: [:p | aSet add: p asString]]
			on: Error do: [:ex | ex return: nil].
		aNode body ifNotNil: [:b |
			(b variables ifNil: [#()]) do: [:v | aSet add: v asString]]].
	(aNode isKindOf: LambdaAst) ifTrue: [
		[aNode allParameterNames do: [:p | aSet add: p asString]]
			on: Error do: [:ex | ex return: nil]].
	((aNode isKindOf: ClassDefAst) and: [aNode ~~ self]) ifTrue: [
		aNode body ifNotNil: [:b |
			(b variables ifNil: [#()]) do: [:v | aSet add: v asString]]].
	aNode class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self ___irCollectInnerBindingsIn___: (aNode instVarAt: i) into: aSet]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irCollectNonlocalNames___: aNode into: aSet [
	"Walk aNode's subtree adding every NonlocalAst's names to aSet.  Skips the
	``parent'' instVar, as every one of these walks must, or it climbs back out
	of the subtree and never terminates."

	aNode isNil ifTrue: [^ self].
	aNode isString ifTrue: [^ self].
	(aNode isKindOf: NonlocalAst) ifTrue: [
		(aNode names ifNil: [#()]) do: [:n | aSet add: n asSymbol].
		^ self].
	(aNode isKindOf: SequenceableCollection) ifTrue: [
		aNode do: [:e | self ___irCollectNonlocalNames___: e into: aSet].
		^ self].
	(aNode isKindOf: AbstractNode) ifFalse: [^ self].
	aNode class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self ___irCollectNonlocalNames___: (aNode instVarAt: i) into: aSet]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irDoitClassFrameCallReason___ [
	"A call of ``globals'', ``locals'', ``vars'', ``dir'', ``eval'' or
	``exec'' in the body of a DOIT's class, outside its defs, as the tail of a
	census row (``class:frameSensitive-<name>''), or nil.  A module class's
	helper admits them (___irClassBodyValueReason___:bound:), but in a doit
	the call is the text's (CallAst >> ___irCallShape___ refuses it there), so
	the helper's build refused it after eligibility had admitted the class,
	and the doit went to the text as a build that raised.  A def of the body
	is a method, built on its own.

	The parser's mention set for the class scope (``reads'', which takes in
	every scope nested in it) answers first, so a class that names none of
	them costs no walk."

	| found reads |
	body isNil ifTrue: [^ nil].
	reads := body reads ifNil: [#()].
	(#('globals' 'locals' 'vars' 'dir' 'eval' 'exec') anySatisfy: [:k |
		(reads includes: k) or: [reads includes: k asSymbol]]) ifFalse: [^ nil].
	found := nil.
	body ___descendantsDo___: [:n |
		(found isNil
			and: [(n isKindOf: CallAst)
			and: [(n function isKindOf: NameAst)
			and: [#(#globals #locals #vars #dir #eval #exec) includes: n function id asSymbol]]])
				ifTrue: [ | p inDef |
					inDef := false.
					p := n parent.
					[p notNil and: [p ~~ self and: [inDef not]]] whileTrue: [
						(p isKindOf: FunctionDefAst) ifTrue: [inDef := true].
						p := p parent].
					inDef ifFalse: [found := n function id asString]]].
	^ found isNil
		ifTrue: [nil]
		ifFalse: [('class:frameSensitive-' , found) asSymbol]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irDoitClassReason___ [
	"Why this class statement of a DOIT -- at the top of exec'd or eval'd
	code, or in a compound statement there -- cannot be built through IR, as
	the tail of a census row (``class:<why>''), or nil when it can (plan
	P5.4, ___emitIRDoitClassStatementOn___:).  Its body is a helper's, judged
	as a method-local class's helper is, with no enclosing locals: every name
	the body does not bind is the doit's, a leaf of its scope or a name
	resolved as the doit runs.  The header is the statement's
	(___irDoitClassStatementReason___:)."

	(type_params isNil or: [type_params isEmpty]) ifFalse: [^ #'class:typeParams'].
	(self ___irClassHelperReason___: Set new) ifNotNil: [:r | ^ ('class:' , r) asSymbol].
	^ self ___irDoitClassFrameCallReason___

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irDoitClassStatementReason___: localSet [
	"Why this class statement at the top of a DOIT cannot be built through IR
	(plan P5.4), as a census Symbol, or nil when it can: its header -- the
	decorators, the bases and the keyword values, evaluated in the doit's
	frame -- judged as a doit statement's values are, with the doit's names as
	the locals (ModuleAst >> ___irDoitRefusalOf___:locals:), then the class
	itself (___irDoitClassReason___)."

	(ModuleBodySeam ___irRefusalInClassHeader___: self) ifNotNil: [:r | ^ r].
	self ___irHeaderNodesDo___: [:n |
		((n isKindOf: Symbol)
			or: [(n isKindOf: ConstantAst)
			or: [n ___irEligibleValueLocals___: localSet]]) ifFalse: [
				^ ('class:header-' , n class name asString) asSymbol]].
	^ self ___irDoitClassReason___

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irEligibleStatementLocals___: localNames [
	"A ``class'' statement inside an IR-built def (cut 76).  The class emit is
	not transcribed into IR nodes: printSmalltalkRuntimeOn: is ~2400 lines of
	branches whose OUTPUT is a linear sequence of Smalltalk statements, and an
	IR twin of it would be a second copy free to drift.  Instead the emit's own
	text is compiled -- by the Smalltalk compiler, so the sends are the text
	path's BY CONSTRUCTION -- as a private helper METHOD on the very class the
	enclosing IR method is being built on, and the IR statement is the unary
	send to it.  Because the helper lands on that same class, Smalltalk ``self''
	means inside it exactly what it means in the enclosing method (the module
	instance for a top-level def, the Python receiver for a class-body method),
	so every ``self''-relative resolution in the emitted text -- a module
	attribute load, ``self.x'' in a base expression -- is unchanged.

	Refused shapes are named for the census (``classDef:...''); see
	___irMethodLocalClassReason___:."

	"A class a class-body loop, ``try'' or ``with'' binds is judged as the
	nested class it is built as (plan P3.7, ___emitIRClassBodyRuntimeClassOn___:)."
	self ___inClassBodyRuntimeScope___ ifTrue: [
		^ (self ___directlyEnclosingClassDef___
			___irNestedClassReason___: self
			bound: self ___directlyEnclosingClassDef___ ___irClassBodyBoundNames___) isNil].
	^ (self ___irMethodLocalClassReason___: localNames) isNil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irEmitClassBodyAsTextDo___: aBlock [
	"Evaluate aBlock with the class-method seam turned off, so a class body
	emitted inside it writes ___compileMethod: statements rather than
	___irInstallDef: ones.  Restored on any exit."

	| saved savedCensus |
	saved := SessionTemps current at: #'___grailIRSeamSuppressed___' otherwise: false.
	savedCensus := SessionTemps current at: #'___grailIRCensusSuppressed___' otherwise: false.
	SessionTemps current at: #'___grailIRSeamSuppressed___' put: true.
	"The CENSUS is suppressed only in METHOD MODE, and the asymmetry is the
	point.  A class-body method's text twin is generated whatever path builds
	it (it is the fallback literal of its own ___irInstallDef: statement), so
	the class emit runs twice and a tally here would DOUBLE-COUNT the inner
	class's methods -- 326 phantom rows over fourteen test modules, which moves
	the denominator and so every share on the board.  A module-level def under
	the flag has no text twin at all: this emit is the only one, and
	suppressing the census would make the inner class's methods VANISH from the
	board instead.  Decided here, where classBeingCompiled still names the
	enclosing class rather than the one about to be emitted."
	SessionTemps current at: #'___grailIRCensusSuppressed___'
		put: (savedCensus or: [CallAst classBeingCompiled notNil]).
	^ aBlock ensure: [
		SessionTemps current at: #'___grailIRSeamSuppressed___' put: saved.
		SessionTemps current at: #'___grailIRCensusSuppressed___' put: savedCensus]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irEnclosingFunctionDef___ [
	"The nearest enclosing def or lambda, from the parent chain, or nil at
	module scope."

	| node |
	node := self parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			ifTrue: [^ node].
		node := node parent].
	^ nil

]


{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irFlowBound___: boundIn locals: localSet [
	"The default rule (a class statement binds its own name), and then a name
	the class body -- or a class nested in it -- declared ``nonlocal'' and
	UNBINDS is no longer definitely bound in the enclosing def
	(___irUnboundNonlocalNames___, #2353).  Without it the def read the name
	with no unbound guard after the class statement and answered nil where
	CPython raises."

	| out |
	out := super ___irFlowBound___: boundIn locals: localSet.
	out isNil ifTrue: [^ out].
	self ___irUnboundNonlocalNames___ do: [:n | out remove: n asString ifAbsent: []].
	^ out

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irHeaderNodes___ [
	"The expressions of the class statement's HEADER that an IR-built helper's
	caller evaluates in the enclosing frame, in CPython's order: the
	decorators top to bottom (each evaluated before the class exists), then
	the bases, then the keyword values -- the order the arguments of
	__build_class__ are computed in.  A starred base contributes the
	expression it splats; the splat itself stays in the helper."

	| nodes |
	nodes := OrderedCollection new.
	self ___irHeaderNodesDo___: [:n | nodes add: n].
	^ nodes asArray

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irHeaderNodesDo___: aBlock [
	"Evaluate aBlock with each node of ___irHeaderNodes___, in that order, under
	the flag the text's header emit sets for it (printClassHeaderOn: and the
	decorator loop): ``inDecoratorEmit'' for a decorator or a keyword value,
	``inBasesEmit'' for a base.  The flags say the expression evaluates in the
	scope ENCLOSING the class statement, which is where the IR helper's caller
	evaluates it; without them a walrus there (``@d := deco'') read its
	target as the enclosing def's local seen from inside the class, a cell, and
	raised ``free variable 'd' has no enclosing binding'' (NamedExprAst >>
	___irClassCellTargetName___).  Restored on any exit."

	| savedBases savedDeco |
	savedBases := CallAst inBasesEmit.
	savedDeco := CallAst inDecoratorEmit.
	[CallAst inDecoratorEmit: true.
	 decorator_list isNil ifFalse: [decorator_list do: [:d | aBlock value: d]].
	 CallAst inDecoratorEmit: (savedDeco == true).
	 CallAst inBasesEmit: true.
	 bases isNil ifFalse: [
		bases do: [:b |
			aBlock value: ((b isKindOf: StarredAst) ifTrue: [b value] ifFalse: [b])]].
	 CallAst inBasesEmit: (savedBases == true).
	 CallAst inDecoratorEmit: true.
	 keywords isNil ifFalse: [keywords do: [:k | aBlock value: k value]]]
		ensure: [
			CallAst inBasesEmit: (savedBases == true).
			CallAst inDecoratorEmit: (savedDeco == true)]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irHelperEmitContext___: carriedNames do: aBlock [
	"Evaluate aBlock, which emits this class's build for its method-local
	helper through IR, in the context the helper is built in: the carried
	captures routed through the passed reader blocks
	(___irWithCaptureCellMap___:do:), the class-method seam turned off so the
	body's defs are compiled-text sources (___irEmitClassBodyAsTextDo___:),
	and the decorator emits told that the helper declares no ``___curPos___''
	(ClassBuildIREmitter >> curPos:).  The compiled-text helper plan P3.7c
	deleted declared one for a body with control flow."

	^ self ___irWithCaptureCellMap___: carriedNames do: [
		self ___irEmitClassBodyAsTextDo___: [ | savedCurPos |
			"The helper declares no ``___curPos___'': the decorator emits ask
			before storing one (#1406, AbstractLocationNode >>
			___curPosStoreAvailable___)."
			savedCurPos := SessionTemps current at: #'___grailIRHelperHasCurPos___' otherwise: nil.
			SessionTemps current at: #'___grailIRHelperHasCurPos___' put: false.
			aBlock ensure: [
				SessionTemps current at: #'___grailIRHelperHasCurPos___' put: savedCurPos]]]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irHelperPreNodes___ [
	"The header nodes the IR helper takes as its ``___irPre___'' argument: the
	bases and the keyword values of ___irHeaderNodes___, in that order.  Not
	the decorators: the helper's caller evaluates them with the rest of the
	header and applies them itself (#2387)."

	^ self ___irHeaderNodes___ reject: [:n | self ___irIsDecoratorNode___: n]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irHelperSelector___: carriedNames [
	"The private selector the class statement's helper is installed under,
	before ___irHelperSelector___:pre: adds the header argument -- unary when
	the class captures nothing, ``...___:setters:'' (the reader and setter
	blocks of the captured values) when it does.  Derived from the
	class's source offset and Python name, so re-building the same method twice
	reuses one selector instead of littering the class's method dictionary with
	a fresh one per build."

	| base |
	base := '___irClassDef_' , (self beginPosition ifNil: [0]) printString , '_'
		, name asString , '___'.
	^ (carriedNames isEmpty ifTrue: [base] ifFalse: [base , ':setters:']) asSymbol

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irHelperSelector___: carriedNames pre: hasPre [
	"___irHelperSelector___: with the IR-built helper's third argument, the
	header values its caller evaluated (___irBuildClassHelper___:...):
	``___irClassDef_<n>_<C>___:'' when the class carries no captures,
	``...___:setters:pre:'' when it does.  The base keeps its trailing ``___''
	before the first colon, which is what BaseException >>
	___classBodyHelperClassNameFor___: parses the frame's name out of."

	| sel |
	hasPre ifFalse: [^ self ___irHelperSelector___: carriedNames].
	sel := self ___irHelperSelector___: #().
	^ (carriedNames isEmpty
		ifTrue: [sel , ':']
		ifFalse: [sel , ':setters:pre:']) asSymbol

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irIsDecoratorNode___: aNode [
	"Is aNode, one of ___irHeaderNodes___, a class decorator?"

	^ decorator_list notNil and: [decorator_list anySatisfy: [:d | d == aNode]]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irIsInsideAFunctionScope___: aNode [
	"Is aNode, below this class, inside a def or a lambda on the way up -- a
	scope whose body the class build does not run?"

	| n |
	n := aNode parent.
	[n notNil and: [n ~~ self]] whileTrue: [
		((n isKindOf: FunctionDefAst) or: [n isKindOf: LambdaAst]) ifTrue: [^ true].
		n := n parent].
	^ false

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irMapsDecoratorNode___: aNode [
	"Can a decorator's application be stamped at aNode -- ClassBuildIREmitter >>
	mapDecorator:of:do:'s test, for a caller that builds the application on a
	plain builder (___irApplyDecorators___:to:on:)?  A node parsed out of an
	f-string is not mapped."

	^ aNode notNil
		and: [(aNode respondsTo: #beginPosition)
		and: [aNode beginPosition notNil
		and: [aNode ___hasFragmentPositions___ not]]]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irMethodAnnotationLocalReads___: localNames [
	"The enclosing def's locals that an annotation of one of the body's defs
	names -- the defs emitMethodAnnotationsTableOn:className:moduleScope: builds annotate
	blocks for."

	| out |
	out := Set new.
	body isNil ifTrue: [^ out].
	self ___allFunctionDefs___ do: [:def |
		def ___annotatedArgs___ do: [:arg |
			arg annotation ___irReadLocalNamesInto___: out locals: localNames].
		def returns ifNotNil: [:returned |
			returned ___irReadLocalNamesInto___: out locals: localNames]].
	^ out

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irMethodLocalClassReason___: localNames [
	"Why this class statement cannot travel as a helper method of the
	enclosing IR def, as a Symbol, or nil when it can.  Each exit is a census
	row, and refuses the WHOLE def, which is then compiled from text.  The
	helper is always built through IR (___irClassHelperReason___:); a class
	it cannot build refuses here as ``classDef:irHelper:<reason>'' (plan
	P3.7c, which deleted the compiled-text helper that took such a class).

	The conditions are all about what the helper's frame can and cannot see.
	The helper is a plain unary method: it takes no arguments, so anything the
	class statement reads out of the ENCLOSING def's locals is unreachable
	there (``classDef:capturesLocal'').  Anything it WRITES back to an
	enclosing binding is unreachable for the same reason unless it is carried
	-- a class-body ``nonlocal''.  (A class-body walrus writes the CLASS
	namespace, not an enclosing binding, and is built since plan P4.4f.)  A PEP 695 type parameter binds names in a scope
	of its own and is deferred.  Decorators and class keywords are NOT deferred
	(cut 82): they are enclosing-scope expressions like the bases, and so are
	covered by the capture tests rather than by a refusal of their own."

	| bound |
	"An exec / eval doit has no module class and resolves names through its own
	symbol-list scope; the helper would be a method on a class the doit does
	not name."
	"...which a class of the doit's own scope in a compound statement of it is
	built as, by a helper the doit performs (plan P5.4,
	___emitIRDoitClassStatementOn___:).  A class in a def of the doit is the
	method-local class it is in a module, with the doit's names for the
	module's (PyMethodIRBuilder >> leafFor:), and its helper is performed by
	the doit too."
	ModuleAst compilingDoitScope notNil
		ifTrue: [
			self ___isDoitScopeClassDef___ ifTrue: [
				^ self ___irDoitClassStatementReason___: localNames]]
		ifFalse: [
			CallAst moduleClassBeingCompiled isNil ifTrue: [^ #'classDef:noModule']].
	"DECORATORS and class KEYWORDS need no test of their own (cut 82).  Each is
	an expression the emit evaluates in the ENCLOSING scope -- the text prints
	them under ``CallAst inDecoratorEmit'', the exact counterpart of the
	``inBasesEmit'' the bases are printed under -- so the only thing about them
	the helper's frame cannot reach is an enclosing LOCAL, which is the capture
	question the tests below already ask: ___irClassCapturedNames___: walks
	decorator_list and the keyword values beside the bases, and cut 78's reader
	blocks carry whatever they name.  PEP 695 type parameters are NOT the same
	shape -- they bind names in a scope of their own that the emit does not
	model here -- so they still refuse."
	(type_params isNil or: [type_params isEmpty]) ifFalse: [^ #'classDef:typeParams'].
	"``global C'' in the enclosing def (or module scope, which cannot happen
	inside a def) makes the class name a MODULE binding, not a local; the
	helper's ``^ C'' would have nothing to answer."
	"A class name bound to the MODULE no longer refuses: the caller stores it
	with ___emitIRModuleScopeStoreOf___:from:on: instead of assigning a leaf.
	What still refuses is the module-SCOPE class def itself -- a class written
	at module level is not inside a def at all, so there is no enclosing method
	for this emit to live in."
	(self ___bindsClassNameToModule___
		and: [(self ___nameStoreRoutesToModule___: (self ___manglePrivate___: name) asSymbol) not])
			ifTrue: [^ #'classDef:moduleScopeTarget'].
	"A class-body ``global'' or ``nonlocal'' is refused only for a name the
	helper cannot REACH, not for the declaration itself.  A ``global'' name is a
	module binding, read and written off the module instance, which the helper
	names as readily as any other scope does.  A ``nonlocal'' one is reachable
	when it is CARRIED: the frame hands the helper a setter block for it, and
	___emitCarriedNonlocalWriteBack___:on: pushes the class body's write out
	through that block.  ``__class__'' is neither -- it is the class's own
	implicit cell, written by ___emitNonlocalClassCellWrite___:on:, which needs
	nothing from the enclosing frame."
	(self ___classBodyOuterBindingUnreachableNames___: localNames) isEmpty
		ifFalse: [^ #'classDef:outerBinding'].
	"A class-body WALRUS no longer refuses (plan P4.4f): it binds the class
	namespace, and the IR helper stores it there as the text does
	(NamedExprAst >> ___emitIRClassBodyStoreOf___:in:on:)."
	"A class the IR helper cannot build refuses its def (plan P3.7c): there is
	no compiled-text helper to take it any more, so the whole def is compiled
	from text, class and all.  Asked BEFORE the capture tests below, which are
	about what a helper's frame can reach, because the rows that used to
	refuse only a class on the text helper -- a walrus in the header (#2170,
	``classDef:headerWalrus''), a late read of a carried ``nonlocal'' or of a
	carried name, an annotation reading an enclosing local
	(``classDef:deferredReadOfNonlocal'', ``classDef:deferredAnnotationRead'',
	``classDef:deferredRead'', #2292) -- are all answered by this one: the IR
	helper evaluates the header in the enclosing IR method (___irHeaderNodes___)
	and reads every carried name through its reader block, so none of them
	refuses a class it builds."
	(self ___irClassHelperReason___: localNames) ifNotNil: [:r |
		^ ('classDef:' , r) asSymbol].
	"A ``nonlocal'' anywhere below (in a body method, not just at class-body
	level) makes the text emit a SETTER cell -- ``___cellSetter_x___ put:
	[:v | x := v]'' -- which writes the ENCLOSING frame's temp.  The helper's
	frame is not that frame, and no marshalling makes it so."
	"``nonlocal'' below the class used to refuse outright, because the setter
	cell the text emits for it writes the ENCLOSING frame's temp and the
	helper's frame is not that frame.  It is carried now, as a one-argument
	block alongside the reader (___emitCellSetterFor___:on:), so the only
	declaration still refused is one naming something the helper does not
	carry -- a name the enclosing def does not bind, or one reached past an
	intervening class, which the two tests below would refuse anyway."
	"``__class__'' is exempt from the carried test, as it is from the class-body
	one above: it is not an enclosing local reached through a setter block but
	the class's OWN implicit cell, written by ___emitNonlocalClassCellWrite___:
	on: (class body) or the ___grailSetClassCell___: branch (a method).  It can
	never appear in the carried set, so requiring it there refused every class
	whose methods mention it -- test_super's test_various___class___pathologies
	being the case on the suite manifest."
	((self ___irNonlocalNamesBelow___: body) allSatisfy: [:n |
		n asString = '__class__'
			or: [(self ___irCarriedCaptureNames___: localNames)
				anySatisfy: [:c | c asString = n asString]]])
				ifFalse: [^ #'classDef:nonlocalNotCarried'].
	"Captured enclosing locals (cut 77).  A capture is carried only when it
	cannot CHANGE after the class statement -- the text's cell is a block, read
	by reference -- which is what an enclosing PARAMETER that the body never
	assigns and never deletes guarantees: it binds once per call and stays.
	Anything else (a body local, a reassigned parameter) still refuses."
	(self ___irUncarriedCaptureNames___: localNames) isEmpty
		ifFalse: [^ #'classDef:capturesLocal'].
	(self ___irCaptureBeyondClassNames___: localNames) isEmpty
		ifFalse: [^ #'classDef:captureBeyondClass'].
	"The carried readers arrive under one reserved argument name, and each is
	unpacked into a ``___irCell_<i>___'' temp; a Python name spelled like
	either would shadow it."
	((self ___irCarriedCaptureNames___: localNames) anySatisfy: [:c |
		| id |
		id := self ___enclosingScopeIdentifierFor___: c asSymbol.
		(id = '___irCaptured___') or: [id beginsWith: '___irCell_']])
			ifTrue: [^ #'classDef:captureNameCollision'].
	bound := (self ___manglePrivate___: name) asString.
	"...and the name need not be a LOCAL when the class binds the MODULE: the
	parser declared it in the module body's variables precisely because
	``global C'' said so, which is what makes ``localNames includes:'' false
	here.  The nested-def cut met the identical guard one level over and
	answered it the same way (nestedDef:nameNotLocal)."
	"...nor when it binds the enclosing function's name past a method-local
	class, through the class's setter cell (#2332)."
	((localNames includes: bound)
		or: [(self ___nameStoreRoutesToModule___: bound asSymbol)
		or: [self ___nameStoreRoutesToClassCell___: bound asSymbol]])
			ifFalse: [^ #'classDef:nameNotLocal'].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irModuleClassReason___ [
	"Why this MODULE-LEVEL class statement cannot be built through an IR
	helper of the module body's seam (P4.4b), as the tail of a census row
	(``msr:class:<why>''), or nil when it can.  The method-local helper's
	shapes (___irClassHelperReason___:), judged with no enclosing locals --
	at module scope every name the body does not bind is a module global --
	and the module-level refusals of their own:

	  * ``typeParams'': a PEP 695 class, which the parser rewrites before it
	    gets here (P4.4e);
	A class at the top of an exec or eval DOIT, or nested in a compound
	statement there, has no module class either; it is built through a helper
	of its own too (plan P5.4, ___irDoitClassReason___).

	The header is judged by the seam beside this (ModuleBodySeam class >>
	irRefusalOf:)."

	ModuleAst compilingDoitScope notNil ifTrue: [^ self ___irDoitClassReason___].
	CallAst moduleClassBeingCompiled isNil ifTrue: [^ #'class:noModule'].
	(type_params isNil or: [type_params isEmpty]) ifFalse: [^ #'class:typeParams'].
	(self ___irClassHelperReason___: Set new) ifNotNil: [:r | ^ ('class:' , r) asSymbol].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irModuleHelperEmitContextDo___: aBlock [
	"Evaluate aBlock, which emits a MODULE-LEVEL class's build for its IR
	helper (P4.4b), in the module body's own emit context with one change:
	the decorator emits are told the helper declares no ``___curPos___''
	(AbstractLocationNode >> ___curPosStoreAvailable___), since an IR method
	derives its positions from its step points.

	Unlike a method-local class's helper (___irHelperEmitContext___:do:) the
	class-method seam is NOT turned off: a module-level class registers its
	defs for their IR build while its emit is the module's own, which this
	is, and its build installs them through ___irInstallDef:, as the text
	arm's does (importlib class >> ___irClassSeamEnabled___).  It carries no
	captures, so there is no capture cell map either."

	| savedCurPos |
	savedCurPos := SessionTemps current at: #'___grailIRHelperHasCurPos___' otherwise: nil.
	SessionTemps current at: #'___grailIRHelperHasCurPos___' put: false.
	^ aBlock ensure: [
		savedCurPos isNil
			ifTrue: [SessionTemps current removeKey: #'___grailIRHelperHasCurPos___' ifAbsent: []]
			ifFalse: [SessionTemps current at: #'___grailIRHelperHasCurPos___' put: savedCurPos]]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irModuleHelperSelector___ [
	"The selector a MODULE-LEVEL class's IR helper is installed under on the
	module class (P4.4b): it captures nothing, and takes the header values as
	its argument when there are bases or keywords.  The statement sends it
	(___emitIRModuleClassStatementOn___:) and the seam measures it
	(ModuleBodySeam >> ___classOverBudget:to:)."

	^ self ___irHelperSelector___: #() pre: self ___irHelperPreNodes___ notEmpty

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irNestedClassReason___: aClassDef bound: boundNames [
	"Why the class aClassDef, nested directly in this class's body, refuses this
	class (and so its def), as a census row, or nil when the IR backend builds
	it through a helper of its own (plan P3.4, ___emitIRNestedClassWith___:).

	Its header is evaluated in THIS body, so each decorator, base and keyword
	is admitted as a class-body value of this class is
	(___irClassBodyValueReason___:bound:); its body is judged as a
	method-local class's is (___irClassHelperBodyReason___), its own nested
	classes included.  Type parameters stay text (P3.5, with PEP 695 class
	bodies)."

	| reason |
	(aClassDef type_params isNil or: [aClassDef type_params isEmpty])
		ifFalse: [^ #'irHelper:nestedClass:typeParams'].
	reason := nil.
	aClassDef ___irHeaderNodesDo___: [:n |
		reason isNil ifTrue: [
			reason := self ___irClassBodyValueReason___: n bound: boundNames]].
	reason ifNotNil: [^ ('irHelper:nestedClass:header:' , reason) asSymbol].
	aClassDef ___irClassHelperBodyReason___ ifNotNil: [:r |
		^ ('irHelper:nestedClass:' , (r asString copyFrom: 'irHelper:' size + 1 to: r size)) asSymbol].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irNestedHelperEmitContextDo___: aBlock [
	"Evaluate aBlock, which emits this class's build for its own IR helper,
	nested in the body of a class whose helper is being built
	(___emitIRNestedClassWith___:), with the class-method seam set for a class
	that is not module-scope: its defs are registered and built NOW, memoized
	(cut 79), and installed by the direct memo statement (P4.6c), as a
	method-local class's are.

	A nested class inherits the outer build's emit context.  In a method-local
	class's helper that is already this one.  In a MODULE-LEVEL class's helper
	(P4.4b) it is the module body's own (___irModuleHelperEmitContextDo___:),
	where the seam registers only module-scope classes
	(importlib class >> ___irClassSeamEnabled___) -- so a class nested in a
	module-level class registered nothing, and every one of its methods was
	compiled from translated text.  The census is left as it is: this emit
	is the only one the nested class gets."

	| saved |
	saved := SessionTemps current at: #'___grailIRSeamSuppressed___' otherwise: false.
	SessionTemps current at: #'___grailIRSeamSuppressed___' put: true.
	^ aBlock ensure: [
		SessionTemps current at: #'___grailIRSeamSuppressed___' put: saved]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irNonlocalNamesBelow___: aNode [
	"Every name declared ``nonlocal'' anywhere in this class's subtree, as a
	Set of Symbols.

	The name-collecting twin of ___irClassBodyDeclaresNonlocalBelow___:, which
	answers only whether there is one.  A boolean was enough while the answer
	was always to refuse; now that the declaration can be carried, the question
	is WHICH names it declares, so they can be checked against what the helper
	carries."

	| found |
	found := Set new.
	self ___irCollectNonlocalNames___: aNode into: found.
	^ found

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irNoteTextInstallOf___: aSource key: irKey classSide: classSideBool [
	"CENSUS ONLY.  aSource = { selector. source. def-or-nil } is about to be
	compiled from text at class build (___emitClassBodySource___:key:at:last:
	classSide:emitter:).  When it is a def's OWN source -- translated Python,
	not templated support code, whose third element is nil -- count it as
	``it:<kind>:<why>'', so what a class build still compiles from translated
	Python has a row of its own inside ``in:Grail-Class Methods'' (P4.6 D1).

	<kind> is the shape of the def: ``redirected'' (a property accessor under
	its private selector, ___isRedirectedAccessor___:), ``staticmethod'',
	``classmethod'' or ``method''.  <why> is why no IR install was emitted:

	  * ``other-def'': the key was registered, by another def (an earlier
	    def of the name, P4.6 D2);
	  * ``key-mismatch'': THIS def was registered, under another key -- the
	    selector its registration carries is not the one its source compiles
	    under, so the lookup missed (#2447 was this);
	  * the reason the seam gave when it judged the def
	    (___irNoteUnregistered___:): ``in-def'' or ``seam-off'' when the class
	    seam was off for that emit, else the def's ineligibility reason;
	  * ``unregistered'': none of these -- a registration that was attempted
	    and failed (a memoized build that raised, counted as a fallback)."

	| def ids why kind |
	importlib ___irCensusOn___ ifFalse: [^ self].
	def := aSource at: 3.
	def isNil ifTrue: [^ self].
	ids := importlib ___irClassDefIdsFor___: self.
	why := (ids includesKey: irKey)
		ifTrue: [#'other-def']
		ifFalse: [(ids anySatisfy: [:entry | entry size >= 3 and: [(entry at: 3) == def]])
			ifTrue: [#'key-mismatch']
			ifFalse: [(SessionTemps current at: #'___grailIRCensusUnregistered___' otherwise: nil)
				ifNil: [#unregistered]
				ifNotNil: [:noted | noted at: def ifAbsent: [#unregistered]]]].
	kind := (self ___isRedirectedAccessor___: def)
		ifTrue: ['redirected']
		ifFalse: [(def isKindOf: StaticFunctionDefAst)
			ifTrue: ['staticmethod']
			ifFalse: [classSideBool ifTrue: ['classmethod'] ifFalse: ['method']]].
	importlib ___irCensusNote___: ('it:' , kind , ':' , why asString) asSymbol
		module: importlib ___irCensusModuleName___
		def: name asString , '.' , def name asString count: 1

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irNoteUnregistered___: aDef [
	"CENSUS ONLY.  The class-method seam has just judged aDef and not registered
	it.  Remember why, for ___irNoteTextInstallOf___:key:classSide:, which counts
	the def's text compile at emission, where this context is gone, else the
	def's ineligibility reason.  When the seam is off for this emit
	(importlib ___irClassSeamEnabled___):

	  * ``in-def'' for a class inside a def.  On the IR arm the emit that gets
	    here is that def's TEXT: the text twin a class-body method's source is
	    generated as whatever path builds it, discarded when the def is built
	    through IR (the class's real install is then counted as ``ii:memo''),
	    or the def's own text when it is not;
	  * ``seam-off'' for any other class: one the census sees compiled from
	    text because its emit does not register."

	| why noted |
	importlib ___irCensusOn___ ifFalse: [^ self].
	why := importlib ___irClassSeamEnabled___
		ifTrue: [[aDef ___irIneligibilityReason___ ifNil: [#unregistered]]
			on: Error do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: #'invariant:reasonProbeRaised']]
		ifFalse: [self ___irEnclosingFunctionDef___ isNil
			ifTrue: [#'seam-off']
			ifFalse: [#'in-def']].
	noted := SessionTemps current at: #'___grailIRCensusUnregistered___' ifAbsent: [
		SessionTemps current at: #'___grailIRCensusUnregistered___' put: IdentityKeyValueDictionary new].
	noted at: aDef put: why

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irReachesThroughHelperCopy___: aSymbol [
	"Is aSymbol, a local of a function beyond an intervening class, one this
	class statement reaches as a variable of the method-local class helper it
	is built in (plan P3.5)?  That is the case for a class inside a def the
	helper builds as a VALUE -- a PEP 695 generic class's scope function in a
	class body (``class Outer: class Inner[C]: ...'') -- when the one class
	crossed is the class that helper builds and the function beyond it binds
	the name: the helper carries it, the value def's closure sees the
	helper's variable, and the reader block this class is handed reads it
	through the helper's own reader (ClassDefAst >> ___emitIRStatementOn___:,
	ClassBuildIREmitter >> readOfCarriedLeaf:).  Answered only inside that
	value def's build, so the text path's question is unchanged."

	| valueDef node crossed insideValueDef |
	valueDef := CallAst classBodyValueDefNode.
	(valueDef isNil or: [CallAst inClassBodyValueEmit ~~ true]) ifTrue: [^ false].
	crossed := nil.
	insideValueDef := false.
	node := parent.
	[node notNil] whileTrue: [
		node == valueDef ifTrue: [insideValueDef := true].
		(node isKindOf: ClassDefAst) ifTrue: [
			crossed notNil ifTrue: [^ false].
			crossed := node].
		(((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			and: [self ___functionBindsPythonLocal___: node named: aSymbol]) ifTrue: [
				^ insideValueDef
					and: [crossed notNil
					and: [crossed name asSymbol == CallAst classBeingCompiled asSymbol]]].
		node := node parent].
	^ false

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	"What the flow analysis must see this statement READ.  The generic subtree
	walk is wrong here: it would count a body method's own parameters and
	locals as reads of the enclosing def's names of the same spelling (every
	method receiver named ``self'' inside a class method, for one).  The
	captured set is the precise answer and the one the emit depends on."

	(self ___irClassCapturedNames___: localSet) do: [:n | aSet add: n].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irRefusalDetail___: localNames [
	"The predicate is this reason's isNil, so a nil here means the two drifted:
	an INVARIANT (P1.3)."

	^ (self ___irMethodLocalClassReason___: localNames) ifNil: [#'invariant:ClassDefAst-noReason']

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irRegisterInstanceMethod___: aDef privateName: aStringOrNil [
	"The IR seam for an instance method (cut 36): an eligible def is registered
	for a deferred build with the compile context as it stands HERE, and the
	emission loop then emits ___irInstallDef:on:or:category: in place of
	___compileMethod:category: (___emitClassBodySource___:key:at:last:
	classSide:emitter:).  The census rows for class methods are taken here
	too, where the context is live.

	Keyed by SELECTOR, not Python name: a @property getter and its @x.setter
	share the name ``x'' and compile to ``x'' / ``x:'', and a name-keyed map
	let the setter's registration overwrite the getter's -- the getter's
	install statement then built the SETTER, its text fallback never ran, and
	the unary getter was simply missing (six AttributePropertyTestCase
	failures on the first flag-on sweep of cut 48).  The emission loop looks
	it up by the selector carried beside each source (see methodSources), so
	aDef's ___irSelector___ must be that selector.

	aStringOrNil is the private name a property accessor compiles under when
	the getter has the plain one (___redirectedAccessorNameFor___:).  It is in
	the compile context for the registration, which is where a method-local
	class's build happens and what a deferred build's snapshot is taken from,
	so ___irSelector___ answers the redirected selector there (FunctionDefAst
	>> privateAccessorName)."

	| saved |
	importlib ___irCensusOn___ ifTrue: [
		importlib ___irCensusNote___:
				('cm:' , ([aDef ___irIneligibilityReason___ ifNil: [#eligible]]
					on: Error do: [:ex | ex return: #'invariant:reasonProbeRaised']) asString) asSymbol
			module: (CallAst moduleNameBeingCompiled ifNil: ['?'])
			def: name asString , '.' , aDef name asString count: 1].
	saved := CallAst redirectedAccessor.
	CallAst redirectedAccessor: (aStringOrNil ifNotNil: [aDef -> aStringOrNil]).
	[(importlib ___irClassSeamEnabled___
		and: [importlib ___irAdmits___: aDef])
			ifTrue: [importlib ___irRegisterDef: aDef forClass: self
				name: aDef ___irSelector___ asString]
			ifFalse: [self ___irNoteUnregistered___: aDef]]
		ensure: [CallAst redirectedAccessor: saved]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irRegisterMethodAnnotationsTable___: aTable moduleScope: aBoolean [
	"Register aTable, this class's ``___methodAnnotationsTable___''
	(MethodAnnotationsTable), with the IR class-method seam as a class-side
	def is registered, and answer its id when the class build installs it
	DIRECTLY (importlib ___irInstallsDirect___:), else nil: the text arm and a
	disabled class seam register nothing, a doit's id names no module, and a
	memo build that failed registered nothing (counted as a fallback).  An
	unconsumed registration is released with the class's map
	(importlib ___irForgetClassDefIds___:).  Census: ``at:IR''."

	| id saved |
	ModuleAst compilingDoitScope notNil ifTrue: [^ nil].
	"Whether the seam is on here, and which registration this is -- deferred
	for a module-scope class, the memo for any other -- are asked with
	CallAst classDefIsModuleScope naming THIS class, as for its defs, whose
	loop sets it.  The table is emitted after that loop has put it back, so
	aBoolean is the value the loop set (printSmalltalkRuntimeWith:).  Asked
	with the enclosing class's, a method-local class's table registered in the
	emit that is not the transport's (importlib ___irClassSeamEnabled___ says
	why that is wrong) and not in the one that is."
	saved := CallAst classDefIsModuleScope.
	CallAst classDefIsModuleScope: aBoolean.
	id := [importlib ___irClassSeamEnabled___ ifTrue: [
			importlib ___irRegisterDef: aTable forClass: self
				name: 'class>>' , aTable ___irSelector___ classSide: true]]
		ensure: [CallAst classDefIsModuleScope: saved].
	(id notNil and: [importlib ___irInstallsDirect___: id]) ifFalse: [^ nil].
	importlib ___irCensusOn___ ifTrue: [
		importlib ___irCensusNote___: #'at:IR'
			module: importlib ___irCensusModuleName___ def: name asString count: 1].
	^ id

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irRunsWithClassReceiver___ [
	"Is this class statement inside a def that runs with a CLASS as its
	receiver -- __new__, or the implicit classmethods __init_subclass__ and
	__class_getitem__, at any depth of nested def?  Those compile
	instance-side but run against the class, so the ``self
	___irClassDef_<n>_<C>___'' send that builds this class looks on the
	METACLASS, and the helper has to be filed there too (#1424): pytz's
	LazyList.__new__ defines a class, and the IR arm died on it with an
	uncatchable MessageNotUnderstood."

	| node |
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst)
			and: [#('__new__' '__init_subclass__' '__class_getitem__')
				includes: node name asString]) ifTrue: [^ true].
		node := node parent].
	^ false

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irTempLeaf___: aSymbol on: aBuilder [
	"The helper temp aSymbol of aBuilder's method (or closure), made once and
	shared by every class statement there that needs it."

	^ (aBuilder leafFor: aSymbol) ifNil: [aBuilder tempNamed: aSymbol]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irTopLevelWriteNames___: localSet [
	"The class statement binds its own name unconditionally when it completes."

	^ { (self ___manglePrivate___: name) asString }

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irUnboundNonlocalNames___ [
	"The names this class body declared ``nonlocal'' and UNBINDS -- ``del x'',
	or ``except E as x'', whose handler ends by deleting it -- together with
	those of the classes nested directly in it, whose ``nonlocal'' skips this
	class and names the same enclosing def's variable."

	| out |
	out := Set new.
	body isNil ifTrue: [^ out].
	body body do: [:stmt |
		body nonlocalNames ifNotNil: [:declared |
			(self ___classBodyDeclaredNamesIn___: stmt unbindingOnly: true) do: [:n |
				(declared includes: n) ifTrue: [out add: n]]].
		(stmt isKindOf: ClassDefAst) ifTrue: [out addAll: stmt ___irUnboundNonlocalNames___]].
	^ out

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irUncarriedCaptureNames___: localNames [
	"The captures the helper cannot carry -- everything ___irCarriedCaptureNames___:
	leaves behind.  Non-empty is the ``classDef:capturesLocal'' refusal.

	Since cut 78 that is only a capture reached PAST AN INTERVENING CLASS: the
	text forwards those through the enclosing class's own cell
	(ClassBuildEmitter >> classCell:) and REGISTERS the name on that class's
	captured set as a side effect, mutating an emit that has already run.  The
	other kind, a name the enclosing def itself binds, is carried."

	| carried |
	carried := self ___irCarriedCaptureNames___: localNames.
	^ (self ___irClassCapturedNames___: localNames) reject: [:n |
		carried anySatisfy: [:c | c asString = n asString]]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irWalksChildrenForRefusal___ [
	"The census's first-refusing-child walk must NOT descend into a class
	statement: nothing under it is emitted as IR at all -- the whole subtree
	travels as compiled text -- so a node inside it that the IR path happens
	not to handle is not why this class refused.  ___irMethodLocalClassReason___:
	is the only answer that means anything here."

	^ false

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irWithCaptureCellMap___: carriedNames do: aBlock [
	"Evaluate aBlock with the captured-name -> argument-index map in place, so
	___emitCellReaderFor___:on: routes each cell reader through the passed
	block instead of naming an enclosing temp the helper does not have.
	Restored on any exit."

	| saved map |
	saved := SessionTemps current at: #'___grailIRCaptureCells___' otherwise: nil.
	map := KeyValueDictionary new.
	carriedNames doWithIndex: [:c :i | map at: c asString put: i].
	SessionTemps current at: #'___grailIRCaptureCells___' put: map.
	^ aBlock ensure: [
		SessionTemps current at: #'___grailIRCaptureCells___' put: saved]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___irWriteLocalNamesInto___: aSet locals: localSet [
	"A class statement writes exactly one enclosing name -- its own -- and that
	is a TOP-LEVEL binding (___irTopLevelWriteNames___:), not a write the flow
	analysis must find already bound.  Everything the body assigns is a class
	attribute or an inner scope's local."

	^ self

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isClassBodyDeclaredBinding___: stmt [
	"Is stmt a top-level def or class of this body that binds a name the body
	declared ``global'' or ``nonlocal'' (#2430)?  One of
	___classBodyValueBindings___, whose binding is the module's or the
	enclosing function's rather than the class's."

	^ ((stmt isKindOf: FunctionDefAst) or: [stmt isKindOf: ClassDefAst])
		and: [stmt name notNil
		and: [(self ___classBodyDeclaresElsewhere___: stmt name asSymbol)
		and: [self ___classBodyValueBindings___ includes: stmt]]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isClassBodyDeclaredNameStatement___: stmt [
	"Is stmt a class-body statement that binds a name the body declared
	``global'' or ``nonlocal'' (___classBodyDeclaredNamesBoundBy___:), other
	than the plain declared assignment the walk already emits on its own
	(___classBodyGlobalTargetNames___: / ___classBodyNonlocalTargetNames___:)?

	Such a statement is a RUNTIME statement (#2353), emitted verbatim under the
	class-body runtime class like a ``for'' or a ``try'': each store in it
	then asks where its name goes (___isClassBodyRuntimeStoreOf___:,
	___nameStoreRoutesToModule___:), so the declared names reach the module or
	the enclosing function and every other name the class.  Without it the
	structural compile took the statement's attribute pairs, which bound an
	import or an unpack of the name on the class or dropped it, and a
	class-body ``if'' stored every name its branches assign on the class."

	((stmt isKindOf: FunctionDefAst) or: [stmt isKindOf: ClassDefAst]) ifTrue: [^ false].
	(self ___classBodyGlobalTargetNames___: stmt) isEmpty ifFalse: [^ false].
	(self ___classBodyNonlocalTargetNames___: stmt) isEmpty ifFalse: [^ false].
	^ (self ___classBodyDeclaredNamesBoundBy___: stmt) notEmpty

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isClassBodyDeleteStatement___: stmt [
	"True for a class-body ``del'' this emit can honour.

	A bare-NAME target is routed to the class (DeleteAst reads
	classBodyRuntimeClass, which the flush sets), except one the body
	declared ``global'' or ``nonlocal'': that names another scope's binding,
	so there is no class attribute to unbind and it needs the enclosing-scope
	emit instead (___isClassBodyDeclaredNameStatement___:).

	A name the body binds with a ``def'' is no exception.  It used to be, and
	the delete was dropped: the def compiled to a Smalltalk METHOD, so there
	was no binding to take, and a sibling alias of it named its selector.
	Flask's NullSession is that shape (``def _fail'', then ``__setitem__ =
	... = _fail'', then ``del _fail'').  Every def a later ``del'' takes is
	now built as a value instead (___classBodyValueBindings___), so the alias
	holds the function, as CPython's does, and the delete takes the name
	(#2402).  A def after the ``del'' is still a method, which the delete
	never removes: it takes only what the body stored
	(object >> ___classBodyDefinitionalDelete___:).

	Subscript and attribute targets carry their own receiver, so they need no
	exclusion and simply emit as they would anywhere else."

	(stmt isKindOf: DeleteAst) ifFalse: [^ false].
	stmt deletedTargets isEmpty ifTrue: [^ false].
	^ stmt deletedTargets allSatisfy: [:t |
		(t isKindOf: NameAst)
			ifTrue: [(self ___classBodyDeclaresElsewhere___: t id asSymbol) not]
			ifFalse: [(t isKindOf: SubscriptAst) or: [t isKindOf: AttributeAst]]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isClassBodyNamespaceBinding___: stmt [
	"True for a class-body ``def'' or nested ``class'' -- the two body
	statements that BIND A NAME without producing a value.

	They join the source-order flush so the name can be offered to the
	prepared namespace AT ITS OWN POSITION.  A def is not emitted there -- it
	compiles to a Smalltalk method -- but a nested class is BUILT there
	(emitNestedClass:on:), so its header reads the body in order.  CPython's
	class namespace holds a function object for every def in the body;
	Grail's held nothing for either, which is the gap
	docs/Class_Body_Namespace.md calls the load-bearing one.

	Both async spellings count: ``async def'' binds a name in a class body
	exactly as ``def'' does.  Including it is currently a NO-OP rather than a
	fix -- Grail does not compile a class-body ``async def'' to an attribute at
	all (``hasattr(K, 'coro')'' is false), so the bind finds nothing to offer
	the mapping and skips.  Listed anyway because the omission would be the
	wrong shape: when that separate gap closes, the binding is already right.

	Not a def or class the body binds as a VALUE (___classBodyValueBindings___):
	that one is a runtime statement, built and stored where it stands."

	^ ((stmt isKindOf: FunctionDefAst)
		or: [(stmt isKindOf: AsyncFunctionDefAst)
		or: [stmt isKindOf: ClassDefAst]])
			and: [(self ___classBodyValueBindings___ includes: stmt) not]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isClassBodyRuntimeStatement___: aStatement [
	"True for a class-body statement that carries no classBodyAttributePairs
	of its own but that CPython still EXECUTES at class-definition time, so
	whatever it binds becomes a class attribute.

	``if'' is deliberately NOT here: it has its own emit
	(emitClassBodyIf:on:), which only honours the binding forms it knows.
	These four are emitted verbatim instead -- re-deriving try/except/finally
	and loop codegen would duplicate it."

	"A body-level AUGMENTED ASSIGNMENT to a bare name joins them.  ``x += 1''
	rebinds the class attribute, so CPython leaves ``class C: x = 1; x += 1''
	with C.x == 2 -- but an AugAssignAst yields no classBodyAttributePairs, so
	the structural compile had nothing to emit and dropped the statement whole,
	leaving C.x == 1 and reporting nothing.  Emitted verbatim here instead, with
	AugAssignAst's class-body branch turning it into a read-modify-write through
	___classBodyDefinitionalStore___:put:.

	A target the body declared ``nonlocal'' is excluded: that one binds the
	ENCLOSING function's variable, not a class attribute, and has its own
	enclosing-scope emit (___classBodyNonlocalTargetNames___:).  Without the
	exclusion it would be emitted twice, once per pass, and the increment would
	be applied to both the class and the outer binding.

	An augmented store through an ATTRIBUTE or a SUBSCRIPT -- ``ns.n += 1'',
	``d['k'] += 1'' -- binds no class attribute, and CPython runs it all the
	same: it was dropped whole, on every path (#2304, #2340)."
	"A statement binding a name the body declared ``global'' or ``nonlocal'',
	other than the plain declared assignment: every store in it finds its own
	scope (#2353)."
	(self ___isClassBodyDeclaredNameStatement___: aStatement) ifTrue: [^ true].
	"A statement binding ``_'' (#2613): a class attribute ``_'' has no
	accessor pair, so its every store is the definitional store's."
	(self ___isClassBodyUnderscoreStatement___: aStatement) ifTrue: [^ true].
	"A def the body takes back with a later ``del'' (#2402): built as a value
	where it stands and stored on the class, so the ``del'' has a binding to
	take (___classBodyValueBindings___).  One of a declared name is not: its
	store goes to the module or the enclosing function
	(___isClassBodyDeclaredBinding___:)."
	((self ___classBodyValueBindings___ includes: aStatement)
		and: [(self ___isClassBodyDeclaredBinding___: aStatement) not])
			ifTrue: [^ true].
	(aStatement isKindOf: AugAssignAst) ifTrue: [
		^ (aStatement target isKindOf: NameAst) not
			or: [(self ___classBodyNonlocalTargetNames___: aStatement) isEmpty]].
	"An ASSIGNMENT the structural compile has no attribute pair for: any
	target that is not a name -- ``ns.a = 1'',
	``d['k'] = 1'', ``a = d['k'] = 1'', ``x, *y = v'', ``u, ns.b = v''.  It
	binds no class attribute the pairs can express, so the compile had
	nothing to emit for it and dropped the statement whole, silently: the
	attribute store never happened, nor did any name the statement binds
	(#2304, #2340).  Emitted verbatim, like the statements below, so it
	reaches AssignAst's own chain, unpack, attribute and subscript stores,
	and a name it binds goes to the class's definitional store.

	A single attribute target whose receiver is a def the body defined
	earlier is one of these too; the walk stores it on the method
	(emitMethodAttributeAssign:on:) rather than through its own emitter.  A
	target the body declared ``nonlocal'' is excluded, as for the augmented
	store above.

	A PLAIN UNPACK of names -- ``a, b = v'' -- is one too, though it has
	attribute pairs (AssignAst >> isPlainNameUnpack).  Its pairs give each name
	an accessor; the statement is what computes the values.  Emitted through
	the pairs, as ``v[0]'', ``v[1]'', it evaluated v once per name, indexed it
	rather than iterating it -- an iterator or a generator raised TypeError --
	and never checked its length (#2365).  Emitted verbatim it unpacks v once,
	as CPython does, and each name goes through the definitional store, which
	finds the accessor (___classBodyDefinitionalStore___:put:).  The walk then
	emits no value for its pairs (___isClassBodyRuntimeUnpackAt___:)."
	(aStatement isKindOf: AssignAst) ifTrue: [
		^ (aStatement classBodyAttributePairs isEmpty or: [aStatement isPlainNameUnpack])
			and: [(self ___classBodyNonlocalTargetNames___: aStatement) isEmpty]].
	"A bare EXPRESSION statement joins them for the same reason.  CPython
	executes one at class-definition time -- it is how a class body calls
	``vars().update({...})'' to define members computed at runtime (test_enum's
	test_dynamic_members_with_static_methods) -- but it binds no name, so it
	carried no classBodyAttributePairs and the structural compile dropped it
	whole.  A class-body ``print(...)'' produced no output and no error either.

	The DOCSTRING is excluded: the leading bare string literal is not an
	expression CPython evaluates for effect, it is lifted into __doc__, and
	___docString___ already emits it as a class attribute.  Every other pure
	constant is excluded with it, since evaluating one can have no effect."
	(aStatement isKindOf: ExprAst) ifTrue: [
		^ (aStatement value isKindOf: ConstantAst) not].
	"An annotated assignment to an ATTRIBUTE or a SUBSCRIPT -- ``obj.attr:
	int = 0'', ``d['k']: int = 1'' -- binds no class attribute and records no
	annotation (PEP 526 annotates a simple name only), but CPython still runs
	it: the value and then the store, or for one with no value the target's
	object alone.  Dropped whole, ``class C: no_such_name.attr: int = 0''
	built C where CPython raises NameError (test_grammar
	test_var_annot_basic_semantics)."
	((aStatement isKindOf: AnnAssignAst)
		and: [(aStatement target isKindOf: NameAst) not]) ifTrue: [^ true].
	"``raise'' and ``assert'' bind nothing either, and were dropped the same
	way -- silently, which is the worst of it: ``class C: raise X'' built C,
	bound it, and carried on, so a class body that refuses to define itself
	(a platform check, a version guard) defined itself anyway.  At the top of
	the body and inside an ``if'' branch, which asks this same question
	(#1696).  A ``match'' and a ``type X = ...'' alias were dropped likewise,
	with every name they bind."
	^ (aStatement isKindOf: TryAst)
		or: [(aStatement isKindOf: ForAst)
		or: [(aStatement isKindOf: WhileAst)
		or: [(aStatement isKindOf: WithAst)
		or: [(aStatement isKindOf: RaiseAst)
		or: [(aStatement isKindOf: AssertAst)
		or: [(aStatement isKindOf: MatchAst)
		or: [aStatement isKindOf: TypeAliasAst]]]]]]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isClassBodyRuntimeUnpackAt___: aPosition [
	"Is the top-level statement at aPosition of the body a plain unpack of
	names that the flush emits as a runtime statement (#2365)?  Its attribute
	pairs then emit no value of their own: the statement stores every name."

	| stmt |
	(aPosition isKindOf: Integer) ifFalse: [^ false].
	(aPosition between: 1 and: body body size) ifFalse: [^ false].
	stmt := body body at: aPosition.
	^ (stmt isKindOf: AssignAst)
		and: [stmt isPlainNameUnpack
		and: [self ___isClassBodyRuntimeStatement___: stmt]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isClassBodyUnderscoreStatement___: stmt [
	"Is stmt a top-level class-body statement that binds ``_'' in the class
	scope -- ``_ = v'', ``_: int = v'', ``_ += 1'', ``(_, a) = v'', ``import m
	as _'', a loop or ``with'' that binds it -- other than a ``def'' or
	``class'' (___classBodyValueBindings___) or an ``if''?

	``_'' is no Smalltalk identifier, so the parser renames it to
	``___unused___'' (PythonParser >> underscoreDefName), and that spelling
	was the attribute: an accessor pair named ``___unused___'', so C._ did
	not exist (#2613).  A class attribute ``_'' can have no accessor pair, so
	such a statement is a RUNTIME statement, as one binding a ``global''
	name is: it carries no attribute pairs, and each of its stores goes
	through the definitional store, which keeps every spelling of ``_'' under
	``_'' (object >> ___classBodyDefinitionalStore___:put:).  An ``if'' has
	its own emit, whose stores already go there.  A ``_'' the body declared
	``global'' or ``nonlocal'' is that case and not this one."

	((stmt isKindOf: FunctionDefAst) or: [stmt isKindOf: ClassDefAst]) ifTrue: [^ false].
	(stmt isKindOf: IfAst) ifTrue: [^ false].
	"Top-level only: a statement in an ``if'' branch is the branch emit's to
	store, and asked here too it was stored twice."
	(body notNil and: [body body includesIdentical: stmt]) ifFalse: [^ false].
	(self ___isClassBodyDeclaredNameStatement___: stmt) ifTrue: [^ false].
	^ (self ___classBodyNamesIn___: stmt unbindingOnly: false) anySatisfy: [:n |
		(NameAst ___isUnderscoreBinding___: n)
			and: [(self ___classBodyDeclaresElsewhere___: n asSymbol) not]]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___isDoitScopeClassDef___ [
	"Is this class statement one of a DOIT's own -- at the top of the exec'd
	or eval'd code, or nested in a compound statement there -- rather than in
	a def, a lambda or a class body?  Asked while a doit is compiled; its name
	is then a name of the doit's scope."

	| node |
	ModuleAst compilingDoitScope isNil ifTrue: [^ false].
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst)
			or: [(node isKindOf: LambdaAst) or: [node isKindOf: ClassDefAst]])
				ifTrue: [^ false].
		node := node parent].
	^ true

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isFunctionLocal___ [
	"Does this class statement stand in a def -- at any depth, through class
	bodies -- so that it makes a new class each time the def runs?  The scope
	function a PEP 695 class or alias is wrapped in
	(PythonParser >> ___rewriteTypeParamStatement___) is not such a def: a
	generic class at module scope is a module-level class."

	| node |
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: LambdaAst)
			or: [(node isKindOf: FunctionDefAst)
				and: [(CallAst ___isTypeParamScope___: node) not]]) ifTrue: [^ true].
		node := node parent].
	^ false

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___isMarkedByCompiledAccessor___: aDef [
	"Does aDef's property form only MARK an accessor this class compiles
	itself -- a @property getter, or the plain @x.setter / @x.deleter of a
	@property def this body declares before it?  Such a def is served by its
	compiled method, and its decorators store nothing over it.

	An @x.getter, @x.setter or @x.deleter over a property that came from
	anywhere else -- ``x = property(doc='hello')'' in the body -- is an
	ordinary decorator: CPython evaluates ``x.setter(f)'' at the def, and the
	class holds the property it answers.  Taken for a marker, it stored
	nothing, and the class kept the bare ``property(doc='hello')'' with no
	accessors (test_descr test_properties_plus)."

	| kind |
	kind := aDef ___propertyAccessorKind___.
	((kind == #getter or: [kind == #setter or: [kind == #deleter]])
		and: [aDef ___wrapsPropertyAccessor___ not]) ifFalse: [^ false].
	kind == #getter ifTrue: [^ true].
	^ self ___declaresPropertyGetter___: aDef ___mangledName___ asSymbol before: aDef

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___isPackedPropertyGetter___: aDef [
	"Is aDef a property's getter that compiles in the packed form, because it
	has a default, *args, **kw or a keyword-only parameter?

	A property is read by performing its getter's plain selector, ``x''.  Such
	a getter has only ``_x:kw:'', which is what an ordinary method with a
	default has, so the read answered a bound method (#3593).  It compiles as
	``____propGetter_x:kw:'' and the class body adds the ``x'' that runs it
	(___packedPropertyGetterSourceFor___:).  Not for a DECORATED property, which
	is an object in the class holder and must have no ``x''."

	^ aDef ___isPackedPropertyGetter___
		and: [(self ___decoratedPropertyNames___ includes: aDef ___mangledName___ asSymbol) not]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isProtocolDunderAttr___: aName [
	"See the class-side method, which NameAst asks too."

	^ self class ___isProtocolDunderAttr___: aName

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isRebindLaterInBody___: aDef [
	"Does a LATER statement of this class body bind aDef's name again -- another
	def, or a plain ``name = ...''?  Then aDef's decorator must not store over
	the class: CPython runs the body in order, so the LAST binding is what the
	class holds.

	Grail compiles every def to a method (the last compile wins, which is
	already source order) but applies method decorators AFTER all of them, and
	a decorator's store shadows the compiled method.  So ``@overload def m'' x2
	followed by the implementation ``def m'' left m bound to typing's
	_overload_dummy, and calling it raised NotImplementedError -- pydantic's
	GenerateSchema._get_args_resolving_forward_refs, for every generic field
	type (docs/Support_Pydantic.md, Phase 5).  Only top-level statements are
	considered; a def inside a compound statement has its own emit."

	| stmts idx nm |
	body isNil ifTrue: [^ false].
	stmts := body body.
	idx := stmts indexOf: aDef.
	idx = 0 ifTrue: [^ false].
	nm := aDef ___mangledName___ asSymbol.
	idx + 1 to: stmts size do: [:i | | st |
		st := stmts at: i.
		"A later def whose decorator READS this binding -- ``@foo.setter'' over
		a non-property ``foo'' -- consumes aDef's store rather than replacing
		it, so the store must run first; keep looking for a real rebind."
		(((st isKindOf: FunctionDefAst) or: [st isKindOf: AsyncFunctionDefAst])
				and: [st ___mangledName___ asSymbol == nm
				and: [(st ___readsEarlierBindingOf___: nm) not]])
			ifTrue: [^ true].
		((st isKindOf: AssignAst)
				and: [st targets anySatisfy: [:t | (t isKindOf: NameAst) and: [t id asSymbol == nm]]])
			ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___isRedirectedAccessor___: aDef [
	"Does aDef compile under a private selector (___redirectedAccessorNameFor___:)
	because its plain one would be taken for something else?

	  * A DELETER is unary, like the getter, and would replace it.
	  * A SETTER is ``x:'', which is also what the call ``obj.x(v)'' compiles to:
	    the call ran the setter and stored v (pytest's ``self.obj(''runTest'')'').
	    A property this body declares gets a generated ``x:'' that tells the two
	    apart (___propertySetterStubSourceFor___:); over any other object the
	    accessor is an ordinary decorator's argument and ``x:'' stays free.
	  * The GETTER of a DECORATED property, for the same reason: ``self.x()'' in
	    a subclass ran it, undecorated, and answered its value uncalled.
	  * A GETTER with a parameter to fill in: see
	    ___isPackedPropertyGetter___:."

	^ aDef isDeleterDecorated
		or: [aDef isSetterDecorated
		or: [aDef ___propertyAccessorKind___ == #getter
			and: [(self ___decoratedPropertyNames___ includes: aDef ___mangledName___ asSymbol)
				or: [self ___isPackedPropertyGetter___: aDef]]]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isReplacedUnread___: aDef [
	"Does a LATER def of this class body take aDef's name before anything in the
	body reads it?  Then no part of the program can reach aDef, and it is not
	compiled.

	CPython's class dict has one entry for a name and the last def wins.  Grail
	spells the argument count in a method's selector, and compiles a
	@staticmethod or @classmethod onto the metaclass, so both defs stood side
	by side whenever they differed in either:

	    class C:
	        def m(self): ...
	        def m(self, a): ...      # C().m(1) raised TypeError

	and a @staticmethod followed by an ordinary def of the name was still the
	one that ``C().m()'' ran.

	A @property is replaced the same way, its ``@m.setter'' and ``@m.deleter''
	with it; left compiled, it kept the name in the class's list of properties,
	and the def was read as one.

	Only what cannot be told apart from running it: aDef has no decorator but
	@staticmethod, @classmethod or @property, or is an accessor of such a
	property, and no default that is computed; and nothing between the two, and
	no decorator or default of the def that replaces it, reads the name --
	``old = m'' -- or asks for the body's namespace.  A statement there may bind
	the name (``m = 3''): that replaces aDef sooner."

	| stmts nm isAccessor |
	nm := aDef ___mangledName___ asSymbol.
	isAccessor := [:def |
		def ___mangledName___ asSymbol == nm
			and: [(#( nil #getter ) includes: def ___propertyAccessorKind___) not
			and: [def decorator_list size == 1
			and: [(self ___declaresPropertyGetter___: nm before: def)
			and: [self ___hasOnlyConstantDefaults___: def]]]]].
	((aDef decorator_list isNil
		or: [aDef decorator_list allSatisfy: [:deco |
			#( #'staticmethod' #'classmethod' #'property' ) includesIdentical: deco]])
		or: [isAccessor value: aDef]) ifFalse: [^ false].
	(self ___hasOnlyConstantDefaults___: aDef) ifFalse: [^ false].
	stmts := body body.
	(stmts indexOfIdentical: aDef) + 1 to: stmts size do: [:i | | st |
		st := stmts at: i.
		((st isKindOf: FunctionDefAst) and: [isAccessor value: st]) ifFalse: [
		(st isKindOf: FunctionDefAst)
			ifTrue: [
				((st decorator_list ifNil: [#()]) anySatisfy: [:deco |
					deco == nm or: [self ___readsBodyName___: nm in: deco]])
						ifTrue: [^ false].
				(self ___readsBodyName___: nm in: st args) ifTrue: [^ false].
				(st ___mangledName___ asSymbol == nm and: [st isOverloadStub not]) ifTrue: [^ true]]
			ifFalse: [(self ___readsBodyName___: nm in: st) ifTrue: [^ false]]]].
	^ false

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___isSlotIdentifier___: aString [
	"Is aString a Python identifier, and so a name slotNames may turn into an
	instVar?  The tokenizer's XID_Start / XID_Continue tests, as the runtime's
	``__slots__ must be identifiers'' check applies them."

	aString isEmpty ifTrue: [^ false].
	(PythonTokenizer ___isIdentifierStart___: aString first) ifFalse: [^ false].
	2 to: aString size do: [:i |
		(PythonTokenizer ___isIdentifierPart___: (aString at: i)) ifFalse: [^ false]].
	^ true

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___isTypeCheckingTest___: aTest [
	"``TYPE_CHECKING'', ``<module>.TYPE_CHECKING'' or an alias ending in it
	(``from typing import TYPE_CHECKING as _TYPE_CHECKING'') -- false at run
	time."

	| nm |
	nm := (aTest isKindOf: NameAst)
		ifTrue: [aTest id asString]
		ifFalse: [(aTest isKindOf: AttributeAst)
			ifTrue: [aTest attr asString]
			ifFalse: [^ false]].
	^ nm size >= 13
		and: [(nm copyFrom: nm size - 12 to: nm size) = 'TYPE_CHECKING']

]

{ #category : 'Grail-Annotations' }
ClassDefAst >> ___keepsExecutionRecord___ [
	"Does this class body record which of its annotations ran?"

	^ self ___scopeAnnotations___ anySatisfy: [:each | self ___recordsExecutionOf___: each]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___lastSourceByKeyIn___: sources tag: aTag classSide: classSideBool into: aDictionary [
	"Record in aDictionary, for each registration key the class-body method
	sources carry (the selector; ``class>>'' + it on the class side), the
	position { aTag. index } of the LAST source carrying it.  Called once per
	collection, in emission order, so a later collection's source of the same
	key wins -- the class side passes the @classmethod sources, then the
	@staticmethod ones, into one dictionary.  See
	___emitClassBodySource___:key:at:last:classSide:emitter:."

	sources doWithIndex: [:src :i |
		aDictionary
			at: (classSideBool ifTrue: ['class>>' , (src at: 1)] ifFalse: [src at: 1])
			put: { aTag. i }].
	^ aDictionary

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___literalChunks___: entries spelledBy: aBlock [
	"entries split, in order, into runs whose accessor literal stays inside
	___tableLiteralBudget___.  aBlock answers an entry's text as the
	accessor spells it, and the entry costs that text's length after the
	OUTER quoting ___compileMethod: applies (every quote doubled again), at
	four bytes a character.

	FOUR, WHATEVER THE ENTRY HOLDS.  GemStone stores a literal as wide as the
	TEXT it is compiled from, and the class-build text is as wide as anything
	in the class needs: one character above U+FFFF anywhere -- even one the
	source spells as an escape, ``\U0001F600'' -- makes every table four bytes
	a character, all-ASCII entries included.  The entry's own code points say
	nothing about that, and the class's other methods are not written yet.
	Measured on 6,000 trivial methods: they import when the module is ASCII,
	and fail on the limit with one such character added, raw or escaped.

	An entry too large for any budget still gets a run of its own: it is one
	method's text, which the class build compiles too."

	| chunks current currentChars budget |
	budget := self ___tableLiteralBudget___.
	chunks := OrderedCollection new.
	current := OrderedCollection new.
	currentChars := 0.
	entries do: [:each |
		| line chars |
		line := aBlock value: each.
		chars := line size + (line occurrencesOf: $').
		(current notEmpty and: [(currentChars + chars) * 4 > budget])
			ifTrue: [
				chunks add: current.
				current := OrderedCollection new.
				currentChars := 0].
		current add: each.
		currentChars := currentChars + chars].
	current notEmpty ifTrue: [chunks add: current].
	^ chunks

]

{ #category : 'Grail-accessing' }
ClassDefAst >> ___mangledName___ [
	"The name this class statement BINDS, as FunctionDefAst answers it for a
	def: private-name mangled inside another class's body.  The two statements
	bind a class-body name alike, so what compares one -- is this name bound
	again later, did an earlier statement bind it -- asks both the same way.

	The parser mangles every bare name it reads in a class body, so a NameAst
	there says _C__x and never the __x a def or class was written with.
	Comparing one with ``name'' is a comparison that cannot succeed for a
	private name."

	^ self ___manglePrivate___: name

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___mangleSlotName___: aName [
	"CPython private-name mangling for a __slots__ entry: a name with at
	least two leading underscores and at most one trailing underscore
	(``__x'', ``__x_'' — but NOT ``__x__'') becomes ``_<class>__x'', where
	<class> is this class's name with leading underscores stripped.  Names
	that don't qualify — and the case where the class name is entirely
	underscores — are returned unchanged.  Mirrors the transform CPython
	applies to BOTH the slot descriptor and ``self.__x'' access; Grail
	doesn't mangle access, so stdlib code uses the explicit mangled name
	and the slot must be created under that same name to match.

	THE ONE RULE, AbstractNode class >> ___mangle___:forClass:, which every
	other private name in the class goes through.  A copy of it here read the
	class's name as the parser spells it, so in a ``class _'' -- named
	``___unused___'' -- a slot ``__s'' was ``_unused_____s'' while
	``self.__s'' read ``__s'' (#3054)."

	^ (AbstractNode ___mangle___: aName forClass: name) asString

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___methodAliasKeywordSourceFor___: aliasName def: origDef [
	"The keyword form, ``_m:kw:'', of the method ___methodAliasSourceFor___:def:
	answers: what a call that names an argument sends, and where an override's
	entry points for its base's other argument counts lead
	(Behavior >> ___grailCoverInheritedSpellings___)."

	^ '_' , aliasName asString , ': ___pos kw: ___kw' , (String with: Character lf)
		, '	^ self _' , origDef name asString , ': ___pos kw: ___kw'

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___methodAliasSourceFor___: aliasName def: origDef [
	"Source of an instance method that aliases origDef: the same (non-varargs)
	selector arity, delegating to origDef's selector with the same arguments.
	``__lt__ = __eq__'' with ``def __eq__(self, other)'' yields
	``__lt__: ___1'' / ``^ self __eq__: ___1''."

	| stream arity emitSel |
	stream := AppendStream on: Unicode7 new.
	arity := origDef instanceMethodArity.
	emitSel := [:sel |
		stream nextPutAll: sel asString.
		arity >= 1 ifTrue: [
			stream nextPutAll: ': ___1'.
			2 to: arity do: [:i | stream nextPutAll: ' _: ___'; nextPutAll: i printString]]].
	emitSel value: aliasName.
	stream nextPut: Character lf.
	stream nextPutAll: '^ self '.
	emitSel value: origDef ___mangledName___.
	^ stream contents

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___methodAnnotationsTableEntriesFor___: annotated on: aMapStream [
	"The text table's entries for annotated (``key -> def''), each
	`` @env0:at: '<key>' put: <annotate block>;'', generated as
	emitMethodAnnotationsTableOn:className:moduleScope: says: the class namespace read
	first.

	All are written on aMapStream, a fresh PrettyWriteStream, so the position
	map their annotation nodes record is kept.  Each is answered as
	{ text. first map index. last map index. offset }: its text, the range of
	aMapStream's map its nodes recorded, and how many characters precede it in
	aMapStream.  ___emitTable___:entries:map:category:emitter: needs the last
	three to move that map to wherever the entry lands (#3134).  Each entry
	used to have a PrettyWriteStream of its own, whose map was dropped with it."

	| spans savedScope all |
	spans := OrderedCollection new.
	savedScope := CallAst methodAnnotationClassScope.
	CallAst methodAnnotationClassScope: self ___annotationScopeNames___.
	[annotated do: [:each | | start first |
		start := aMapStream position.
		first := aMapStream positionMapSize + 1.
		aMapStream nextPutAll: ' @env0:at: '''; nextPutAll: each key; nextPutAll: ''' put: '.
		each value emitAnnotateBlockOn: aMapStream.
		aMapStream nextPut: $;.
		spans add: { start. aMapStream position. first. aMapStream positionMapSize - 5 }]]
		ensure: [CallAst methodAnnotationClassScope: savedScope].
	"One copy of the stream for all the entries: ``contents'' copies the whole
	buffer, so asking it per entry would cost the square of the table's size."
	all := aMapStream contents.
	^ spans collect: [:span |
		{ all copyFrom: (span at: 1) + 1 to: (span at: 2). span at: 3. span at: 4. span at: 1 }]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___methodAnnotationsTableSourceFor___: annotated [
	"The whole text table for annotated as ONE accessor's source, what a failed
	IR build of the table compiles instead (MethodAnnotationsTable >>
	generateMethodSourceOn:), marked and mapped as
	___emitTable___:entries:map:category:emitter: marks and maps the accessor it
	compiles, for the same reason (#3134)."

	| src map segments |
	map := PrettyWriteStream on: Unicode7 new.
	src := WriteStream on: String new.
	src nextPutAll: '___methodAnnotationsTable___'; lf.
	self ___emitPythonPragmaOn___: src.
	src nextPutAll: '	^ ((KeyValueDictionary @env0:new)'.
	segments := self
		___writeTableEntries___: (self ___methodAnnotationsTableEntriesFor___: annotated on: map)
		on: src
		map: map.
	src nextPutAll: ' @env0:yourself)'.
	src nextPutAll: (map mapCommentSegments: segments).
	^ src contents

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___methodAttributeAssigns___ [
	"The class-body statements ``f.attr = value'' whose ``f'' is a plain
	(undecorated, non-overload) instance DEF defined EARLIER in the body -- an
	attribute of that function.  The source-order flush emits each at its own
	place (emitMethodAttributeAssign:on:).

	Only while ``f'' still NAMES that def.  A later statement that binds it
	again -- ``f = staticmethod(f)'', ``f = wrap(f)'', a ``for f in ...'' --
	leaves the class holding something else, and ``f.attr = value'' after it
	marks THAT, as any other runtime statement's store does.  Taken for the
	def's, it stored on the compiled method's UnboundMethod, which the class no
	longer holds, so the mark was lost (#2364)."

	| seen result |
	result := OrderedCollection new.
	body isNil ifTrue: [^ result].
	seen := IdentitySet new.
	body body do: [:st |
		(self ___classBodyNamesRebindBy___: st) do: [:nm | seen remove: nm ifAbsent: []].
		((st isKindOf: InstanceFunctionDefAst)
				and: [st applicableMethodDecorators isEmpty and: [st isOverloadStub not]])
			ifTrue: [seen add: st ___mangledName___ asSymbol].
		((st isKindOf: AssignAst)
				and: [st targets size = 1
				and: [(st targets first isKindOf: AttributeAst)
				and: [(st targets first value isKindOf: NameAst)
				and: [seen includes: st targets first value id asSymbol]]]])
			ifTrue: [result add: st]].
	^ result

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___methodTableDefs___ [
	"``key -> def'' for each def the per-method tables describe, in source order.
	The key is what the method's function handle looks itself up by
	(___codeTableKeyFor___:), so a property's getter, setter and deleter each
	have an entry; keyed by name they shared one, and C.p.fget reported the
	setter's annotations and parameters.

	The LAST def of a key is the method.  An annotated ``def m'' followed by a
	plain one has no annotations, and selecting the annotated defs first kept the
	replaced def's.  An overload stub is not the implementation."

	| last |
	last := Dictionary new.
	self ___allFunctionDefs___ do: [:def |
		def isOverloadStub ifFalse: [last at: (self ___codeTableKeyFor___: def) put: def]].
	^ (self ___allFunctionDefs___ select: [:def |
			(last at: (self ___codeTableKeyFor___: def) otherwise: nil) == def])
		collect: [:def | (self ___codeTableKeyFor___: def) -> def]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___moduleClassCellKey___ [
	"The key of this MODULE-SCOPE class's ``__class__'' cell, as a String:
	``___cell_<Name>@<module>@<offset>___''.  The class statement's, not the
	class name's: ``class B(B)'' makes two classes named B, one in the other's
	chain, and a name-keyed cell found through the receiver's chain would hand
	the first B's methods the second B -- the very by-name read the cell
	replaces (#2388).  The module and the offset of the statement in its
	source make it unique in a chain; both are what the store and every read
	compute from the same AST, a rebuild from source included.

	The ``___cell_<Name>'' prefix is the closure-cell spelling the readers'
	stack recovery parses (Object >> ___grailClassCellFromFrames___:, which
	stops the name at the first ``@'', a character no Python name has)."

	^ '___cell_' , name asString , '@' , self ___enclosingModuleName___ asString
		, '@' , (self beginPosition ifNil: [0]) printString , '___'

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___moduleNameValueAst___ [
	"The value of CPython's ``__module__ = __name__'' as an expression node,
	for a store that goes through a statement's own emit
	(___emitImplicitStoreElsewhere___:value:on:): the module's name as a
	literal, where ___emitModuleNameValueWith___: compiles one in, and a read
	of ``__name__'' where it reads that at run time."

	| read |
	(self ___readsModuleNameAtRunTime___ or: [self ___readsRebindableModuleName___])
		ifFalse: [^ ConstantAst new value: self ___enclosingModuleName___ asString; kind: nil; yourself].
	read := NameAst with: #'__name__'.
	read ctx: LoadAst basicNew.
	^ read

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___nestedClassNames___ [
	"The names this class body's own ``class'' statements bind, as Symbols --
	mangled for a private one, which is how a NameAst of the body asks."

	| values |
	values := self ___classBodyValueBindings___.
	^ IdentitySet withAll: ((body body select: [:stmt |
			(stmt isKindOf: ClassDefAst) and: [(values includes: stmt) not]])
		collect: [:c | c ___mangledName___ asSymbol])

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___nonlocalTargetIsAssignableHere___: aSymbol [
	"True when aSymbol is a plain assignable Smalltalk temp in the scope this
	classdef is being emitted into, so ``aSymbol := value'' compiles there.

	A ``nonlocal'' declaration only says the name is not local to the class
	body; it does not guarantee Grail HAS a temp for it.  ``__class__'' is the
	counter-example that matters -- CPython gives every method an implicit
	__class__ closure cell, so

	    class X:
	        nonlocal __class__
	        __class__ = 42

	is legal there and Grail has no such temp, making the emitted
	``__class__ := 42'' a CompileError 1001 that takes the whole enclosing
	method down (test_super's test_various___class___pathologies, which went
	from a plain assertion failure to a codegen-gap stub when the write was
	emitted unconditionally).

	Tested the same way the closure-cell writer is: render the name through
	NameAst at the emission point and require it to come back as the bare
	identifier.  Anything else -- Smalltalk ``self'', a ___classCell___ read, a
	module attribute load -- is not an assignable variable.  Failing the test
	the statement stays dropped, which is what it was before; the name is still
	excluded from the class attributes, so the CPython-visible
	``__class__ not in X.__dict__'' half keeps holding."

	^ CallAst ___freeVariableIsAssignableTemp___: aSymbol parent: self parent

]

{ #category : 'Grail-declaration checks' }
ClassDefAst >> ___noteNamesIn___: aScope [

	aScope bind: name.
	aScope visit: decorator_list.
	aScope visit: bases.
	aScope visit: keywords.
	(aScope classScope: name) visit: body

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___packedPropertyGetterSourceFor___: aDef [
	"Source of the plain getter ``x'' of a property whose getter compiles in
	the packed form (___isPackedPropertyGetter___:).  It passes no argument, so
	the def fills in its defaults, as CPython's call of fget(obj) does."

	^ aDef ___mangledName___ asString , (String with: Character lf)
		, '	^ self _' , (self ___redirectedAccessorNameFor___: aDef) , ': { } kw: nil'

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___printDecoratedPropertyStep___: aDef on: e siblingNames: siblingNames [
	"At aDef, one accessor of a DECORATED property (___decoratedPropertyNames___):
	store in the class holder the property so far with aDef's accessor in it
	-- the getter under the plain name, the setter and deleter under their
	private ones -- each its def's decorator chain over the method it compiled
	to (object class >> ___grailDecoratedPropertyStep___:kind:accessor:).

	At the def, because that is where CPython runs a def's decorators: in
	source order with every other def's, before the statements below it and
	before a nested class after it is built.  The property was built once,
	after the body, from all its accessors, so their decorators ran after
	every other method decorator of the body (#2330).  The object the class
	ends up holding is the same: ``property(fget, fset, fdel)'' over the
	decorated accessors, None for an absent one.

	A decorator that raises propagates out of the class statement, as in
	CPython.  It used to be applied inside ``on: AbstractException do:'',
	whose handler stored the property over the UNDECORATED accessors instead
	(issue #1369)."

	| className kind |
	className := self ___stVarName___.
	kind := aDef ___propertyAccessorKind___.
	e statement: [
		e send: #'___grailDecoratedPropertyStep___:kind:accessor:' env: 1
			to: [e var: className]
			with: {
				[e symbol: aDef ___mangledName___ asString].
				[e symbol: kind asString].
				[e paren: [
					aDef
						printPropertyAccessorOn: e
						className: className
						siblingNames: siblingNames
						baseName: (self ___redirectedAccessorNameFor___: aDef)]]}]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___propertyNamesForSlots___ [
	"The names this class body defines as @property
	getters, or as ``@x.setter'' / ``@x.deleter'' methods, as an
	OrderedCollection of Symbols (mangled as the methods are).  Excluded
	from slot inference, and handed to the runtime accessor installer so a
	property that shadows an ancestor's INFERRED slot gets its forwarders."

	| names |
	names := OrderedCollection new.
	self instanceMethodDefs do: [:def |
		def decoratorList isNil ifFalse: [
			def decoratorList do: [:deco |
				(((deco isKindOf: Symbol) and: [deco asString = 'property'])
					or: [(deco isKindOf: NameAst)
						and: [deco id asString = 'property']])
					ifTrue: [names add: def ___mangledName___ asSymbol].
				"Only an accessor of a property the class declares: one over an
				ASSIGNED property is an ordinary decorator, whose result the class
				holds (FunctionDefAst >> ___classBodyNamesAProperty___:)."
				(def isPropertyAccessorDecorator: deco)
					ifTrue: [names add: (deco value ___manglePrivate___: deco value id) asSymbol]]]].
	^ (IdentitySet withAll: names) asOrderedCollection

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___propertySetterStubSourceFor___: aDef [
	"Source of the public setter ``x:'' of a property whose ``@x.setter'' is
	aDef:

	    x: ___1
	        (___object___ ___grailClassAttrSetterDiverts___)
	            ifTrue: [^ (self ___pyAttrLoad___: #'x') value: { ___1 } value: nil].
	        ^ self ___propSetter_x: ___1

	The selector has two senders.  A STORE, ``obj.x = v'', arrives marked
	(object class >> ___grailPerformClassAttrSetter___:on:with:) and runs the
	def.  A CALL, ``obj.x(v)'' compiled to a direct send, is not marked, and means
	what it does in Python: read the property, then call what it answers.  When
	the def itself was ``x:'', the call ran it, so ``self.obj(''runTest'')''
	replaced the object it should have called.  The def's own selector takes no
	guard, because what runs it by name -- ``C.x.fset(obj, v)'' -- is never a
	call of the property's value.

	A def that does not take exactly one plain argument is reached through its
	packed form, which fills in a default or refuses the count."

	| lf property |
	lf := Character lf asString.
	property := aDef ___mangledName___ asString.
	^ property , ': ___1' , lf ,
		'	(___object___ @env0:___grailClassAttrSetterDiverts___) ifTrue: [^ (self @env1:___pyAttrLoad___: #''' , property , ''') @env1:value: { ___1 } value: nil].' , lf ,
		((aDef compilesAsVarargs not and: [aDef instanceMethodParameterNames size = 1])
			ifTrue: ['	^ self ' , (self ___redirectedAccessorNameFor___: aDef) , ': ___1']
			ifFalse: ['	^ self _' , (self ___redirectedAccessorNameFor___: aDef) , ': { ___1 } kw: nil'])

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___readsBodyName___: aSymbol in: aValue [
	"Does aValue, part of a class-body statement, mention the bare name aSymbol
	other than to bind it, or a function that could read it out of the body's
	namespace?  The walk over each node's instance variables is FunctionDefAst >>
	___node:readsName:'s.  ``b += 1'' reads what it binds, and ``del b'' needs it
	bound."

	(aValue isNil or: [aValue isString]) ifTrue: [^ false].
	(aValue isKindOf: NameAst) ifTrue: [ | id |
		id := aValue id asSymbol.
		^ (id == aSymbol and: [(aValue ctx isKindOf: StoreAst) not])
			or: [#( #'locals' #'vars' #'globals' #'dir' #'eval' #'exec' ) includesIdentical: id]].
	((aValue isKindOf: AugAssignAst)
		and: [(aValue target isKindOf: NameAst)
		and: [aValue target id asSymbol == aSymbol]]) ifTrue: [^ true].
	(aValue isKindOf: AbstractNode) ifTrue: [
		aValue class allInstVarNames doWithIndex: [:nameSym :i |
			nameSym == #'parent' ifFalse: [
				(self ___readsBodyName___: aSymbol in: (aValue instVarAt: i)) ifTrue: [^ true]]].
		^ false].
	(aValue isKindOf: Collection) ifTrue: [
		^ aValue anySatisfy: [:each | self ___readsBodyName___: aSymbol in: each]].
	^ false

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___readsModuleNameAtRunTime___ [
	"True when ``__module__'' must be read from ``__name__'' as the class
	statement runs rather than compiled in: a DOIT (exec, eval, the REPL, an
	embedder's evaluateSource:usingModuleScope:).  A module's class statement
	keeps the compile-time literal -- the hot path, and already right
	(GemTalk/Grail#1170).

	Asked of the doit SCOPE, not of the ModuleAst's name.  The parser names
	every module '__main__' until loadModuleFromPath: stamps the real one, so
	a doit's ModuleAst is never unnamed and the name cannot tell the two
	apart.  The scope can: it is set only around a doit's compile."

	^ ModuleAst compilingDoitScope notNil

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___readsRebindableModuleName___ [
	"True when this module-level class's ``__module__'' must be read from the
	module's ``__name__'' as the class statement runs, because the module
	rebinds that name (ModuleAst >> ___rebindsName___): _pydecimal's classes
	are decimal.Decimal, not _pydecimal.Decimal, which statistics' doctests
	print.  Module level only, where the emit runs in the module's initialize
	and ``self'' is the module; a nested class keeps the literal."

	self isModuleLevelClassDef ifFalse: [^ false].
	^ parent parent ___rebindsName___

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___recordsDefiningModule___ [
	"Do this class's methods read their module's names on the module instance
	its statement runs in (CallAst class >> readsDefiningModule, #2586)?  When
	the statement stands in a def of a module: a function-local class.  Not in
	exec'd source, whose names come from its globals."

	^ CallAst moduleClassBeingCompiled notNil
		and: [ModuleAst compilingDoitScope isNil
		and: [self ___isFunctionLocal___]]

]

{ #category : 'Grail-Annotations' }
ClassDefAst >> ___recordsExecutionOf___: anAnnotation [
	"An annotation inside one of the body's if, for, while, try, with or match
	statements, which CPython calls conditional (Python/symtable.c:2798-2806).
	One at the top of the body has always run by the time anything can read
	the class's annotations, since a class whose body raised does not exist.
	Not under ``from __future__ import annotations'', which gives the class an
	eager dict instead of an annotate function."

	^ CallAst futureAnnotations not
		and: [(body body includesIdentical: anAnnotation) not]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___redirectedAccessorNameFor___: aDef [
	"The private selector base a property accessor that must not claim the
	plain name compiles under: ``___propDeleter_x'' for a deleter (which
	object >> ___pyAttrDelete___ looks for), ``___propSetter_x'' for a setter,
	``___propGetter_x'' for a decorated property's getter
	(___isRedirectedAccessor___:)."

	^ (aDef isDeleterDecorated
		ifTrue: ['___propDeleter_']
		ifFalse: [aDef isSetterDecorated
			ifTrue: ['___propSetter_']
			ifFalse: ['___propGetter_']])
		, aDef ___mangledName___ asString

]

{ #category : 'Grail-Annotations' }
ClassDefAst >> ___scopeAnnotations___ [
	"Every annotated name of this class, in source order: at the top of the
	body and inside its if, for, while, try, with and match statements, but not
	in a def or class, which have annotations of their own."

	| annotations |
	annotations := OrderedCollection new.
	body ___addScopeAnnotationsTo___: annotations.
	^ annotations

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___standingNestedClassNames___ [
	"The nested class names the body never deletes, which a read can take
	straight from the class.  A deleted one is a CONDITIONAL name
	(___classBodyConditionalNames___)."

	| deleted |
	deleted := self ___classBodyDeletedNames___.
	^ self ___nestedClassNames___ reject: [:n | deleted includes: n]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___startsAnAccessorChain___: aDef [
	"Is aDef the getter of a property this class compiles from an inherited one:
	``@Base.p.getter def p(self)'', with a ``@p.setter'' or ``@p.deleter'' after
	it?  The compiled methods are then the property.  With nothing after it, the
	getter's decorator is applied, and the class holds the property it answers."

	| stmts idx |
	(aDef ___declaresPropertyBinding___
		and: [aDef ___propertyAccessorKind___ isNil]) ifFalse: [^ false].
	stmts := body body.
	idx := stmts indexOf: aDef.
	idx = 0 ifTrue: [^ false].
	^ (stmts copyFrom: idx + 1 to: stmts size) anySatisfy: [:each |
		(each isKindOf: FunctionDefAst)
			and: [each ___mangledName___ asSymbol == aDef ___mangledName___ asSymbol
			and: [#(#setter #deleter) includes: each ___propertyAccessorKind___]]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___staticAttributeNames___ [
	"CPython 3.13's __static_attributes__, as sorted Strings: every X in a
	``self.X'' STORE -- assignment, augmented, annotated, a tuple element, a
	for or with target -- in any function of the class body, nested functions
	and lambdas included.  Purely syntactic, as CPython's compiler makes it:
	the receiver must be spelled ``self'' whatever the first parameter is
	called, ``del self.X'' does not count, names are not mangled, and a nested
	CLASS's functions count for that class instead.

	Not ___inferredSlotNames___'s walk, which answers a different question (what
	storage do the instances need?) and so stops at nested defs, takes Del, and
	drops dunders and properties."

	| names |
	names := Set new.
	self ___collectStaticAttributes___: body body inFunction: false into: names.
	^ names asSortedCollection asArray

]

{ #category : 'Grail-other' }
ClassDefAst >> ___stBindName___ [
	"The Smalltalk IDENTIFIER of the BINDING this class statement assigns when
	the class is complete: the enclosing def's temp, spelled as FunctionDefAst
	declared it -- PRIVATE-MANGLED (``class __P'' in a method of ``Host'' is
	the local ``_Host__P'') and under the reserved-name transport (``super''
	-> ``___super___'').

	The mangled spelling is what the def declares and every read of the name
	emits, so the class statement assigning the bare ``__P'' named an undefined
	symbol and the whole method failed to compile (a codegen-gap stub on the
	text arm).  Asked only outside the class's own emit, where
	classBeingCompiled names the ENCLOSING class, which is what mangles.

	A class of a DOIT's own scope built through IR (plan P5.4) binds a temp of
	its helper, which answers it to the doit, and the doit binds its name
	(___emitIRDoitClassStatementOn___:).  That temp is not spelled like the
	name, which the body reads as the doit's: ``C = 1; class C: x = C''."

	(ModuleAst ___irBuildingDoit___ and: [self ___isDoitScopeClassDef___])
		ifTrue: [^ '___irDoitClass___'].
	^ self ___buildsIntoBlockTemp___
		ifTrue: [NameAst ___transportIdentifierFor___: (self ___manglePrivate___: name) asSymbol]
		ifFalse: [self ___stVarName___]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___storePositionOf___: aName in: storePositions seen: storesSeen [
	"The body position of the NEXT store of aName, counting the calls made
	so far in storesSeen, or nil when the scan recorded none (an injected
	``__doc__'').  Past the last recorded store it keeps answering the last
	one, so a pair the scan did not see can only be emitted late, never
	early."

	| positions n |
	positions := storePositions at: aName ifAbsent: [^ nil].
	n := (storesSeen at: aName ifAbsent: [0]) + 1.
	storesSeen at: aName put: n.
	^ positions at: (n min: positions size)

]

{ #category : 'Grail-code generation' }
ClassDefAst >> ___storesDefaultsFor___: aStmt [
	"Does this class-body statement get per-class default stores: a def with a
	positional or keyword-only default that is not an overload stub?  A
	staticmethod included (#1575).  The selection
	emitMethodDefaultStoresOn:className:except: and the key table both make;
	FunctionDefAst >> ___defaultOwnerClassName___ is the read side.

	Not a def the body binds as a VALUE (___classBodyValueBindings___): one a
	later ``del'' takes back, a dunder or sunder def of a body that can unbind
	names dynamically, a declared name's.  Its closure evaluates its defaults
	where the def stands and keeps them, so a per-class store for it was a
	second evaluation nothing read -- a default with a side effect ran twice
	(#3187).  It is no method either, so no method reads the key table's
	entry for it."

	^ (aStmt isKindOf: FunctionDefAst)
		and: [aStmt isOverloadStub not
		and: [(aStmt ___defaultedPositionalParams___ notEmpty
			or: [aStmt ___defaultedKeywordOnlyParams___ notEmpty])
		and: [(self ___classBodyValueBindings___ includes: aStmt) not]]]

]

{ #category : 'Grail-other' }
ClassDefAst >> ___stVarName___ [
	"The Smalltalk IDENTIFIER that holds this class while its own body is
	being built -- the assignment target of ``<var> := (...) ___subclass___:''
	and the receiver of every ___compileMethod: that follows.

	It is NOT always the Python name.  Six names are Smalltalk
	pseudo-variables (``self'', ``super'', ``thisContext'', ``nil'', ``true'',
	``false'') and cannot be assigned, so a Python class called one of them
	has to travel under ``_<name>''.  FunctionDefAst already declares a
	reserved-named function local that way and NameAst already reads it that
	way; this emit did not, so ``class super:'' inside a def produced a method
	whose temps said ``_super'' and whose body said ``super := ...''.  That is
	not a runtime bug -- the METHOD FAILS TO COMPILE (``expected an assignable
	variable''), and the whole enclosing function is replaced by a codegen-gap
	stub (test_super's test_shadowed_local).

	Applied at EVERY variable site, including the two places that declare
	their own block temp (a module-scope class and a class nested in a class
	body).  A block temp named ``super'' is in fact legal -- which is exactly
	why the module-scope form of this fixture has always worked and hid the
	bug -- but having one identifier for all three shapes is what keeps the
	declaration and the uses from drifting apart again.

	Deliberately NOT applied where ``name'' is the PYTHON name: the
	___asSmalltalkClassName___ argument, the canonical-class probe key, the
	attribute symbol a class is stored under, and printOn:.

	For a class bound to a LOCAL of the enclosing def it is not the binding
	at all but a block temp of its own (___buildsIntoBlockTemp___), so the
	name is bound only once the class is complete."

	self ___buildsIntoBlockTemp___ ifTrue: [
		^ '___classBuild_' , name asString , '___'].
	^ NameAst ___transportIdentifierFor___: name asSymbol

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___tableLiteralBudget___ [
	"Bytes one per-method table accessor's literal may occupy in the
	class-build text (___emitTable___:...).  A fifth of GemStone's 5M-byte
	limit: ___literalChunks___:spelledBy: counts the outer quote doubling and
	the widest storage, but not every byte a literal costs, and the margin is
	cheap -- a chunk is one more method on the metaclass.

	A session may lower it (``___grailClassTableLiteralBudget___'' in
	SessionTemps) so a test can split a SMALL class and check the split loses
	nothing -- proving that on a class big enough to need it would cost a
	1.3M-character fixture."

	^ SessionTemps current at: #'___grailClassTableLiteralBudget___' otherwise: 1000000

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> ___unhashableByClassBody___ [
	"True when CPython would give this class NO hash, which it decides at class
	creation (type_new clears tp_hash) rather than at hash time.

	Two cases, and CPython treats them identically:

	  * EXPLICIT -- the body assigns ``__hash__ = None''.  This is how a class
	    opts out, and how CPython's own list/dict/set do it.
	  * IMPLICIT -- the body supplies __eq__ and no __hash__ at all.  Redefining
	    equality without redefining hash would leave an inherited hash that no
	    longer agrees with it, so CPython refuses to guess and makes the class
	    unhashable.  This is the case that surprises people, and it is the one
	    Grail was silently getting wrong: such a class kept object's IDENTITY
	    hash, so two equal instances hashed differently and a dict happily held
	    both.

	Either way an explicit __hash__ -- def or a non-None assignment -- wins and
	nothing is emitted, so a class that defines both keeps its own hash.

	Applies only to classes compiled from a Python class BODY.  Grail's
	hand-written Smalltalk classes are not affected: BaseException, for one,
	defines __eq__ and must stay hashable (CPython exceptions are)."

	| hashAttr namesAssigned |
	(self ___classBodyDefinesOrBindsDef___: #'__hash__') ifTrue: [^ false].
	"``__hash__ = some_sibling_method'' is a real hash function.  It does NOT
	appear in classBodyAttributes -- that deliberately excludes sibling-method
	aliases, which are compiled as delegating METHODS instead -- so without this
	check the implicit rule below fired and the emitted raising __hash__
	overwrote the alias."
	((self ___classBodyMethodAliases___
		detect: [:a | a key == #'__hash__']
		ifNone: [nil]) notNil) ifTrue: [^ false].
	namesAssigned := self classBodyAttributes.
	hashAttr := namesAssigned
		detect: [:p | p key == #'__hash__']
		ifNone: [nil].
	hashAttr notNil ifTrue: [
		"``__hash__ = None'' opts out; ``__hash__ = anything_else'' is a real
		hash function and must not be overwritten."
		^ (hashAttr value isKindOf: ConstantAst) and: [hashAttr value value isNil]].
	"A __hash__ bound under a class-body ``if'' is decided when the body RUNS,
	so the implicit rule must not pre-empt it.  SQLAlchemy's ColumnOperators
	keeps its hash with ``if TYPE_CHECKING: def __hash__ ... else: __hash__ =
	Operators.__hash__'' beside its __eq__; read as no __hash__ at all, every
	column element -- the Null singleton first, at import -- was unhashable."
	self ___classBodyBindsHashConditionally___ ifTrue: [^ false].
	"No __hash__ in the body at all -- unhashable iff __eq__ is there, whether
	as a def or as an assignment (CPython only asks whether the name is in the
	class namespace)."
	(self ___classBodyDefinesOrBindsDef___: #'__eq__') ifTrue: [^ true].
	^ (namesAssigned detect: [:p | p key == #'__eq__'] ifNone: [nil]) notNil

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> ___writeTableEntries___: entries on: aWriteStream map: aMapStreamOrNil [
	"Write entries, a table accessor's, on aWriteStream, which holds that
	accessor's source so far.  Answer the segments of aMapStreamOrNil's position
	map they carry, for PrettyWriteStream >> mapCommentSegments:, or none when
	the entries are plain text (aMapStreamOrNil nil).

	A map entry counts characters from the start of the stream that recorded it,
	so each segment is shifted by where its entry lands in the accessor less where
	it began in aMapStreamOrNil: both are the characters written before it."

	| segments |
	segments := OrderedCollection new.
	entries do: [:each |
		aMapStreamOrNil isNil
			ifTrue: [aWriteStream nextPutAll: each]
			ifFalse: [
				segments add: { each at: 2. each at: 3. aWriteStream position - (each at: 4) }.
				aWriteStream nextPutAll: (each at: 1)]].
	^ segments

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> annotatedFieldNames [
	"Ordered names of every annotated assignment in the class body —
	bare ``x: int'' AND ``x: int = default'' alike.  ClassDefAst's
	``___bareAnnotatedFields___'' captures only the bare ones (annotated-with-value lines
	route to class-attribute storage), so this is what
	dataclasses._collect_fields and typing.NamedTuple need to recover the
	full field layout and each field's default.  Plain (un-annotated)
	assignments such as ``x = 1'' are excluded — they are not fields.

	Order matters and is the reason this exists at all: ``__annotations__''
	carries the same NAMES but as a KeyValueDictionary, whose iteration is
	hash order, so it cannot answer ``which field is first''."

	| names |
	names := OrderedCollection new.
	body body do: [:stmt |
		((stmt isKindOf: AnnAssignAst) and: [stmt ___isSimpleAnnotation___])
			ifTrue: [names add: stmt target id asString]].
	^ names

]

{ #category : 'Grail-other' }
ClassDefAst >> astNode [

	^self

]

{ #category : 'Grail-other' }
ClassDefAst >> bases [

	^bases

]

{ #category : 'Grail-other' }
ClassDefAst >> bases: newValue [
	bases := newValue

]

{ #category : 'Grail-accessing' }
ClassDefAst >> body [

	^ body

]

{ #category : 'Grail-other' }
ClassDefAst >> body: newValue [
	body := newValue

]

{ #category : 'Grail-other' }
ClassDefAst >> call: aSymbol withArguments: anArray keywords: aSymbolDictionary scope: aScope [

	| function |
	function := self get: aSymbol.
	^function
		callFromClass: self
		arguments: anArray
		keywords: aSymbolDictionary
		scope: aScope

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> classAnnotationPairs [
	"Ordered ``name -> annotation-SOURCE-STRING'' associations for every
	annotated class-body assignment (bare ``x: int'' AND ``x: int =
	default''), in declaration order.  Drives ``Cls.__annotations__''.
	Annotations are stored as PEP 563 source strings and NEVER evaluated
	(see FunctionDefAst >> emitAnnotationsDictOn:) — the recursive
	``___annotationSourceString___'' unparser builds them at codegen."

	| pairs |
	pairs := OrderedCollection new.
	body body do: [:stmt |
		((stmt isKindOf: AnnAssignAst) and: [stmt ___isSimpleAnnotation___])
			ifTrue: [pairs add:
				(NameAst ___writtenSpellingOf___: stmt target id) -> stmt annotation ___annotationSourceString___]].
	^ pairs

]

{ #category : 'Grail-other' }
ClassDefAst >> classAst [

	^self

]

{ #category : 'Grail-code generation' }
ClassDefAst >> classBodyAttributes [
	"Every class attribute the body declares, as an OrderedCollection of
	(Symbol -> ExpressionAst) associations in source order.  Used by codegen
	to materialize them (e.g. ``class Color: RED = 1``) as Smalltalk
	classInstVars + class-side accessor/setter pairs on the new class.

	The pairs come from the statements themselves, via
	classBodyAttributePairs -- see StatementAst for the protocol.  A chained
	``A = B = expr'' yields one entry per target, all pointing at the SAME
	value AST (emitted once below, the rest aliased); attribute and
	subscript targets declare nothing on the class and yield no entry."

	| pairs aliasNames nonlocals globals |
	"Sibling-method aliases (``__lt__ = __eq__'') are compiled as real
	delegating methods (see ___classBodyMethodAliases___), NOT materialized
	as class attributes -- exclude their names here."
	aliasNames := (self ___classBodyMethodAliases___ collect: [:a | a key]) asIdentitySet.
	"...and so is a SELF-alias of a def, ``plain = plain''.  That one is not in
	the collection above -- it must not become a delegating method, which would
	be ``plain ^ self plain'', an infinite recursion -- so it fell through to
	here and was materialized as a class ATTRIBUTE holding a receiver-less
	BoundMethod.  That attribute SHADOWS the compiled method, and calling it
	through an instance popped a receiver off an empty argument array:
	``NotAliases().plain()'' died with an OffsetError, an UNCATCHABLE Smalltalk
	error rather than a Python one.

	CPython makes the statement a pure no-op -- it reads the name the def just
	bound and binds it right back -- so declaring nothing is not an
	approximation, it is the whole meaning."
	aliasNames addAll: self ___classBodyDefSelfAliasNames___.
	"A name the body declared ``nonlocal'' names the ENCLOSING function's
	binding, so an assignment to it is not a class attribute at all -- CPython
	keeps it out of the class __dict__, which test_scope's testNonLocalClass
	asserts directly.  Grail bound it as an attribute AND left the enclosing
	variable untouched, so the statement was wrong in both directions; the
	write itself is emitted by emitClassBodyNonlocalWritesOn:."
	nonlocals := (body notNil and: [body nonlocalNames notNil])
		ifTrue: [body nonlocalNames]
		ifFalse: [#()].
	"A name the body declared ``global'' is the same story one scope further
	out: it names the MODULE binding, so an assignment to it is not a class
	attribute either.  ``class Global: global x; x = 13'' leaves Global with no
	``x'' at all -- test_scope's testScopeOfGlobalStmt reads it back through a
	method, which sees the module value.  Grail bound a class attribute AND
	left the module binding untouched, wrong in both directions.  The write
	itself is emitted by the global-write flush in printSmalltalkRuntimeOn:,
	interleaved with these attributes in SOURCE ORDER."
	globals := (body notNil and: [body globalNames notNil])
		ifTrue: [body globalNames]
		ifFalse: [#()].
	pairs := OrderedCollection new.
	"Each binding form says which attributes it yields; this method only
	applies the rule ClassDefAst owns -- drop the sibling-method aliases,
	which is cross-statement knowledge no single statement has.  A new
	binding form joins in by implementing classBodyAttributePairs; nothing
	here has to learn about it.  (``import x'' in a class body is exactly
	such a form: CPython binds x in the class NAMESPACE, so it becomes a
	class attribute like any assignment -- werkzeug's EnvironBuilder does
	that, then ``del json''.)"
	body body do: [:stmt |
		(self ___classBodyAttributePairsOf___: stmt) do: [:pair |
			((aliasNames includes: pair key)
				or: [(nonlocals includes: pair key asSymbol)
				or: [globals includes: pair key asSymbol]])
					ifFalse: [pairs add: pair]]].
	^ pairs

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> classMethodDefs [
	"Return all ClassFunctionDefAst nodes from the class body.
	These are ``@classmethod``-decorated functions that the parser
	re-classed at parse time (see PythonParser >>
	parseFunctionDefWithDecorators:).  ``@overload''-decorated stubs
	skipped — see instanceMethodDefs."

	^ self ___compiledDefsOfKind___: ClassFunctionDefAst

]

{ #category : 'Grail-other' }
ClassDefAst >> decorator_list [
	^decorator_list

]

{ #category : 'Grail-other' }
ClassDefAst >> decorator_list: newValue [
	decorator_list := newValue

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> decoratorRefersToDataclass: deco [
	"Recurse through a CallAst (``@dataclass(frozen=True)'') to its
	function, and recognise both the bare name and the attribute form."

	(deco isKindOf: NameAst) ifTrue: [^ deco id asString = 'dataclass'].
	(deco isKindOf: AttributeAst) ifTrue: [^ deco attr asString = 'dataclass'].
	(deco isKindOf: CallAst) ifTrue: [^ self decoratorRefersToDataclass: deco function].
	^ false

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> definesOwnNew [
	"True when the class body defines its own ``__new__''.  When it does, a
	built-in-collection subclass's inherited __init__ is lenient about the
	extra constructor args (CPython: __new__ consumed them) -- see
	___pyBuiltinSubclassInit___ (test_list test_keywords_in_subclass's
	subclass_with_new)."

	^ (self instanceMethodDefs
		detect: [:def | def name asSymbol == #'__new__'] ifNone: [nil]) notNil

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitClassAnnotationsDictOn: aStream [
	"Emit the ``{ name -> annotation-source-string, ... }'' dict expression
	for this class's class-body annotations — same shape as
	FunctionDefAst >> emitAnnotationsDictOn:."

	aStream nextPutAll: '((KeyValueDictionary @env0:new)'.
	self classAnnotationPairs do: [:assoc |
		aStream nextPutAll: ' @env0:at: '''; nextPutAll: assoc key; nextPutAll: ''' put: '.
		self printQuotedString: assoc value on: aStream.
		aStream nextPut: $;].
	aStream nextPutAll: ' @env0:yourself)'

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> emitClassBodyIf: ifStmt on: e [
	"Emit a class-body ``if'' as a runtime conditional over per-class
	dynamic-attr stores (see the call site in the attr-init section)."

	e statement: [
		e
			ifTrue: [e paren: [e send: #'___isTruthy___' env: nil to: [e parenthesizedNode: ifStmt test]]]
			do: [
				e newline.
				self emitClassBodyIfBranch: ifStmt body on: e]
			ifFalse: [
				e newline.
				self emitClassBodyIfBranch: ifStmt orelse on: e]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> emitClassBodyIfBranch: aSuite on: e [
	"One branch of a class-body ``if'': simple NAME = value assignments and
	``def''s become class-attribute stores on the class temp; nested ifs
	recurse; loops, try, with and non-name assignment targets are emitted
	verbatim under the class-body runtime class.

	The stores go through ___classBodyDefinitionalStore___, which picks
	between the accessor pair and the ___dynInstVars___ holder at runtime -- a
	conditional binding cannot know at emit time which home the name has.
	NOT ___pyAttrStore___, which would dispatch the same way but divert to
	the session overlay for a canonically-registered class; see the
	nested-class emit in printSmalltalkRuntimeOn: for why that is not
	cosmetic.  ___pyAttrStore___ is what these used to be, and the
	consequence was that a class-body ``if'' binding survived the first
	import of a module and vanished from every later one."

	(aSuite isNil or: [aSuite body isNil]) ifTrue: [^ self].
	aSuite body do: [:stmt |
		(stmt isKindOf: IfAst) ifTrue: [
			self emitClassBodyIf: stmt on: e].
		"A try/for/while/with INSIDE an if branch: same verbatim emit the
		top-level ones get, so ``if flag: try: x = 1'' binds x like every
		other class-body path rather than silently dropping the statement."
		(self ___isClassBodyRuntimeStatement___: stmt) ifTrue: [
			| savedRuntimeClass |
			savedRuntimeClass := CallAst classBodyRuntimeClass.
			CallAst classBodyRuntimeClass: self ___stVarName___.
			[e statementNode: stmt]
				ensure: [CallAst classBodyRuntimeClass: savedRuntimeClass].
			e newline].
		(stmt isKindOf: FunctionDefAst) ifTrue: [
			self emitClassBodyIfDef: stmt on: e].
		"A nested CLASS in a branch: the top-level nested-class emit (see the
		attr-init section), stored through the definitional store like every
		other branch binding.  It was dropped, so the class was never bound at
		all -- SQLAlchemy's SelectState defines ``default_select_compile_options''
		in the else of an ``if TYPE_CHECKING:'', and selectable.py read it a few
		hundred lines later, at import."
		(stmt isKindOf: ClassDefAst) ifTrue: [
			e openValueBlockLine: {stmt ___stVarName___}.
			e statementNode: stmt.
			e newline.
			self ___emitDefinitionalStore___: (stmt ___manglePrivate___: stmt name) asString
				with: [e var: stmt ___stVarName___] on: e.
			e closeValueBlockLine].
		((stmt isKindOf: AssignAst)
			and: [stmt targets allSatisfy: [:t | t isKindOf: NameAst]]) ifTrue: [
			stmt targets do: [:t |
				self ___emitDefinitionalStore___: t id asString
					with: [e parenthesizedNode: stmt value] on: e]].
		"An assignment whose target is NOT a plain name -- ``p, q = 5, 6'',
		``obj.attr = v'', ``d[k] = v'' -- was DROPPED here, silently: no error,
		and the binding simply never happened, so a later statement in the same
		branch raised NameError naming a variable the reader can see being
		assigned two lines up.  Emitted verbatim under the class-body runtime
		class, exactly as a for / while / try / with in the same branch is, so
		it reaches AssignAst's own unpacking emit and each name is stored where
		NameAst reads it from.  Nearly all of them are runtime statements,
		emitted above -- the plain unpack of names too, since #2365; what is
		left here is one whose target the body declared ``nonlocal''."
		((stmt isKindOf: AssignAst)
			and: [(stmt targets allSatisfy: [:t | t isKindOf: NameAst]) not
			and: [(self ___isClassBodyRuntimeStatement___: stmt) not]]) ifTrue: [
			| savedRuntimeClass |
			savedRuntimeClass := CallAst classBodyRuntimeClass.
			CallAst classBodyRuntimeClass: self ___stVarName___.
			[e statementNode: stmt]
				ensure: [CallAst classBodyRuntimeClass: savedRuntimeClass].
			e newline].
		"A ``del'' or an ``import'' in a branch: dropped the same way, so ``if
		flag: import os'' left no C.os and ``if flag: del x'' left C.x in place
		(#1696).  The top-level forms have emits of their own, which is why
		they are not in ___isClassBodyRuntimeStatement___:; in a branch they
		take the verbatim emit everything else there does."
		(((stmt isKindOf: DeleteAst) or: [stmt isKindOf: ImportAst])
			or: [stmt isKindOf: ImportFromAst]) ifTrue: [
			| savedRuntimeClass |
			savedRuntimeClass := CallAst classBodyRuntimeClass.
			CallAst classBodyRuntimeClass: self ___stVarName___.
			[e statementNode: stmt]
				ensure: [CallAst classBodyRuntimeClass: savedRuntimeClass].
			e newline].
		"An annotated name in a branch also records that it ran, bare or not: the
		class's annotate function lists it only if it did."
		(stmt isKindOf: AnnAssignAst) ifTrue: [
			((stmt target isKindOf: NameAst) and: [stmt value notNil]) ifTrue: [
				self ___emitDefinitionalStore___: stmt target id asString
					with: [e parenthesizedNode: stmt value] on: e].
			stmt ___emitExecutionRecordWith___: e.
			e newline]]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> emitClassBodyIfDef: aDef on: e [
	"A ``def'' inside a class-body ``if'' branch.  It cannot be compiled as
	a Smalltalk METHOD the way an unconditional class-body def is: whether
	it exists at all is a runtime fact, and both branches of the same if
	would otherwise install the same selector with the last emit winning.

	So emit it as a VALUE -- the nested-def block form -- into a bracketed
	scope whose block temp gives FunctionDefAst >> printSmalltalkOn: the
	``<name> := ...'' target it expects (and gives its decorator chain the
	same target to rebind), then store the result as a class attribute.  A
	plain function stored there binds the receiver on an instance read and
	comes back raw on a class read, which is exactly what CPython does with
	a function in a class namespace.

	@staticmethod / @classmethod reach here re-classed by the parser rather
	than carrying a runtime decorator.  The def's decorator chain applies
	them at their own place, as CPython does (#2987), so the store wraps only
	for an IMPLICIT descriptor -- __new__ as a PyStaticMethod, which
	suppresses the receiver bind, __init_subclass__ and __class_getitem__ as
	PyClassMethods, which redirect it to the owner: FunctionDefAst >>
	___classBodyValueStoreWrapper___."

	| fname wrapper savedValueDefNode |
	"A def of a name the body declared ``global'' or ``nonlocal'' binds that
	name where the declaration sends it, in a branch as at the top of the body
	(___emitClassBodyDeclaredDef___:on:): not the class."
	(aDef name notNil and: [self ___classBodyDeclaresElsewhere___: aDef name asSymbol])
		ifTrue: [^ self ___emitClassBodyDeclaredDef___: aDef on: e].
	"The name the def BINDS: a private ``def __helper'' binds _K__helper, and
	its own emit assigns that -- so a temp and a store under the written name
	left _K__helper undeclared (CompileError 1001, sortedcontainers'
	SortedDict).  printSmalltalkClassBodyRuntimeDefOn: already did this."
	fname := aDef ___mangledName___ asString.
	wrapper := aDef ___classBodyValueStoreWrapper___.
	e openValueBlockLine: {fname}.
	savedValueDefNode := CallAst classBodyValueDefNode.
	CallAst classBodyValueDefNode: aDef.
	[e statementNode: aDef]
		ensure: [CallAst classBodyValueDefNode: savedValueDefNode].
	e newline.
	e statementWithoutNewline: [
		e send: #'___classBodyDefinitionalStore___:put:' env: 1 to: [e var: self ___stVarName___] with: {
			[e symbol: fname].
			[wrapper
				ifNil: [e var: fname]
				ifNotNil: [e paren: [
					e send: #'value:value:' env: nil to: [e var: wrapper]
						with: {[e braceArray: {[e var: fname]}]. [e nilLiteral]}]]]}].
	e closeValueBlockLine

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitCompileMethodOn: classVarName source: sourceString category: categoryString env: envId classSide: classSideBool emitter: e [
	"Emit a `<class> [class] ___compileMethod: '...' category: '...'.`
	statement that calls the Class >> ___compileMethod:category:
	helper.  The helper compiles env-1, uses the Grail symbol list,
	and wraps in a CompileWarning handler that resumes — the same
	machinery the module-body compile uses (an upstream-shaped class
	body that shadows a method argument would otherwise abort the
	whole module load).  ``envId'' is currently unused — the helper
	hardcodes env-1, which matches every emit site here today; if a
	non-env-1 compile target ever appears, lift the env into the
	helper's signature."

	| args |
	importlib ___irCensusOn___ ifTrue: [
		| m |
		m := importlib ___irCensusModuleName___.
		importlib ___irCensusNote___: ('in:' , categoryString) asSymbol
			module: m def: name asString count: 1.
		importlib ___irCensusNote___: #'lit:text'
			module: m def: name asString count: sourceString size].
	args := OrderedCollection new.
	args add: [e string: sourceString]; add: [e string: categoryString].
	"Inside a DOIT, hand the helper the doit's own scope.  These methods
	compile at RUNTIME against the user profile's symbol list, which an
	exec's SymbolDictionary is not on, so without this a method could not
	read a name from the source it was written in -- ``exec('x = 12; class
	C: ...')'' left every method that mentions x uncompilable, and the
	classdef survived only through the raising stub Grail installs for a
	method it cannot compile.  The handle ensureModuleScope: parks in the
	scope is what names it here; outside a doit there is no scope to pass
	and the plain two-keyword form stands.  ``globals:'' and not ``scope:''
	so the class notes it: a method copied later (an instance attribute over
	it, ``del'', the MI merge) is recompiled with it too."
	ModuleAst compilingDoitScope ifNotNil: [
		args add: [e var: '___pyGlobals___']].
	e statement: [
		e send: (args size = 2
				ifTrue: [#'___compileMethod:category:']
				ifFalse: [#'___compileMethod:category:globals:'])
			env: nil
			to: [classSideBool
				ifTrue: [e send: #class env: 0 to: [e var: classVarName]]
				ifFalse: [e var: classVarName]]
			with: args]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitInstantiationMethodFor: classVarName initSelector: initSelector emitter: e [
	"Emit the class-side `value: ___pos___ value: ___kw___` method
	used as the entry point when Python code instantiates the class.

	str subclasses are special-cased: ``self new`` returns an empty
	byte object with no way for Grail to back-fill the string content
	from positional[0] without going through ``str.__new__(cls, v)``.
	For ``class Markup(str):`` we emit ``instance := self __new__:
	positional[0]`` (or an empty value when no arg is supplied),
	which routes through CharacterCollection >> __new__: — the env-1
	allocator that creates a self-typed string carrying the input
	content.

	A str subclass that defines its OWN ``__new__`` now falls through
	to the runtime allocator instead, exactly as the bytes-like path
	already did, so that constructor runs (markupsafe.Markup's
	``__html__`` detour, and any __new__ that sets attributes on the
	instance before returning it — test_bytes' StrWithBytes).  Only a
	subclass with no __new__ of its own takes the direct allocator
	shortcut above."

	| src lf shortcut |
	lf := Character lf asString.
	src := AppendStream on: Unicode7 new.
	src nextPutAll: 'value: ___pos___ value: ___kw___'; nextPutAll: lf.
	src nextPutAll: '| instance dynInit ___metaResult___ |'; nextPutAll: lf.
	"A METACLASS __call__ OWNS INSTANTIATION.  ``Owned(...)'' is
	``type(Owned).__call__(Owned, ...)'' in CPython, so a metaclass defining
	__call__ replaces __new__/__init__ entirely -- and this method IS the
	__new__/__init__ path, so the question has to be asked before it runs.

	Emitted for every class rather than only for one written with a
	``metaclass='' keyword, because a metaclass is INHERITED: ``class
	Sub(Owned)'' has Meta too and its own synthesized method here would
	otherwise skip it.  The cost is one send whose answer is cached per class
	(___grailMetaclassCallHandler___) -- resolving it properly means a
	SessionTemps read, a superclass walk and a selector-family probe, none of
	which can happen per object."
	src nextPutAll: '___metaResult___ := self @env1:___grailMetaclassCall___: ___pos___ kw: ___kw___.';
		nextPutAll: lf.
	src nextPutAll: '___metaResult___ @env0:== #''___noMetaCall___'' ifFalse: [^ ___metaResult___].';
		nextPutAll: lf.
	"The three shortcuts below are the built-in's own __new__.  A __new__
	ASSIGNED to the class -- ``C.__new__ = f'', or ``__new__ = f'' in the body
	-- is an attribute, which definesOwnNew does not see, so the shortcut
	ignored it where CPython calls it.  The runtime allocator calls it."
	shortcut := self definesOwnNew not
		and: [self firstBaseIsStr or: [self firstBaseIsBytesLike
		or: [self firstBaseIsTuple or: [self firstBaseIsDict]]]].
	shortcut ifTrue: [
		src nextPutAll: '(self @env1:___dynamicClassAttr___: #''__new__'') == nil ifTrue: ['; nextPutAll: lf].
	((self firstBaseIsStr or: [self firstBaseIsBytesLike])
		and: [self definesOwnNew not])
		ifTrue: [
			self firstBaseIsStr
				ifTrue: [
					"str subclass: CharacterCollection class >>
					___grailStrSubclassNew___:kw: builds the self-typed string --
					``str''s (object, encoding, errors), positionally or by
					keyword.  It is shared with the runtime allocator a class
					built by type() reaches (#1706)."
					src
						nextPutAll: 'instance := self @env1:___grailStrSubclassNew___: ___pos___ kw: ___kw___.';
						nextPutAll: lf ]
				ifFalse: [
					"bytes/bytearray subclass: bytes>>__new__: is self-typed, so
					``C(arg)'' allocates a C carrying the content.  No positional ->
					the 0-arg __new__ (empty); do NOT pass '''' -- bytes __new__: with
					a str source is a ''string without encoding'' TypeError."
					initSelector isNil
						ifTrue: [
							"No user __init__: __new__ builds the content, so forward a
							SECOND and THIRD positional to the ``__new__:_:'' /
							``__new__:_:_:'' encode arities (``bytes'' takes source,
							encoding, errors).  Passing only the first meant
							``C(str, 'ascii')'' dropped the encoding and fell to the
							1-arg __bytes__/buffer path (test_bytes' BytesTest.test_custom:
							a bytes-subclass of a str carrying __bytes__ returned the
							__bytes__ payload instead of the encoded string)."
							src
								nextPutAll: 'instance := ___pos___ @env0:size @env0:= 0';
								nextPutAll: ' ifTrue: [self @env1:__new__]';
								nextPutAll: ' ifFalse: [___pos___ @env0:size @env0:= 1';
								nextPutAll: ' ifTrue: [self @env1:__new__: (___pos___ @env0:at: 1)]';
								nextPutAll: ' ifFalse: [___pos___ @env0:size @env0:= 2';
								nextPutAll: ' ifTrue: [self @env1:__new__: (___pos___ @env0:at: 1) _: (___pos___ @env0:at: 2)]';
								nextPutAll: ' ifFalse: [self @env1:__new__: (___pos___ @env0:at: 1) _: (___pos___ @env0:at: 2) _: (___pos___ @env0:at: 3)]]].';
								nextPutAll: lf ]
						ifFalse: [
							"A user __init__ owns the constructor positionals (they are
							ITS signature -- e.g. ``(newarg=1, *args)'' forwarding *args
							to bytearray.__init__, test_init_override), so __new__ must
							NOT read arg 2 as an encoding.  Allocate self-typed from the
							first positional (a mutable bytearray __init__ repopulates)
							and let __init__ run below."
							src
								nextPutAll: 'instance := (___pos___ @env0:size @env0:>= 1) ifTrue: [self @env1:__new__: (___pos___ @env0:at: 1)] ifFalse: [self @env1:__new__].';
								nextPutAll: lf ] ].
			"Watched for __del__ here, as on every path below
			(Object >> ___grailWatchForDel___, #2755)."
			src nextPutAll: 'instance @env1:___grailWatchForDel___.'; nextPutAll: lf
		]
		ifFalse: [(self firstBaseIsTuple and: [self definesOwnNew not])
			ifTrue: [
				"Tuple subclasses — route a single-positional construction
				through tuple's ``__new__:`` so the iterable populates the
				instance (matches CPython's ``tuple(iterable)`` semantics).
				Used by jinja2's ``OptionalLStrip`` factory which builds a
				marker tuple from an iterable.  Empty positional yields
				the empty-tuple fast path.  A subclass that defines its OWN
				__new__ falls through to the runtime allocator below so that
				__new__ runs with all args (test_keywords_in_subclass's
				subclass_with_new)."
				src
					nextPutAll: 'instance := ___pos___ @env0:size @env0:= 0 ifTrue: [self @env0:new] ifFalse: [self @env1:__new__: (___pos___ @env0:at: 1)].';
					nextPutAll: lf.
				src nextPutAll: 'instance @env1:___grailWatchForDel___.'; nextPutAll: lf.
				"tuple.__new__ takes no keyword arguments; a plain subclass
				(no own __new__/__init__ to consume them) must reject them
				(test_keywords_in_subclass)."
				(initSelector isNil and: [self definesOwnNew not]) ifTrue: [
					src
						nextPutAll: '((___kw___ @env0:notNil) @env0:and: [___kw___ @env0:notEmpty]) ifTrue: [TypeError ___signal___: ''tuple() takes no keyword arguments''].';
						nextPutAll: lf]
			]
			ifFalse: [(self firstBaseIsDict and: [self definesOwnNew not])
				ifTrue: [
					"dict subclasses — allocate an empty instance (of the
					subclass), then, ONLY when the subclass does not
					override __init__, populate it from the positional
					mapping/iterable + kwargs.  CPython puts population in
					the inherited dict.__init__, so a subclass WITH its own
					__init__ must NOT be auto-populated (its __init__ owns
					that, and may or may not call super().__init__); that
					case falls through to the static __init__ dispatch
					below.  ``self new'' keeps the subclass storage.

					A subclass that defines its OWN __new__ falls through to
					the runtime allocator below, as the str and tuple paths
					do, so that __new__ runs: this path used to bypass it, so
					CPython's pure-Python OrderedDict, which builds its
					linked list in __new__, had no list when __init__ ran
					(test_ordered_dict).  The allocator's
					___pyBuiltinSubclassInit___:kw:new: populates it, as it
					already did for ``class C(base)'' with base bound to
					dict."
					src nextPutAll: 'instance := self @env0:new.'; nextPutAll: lf.
					src nextPutAll: 'instance @env1:___grailWatchForDel___.'; nextPutAll: lf.
					initSelector isNil ifTrue: [
						src nextPutAll: 'instance @env1:___initFrom___: ___pos___ kw: ___kw___.'; nextPutAll: lf]]
				ifFalse: [
					self ___emitRuntimeAllocationOn___: src initSelector: initSelector
						ownNew: self definesOwnNew]]].
	shortcut ifTrue: [src nextPutAll: ']'; nextPutAll: lf.
		src nextPutAll: 'ifFalse: ['; nextPutAll: lf.
		self ___emitRuntimeAllocationOn___: src initSelector: initSelector ownNew: true.
		src nextPutAll: '].'; nextPutAll: lf].
	"Descriptor-bound __init__ override: a setattr-installed
	``cls.__init__ = synth_fn'' lands in the class''s ___dynInstVars___
	store.  Probe for it BEFORE the static dispatch so dataclass-
	style synthesis (or any runtime mutation of __init__) takes
	effect.  When found, bind it as CPython''s descriptor read does
	(object >> ___typeAttrBound___:: a function takes the instance, a
	Mock does not) and forward via ___pyCallValue___.  When absent (the
	common case), fall through to the statically-compiled dispatch below.

	Whichever __init__ runs, what it answers is checked: CPython refuses
	one that returns anything but None (Object >> ___checkInitResult___)."
	src
		nextPutAll: 'dynInit := self @env1:___dynamicClassAttr___: #''__init__''.';
		nextPutAll: lf;
		nextPutAll: 'dynInit == nil ifFalse: [';
		nextPutAll: '((instance @env1:___typeAttrBound___: dynInit) @env1:___pyCallValue___: ___pos___ kw: ___kw___) @env0:___checkInitResult___.';
		nextPutAll: '^ instance].';
		nextPutAll: lf.
	initSelector ifNotNil: [
		"Varargs __init__ (defaults, *args, or **kwargs) compiles to a
		`___init__:kw:` selector that takes both ___pos___ and keyword
		arrays; the fixed-arity form takes the ___pos___ values
		spread."
		(initSelector asString endsWith: ':kw:')
			ifTrue: [
				src
					nextPutAll: '(instance perform: #''';
					nextPutAll: initSelector asString;
					nextPutAll: ''' env: 1 withArguments: (Array @env0:with: ___pos___ @env0:with: ___kw___)) @env0:___checkInitResult___.';
					nextPutAll: lf.
			] ifFalse: [
				src
					nextPutAll: '(instance perform: #''';
					nextPutAll: initSelector asString;
					nextPutAll: ''' env: 1 withArguments: ___pos___) @env0:___checkInitResult___.';
					nextPutAll: lf.
			].
	] ifNil: [
		"No __init__ defined locally — still dispatch to an inherited
		varargs ___init__:kw: if any ancestor provides one (e.g. typing.
		NamedTuple subclasses inherit field-binding init from the
		stub).  MessageNotUnderstood is swallowed so plain-old data
		classes without any __init__ in the hierarchy keep their
		zero-arg ``new`` semantics.

		Only the one this send raises, for the instance itself.  One raised
		INSIDE an __init__ it reached is how a call of the wrong arity
		surfaces, which the env-1 DNU backstop turns into CPython's
		TypeError: a ``@staticmethod def __init__(b, c)'' called as
		``C(1)'' did nothing at all."
		src
			nextPutAll: '([instance perform: #''___init__:kw:'' env: 1 withArguments:';
			nextPutAll: ' (Array @env0:with: ___pos___ @env0:with: ___kw___)] @env0:on: MessageNotUnderstood do: [:___ex |';
			nextPutAll: ' ((___ex @env0:receiver @env0:== instance) @env0:and: [___ex @env0:message @env0:selector @env0:== #''___init__:kw:''])';
			nextPutAll: ' ifTrue: [nil] ifFalse: [___ex @env0:pass]]) @env0:___checkInitResult___.';
			nextPutAll: lf.
	].
	src nextPutAll: '^ instance'.

	self
		emitCompileMethodOn: classVarName
		source: src contents
		category: 'Grail-Instantiation'
		env: 1
		classSide: true
		emitter: e.

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> emitIRDirectInstallOn: classVarName id: anId check: aCheckOrNil category: categoryString classSide: classSideBool emitter: e [
	"The DIRECT install statement (P4.6b) of a module-scope class's def:
	  importlib @env0:___irInstallDef: #'<id>' on: <cls>[ class] check: <n> category: '<cat>'
	-- the id and the def's check value (P4.6 D8, FunctionDefAst >>
	___irDefCheck___), and NO source literal.  At run time importlib builds the
	def from this session's registration, its id cache or a rebuild by id from
	the module's source; a build that fails compiles text generated then, and an
	id it cannot rebuild raises (importlib ___irInstallDef:on:check:category:).

	Only for an id ___irInstallsDirect___: admits: a registration that names
	its module -- deferred, a module-scope class's (P4.6b), or a memo, a
	method-local, nested or PEP 695 class's (P4.6c), which a later session
	makes again by rebuilding the enclosing def.  A doit's id keeps
	emitIRInstallOn:'s literal (P5).  The text arm never registers a def, so
	it never writes this either.  A memo id's statement also carries its
	module class and file."

	| modClass path target check |
	importlib ___irCensusOn___ ifTrue: [
		importlib ___irCensusNote___: #'in:IR'
			module: importlib ___irCensusModuleName___ def: name asString count: 1].
	target := [classSideBool
		ifTrue: [e send: #class env: 0 to: [e var: classVarName]]
		ifFalse: [e var: classVarName]].
	check := [aCheckOrNil isNil ifTrue: [e nilLiteral] ifFalse: [e integer: aCheckOrNil]].
	"A MEMO id's statement (P4.6c) runs on every call of the enclosing def, in
	any later session, wherever that code is reached from -- a session that
	never ran or joined the module's namespace, or one whose ``__main__'' is
	another file.  So it names its module by the module CLASS, a literal (not
	a name: every app's top file is ``__main__''), and the file it was
	compiled from, which a rebuild reads when no instance of that class is
	loaded (importlib ___irInstallDef:on:check:module:file:category:).  A
	module-scope class's statement runs only in its module's body, whose
	module the session has by name (P4.6b).
	On the text emitter -- an enclosing def that fell back to text after its
	classes' defs registered -- the class is named the way that text reaches
	its module everywhere else (NameAst's ``<ModClass> @env0:___instance___''),
	so it binds what the text binds."
	modClass := CallAst moduleClassBeingCompiled.
	path := CallAst sourcePath.
	((importlib ___irIsMemoId___: anId) and: [modClass notNil and: [path notNil]])
		ifTrue: [
			^ e statement: [
				e send: #'___irInstallDef:on:check:module:file:category:' env: 0
					to: [e var: '___importlib___']
					with: {
						[e integer: anId].
						target.
						check.
						((e isKindOf: ClassBuildIREmitter)
							ifTrue: [[e node: (e builder obj: modClass)]]
							ifFalse: [[e var: modClass name asString]]).
						[e string: path asString].
						[e string: categoryString]}]].
	e statement: [
		e send: #'___irInstallDef:on:check:category:' env: 0
			to: [e var: '___importlib___']
			with: {
				[e integer: anId].
				target.
				check.
				[e string: categoryString]}]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> emitIRDoitInstallOn: classVarName id: anId builder: aBuilder source: sourceString category: categoryString classSide: classSideBool emitter: e [
	"The install statement of a def of a class a DOIT defines (plan P5.4):
	  importlib @env0:___irInstallDoitDef: #'<doit>|n' builder: <the builder>
	      on: <cls>[ class] or: '<source>' category: '<cat>' globals: ___pyGlobals___
	-- emitIRInstallOn:'s, with the def's BUILDER as a literal of the doit,
	which built it (importlib ___irRegisterDef:forClass:name:classSide:), and
	the doit's globals for the text fallback.  The id and the literal are kept
	(decision D3): the method carries its ``<doit>|n'' id, and nothing in a
	later session rebuilds it.  Only the IR emitter writes it: a doit's class
	registers its defs only while it is built through IR."

	importlib ___irCensusOn___ ifTrue: [
		| m |
		m := importlib ___irCensusModuleName___.
		importlib ___irCensusNote___: #'in:IR+doit'
			module: m def: name asString count: 1].
	e statement: [
		e send: #'___irInstallDoitDef:builder:on:or:category:globals:' env: 0
			to: [e var: '___importlib___']
			with: {
				[e symbol: anId asString].
				[e node: (e builder obj: aBuilder)].
				[classSideBool
					ifTrue: [e send: #class env: 0 to: [e var: classVarName]]
					ifFalse: [e var: classVarName]].
				[e string: sourceString].
				[e string: categoryString].
				[e var: '___pyGlobals___']}]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> emitIRInstallOn: classVarName id: anId source: sourceString category: categoryString classSide: classSideBool emitter: e [
	"emitIRInstallOn:... with the install target chosen as emitCompileMethodOn:
	chooses it: the class, or ``<cls> @env0:class'' for a @classmethod (cut
	61), where the metaclass is what the IR method is built onto and what the
	text fallback compiles onto."

	"The census row P4.6 retires: an IR install still carries the method's
	text twin as a literal, compiled into the class build and kept as the
	fallback.  Since P4.6c only a doit's id comes here: every id that names its
	module installs directly (emitIRDirectInstallOn:..., census row
	``in:IR'')."
	importlib ___irCensusOn___ ifTrue: [
		| m |
		m := importlib ___irCensusModuleName___.
		importlib ___irCensusNote___: #'in:IR+literal'
			module: m def: name asString count: 1.
		importlib ___irCensusNote___: #'lit:IR'
			module: m def: name asString count: sourceString size].
	e statement: [
		e send: #'___irInstallDef:on:or:category:' env: 0
			to: [e var: '___importlib___']
			with: {
				[e integer: anId].
				[classSideBool
					ifTrue: [e send: #class env: 0 to: [e var: classVarName]]
					ifFalse: [e var: classVarName]].
				[e string: sourceString].
				[e string: categoryString]}]

]

{ #category : 'Grail-IR Codegen' }
ClassDefAst >> emitIRInstallOn: classVarName id: anId source: sourceString category: categoryString emitter: e [
	"The class-method IR seam's emitted statement (cut 36):
	  importlib @env0:___irInstallDef: <id> on: <cls> or: '<source>' category: '<cat>'.
	At run time the class exists; importlib builds the registered def through
	generateFromIR: onto it, or compiles the embedded text source exactly as
	emitCompileMethodOn:... would have, on any failure or with the flag off.
	Never emitted inside a doit (method-mode eligibility refuses it), so the
	``scope:'' variant is not needed."

	^ self emitIRInstallOn: classVarName id: anId source: sourceString
		category: categoryString classSide: false emitter: e

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitMethodAnnotationsTableOn: e className: aClassName moduleScope: aBoolean [
	"Compile a class-side ``___methodAnnotationsTable___'' returning a dict
	``method-name -> annotate function'' for every annotated method.  The
	values are FunctionDefAst >> emitAnnotateBlockOn: output (PEP 649);
	the CALLER supplies the Format.  No-op when no method is annotated, so
	only classes that need it pay for the extra class-side method.

	The blocks are built when the table method RUNS, so -- unlike a nested
	def, whose annotate function is stamped once at def-time -- a method's
	``__annotate__'' is not identity-stable across reads.  Nothing asserts
	that for methods, and the dict it computes was already rebuilt per
	read before this.

	EVERY def, not just the instance-side ones: a @classmethod or @staticmethod
	has annotations that Python reports the same way, and singledispatch's
	annotation form (``@go.register'' with no argument) reads them to infer the
	dispatch type.  Listing only instance methods made that form report ``no
	type annotation found'' for a class-side implementation and drop the
	registration.  Overload stubs stay out, as they do for instanceMethodDefs
	-- the stub is not the implementation.

	Each entry is built in a PrettyWriteStream, not a bare AppendStream: an
	annotation holding a comprehension or a generator expression emits its
	loop with indentation protocol (#increaseIndent), and on an AppendStream
	that was a Smalltalk MessageNotUnderstood no Python handler could catch,
	raised while compiling the class.

	The blocks see the class namespace, as CPython's annotation scope for a
	method does: a name the body binds is read from the class first (CallAst
	>> methodAnnotationClassScope).  The class is the table's receiver, which
	is why every walk over this table sends it to the class that compiled it
	rather than to a subclass that inherits the method.

	ON THE IR ARM the table is built through IR instead (MethodAnnotationsTable):
	registered with the class's defs, it is installed by the class build's
	direct install statement, with no source.  Its text entries are still
	generated first, and thrown away, as a def's text twin is (P4.6 D10): the
	generation registers what the class's cells need (an enclosing local read
	through the class cell), on both arms alike.  A doit's class, whose id names
	no module to rebuild from, keeps the text table (P5)."

	| annotated entries id table map |
	annotated := self ___methodTableDefs___ select: [:each | each value hasAnnotations].
	annotated isEmpty ifTrue: [^ self].
	map := PrettyWriteStream on: Unicode7 new.
	entries := self ___methodAnnotationsTableEntriesFor___: annotated on: map.
	table := MethodAnnotationsTable forClass: self entries: annotated.
	id := self ___irRegisterMethodAnnotationsTable___: table moduleScope: aBoolean.
	id notNil ifTrue: [
		self
			emitIRDirectInstallOn: self ___stVarName___
			id: id
			check: table ___irDefCheck___
			category: 'Grail-Annotations'
			classSide: true
			emitter: e.
		^ importlib ___irClassDefIdConsumed___: self name: 'class>>' , table ___irSelector___].
	"A text table compiled is counted where it compiles, on the census row
	``tx:rt:Grail-Annotations (method table)'' (Behavior >> ___compileMethod:...)."
	self ___emitTable___: '___methodAnnotationsTable___' entries: entries map: map category: 'Grail-Annotations' emitter: e

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> emitMethodAttributeAssign: anAssign on: e [
	"``f.attr = value'' on a sibling DEF in the class body -- an attribute of the
	FUNCTION, which CPython sets while the body runs.  Such statements were
	dropped, so ``C.f.attr'' was
	missing.  pydantic marks its own initializer that way --
	``__init__.__pydantic_base_init__ = True'' in BaseModel's body -- and,
	finding no mark, took EVERY model for one with a custom __init__, so a
	nested model was validated through a Python call and its errors lost the
	outer field's location (docs/Support_Pydantic.md, Phase 5).

	Stored onto the same UnboundMethod a later ``C.f.attr = v'' stores
	through, under the class-body runtime class so the value expression reads
	the body's names.  Sent from the source-order flush, at the statement's
	OWN position: the method already exists there, compiled before the body
	runs, and a statement after it reads the mark.  Emitted once the whole
	body had run, ``f.__isabstractmethod__ = v; f = DynamicClassAttribute(f)''
	built the descriptor before the mark (test_dynamicclassattribute
	test_property___isabstractmethod__descriptor), and the value read each
	name as the body LEFT it, not as it stood at the statement."

	| target |
	target := anAssign targets first.
	e statementWithoutNewline: [
		e send: #'__setattr__:_:' env: 1
			to: [e paren: [
				e send: #'definingClass:selector:' env: nil to: [e var: 'UnboundMethod']
					with: {[e var: self ___stVarName___]. [e symbol: target value id asString]}]]
			with: {
				[e string: target attr asString].
				[e paren: [
					| savedRuntimeClass |
					savedRuntimeClass := CallAst classBodyRuntimeClass.
					CallAst classBodyRuntimeClass: self ___stVarName___.
					[e expressionNode: anAssign value]
						ensure: [CallAst classBodyRuntimeClass: savedRuntimeClass]]]}]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitMethodClassCellNamesOn: e [
	"Compile a class-side ``___methodClassCellNames___'' -- the class-body defs
	that closed over the class cell.  Emitted only for a class that injected a
	cell at all, so a class whose methods never ask carries no table and
	UnboundMethod >> __closure__ answers None without walking anything."

	| names src |
	names := CallAst classCellMethodNames.
	(names == nil or: [names isEmpty]) ifTrue: [^ self].
	src := WriteStream on: String new.
	src nextPutAll: '___methodClassCellNames___
	^ #( '.
	names asSortedCollection do: [:each |
		src nextPutAll: '#'''; nextPutAll: each asString; nextPutAll: ''' '].
	src nextPutAll: ')'.
	self
		emitCompileMethodOn: self ___stVarName___
		source: src contents
		category: 'Grail-Class Attrs'
		env: 1
		classSide: true
		emitter: e

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitMethodCodeTableOn: e className: aClassName [
	"Compile a class-side ``___methodCodeTable___'' returning a dict
	``method-name -> PyCode'' for every method in this class body.

	A class-body def compiles to a Smalltalk METHOD, so -- exactly as with the
	doc / signature / annotations tables beside it -- it cannot carry the
	def-time ``___pyCode___:'' cascade that stamps a nested def's ExecBlock.
	Without this table ``C.m.__code__'' / ``instance.m.__code__'' raised
	AttributeError, which is what blocked test.test_traceback at IMPORT: a
	CLASS-BODY line ``callable_line = get_exception.__code__.co_firstlineno + 2''
	runs while the class body executes.

	EVERY def, including @classmethod / @staticmethod / @property: CPython gives
	each a code object, and the reader is usually asking for co_firstlineno.
	Overload stubs stay out -- the stub is not the implementation, matching the
	sibling tables.  That it names every def is also how a reader of the SIBLING
	tables knows this class defines the method, so that a missing entry there
	means ``has none'' (importlib class >> ___methodTable___:entryFor:from:).

	Unconditional otherwise (no ``isEmpty ifTrue: [^ self]'' guard beyond the
	no-defs case): unlike a docstring, EVERY def has a line number, so there is
	no ``method without one'' to skip.

	co_qualname is the def's LEXICAL qualified name -- the class's own, as
	CallAst ___qualnameFor___:name: gives it (``f.<locals>.C'', ``O.I''), then
	the def's name -- and UnboundMethod >> __qualname__ answers it.  It was
	built from the bare class name, so a method of a nested or function-local
	class had ``I.m'' where CPython has ``O.I.m'' (#2329).  Fixed here, at
	compile time, it is also what a ``__qualname__ = ...'' in the class body
	or a later ``C.__qualname__ = ...'' cannot change, as in CPython (#2331)."

	| defs entries classQualname |
	defs := self ___methodTableDefs___.
	defs isEmpty ifTrue: [^ self].
	classQualname := CallAst ___qualnameFor___: self name: aClassName.
	entries := OrderedCollection new.
	defs do: [:each | | src |
		src := WriteStream on: String new.
		src nextPutAll: ' @env0:at: '''; nextPutAll: each key; nextPutAll: ''' put: '.
		each value emitPyCodeExprOn: src qualname: classQualname , '.' , each value ___pythonName___.
		src nextPut: $;.
		entries add: src contents].
	self ___emitTable___: '___methodCodeTable___' entries: entries category: 'Grail-Tracebacks' emitter: e

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitMethodDefaultKeysTableOn: e className: aClassName [
	"Compile a class-side ``___methodDefaultKeysTable___'' -- method name ->
	``#( #( posKey ... ) #( 'kwName' kwKey ... ) )'' -- naming, for each method
	with defaults, the per-class store entries emitMethodDefaultStoresOn:
	fills while the class body runs.  BoundMethod / UnboundMethod >>
	__defaults__ read the values through it, so ``m.__defaults__'' and
	inspect.signature report the objects a call binds -- which is how FastAPI
	finds ``Depends(...)'' on a dependency class's __init__.

	KEYS, NOT EXPRESSIONS.  The table is literals only, so it always compiles
	-- a default expression naming an enclosing function's local would not
	compile in a separate class-side method, and would take every method's
	entry with it.  The store holds the evaluated values already.

	Exactly the defs that store does (___storesDefaultsFor___:), keyed by the
	same ___classDefaultKeyFor___:className: spelling."

	| defs entries |
	defs := self ___methodTableDefs___ select: [:each |
		self ___storesDefaultsFor___: each value].
	defs isEmpty ifTrue: [^ self].
	entries := OrderedCollection new.
	defs do: [:each | | src def |
		def := each value.
		src := WriteStream on: String new.
		src nextPutAll: ' @env0:at: '''; nextPutAll: each key;
			nextPutAll: ''' put: #( #('.
		def ___defaultedPositionalParams___ do: [:pair |
			src nextPutAll: ' #'''; nextPutAll: (def ___classDefaultKeyFor___: (pair at: 1)
				className: aClassName); nextPut: $'].
		src nextPutAll: ' ) #('.
		def ___defaultedKeywordOnlyParams___ do: [:pair |
			src nextPutAll: ' '''; nextPutAll: (pair at: 1) asString; nextPutAll: ''' #''';
				nextPutAll: (def ___classDefaultKeyFor___: (pair at: 1) className: aClassName);
				nextPut: $'].
		src nextPutAll: ' ) );'.
		entries add: src contents].
	self ___emitTable___: '___methodDefaultKeysTable___' entries: entries category: 'Grail-Signatures' emitter: e

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitMethodDefaultStoresOn: e className: aClassName except: aSet [
	"Evaluate every class-body method's parameter defaults ONCE, in the class body,
	and stash each on the class it was declared in.  Both kinds: positional AND
	KEYWORD-ONLY.

	WHY HERE.  For a method, the class body IS def time -- it is the scope CPython
	evaluates the default in, and the moment it does so.  Emitting the store
	alongside the other per-class tables also puts it after the class exists, so the
	class object is available to own the entry.

	AND WHY THE SCOPE MATTERS AS MUCH AS THE TIMING.  Emitted here, the expression
	compiles in CLASS-BODY scope, where the class's own names are in scope; emitted
	inline in the method body it compiles as a module GLOBAL read, so
	``def __init__(self, *, socket_options=default_socket_options)'' -- urllib3's
	HTTPConnection -- raised ``NameError: name 'default_socket_options' is not
	defined'' on every call.  The keyword-only half of this store is what fixes that.

	SKIPPED for a def with no defaults at all and for an overload stub.  A STATIC
	method is stored like any other (#1575): it compiles onto the metaclass, so its
	receiver is the class and the read walks out from there.
	FunctionDefAst >> ___defaultOwnerClassName___ -- which both the positional and
	the keyword-only read consult -- must agree with this selection: a store with no
	matching read is dead weight, and a read with no store silently recomputes,
	which is the bug this fixes wearing a disguise."

	(self ___allFunctionDefs___ select: [:def |
		(self ___storesDefaultsFor___: def) and: [(aSet includes: def) not]])
			do: [:def | self ___emitDefaultStoresFor___: def on: e className: aClassName]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitMethodDocTableOn: e className: aClassName [
	"Compile a class-side ``___methodDocTable___'' returning a dict
	``method-name -> docstring'' for every method that opens with one.

	A class-body def compiles to a Smalltalk METHOD rather than a block, so
	it cannot carry the def-time ``___pyNamed___:doc:'' stamp that gives a
	nested def its ``__doc__''.  Without this table the read fell all the way
	through to Object's own __doc__, and EVERY method -- plain, @property,
	@staticmethod, @classmethod -- reported ``The base class of the class
	hierarchy...''.

	Same shape as the annotations and signature tables, and for the same
	reason.  Overload stubs stay out: the stub is not the implementation.

	An UNDOCUMENTED def is recorded too, as nil, and that entry is what stops
	the readers' superclass walk here (BoundMethod >> ___methodDocForClass___:
	name:, UnboundMethod >> ___tableEntryFor___:table:).  With documented defs
	only, an override without a docstring had no entry, the walk went on to
	the base, and the override reported the BASE method's docstring where
	CPython says None -- which google-auth's ``copy_docstring'' decorator reads
	as ``Method already has a docstring'' and raises on (#1650).  So the table
	is compiled for every class body that has a def, not only a documented
	one: whether a base documents the same name is not known until the bases
	are."

	| defs entries |
	"``@Base.p.setter def p'' over a property this body does not declare: where
	the def has no key of its own, CPython's property.setter carries the
	property's docstring over, so it records nothing
	(FunctionDefAst >> ___keepsThePropertyDocstring___)."
	defs := self ___methodTableDefs___ reject: [:each |
		each value ___keepsThePropertyDocstring___
			and: [(self ___isRedirectedAccessor___: each value) not]].
	defs isEmpty ifTrue: [^ self].
	entries := OrderedCollection new.
	defs do: [:each | | src |
		src := WriteStream on: String new.
		src nextPutAll: ' @env0:at: '''; nextPutAll: each key; nextPutAll: ''' put: '.
		each value ___docString___ isNil
			ifTrue: [src nextPutAll: 'nil']
			ifFalse: [each value emitStringLiteral: each value ___docString___ on: src].
		src nextPut: $;.
		entries add: src contents].
	self ___emitTable___: '___methodDocTable___' entries: entries category: 'Grail-Docstrings' emitter: e

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitMethodReceiverTableOn: e className: aClassName [
	"Compile a class-side ``___methodReceiverTable___'' -- method-name -> the
	name of the receiver parameter the SIGNATURE table drops (``self'',
	``cls'', or whatever the def wrote).

	ADDITIVE on purpose: ___methodSignatureTable___ stays byte-identical and
	bound-shaped, which is what a bound access reports, and the unbound read
	reconstructs CPython's form by prepending this.  Emitting the receiver into
	the spec itself and stripping it at every bound read would have needed a
	staticness marker in that table as well, and would have changed what every
	existing reader sees.

	A @staticmethod has no receiver to record, so it is skipped and its unbound
	read stays exactly as it is."

	| withReceiver entries |
	withReceiver := self ___methodTableDefs___ select: [:each |
		each value hasSignatureSpec
			and: [(each value isKindOf: StaticFunctionDefAst) not
			and: [each value ___receiverParamName___ notNil]]].
	withReceiver isEmpty ifTrue: [^ self].
	entries := OrderedCollection new.
	withReceiver do: [:each | | src |
		src := WriteStream on: String new.
		src nextPutAll: ' @env0:at: '''; nextPutAll: each key;
			nextPutAll: ''' put: '''; nextPutAll: each value ___receiverParamName___;
			nextPutAll: ''''; nextPut: $;.
		entries add: src contents].
	self ___emitTable___: '___methodReceiverTable___' entries: entries category: 'Grail-Signatures' emitter: e

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitMethodSignatureTableOn: e className: aClassName [
	"Compile a class-side ``___methodSignatureTable___'' returning a dict
	``method-name -> parameter spec'' for every method that declares a
	parameter.  The values are FunctionDefAst >> emitSignatureSpecOn: output --
	the same triples a nested def carries in ``__signature_spec__''.

	EVERY def, as with the annotations table: a @classmethod or @staticmethod
	has a signature Python reports the same way, and singledispatchmethod
	reads one off a class-side implementation.  Overload stubs stay out -- the
	stub is not the implementation.

	No-op when no method declares a parameter, so only classes that need it
	pay for the extra class-side method."

	| withParams entries |
	withParams := self ___methodTableDefs___ select: [:each | each value hasSignatureSpec].
	withParams isEmpty ifTrue: [^ self].
	entries := OrderedCollection new.
	withParams do: [:each | | src |
		src := WriteStream on: String new.
		src nextPutAll: ' @env0:at: '''; nextPutAll: each key; nextPutAll: ''' put: '.
		"Skip ``self''/``cls'' for an instance method or classmethod: what this
		table feeds is a BOUND access (``instance.method'', or a classmethod
		reached through its class), where the receiver is already supplied and
		CPython omits it.  A @staticmethod has no receiver parameter to omit.

		Known divergence: ``signature(Cls.instance_method)'' -- UNBOUND, where
		CPython DOES show ``self'' -- reports without it, because one table
		serves both accesses.  Nothing in the corpus reads that form; a method
		wrapped by a descriptor (singledispatchmethod) reports through
		``__wrapped__'' and the raw def's own spec, which keeps ``self''."
		each value emitSignatureSpecOn: src
			skipReceiver: (each value isKindOf: StaticFunctionDefAst) not.
		src nextPut: $;.
		entries add: src contents].
	self ___emitTable___: '___methodSignatureTable___' entries: entries category: 'Grail-Signatures' emitter: e

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitMethodTypeParamsTableOn: e className: aClassName [
	"Compile a class-side ``___methodTypeParamsTable___'' returning a dict
	``method-name -> type-parameter names'' for every PEP 695 generic method
	(``def m[T](self, x: T)''), the names carrying their kind prefix (``*Ts'',
	``**P'').  A class-body def compiles to a Smalltalk METHOD, so -- like the
	doc and code tables beside it -- it cannot carry the ``___pyTypeParams___:''
	cascade a nested def's ExecBlock does, and ``Cls.m.__type_params__'' had
	nowhere to come from.  UnboundMethod / BoundMethod >> __type_params__ read
	it and build the placeholders on first read.

	No-op when no method is generic."

	| generic entries |
	generic := self ___methodTableDefs___ select: [:each |
		each value type_params notNil and: [each value type_params notEmpty]].
	generic isEmpty ifTrue: [^ self].
	entries := OrderedCollection new.
	generic do: [:each | | src |
		src := WriteStream on: String new.
		src nextPutAll: ' @env0:at: '''; nextPutAll: each key; nextPutAll: ''' put: #('.
		each value type_params do: [:n | src nextPut: $'; nextPutAll: n asString; nextPutAll: ''' '].
		src nextPutAll: ');'.
		entries add: src contents].
	self ___emitTable___: '___methodTypeParamsTable___' entries: entries category: 'Grail-Python Metadata' emitter: e

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> emitNestedClass: aClassDef on: e [
	"A nested ``class'' at the top of this class body: built inside a bracketed
	block (its class variable is block-local, not a module temp) and stored as
	a class attribute on this class.  The nested emit saves and restores the
	CallAst compile context itself.

	Sent from the source-order flush, at the nested class's OWN position.  Its
	header -- bases, keywords, decorators -- is evaluated in this class body,
	so it must see exactly the names bound above it: ``base = int; class
	B(base)'' and ``class C[T]: T = 'class'; class Inner(make_base(T))'' both
	read the class-body binding (test_type_params
	test_gen_exp_in_nested_class).  Built ahead of the attribute section, as
	it was, the header ran before any of them and read past the class."

	e openValueBlockLine: {aClassDef ___stVarName___}.
	e statementNode: aClassDef.
	e newline.
	"The BINDING is mangled (C._C__Inner) while the class's own __name__
	 and __qualname__ keep the written spelling (__Inner, C.__Inner) --
	 measured on CPython 3.14.6.  Stored raw, ``C._C__Inner'' was an
	 AttributeError and the class could not be reached at all."
	e statement: [
		e send: #'___classHolderAttrStore___:put:' env: 1 to: [e var: self ___stVarName___] with: {
			"A ``class _'' is stored as ``_'', whatever the parser spelled it
			(NameAst class >> ___bindingKeyFor___:, #2613)."
			[e symbol: (NameAst ___bindingKeyFor___: (aClassDef ___manglePrivate___: aClassDef name)) asString].
			[e var: aClassDef ___stVarName___]}].
	"No __qualname__ store here.  The nested class stamps its OWN dotted
	name during its own emit, from the lexical scope stack -- this class's
	frame is on it, pushed beside classBeingCompiled.  A store built here
	from ``self __qualname__'' would run BEFORE this class's qualname was
	stamped (that happens after the attribute section), so a doubly nested
	class read the short answer."
	e closeValueBlockLine

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitReceiverlessMethodTableOn: e className: aClassName [
	"Compile a class-side ``___receiverlessMethods___'' -- the methods of this
	class that ``Cls.meth()'' may call with NO arguments at all.

	Python 3 dropped unbound methods: ``Cls.meth'' fetches the plain function
	off the class, so ``def f(): ...'' is callable as ``C.f()''.  Grail still
	enforced the Python-2 rule and refused it (``unbound method 'f' must be
	called with an instance as the first argument''), which is what stopped
	test_super's test_obscure_super_errors before it could observe the
	``super(): no arguments'' the def would have raised.

	Grail compiles such a def to a ZERO-ARGUMENT Smalltalk method, so the call
	works -- performMethod: runs it against whatever receiver it is given, and a
	def with no parameters has no name bound to one.  UnboundMethod hands it
	___noReceiver___, the one receiver its opening check (FunctionDefAst >>
	___refusesReceiver___) does not refuse as an instance passed by mistake.

	NOT EVERY ZERO-PARAMETER DEF QUALIFIES, and the exclusion is the reason this
	table exists rather than a plain argcount test at the call site.  A
	method-local class can close over the ENCLOSING method's receiver:

	    class Host:
	        def run(self):
	            class C:
	                def peek():
	                    return self.tag     # ``self'' is Host's, from the closure

	Grail compiles a captured receiver to the bare Smalltalk ``self'' (see
	ReservedNameLocalClassTestCase >> testACapturedSelfIsStillTheReceiver), so
	handing such a def the class as its receiver would read the CLASS's
	attributes and answer something plausible instead of raising.  Today that
	call is refused, loudly and wrongly; making it quietly wrong would be worse,
	so a def whose body mentions the receiver name in scope is left out and
	keeps the existing TypeError.

	The test OVER-APPROXIMATES on purpose -- it asks whether the body names the
	receiver anywhere, not whether that name resolves to the enclosing one -- so
	its errors can only be a refusal to fix, never a wrong answer."

	| callable src |
	callable := (self ___methodTableDefs___ collect: [:each | each value]) select: [:def |
		(def isKindOf: StaticFunctionDefAst) not
			and: [def ___receiverParamName___ == nil
			and: [(def ___namesEnclosingReceiver___: CallAst selfParameterName) not]]].
	callable isEmpty ifTrue: [^ self].
	src := WriteStream on: String new.
	src nextPutAll: '___receiverlessMethods___'; lf.
	src nextPutAll: '	^ #('.
	callable do: [:def |
		src nextPutAll: ' #'''; nextPutAll: def ___mangledName___ asString;
			nextPutAll: ''''].
	src nextPutAll: ' )'.
	self
		emitCompileMethodOn: self ___stVarName___
		source: src contents
		category: 'Grail-Signatures'
		env: 1
		classSide: true
		emitter: e

]

{ #category : 'Grail-code generation' }
ClassDefAst >> emitStaticMethodTableOn: e className: aClassName [
	"Compile a class-side ``___staticMethodNames___'' naming every
	@staticmethod in this class body.

	@classmethod AND @staticmethod BOTH COMPILE ONTO THE METACLASS -- a
	staticmethod so that ``Cls.f(args)'' dispatches class-side with the same
	arity, a classmethod because that is what it is -- and NOTHING recorded
	which was which.  At runtime both arrive as a callable whose receiver is
	the CLASS, indistinguishable, so everything downstream had to guess:
	BoundMethod >> __repr__ printed CPython''''s bound-method form for both,
	which is right for @classmethod and wrong for @staticmethod (CPython gives
	``<function Cls.f at 0x...>'' -- a staticmethod is bound to nothing).

	The compiler is the only place that still KNOWS: staticMethodDefs is a
	separate collection here, and the distinction is erased by the time the
	method exists.  So it is written down, in the same shape as the doc /
	signature / annotations tables beside it and for the same reason.

	No-op when the class body has no @staticmethod, so only classes that need
	it pay for the extra class-side method."

	| statics src |
	statics := (self ___methodTableDefs___ collect: [:each | each value])
		select: [:def | self staticMethodDefs includesIdentical: def].
	statics isEmpty ifTrue: [^ self].
	src := WriteStream on: String new.
	src nextPutAll: '___staticMethodNames___'; lf.
	src nextPutAll: '	^ ((IdentitySet @env0:new)'.
	statics do: [:def |
		src nextPutAll: ' @env0:add: #'''; nextPutAll: def ___mangledName___ asString;
			nextPutAll: ''';'].
	src nextPutAll: ' @env0:yourself)'.
	self
		emitCompileMethodOn: self ___stVarName___
		source: src contents
		category: 'Grail-Class Methods'
		env: 1
		classSide: true
		emitter: e

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> firstBaseIsBytesLike [
	"True when this class is a direct ``bytes'' or ``bytearray'' subclass.
	Gates the bytes-specific instantiation path: ``bytes''/``bytearray''
	are byte-format kernel classes (like ``str''), and ``bytes>>__new__:''
	is self-typed, so ``C(arg)'' must route through it to allocate a
	C-typed instance carrying the content -- the generic allocator returns
	an empty base ByteArray otherwise (test_bytes ByteArraySubclass /
	BytesSubclass).  Static check on the bases list; Grail can't resolve
	transitive ancestry at codegen."

	bases isEmpty ifTrue: [^ false].
	^ (bases first isKindOf: NameAst)
		and: [#(#bytes #bytearray) includes: bases first id asSymbol]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> firstBaseIsDict [
	"True when this class is a direct ``dict`` subclass.  Gates the
	dict-specific value:value: path that populates the allocated
	instance from the positional mapping/iterable + kwargs (the
	inherited dict.__init__ behavior), since the Smalltalk allocator
	returns an empty KeyValueDictionary otherwise.  Static check on the
	bases list; Grail can't resolve transitive ancestry at codegen."

	bases isEmpty ifTrue: [^ false].
	^ (bases first isKindOf: NameAst)
		and: [bases first id asSymbol = #'dict']

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> firstBaseIsStr [
	"True when ``str`` is this class's STORAGE base — used to gate the
	str-specific value:value: instantiation path that creates a
	self-typed string carrying the first positional argument.  Static
	check on the bases list; Grail can't resolve transitive ancestry
	at codegen time.

	``str'' need not be written FIRST.  ``class X(Mixin, str)'' takes its
	Smalltalk superclass from importlib >> ___selectStorageBase___:, which
	answers the leftmost base with built-in storage and so still picks
	str -- but this gate used to test ``bases first'' alone, so the
	population step was skipped and every instance came out EMPTY, at
	ASCII width too (``X('abc')'' answered ``''''').  str is the only
	builtin base with that gap: bytes/tuple/list/dict all get populated
	on other paths, verified directly.

	Scanning stops at the first base naming a builtin storage type, which
	mirrors ___selectStorageBase___:'s leftmost-wins rule, so
	``class X(SomeDict, str)'' would still be treated as dict-backed.
	CPython forbids inheriting from two different builtin types anyway
	(instance layout conflict), so in practice at most one such base
	exists and the earlier bases are storage-less mixins."

	| storageNames |
	storageNames := #(#str #bytes #bytearray #tuple #list #dict #set
		#frozenset).
	bases do: [:b |
		(b isKindOf: NameAst) ifTrue: [
			| n |
			n := b id asSymbol.
			(storageNames includes: n) ifTrue: [^ n = #'str']]].
	^ false

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> firstBaseIsTuple [
	"True when this class is a direct ``tuple`` subclass.  Gates the
	tuple-specific value:value: path that routes single-positional
	construction through tuple's ``__new__: iterable`` so the
	instance carries the iterable's elements (the Smalltalk
	allocator returns an empty 0-size Array otherwise)."

	bases isEmpty ifTrue: [^ false].
	^ (bases first isKindOf: NameAst)
		and: [bases first id asSymbol = #'tuple']

]

{ #category : 'Grail-other' }
ClassDefAst >> get: aSymbol [

	self halt.

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> instanceMethodDefs [
	"Return all InstanceFunctionDefAst nodes from the class body.
	Skip ``@typing.overload''-decorated stubs — those are type-checker
	annotations only and should not be compiled into the class method
	dict (they would otherwise overwrite the real implementation's
	fixed-arity entries; see FunctionDefAst >> isOverloadStub) -- and a def a
	later one replaces (___isReplacedUnread___:)."

	^ self ___compiledDefsOfKind___: InstanceFunctionDefAst

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> isDataclassDecorated [
	"True when one of this class's decorators is ``@dataclass'' —
	``@dataclass'', ``@dataclass(...)'', ``@dataclasses.dataclass'' or
	``@dataclasses.dataclass(...)''.  Gates emission of the
	``___annotatedFields___'' accessor so ONLY dataclasses pay for it
	(most classes carry annotations but are not dataclasses).
	Limitation: an import alias (``from dataclasses import dataclass as
	dc'') is not recognised."

	decorator_list isNil ifTrue: [^ false].
	^ decorator_list anySatisfy: [:deco | self decoratorRefersToDataclass: deco]

]

{ #category : 'Grail-other' }
ClassDefAst >> isDerivedFrom: aClass scope: aScope [

"distinct from isSubclassOf: because
1) isDerivedFrom: checks the Python class hierarchy
2) isSubclassOf: checks the Smalltalk class hierarchy"

	(aClass name = name) ifTrue: [^true].
	bases do: [:base | ((base isKindOf: NameAst)
		and: [(aScope get: base id) astNode isDerivedFrom: aClass scope: aScope]) ifTrue: [^true]].
	^false

]

{ #category : 'Grail-other' }
ClassDefAst >> isInClass [

	^true

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> isModuleLevelClassDef [
	"True if this class def is a direct child of a module body (not nested in
	a function or another class).  Parent chain: self -> BlockAst -> ModuleAst.
	Only module-level classes are routed through the phase-1 canonical-class
	registry (docs/Persistent_Modules_and_Classes.md); method-local classes
	are minted fresh per execution, matching CPython (a class statement in a
	function body produces a new class object on each call)."

	parent ifNil: [^ false].
	(parent isKindOf: BlockAst) ifFalse: [^ false].
	parent parent ifNil: [^ false].
	^ parent parent isKindOf: ModuleAst

]

{ #category : 'Grail-code generation' }
ClassDefAst >> isModuleScopeClassDef [
	"Phase A: true when this class definition lands directly at module
	scope (top-level of the module body, not nested inside another
	class body or a function/method).  Used to decide whether to wrap
	the emit in a block-with-temp + dynamicInstVarAt:put: epilogue
	(module-scope) or leave the existing bare-assignment emit
	in place (nested — declares ``<name>'' in the enclosing scope's
	Smalltalk temps via parser declareWrite)."

	| node |
	CallAst moduleClassBeingCompiled ifNil: [^ false].
	CallAst classBeingCompiled ifNotNil: [^ false].
	"Walk up to see if any enclosing scope is a function/lambda — if
	so we're nested and the function's BlockAst declares <name> as a
	Smalltalk temp."
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			ifTrue: [^ false].
		node := node parent.
	].
	^ true

]

{ #category : 'Grail-other' }
ClassDefAst >> keywords [
	^keywords

]

{ #category : 'Grail-other' }
ClassDefAst >> keywords: newValue [
	keywords := newValue

]

{ #category : 'Grail-other' }
ClassDefAst >> name [

	^name

]

{ #category : 'Grail-other' }
ClassDefAst >> name: newValue [
	name := newValue

]

{ #category : 'Grail-code generation' }
ClassDefAst >> printClassHeaderOn: e [
	"Evaluate the class HEADER once, left to right, before anything uses it.

	CPython's order is fixed and observable: the bases in the order written,
	then the keywords in the order written, then __prepare__, then the body,
	then the metaclass call.  Each expression is evaluated exactly once.

	Grail re-emitted the SAME expressions at every consumer.  The bases went
	to ___selectStorageBase___: and again to ___mergeSecondaryBases___:, so
	``class R(f(P), f(Q))'' called f four times; the metaclass went to
	___grailPrepareNamespace___: and again to ___grailSetMetaclass___:, AFTER
	the body; and every other keyword was evaluated after __prepare__ had
	already run.  A base or keyword expression with a side effect -- a
	registry, a counter, a factory -- did it twice, or at the wrong moment,
	with no error to say so.

	Now each is evaluated into a temp here and every consumer reads the temp.
	The bases are also RESOLVED here, once: PEP 560 asks each non-class base
	for __mro_entries__ exactly once per class statement, and three consumers
	each resolving the raw list ran the hook three times.  The raw list still
	travels too, because __orig_bases__ records what was written.

	The resolve comes AFTER the keywords.  CPython's __mro_entries__ runs inside
	__build_class__, which is called with every header value already computed,
	so ``class C(entry, kw=f())'' calls f before the hook.

	A sole base is hoisted as well, so that __prepare__ can be handed it and so
	that it is evaluated before the keywords rather than after them: while it
	was emitted inline in the superclass expression, the hoisted keywords ran
	FIRST.

	The inBasesEmit / inDecoratorEmit flags are the ones the consumers used to
	set: a header expression evaluates in the scope ENCLOSING the class
	statement, and those flags are what keep NameAst from resolving a base name
	as one of the class's own cells."

	(bases notNil and: [bases notEmpty]) ifTrue: [
		| savedBasesFlag |
		savedBasesFlag := CallAst inBasesEmit.
		CallAst inBasesEmit: true.
		[self ___hasStarredBase___
			ifTrue: [
				"``class C(A, *more)'': the list is built at run time, each
				starred expression splatted in place -- TupleAst's splat
				shape -- and the statement takes the multiple-base path
				whatever the written count (___hasStarredBase___)."
				"``{} @env0:, a @env0:, b'': each base appended to the one
				before, so the receiver of each `,' is the chain so far."
				e statement: [e assign: '___hdrBases___' from: [e paren: [e paren: [
					(bases
						inject: [e compactBraceArray: #()]
						into: [:rcvr :each |
							[e send: #',' env: 0 to: rcvr with: {
								(each isKindOf: StarredAst)
									ifTrue: [[e paren: [
										e send: #'___pyStarToArray___' env: 0
											to: [e parenthesizedNode: each value]]]]
									ifFalse: [[e terminatedBraceArray: {[e parenthesizedNode: each]}]]}]])
						value]]]]]
			ifFalse: [
				e statement: [e assign: '___hdrBases___' from: [
					e braceArray: (bases collect: [:each | [e parenthesizedNode: each]])]]]]
			ensure: [CallAst inBasesEmit: (savedBasesFlag == true)]].
	keywords isNil ifFalse: [
		| savedDeco |
		savedDeco := CallAst inDecoratorEmit.
		CallAst inDecoratorEmit: true.
		[1 to: keywords size do: [:i |
			e statement: [e assign: (self ___hdrKeywordTempAt___: i) from: [
				e parenthesizedNode: (keywords at: i) value]]]]
			ensure: [CallAst inDecoratorEmit: (savedDeco == true)]].
	"A ``**splat'' among them: gather them all into one dict, in header order,
	refusing a key given twice as CPython does (___hasKeywordSplat___).  After
	every keyword is evaluated, because CPython evaluates them all before
	__build_class__ looks at any."
	self ___hasKeywordSplat___ ifTrue: [
		e statement: [e assign: '___hdrKwAll___' from: [
			e send: #'___classKeywordsFrom___:' env: 0
				to: [self ___emitImportlibOn___: e]
				with: {[e braceArray: ((1 to: keywords size) inject: #() into: [:acc :i |
					| kw |
					kw := keywords at: i.
					acc , {
						kw name isNil
							ifTrue: [[e nilLiteral]]
							ifFalse: [[e string: kw name asString]].
						[e var: (self ___hdrKeywordTempAt___: i)]}])]}]]].
	(bases notNil and: [bases size > 1 or: [self ___hasStarredBase___]]) ifTrue: [
		e statement: [e assign: '___hdrResolved___' from: [
			e send: #'___resolveMroEntries___:' env: 0
				to: [self ___emitImportlibOn___: e]
				with: {[e var: '___hdrBases___']}]]]

]

{ #category : 'Grail-other' }
ClassDefAst >> printClassKeywordsDictOn: e [
	"The class keywords that PEP 487 forwards to __init_subclass__, as the
	kwargs expression for ___grailInitSubclass___: -- ``nil'' when there are
	none, mirroring CallAst >> printKeywordsDictOn:.

	``metaclass'' and ``boundary'' are withheld: both are consumed by the class
	machinery itself (see the caller), so forwarding them would hand
	object.__init_subclass__ a keyword nobody asked for and turn every
	``class E(Flag, boundary=KEEP)'' into a TypeError.

	A ``**splat'' in a class header carries no compile-time name, so it cannot
	be split against those two; it is forwarded whole via update:, and a splat
	that happens to carry ``metaclass'' would reach __init_subclass__.  Nothing
	in the corpus writes one -- the header form exists mainly for metaclass
	factories -- and the alternative, dropping it, would lose the keywords that
	ARE meant to travel.

	PyDict, and String keys, for the reasons CallAst spells out: kwargs are
	looked up with ``='' and user code expects ``kwargs['tag']'' to work."

	self printClassKeywordsDictOn: e withholding: #('metaclass' 'boundary')

]

{ #category : 'Grail-other' }
ClassDefAst >> printClassKeywordsDictOn: e withholding: someNames [
	"The class keywords other than someNames, as a kwargs expression -- ``nil''
	when none are left.  __init_subclass__ withholds ``metaclass'' and
	``boundary'' (see printClassKeywordsDictOn:); __prepare__ withholds only
	``metaclass'', because CPython's __build_class__ hands it every other
	keyword, ``boundary'' included -- EnumType.__prepare__ accepts it."

	| forwarded |
	keywords isNil ifTrue: [^ e nilLiteral].
	"With a ``**splat'' the names are known only at run time, so the split is
	made there, from the header's one dict (___hasKeywordSplat___)."
	self ___hasKeywordSplat___ ifTrue: [
		^ e paren: [
			e send: #'___classKeywords___:withholding:' env: 0
				to: [self ___emitImportlibOn___: e]
				with: {
					[e var: '___hdrKwAll___'].
					[e braceArray: (someNames asArray collect: [:nm | [e string: nm]])]}]].
	forwarded := keywords reject: [:kw |
		kw name notNil and: [someNames includes: kw name asString]].
	forwarded isEmpty ifTrue: [^ e nilLiteral].
	e paren: [
		e
			cascadeTo: [e paren: [e send: #new env: 0 to: [e var: 'PyDict']]]
			sends: (forwarded asArray collect: [:kw |
				kw name
					ifNotNil: [
						{#'at:put:'.
						 {[e string: kw name asString]. [e var: (self ___hdrTempForKeyword___: kw)]}.
						 0}]
					ifNil: [
						{#'___pyUpdate___:'.
						 {[e var: (self ___hdrTempForKeyword___: kw)]}.
						 1}]]) , {{#yourself. #(). nil}}]

]

{ #category : 'Grail-other' }
ClassDefAst >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: name;
		nextPut: $);
		yourself.

]

{ #category : 'Grail-code generation' }
ClassDefAst >> printQuotedString: aString on: aStream [
	"Emit aString as a Smalltalk string literal, escaping embedded single
	quotes by doubling them -- ClassBuildTextEmitter >> string:, which builds
	the literal in a local buffer and writes it with ONE nextPutAll:.

	NOT character-by-character onto aStream: aStream is a PrettyWriteStream
	whose nextPut: inserts indentCount tabs after every linefeed.  Writing
	char-by-char splices that indentation into any newline EMBEDDED in the
	literal -- e.g. a compiled method's source carrying a Python string
	constant like ``''a\nb''`` verbatim -- corrupting the value by one tab per
	nesting level when the class is defined inside try/for/if/... (test_iter
	test_writelines: a class whose __next__ returns ``str(i) + '\n''' inside a
	try block wrote ``\n\t'' instead of ``\n'')."

	(ClassBuildTextEmitter on: aStream) string: aString

]

{ #category : 'Grail-code generation' }
ClassDefAst >> printSmalltalkOn: aStream [
	"A Python `class X:` statement is an executable statement that
	creates a fresh class object on every execution.  We emit the GemStone
	equivalent inline: an ``importlib ___subclassOf:`` call that produces a
	gensym'd subclass, followed by a sequence of compileMethod: calls for each
	instance method, accessor, and the class-side value:value: instantiation
	method.

	This used to be gated on ``CallAst moduleClassBeingCompiled notNil'', with
	an eval/exec context falling back to a ``legacy dict-based
	representation'' that built a PythonClass (a SymbolDictionary of class
	attributes).  That fallback could never run: PythonClass.gs was never in
	install.gs's input list (it has since been deleted), so the class was
	never created -- the name was pre-declared as nil in the Python dictionary
	and stayed nil.  The emitted
	``PythonClass perform: #new env: 0'' therefore raised
	``a UndefinedObject does not understand #new'', a SMALLTALK error, so
	every ``exec(''class C: ...'')'' aborted uncatchably.  That was 30 of
	test_listcomps' 52 errors, whose harness execs each snippet in module,
	class AND function scope.

	The runtime path needs nothing the module compilation provides:
	``importlib ___subclassOf:'' and compileMethod: are runtime sends, and
	isModuleScopeClassDef already answers false without a module class, which
	selects exactly the bare-assignment emit an exec doit wants (the
	assignment lands in the doit's symbol-list scope, which builtins>>_exec:
	then reflects back into the caller's globals).  So a class defined by
	exec/eval is now the SAME kind of object as one defined in a module --
	real Smalltalk class, MRO, descriptors, isinstance -- rather than a
	second, shallower class model."

	"A CLASS STATEMENT NEEDS __build_class__, and under a ``__builtins__''
	override it may not have one.  CPython compiles ``class A: pass'' to a
	LOAD_BUILD_CLASS, which looks __build_class__ up in the code's builtins
	and raises ``NameError: __build_class__ not found'' when it is absent --
	so an empty __builtins__ forbids class definitions, which is most of the
	point of passing one.

	Grail does not route class creation through a builtin at all; it emits
	importlib sends directly, so there was nothing for the override to
	withhold.  The requirement is asserted explicitly instead, and only where
	it can apply: inside a doit whose builtins were replaced.

	THIS ONLY WORKS BECAUSE builtins NOW HAS THE NAME.  An override is very
	often a COPY of the real builtins -- a bare ``exec(src)'' inside a
	function gets one -- and while Grail listed __build_class__ in
	___builtinNamespaceNames___ without implementing it, every such copy came
	out without the name and this gate refused a class definition CPython
	allows.  It cost test_scope two tests the first time it was written."
	| e |
	e := ClassBuildTextEmitter on: aStream.
	self ___builtinsAreOverridden___ ifTrue: [
		e statementWithoutNewline: [
			e paren: [e send: #'___requireBuildClass___' env: 0 to: [e var: 'NameError']]].
		e space].
	"A CLASS NESTED IN A CLASS-BODY try / for / while / with.  Those
	statements are emitted verbatim under the class-body runtime class, and a
	class among them assigned its name as a bare variable that nothing
	declares -- an UNDEFINED SYMBOL, so the whole module failed to compile
	(uncatchable at module scope; a codegen-gap SystemError under exec).  The
	if-branch emit already builds such a class in a block temp and stores it
	into the enclosing class; this is the same emit, for the same reason."
	CallAst classBodyRuntimeClass notNil ifTrue: [
		(self ___directlyEnclosingClassDef___) ifNotNil: [:outer |
			e openValueBlockLine: {self ___stVarName___}.
			self printSmalltalkRuntimeWith: e.
			e newline.
			e statement: [
				e send: #'___classBodyDefinitionalStore___:put:' env: 1
					to: [e var: outer ___stVarName___]
					with: {[e symbol: (self ___manglePrivate___: name) asString]. [e var: self ___stVarName___]}].
			e closeValueBlockLine.
			e assertDepth: 0.
			^ self]].
	"The census's share of a module body (or doit) that is CLASS BUILD: the
	characters a module-scope class statement adds to the one text method, so
	the report can split ``initialize'' into class statements and the rest.
	A class nested in a class or a def is inside its outer statement's span."
	(importlib ___irCensusOn___
		and: [CallAst moduleBodyBeingCompiled == true
		and: [CallAst classBeingCompiled isNil
		and: [CallAst functionBeingCompiled isNil]]]) ifTrue: [
			| start |
			start := aStream position.
			self printSmalltalkRuntimeWith: e.
			importlib
				___irCensusNote___: (ModuleAst compilingDoitScope isNil
					ifTrue: [#'by:moduleBody:classBuild']
					ifFalse: [#'by:doit:classBuild'])
				module: importlib ___irCensusModuleName___
				def: name asString
				count: aStream position - start.
			^ self].
	^ self printSmalltalkRuntimeWith: e

]

{ #category : 'Grail-code generation' }
ClassDefAst >> printSmalltalkRuntimeOn: aStream [
	"The class build as Smalltalk TEXT on aStream -- see
	printSmalltalkRuntimeWith:, which writes it through a ClassBuildEmitter."

	self printSmalltalkRuntimeWith: (ClassBuildTextEmitter on: aStream)

]

{ #category : 'Grail-code generation' }
ClassDefAst >> printSmalltalkRuntimeWith: e [
	"Emit code that, at run time, creates a fresh Smalltalk class for
	this Python class definition and installs its methods.  Method
	source strings are produced now (under a saved class-compile
	context), then embedded as Smalltalk string literals in
	compileMethod: calls in the emitted code.

	Written through ``e'', a ClassBuildEmitter, so that the one emitter can
	have two outputs: today ClassBuildTextEmitter, the Smalltalk text this
	method always wrote, byte for byte.  The helpers it calls take ``e'' too,
	so nothing here or below writes the text directly; ``clsVar'' reads the
	class variable (``___stVarName___'', asked at each use as before)."

	| methodDefs classMethodDefs staticMethodDefs selfParam
	  funcNames varargsFuncNames
	  methodSources fixedArityForwarderSources classMethodSources staticMethodSources
	  classFixedArityForwarderSources
	  lastByKey classLastByKey
	  initMethod initSelector classAttrs allClassInstVars staticFuncNames savedStaticFuncNames savedIsModuleScope savedDynamicLocals decoratorScope propertyFuncNames savedPropertyFuncNames
	  savedClass savedFuncNames savedVarargsFuncNames
	  savedSelfParam savedClassAttrNames settersByName decoratedProps descriptorDefNames
	  slotNamesOrdered slotNameSet mangledSlotNames savedBackingInstVars
	  inferredSlotNames inferredSlotNameSet savedInferredSlotNames allMangledSlotNames
	  slotPropertyNames accessorInferredNames accessorPairsWanted renamedPairsOrdered declaresTransient
	  savedInBodyEmit savedBoundNames savedNestedNames
	  savedCapturedNames savedCapturedWriteNames
	  siblings savedConditionalNames decoratedFuncNames savedDecoratedFuncNames
	  metaclassKw savedAliasTargets savedNeedsClassCell savedNeedsClassDict savedCellMethodNames
	  savedCellRebindable moduleCellKey savedModuleCellKey localCellKey savedLocalCellKey savedModuleReceiver bodyModuleReceiver savedBodyModuleReceiver
	  savedEnclosingClassCtx savedScopeForMethods savedScopeForBody
	  savedMethodBodyEmit savedMethodDynamicLocals readInOrder earlyDecorated
	  defsTakingANameInOrder namesTakenByDefs deletedNames ownModuleScope
	  clsVar superclass entryDepth callerDecorates bindsModuleHere bindsCellHere callerGuards |
	clsVar := [e var: self ___stVarName___].
	entryDepth := e depth.
	"Built as an IR helper whose CALLER applies the class decorators (#2387,
	ClassBuildIREmitter >> leavesDecoratorsToCaller): the helper answers the
	UNDECORATED class, and the decorators, the closure cells' second emit and
	the binding are the caller's.  False on the text arm, whose emit is
	unchanged by it."
	callerDecorates := e leavesDecoratorsToCaller.
	"Built as the IR helper of a MODULE-LEVEL class statement (P4.4b,
	ClassBuildIREmitter >> leavesModuleStatementToCaller): the canonical-class
	probe and its guard, the end-of-build mark, the register, the overlay reset
	and the module binding are the statement's, around the helper send
	(ClassDefAst >> ___emitIRModuleClassStatementOn___:).  False on the text
	arm, whose emit is unchanged by it."
	callerGuards := e leavesModuleStatementToCaller.
	"Built as the IR helper of a DOIT's class statement (P5.4,
	___emitIRDoitClassStatementOn___:): the statement binds the name, in the
	doit's scope or, declared ``global'', its globals, from what the helper
	answers -- which must then be the class."
	bindsModuleHere := self ___bindsClassNameToModule___
		and: [callerDecorates not and: [callerGuards not
		and: [(ModuleAst ___irBuildingDoit___ and: [self ___isDoitScopeClassDef___]) not]]].
	"``nonlocal C; class C: ...'' in a method of a function-local class, or in
	a def nested in one: the function's C, through the class's setter cell
	(#2332) -- a bare ``C := ...'' named an undeclared temp.  Asked before this
	class becomes classBeingCompiled, and registered on the ENCLOSING class,
	whose setter it is.  The text arm only: the IR helper binds its own temp
	and answers it, and its caller makes the store (___emitIRStatementOn___:)."
	bindsCellHere := bindsModuleHere not
		and: [(e isKindOf: ClassBuildTextEmitter)
		and: [self ___nameStoreRoutesToClassCell___: (self ___manglePrivate___: name) asSymbol]].
	bindsCellHere ifTrue: [
		CallAst addCapturedWriteName: (self ___manglePrivate___: name) asSymbol].
	"Every class-body statement is emitted as text, wherever the class is:
	inline in a module body or doit, inside a method's text, or under a
	method-local class's IR helper."
	importlib ___irCensusOn___ ifTrue: [
		importlib ___irCensusStatements: body body prefix: 'cs:' def: name asString].
	methodDefs := self instanceMethodDefs.
	earlyDecorated := IdentitySet new.
	classMethodDefs := self classMethodDefs.
	staticMethodDefs := self staticMethodDefs.
	selfParam := self selfParameterName.
	funcNames := IdentitySet new.
	staticFuncNames := IdentitySet new.
	"``classBeingCompiled'' must already name THIS class while the name sets
	are collected: ___mangledName___ mangles through it (AbstractNode >>
	___manglePrivate___: reads it), and it was not set until well below --
	so every set was filled with UNMANGLED names while the call sites, emitted
	later with it set, asked for the MANGLED one.  classSelfSendSelector's
	membership test then missed, and every private-method call fell off the
	direct-send fast path onto the far heavier ___pyAttrLoad___ route.  That
	is a stack-depth regression, not just a slow path: a private recursion
	bottomed out at depth 400 where the public equivalent reached 1137, and it
	died with an uncatchable ``cross frame of C primitive'' instead of raising
	RecursionError (test_richcmp MiscTest.test_recursion, whose UserList
	comparison chain runs through UserList.__eq__ -> self.__cast()).
	Saved and restored by the existing savedClass handling below."
	savedClass := CallAst classBeingCompiled.
	"How the code this statement stands in reaches its module, which is how a
	function-local class's BODY, run as that code, reaches it too
	(CallAst class >> moduleReceiver, #2586): what that code was told, else
	``self'' outside any class -- a module's own def."
	bodyModuleReceiver := CallAst moduleReceiver
		ifNil: [savedClass isNil ifTrue: [#self] ifFalse: [nil]].
	CallAst classBeingCompiled: name asSymbol.
	staticMethodDefs do: [:def | staticFuncNames add: def ___mangledName___ asSymbol].
	varargsFuncNames := IdentitySet new.
	decoratedFuncNames := IdentitySet new.
	propertyFuncNames := IdentitySet new.
	methodDefs do: [:def |
		funcNames add: def ___mangledName___ asSymbol.
		"A def that compiles to the varargs ``_name:kw:`` form (complex
		signature, or __init__ which is forced to varargs so it can bind
		keyword args) is marked so classSelfSendSelector dispatches via
		the varargs selector rather than a fixed-arity send into thin air."
		def compilesAsVarargs ifTrue: [
			varargsFuncNames add: def ___mangledName___ asSymbol
		].
		"A WRAPPED def (@contextlib.contextmanager, a user decorator, ...)
		has a class-dict entry that is the decorator's RESULT, while the
		compiled selector is the raw function -- so a self.m() fast-path
		send would bypass the decorator entirely."
		def ___hasWrappingDecorator___ ifTrue: [
			decoratedFuncNames add: def ___mangledName___ asSymbol
		].
		"A @property is a STRUCTURAL decorator: its getter compiles to a plain
		unary method, which is what a READ of the attribute needs.  A CALL is
		the other case -- ``self.kind(n)'' fused into ``self kind: n'' is the
		property's SETTER selector, and a read-only property answers that by
		raising ``has no setter''.  Named here so classSelfSendSelector can
		decline, leaving the call to load the attribute and call what it
		answers, as CPython does."
		def ___isPropertyDef___ ifTrue: [
			propertyFuncNames add: def ___mangledName___ asSymbol
		].
	].
	"Track @classmethod-decorated funcs in the same name set so a
	self-send like ``cls.foo`` from another method resolves to a
	known function name (and uses the correct varargs/fixed-arity
	selector below)."
	classMethodDefs do: [:def |
		funcNames add: def ___mangledName___ asSymbol.
		def isSimplePositionalArgs ifFalse: [
			varargsFuncNames add: def ___mangledName___ asSymbol
		].
		"Extended to @classmethod defs as well.  This was previously held
		back because a class-side method was not reachable through an
		instance's ___pyAttrLoad___, so suppressing the fast path turned
		``self.cm0()'' into an AttributeError; that probe now exists, and
		a decorated classmethod is stored as a PyClassMethod descriptor
		which only the attribute path consults.  Without this, ``self.m()''
		still reached the RAW class-side method and bypassed the wrapper."
		def ___hasWrappingDecorator___ ifTrue: [
			decoratedFuncNames add: def ___mangledName___ asSymbol
		].
	].
	"Collection done -- put classBeingCompiled BACK to the outer value.
	It was set early only so ___mangledName___ could mangle through it.
	It must NOT stay set here: isModuleScopeClassDef answers false
	whenever classBeingCompiled is non-nil (that is its `nested inside
	another class' test), so leaving it set reports EVERY class as
	non-module-scope and routes every super() through the method-local
	closure-cell path -- which broke super().__init__ argument passing
	(werkzeug's Request lost `environ', taking out a whole SUnit shard).
	The real set, for the per-method codegen, happens further down."
	CallAst classBeingCompiled: savedClass.
	"Scan body for class-level simple assignments (`NAME = value`,
	or chained `A = B = value`).  Each declared name becomes a
	class-side attribute (Smalltalk classInstVar + class-side getter/
	setter)."
	classAttrs := self classBodyAttributes.

	"Stamp ``__doc__'': CPython lifts a class body's leading string literal
	into ``Cls.__doc__'', and a class with NO docstring has ``__doc__ ==
	None'' -- it does NOT inherit a base's (or object's) docstring.  Grail
	classes otherwise fell through to Object>>__doc__ and reported object's
	own docstring for every user class (test_enum test_doc_1..4 assert a
	docstring-less enum's __doc__ is None).  Inject it as a class attribute
	so it rides the existing getter+setter value-attr path -- and so a
	subclass with no docstring stamps its OWN None slot (classInstVars are
	per-class), shadowing a documented base exactly as CPython does.  Skipped
	when the body already assigns __doc__ itself -- or DEFINES it: a ``def
	__doc__'' is the later binding in CPython, docstring or not, and the
	injected one made the body's own reads answer the string, so
	SQLAlchemy's ``@__doc__.setter'' / ``@__doc__.classlevel'' hybrid
	(InstrumentedAttribute) raised at import.  A ConstantAst holding nil
	emits as the ``None'' singleton; a string ConstantAst emits an escaped
	literal."
	((classAttrs anySatisfy: [:p | p key == #'__doc__'])
		or: [self ___classBodyDefines___: #'__doc__']) ifFalse: [
		| docNode |
		docNode := self ___docString___ ifNil: [
			ConstantAst new 
				value: nil;
				kind: nil;
				yourself ].
		classAttrs := classAttrs copy.
		classAttrs addFirst: (#'__doc__' -> docNode)].

	"Python ``__slots__''.  ``slotNamesOrdered'' is the declaration-order slot
	list; ``slotNameSet'' the identity set the inference below is kept
	disjoint from.  A declared slot is a POSITION in the instance's indexed
	part, exactly like an inferred one (docs/Instance_Attribute_Indexed_Slots.md):
	the installer lays it out at run time from the class's ___pySlotLayout___
	and compiles the accessor pair, and every method-body ``self.x'' /
	``self.x = v'' is the SEND ``self ___pyattr_x___'' / ``self ___pyattr_x___:
	v'' -- so the class has no instVar shape an edit could fail to grow.  What
	a declaration adds over inference is the strictness markers and the
	``not in __dict__'' rule, below.

	The NAME-MANGLED spelling (``x'' → ``___slot_x___'') survives for one case:
	a class rooted at a KERNEL class (Exception, dict, ...) uses its indexed
	part for content, so there a declared slot is still a named instVar.  The
	names are passed to ___subclass___: unconditionally and Class >>
	___subclass___: drops them for a PythonInstance-rooted class, which is the
	only place the root is known.  Mangled so they never collide with a Python
	method parameter / local of the same name: Grail emits such locals as
	Smalltalk method temps, and a temp that shadows an instVar is a GemStone
	CompileError."
	slotNamesOrdered := self slotNames.
	slotNameSet := IdentitySet withAll: slotNamesOrdered.
	mangledSlotNames := slotNamesOrdered collect: [:n | '___slot_' , n asString , '___'].

	"INFERRED slots (GRAIL_INFERRED_SLOTS): every attribute this class's own
	instance methods assign through ``self'' gets a position and a pair too
	(see CallAst classInferredSlotNames and object class >>
	___grailInstallInferredSlots___:declared:properties:indexed:), non-strict:
	a name not inferred keeps going to dynamic-instVar storage exactly as
	before.  Empty when the flag is off, and empty for a class that declares
	__slots__ (___inferredSlotNames___): the reject: below is then a no-op
	kept for the shape."
	"GRAIL_ATTR_ACCESSORS (stage 3) runs the same inference for every class
	but lays out NO position of its own: ``accessorInferredNames'' is what gets
	an accessor pair (the installer compiles the DYNAMIC pair when the class
	gives the name no position), ``inferredSlotNames'' is the subset that also
	gets a position -- non-empty only with GRAIL_INFERRED_SLOTS.  The emit
	sites (CallAst classInferredSlotNames) see the accessor set."
	accessorInferredNames := self ___inferredSlotNames___.
	accessorInferredNames := accessorInferredNames reject: [:n | slotNameSet includes: n].
	inferredSlotNames := (importlib ___inferredSlotsEnabledForSource___: CallAst sourcePath)
		ifTrue: [accessorInferredNames]
		ifFalse: [OrderedCollection new].
	"The PAIR (getter + setter, and the method bodies' ``self ___pyattr_x___''
	sends) is for user sources only; a BUNDLED source (grailDir/src/python)
	gets a getter alone through the read-accessor line below, and its method
	bodies keep today's dynamic-instVar shapes -- see importlib class >>
	___attrAccessorsEnabledForSource___:."
	accessorPairsWanted := (importlib ___inferredSlotsEnabledForSource___: CallAst sourcePath)
		or: [importlib ___attrAccessorsEnabledForSource___: CallAst sourcePath].
	inferredSlotNameSet := accessorPairsWanted
		ifTrue: [IdentitySet withAll: accessorInferredNames]
		ifFalse: [IdentitySet new].
	"A DECLARED slot is always an accessor send, flag or no flag, bundled
	source or not: its pair is compiled for every class that declares one."
	inferredSlotNameSet addAll: slotNamesOrdered.
	allMangledSlotNames := mangledSlotNames.
	slotPropertyNames := ((importlib ___inferredSlotsEnabledForSource___: CallAst sourcePath)
			or: [importlib ___attrAccessorsEnabledForSource___: CallAst sourcePath])
		ifTrue: [self ___propertyNamesForSlots___]
		ifFalse: [OrderedCollection new].

	"Push the class-compile context that the per-method codegen reads
	(CallAst consults these to decide how to dispatch self-sends,
	etc.).  Save outer values so a class nested in another class
	restores correctly.  ``savedClass'' is NOT re-captured here: it was
	already taken further up, before classBeingCompiled had to be set early
	for the name-mangling collection, and re-taking it now would save THIS
	class instead of the enclosing one."
	savedFuncNames := CallAst classFunctionNames.
	savedVarargsFuncNames := CallAst classVarargsFunctionNames.
	savedClassAttrNames := CallAst classAttrNames.
	savedSelfParam := CallAst selfParameterName.
	savedInferredSlotNames := CallAst classInferredSlotNames.
	savedBackingInstVars := CallAst classBackingInstVarNames.

	"Capture module-scope-ness NOW, BEFORE classBeingCompiled is set to
	this class below: isModuleScopeClassDef returns false when
	classBeingCompiled is non-nil (its ``nested inside another class''
	test), so reading it after the set would report EVERY class as
	non-module-scope and route every super() through the method-local
	closure-cell path."
	savedIsModuleScope := CallAst classDefIsModuleScope.
	CallAst classDefIsModuleScope: self isModuleScopeClassDef.
	ownModuleScope := CallAst classDefIsModuleScope.
	"A module-scope class stores a ``__class__'' cell on itself (below, after
	___grailBeginClassBuild___), and its methods read their class from it
	(#2388).  A nested class resets it, so its own methods are not taken for
	this class's."
	savedModuleCellKey := CallAst moduleClassCellKey.
	moduleCellKey := (CallAst classDefIsModuleScope == true
			and: [CallAst moduleClassBeingCompiled notNil])
		ifTrue: [self ___moduleClassCellKey___]
		ifFalse: [nil].
	CallAst moduleClassCellKey: moduleCellKey.
	"A METHOD-LOCAL class -- in a function, in another class's body, or in
	exec'd source -- stores a ``__class__'' cell keyed by its statement too,
	which ``__class__'' and zero-argument super() in its methods read instead of
	the name-binding cell (CallAst class >> localClassCellKey says why).  The
	condition is the one the readers' method-local branch tests
	(CallAst class >> ___printClassObjectOn___:cellSelector:)."
	savedLocalCellKey := CallAst localClassCellKey.
	localCellKey := (CallAst classDefIsModuleScope == false
			or: [CallAst moduleClassBeingCompiled isNil])
		ifTrue: [self ___moduleClassCellKey___]
		ifFalse: [nil].
	CallAst localClassCellKey: localCellKey.
	"A FUNCTION-LOCAL class's methods read their module's names on the module
	instance its class statement ran in, which the statement records on the
	class (___emitDefiningModuleRecordOn___:), not on the session's instance of
	the module class (CallAst class >> moduleReceiver, #2586).  Every other
	class's methods keep that instance.  The body is set below."
	savedModuleReceiver := CallAst moduleReceiver.
	CallAst moduleReceiver: (self ___recordsDefiningModule___
		ifTrue: [#definingModule] ifFalse: [nil]).

	"classBeingCompiled is only used as a non-nil marker here; the
	actual class doesn't exist until the emitted code runs."
	CallAst classBeingCompiled: name asSymbol.
	"A METHOD BODY is not a class body.  CPython compiles a class-body read to
	LOAD_NAME and a method-body read to LOAD_FAST/LOAD_GLOBAL, so the
	class-body probes -- inClassBodyValueEmit and the locals()/vars() gate it
	carries -- must be OFF while the method sources below are generated.
	They already are for a module-scope class, because nothing outside a class
	body ever sets them.  For a class NESTED in another class body they were
	not: the outer's emit turns both on before it reaches the nested classdef
	(see the attribute-value section further down), and the nested emit does
	not set its OWN values until after this point -- so the nested class's
	METHODS were generated under the OUTER class's flags.

	With a locals()/vars() call anywhere in the outer class (argparse's
	HelpFormatter._expand_help calls vars(action)), every name read in a
	nested class's method bodies then emitted

	    ((_Section @env1:___classBodyDynamicRead___: #'parent') ifNil: [...])

	whose receiver is the nested class's BLOCK TEMP, invisible to the runtime
	compileMethod: that compiles the method source against the symbol list.
	Every such method failed to compile (CompileError 1001, ``undefined symbol
	_Section'') and was replaced by the codegen-gap stub, so calling it raised
	``Grail could not compile this method''.  argparse's
	HelpFormatter._Section and _SubParsersAction._ChoicesPseudoAction are two
	live examples; the probe was also plain wrong there, since it let a
	class-body dynamic name outrank a method LOCAL."
	savedMethodBodyEmit := CallAst inClassBodyValueEmit.
	savedMethodDynamicLocals := CallAst classBodyDynamicLocals.
	CallAst inClassBodyValueEmit: false.
	CallAst classBodyDynamicLocals: false.
	CallAst classFunctionNames: funcNames.
	savedStaticFuncNames := CallAst classStaticFunctionNames.
	CallAst classStaticFunctionNames: staticFuncNames.
	CallAst classVarargsFunctionNames: varargsFuncNames.
	savedDecoratedFuncNames := CallAst classDecoratedFunctionNames.
	CallAst classDecoratedFunctionNames: decoratedFuncNames.
	savedPropertyFuncNames := CallAst classPropertyNames.
	CallAst classPropertyNames: propertyFuncNames.
	CallAst classAttrNames: (IdentitySet withAll: (classAttrs collect: [:p | p key])).
	CallAst selfParameterName: selfParam.
	CallAst classInferredSlotNames: inferredSlotNameSet.
	"The instVar set the method sources emitted below must not shadow
	with a method temp.  See CallAst >> classBackingInstVarNames."
	CallAst classBackingInstVarNames: self ___backingInstVarNames___.

	savedCapturedNames := CallAst classCapturedNames.
	CallAst classCapturedNames: IdentitySet new.
	"Whether a method body reads ``__class__'' is a question about THIS class,
	so a nested class statement must not inherit or clobber the outer answer."
	savedNeedsClassCell := CallAst classNeedsClassCell.
	CallAst classNeedsClassCell: false.
	savedNeedsClassDict := CallAst classNeedsClassDict.
	CallAst classNeedsClassDict: false.
	"Whether this class's cell can be REBOUND -- decided by a subtree walk here,
	before any method source is generated, because it cannot be discovered
	during the emit (see ___classCellIsRebindable___)."
	savedCellRebindable := CallAst classCellRebindable.
	CallAst classCellRebindable: self ___classCellIsRebindable___.
	savedCellMethodNames := CallAst classCellMethodNames.
	CallAst classCellMethodNames: IdentitySet new.
	savedCapturedWriteNames := CallAst classCapturedWriteNames.
	CallAst classCapturedWriteNames: IdentitySet new.
	"Each source is carried as ``{ selector. source. def-or-nil }'': the
	selector it compiles under, answered from the def that produced it (P4.5),
	never read back off the text, and the def whose OWN method the source is --
	nil for every companion, skip body and redirected accessor -- which is what
	the last-source rule compares with a registration (P4.6 D2,
	___emitClassBodySource___:key:at:last:classSide:emitter:).  The selector:
	___methodSourceSelector___ / ___moduleMethodSourceSelector___
	for a def's own method, the plain name for the skip bodies,
	``_<mangled>:kw:'' for a varargs companion, the
	redirected head for a deleter or redirected setter.  The emission loops
	key the IR install by it (``class>>'' + it on the class side), so it must
	be EXACTLY the selector the source compiles under: a registration whose
	IR build compiles under any other selector is then never installed."
	methodSources := OrderedCollection new.
	fixedArityForwarderSources := OrderedCollection new.
	classFixedArityForwarderSources := OrderedCollection new.
	classMethodSources := OrderedCollection new.
	staticMethodSources := OrderedCollection new.
	"This class's frame on the LEXICAL SCOPE STACK, for exactly the window in
	which classBeingCompiled names it.  Method BODIES are generated inside this
	window, so a class or def written in one reads its enclosing chain from here
	-- ``Outer.meth.<locals>.Inner'' needs Outer's frame to still be underneath
	meth's when Inner is emitted, and a single slot cannot hold both."
	savedScopeForMethods := CallAst ___pushScope___: self kind: #class name: name.
	[
		methodDefs do: [:def |
			| s savedSelfForIM |
			"Per-def receiver name: each method's FIRST parameter is its
			receiver (Python binds it to the instance regardless of what
			it is called), so switch selfParameterName per def -- the
			class-wide value (from __init__/`self` methods) mis-binds a
			``def __new__(cls, ...)`` body, leaving ``cls`` an
			UnboundLocal.  Mirrors the @classmethod loop below.  A def
			with no plain params (only *args/**kwargs) keeps the
			class-wide name."
			savedSelfForIM := CallAst selfParameterName.
			"...UNLESS the carried-over name is one this def binds ITSELF.
			A def with no plain positional has no self parameter, so the
			class-wide name is kept for its body -- but when that same name is
			this def's keyword-only, *vararg or **kwarg, every reference to the
			def's OWN parameter compiled to the RECEIVER instead.  ``def
			m(*args, a=1)'' in a class whose other methods start with ``a''
			returned self where the caller passed a=3 -- a silently wrong
			VALUE, not an error, which is the worst way for this to fail.

			nil in that case, so nothing in the body maps to the receiver --
			which is also what CPython has, the def having taken no self.

			...and nil too when the carried-over name belongs to an ENCLOSING
			FUNCTION beyond this class -- a method-local class whose def takes no
			positional and reads the enclosing method's ``self'':

			    def test_copy_reduce_ex(self):
			        class C(object):
			            def __reduce__(*args):
			                self.fail(...)      # the TEST's self

			CPython reads that ``self'' from the closure; mapping it to the
			receiver answered the C instance instead (test_copy's four
			__reduce__ / __reduce_ex__ hooks).  With the name unmapped the read
			goes through the class cell, as a @staticmethod's captured ``self''
			already does, and the IR path builds the def (it refused it as
			method:noSelfNamesReceiver for want of exactly this answer)."
			CallAst selfParameterName: (def allParameterNames isEmpty
				ifTrue: [
					(savedSelfForIM notNil
						and: [(def ___bindsOwnParameterNamed___: savedSelfForIM)
							or: [def ___enclosingFunctionLocalBeyondClass___: savedSelfForIM]])
							ifTrue: [nil]
							ifFalse: [savedSelfForIM]]
				ifFalse: [def allParameterNames first asSymbol]).
			[
				"A ``@requires_resource(res)''-decorated test method skips
				itself in a CPython run that does not enable res (regrtest's
				``-u''); Grail has no ``-u'' and drops this decorator, so for
				a resource it does not enable (FunctionDefAst class >>
				enabledTestResources) emit a self.skipTest(...) body in place
				of the real one -- the method stays discoverable under its
				plain selector but is counted as skipped, matching CPython."
				def isSkippedForItsResource
					ifTrue: [
						methodSources add: { def name asString.
							def generateResourceSkipSource. nil }]
					ifFalse: [
					def isCpythonOnlyDecorated
					ifTrue: [
						"A ``@cpython_only''-decorated test skips under an
						alternative Python implementation (see
						isCpythonOnlyDecorated); emit a skipping body."
						methodSources add: { def name asString.
							def generateCpythonOnlySkipSource. nil }]
					ifFalse: [
						s := PrettyWriteStream on: Unicode7 new.
						s markStartOfMethod.
						def generateMethodSourceOn: s.
						(self ___isRedirectedAccessor___: def)
							ifTrue: [
								"A property DELETER (``@x.deleter def x(self)'') is unary
								like the getter; emitting it as ``x'' would clobber the
								getter.  Redirect to ``___propDeleter_x'', invoked by
								object>>___pyAttrDelete___ for ``del obj.x''."
								"Every SETTER goes the same way, to ``___propSetter_x:'',
								because ``x:'' is also what the call ``obj.x(v)'' sends, and
								a DECORATED property's getter to ``___propGetter_x''; see
								___isRedirectedAccessor___:.  For a decorated property no
								``x:'' is compiled at all: paired with a getter, it would win
								every read and write over the property object that carries
								the decorated accessors (___decoratedPropertyNames___)."
								"The IR build installs under the same private name
								(___irRegisterInstanceMethod___:privateName:), so the accessor
								reads its class through the class statement's cell as
								the getter does.  Compiled from text, a module-scope
								class's accessor read ``__class__'' by NAME off the
								module, which a dataclass(slots=True) rebuild bound to
								the old class: ``del b.x'' saw A where the getter saw B."
								methodSources add: {
									self class ___redirectUnarySelectorIn: def ___methodSourceSelector___
										from: def ___mangledName___ asString
										to: (self ___redirectedAccessorNameFor___: def).
									self class ___redirectedSourceOn___: s def: def
										to: (self ___redirectedAccessorNameFor___: def).
									def }.
								self ___irRegisterInstanceMethod___: def
									privateName: (self ___redirectedAccessorNameFor___: def)]
							ifFalse: [
								s writeMapAsComment.
								methodSources add: { def ___methodSourceSelector___. s contents. def }.
								self ___irRegisterInstanceMethod___: def privateName: nil].
						"Keyword-call companion for a simple-positional instance
						method: a varargs ``_name:kw:'' forwarder so ``obj.m(a,
						kw=v)'' binds by name rather than DNU-ing (django calls
						view/handler methods with keyword arguments)."
						"A redirected accessor's companion forwards to, and is named
						after, its private selector: under the plain name it forwarded
						to ``x:'', which no longer runs the setter's body, and replaced
						the getter's own companion."
						def needsVarargsForwarder ifTrue: [
							| stem |
							stem := (self ___isRedirectedAccessor___: def)
								ifTrue: [self ___redirectedAccessorNameFor___: def]
								ifFalse: [def ___mangledName___ asString].
							methodSources add: { (CallAst varargsSelectorForName: stem) asString.
								def generateInstanceVarargsForwarderSourceNamed: stem. nil }].
						"The MIRROR of the above: fixed-arity entry points for a
						method that compiled as varargs, so a fixed-arity send
						reaches it.  Without them an override written
						``def m(self, x, flag=False)'' cannot replace a base
						``def m(self, x)'': base code calling ``self.m(x)'' emits
						``m:'', the override is only ``_m:kw:'', and the send
						silently finds the BASE.  See §9.35.

						Kept in a SEPARATE collection because these compile into
						their own method category, only where the superclass
						implements the selector.  See §9.36.

						Not for a redirected accessor: nothing sends it by arity, and
						``x:'' belongs to the property (___isRedirectedAccessor___:)."
						(def needsFixedArityForwarders
							and: [(self ___isRedirectedAccessor___: def) not]) ifTrue: [
							def fixedArityForwarderArities do: [:n |
								fixedArityForwarderSources
									add: (def fixedAritySelectorFor: n)
										-> (def generateInstanceFixedArityForwarderSource: n)]].
						"The plain getter of a property whose own compiles packed."
						(self ___isPackedPropertyGetter___: def) ifTrue: [
							methodSources add: { def ___mangledName___ asString.
								self ___packedPropertyGetterSourceFor___: def. nil }]]].
			] ensure: [CallAst selfParameterName: savedSelfForIM].
		].
		"@classmethod bodies use the same per-method source generator
		(both strip the first positional — ``self`` or ``cls`` — and
		the Smalltalk receiver IS the class for class-side methods, so
		``cls`` becomes the implicit ``self``).  Compile target is
		class-side; see the classSide: true emit further below."
		classMethodDefs isEmpty ifFalse: [
			classMethodDefs do: [:def |
				| s savedSelfForCM |
				"For each classmethod, switch ``selfParameterName'' to its
				own first argument (typically ``cls'') so NameAst maps
				body references like ``cls(...)'' and ``cls.X'' to
				Smalltalk ``self'' (which on a class-side method IS the
				class)."
				savedSelfForCM := CallAst selfParameterName.
				CallAst selfParameterName: (def allParameterNames isEmpty
					ifTrue: [#cls asSymbol]
					ifFalse: [def allParameterNames first asSymbol]).
				[
					s := PrettyWriteStream on: Unicode7 new.
					s markStartOfMethod.
					def generateMethodSourceOn: s.
					s writeMapAsComment.
					classMethodSources add: { def ___methodSourceSelector___. s contents. def }.
					"And the varargs ``_m:kw:'' entry an instance method gets, so a
					KEYWORD call through ``cls'' -- ``cls.m(x, a=1)'', which compiles
					to that send -- binds by name.  A classmethod compiled only its
					fixed-arity form, and the send was an uncatchable
					MessageNotUnderstood on the class: pydantic-settings'
					``cls.settings_customise_sources(cls, init_settings=..., ...)''
					left every BaseSettings model empty.

					A def whose only parameter is ``cls'' has one too, for the
					argument it refuses: ``cls.m(k=1)'' was that same uncatchable
					error, and an override's entry points for the argument counts
					of its base call this form (Behavior >>
					___grailCoverInheritedSpellings___).

					Never for __init_subclass__, whose
					``___init_subclass__:kw:'' is the packed body the subclass hook
					machinery (object class >> ___grailInitSubclass___:) calls."
					(def needsVarargsForwarder
						and: [def name asString ~= '__init_subclass__']) ifTrue: [
						classMethodSources add: { (CallAst varargsSelectorForName: def ___mangledName___) asString.
							def generateInstanceVarargsForwarderSource. nil }].
					"And the fixed-arity entry points an instance method gets (the
					MIRROR above, §9.35/§9.36), on the class side: a classmethod
					written ``def fromkeys(cls, it, value=None)'' compiles only to
					``_fromkeys:kw:'', so a fixed-arity send to the CLASS --
					``cls.fromkeys(x)'', which a direct call compiles to
					``fromkeys:'' -- found the BASE's ``fromkeys:'' and the
					override never ran (builtin_default_skips_the_override:
					dict.fromkeys, str.maketrans, int.from_bytes, datetime.now).
					Gated at runtime, as the instance ones are, on the METACLASS's
					superclass answering the selector."
					def needsFixedArityForwarders ifTrue: [
						def fixedArityForwarderArities do: [:n |
							classFixedArityForwarderSources
								add: (def fixedAritySelectorFor: n)
									-> (def generateInstanceFixedArityForwarderSource: n)]].
					"IR seam for @classmethods (cut 61), as for instance methods
					above: judged and registered HERE, with selfParameterName
					switched to the def's own receiver, so the snapshot the
					deferred build runs under maps ``cls'' to the Smalltalk
					receiver -- the class, on a class-side method.  Keyed
					``class>>'' + selector so a class-side and an instance-side
					method of one selector cannot collide in the per-class map."
					importlib ___irCensusOn___ ifTrue: [
						importlib ___irCensusNote___:
								('cm:' , ([def ___irIneligibilityReason___ ifNil: [#eligible]]
									on: Error do: [:ex | ex return: #'invariant:reasonProbeRaised']) asString) asSymbol
							module: (CallAst moduleNameBeingCompiled ifNil: ['?'])
							def: name asString , '.' , def name asString count: 1].
					(importlib ___irClassSeamEnabled___
						and: [importlib ___irAdmits___: def])
							ifTrue: [importlib ___irRegisterDef: def forClass: self
								name: 'class>>' , def ___irSelector___ asString
								classSide: true]
							ifFalse: [self ___irNoteUnregistered___: def].
				] ensure: [
					CallAst selfParameterName: savedSelfForCM.
				].
			]
		].
		"@staticmethod bodies have no implicit ``self``/``cls`` —
		first arg is a regular parameter.  Use the module-method
		source generator (no first-param strip).  Clear
		selfParameterName so the body's bare-name resolution still
		finds module-scope names (class-level dispatch context stays
		intact for ``ClassName.X'' references)."
		staticMethodDefs isEmpty ifFalse: [
			| savedSelfForSM |
			savedSelfForSM := CallAst selfParameterName.
			CallAst selfParameterName: nil.
			[
				staticMethodDefs do: [:def |
					| s |
					s := PrettyWriteStream on: Unicode7 new.
					s markStartOfMethod.
					def generateModuleMethodSourceOn: s.
					s writeMapAsComment.
					staticMethodSources add: { def ___moduleMethodSourceSelector___. s contents. def }.
					"And the varargs ``_m:kw:'' entry a @classmethod gets (above), for
					the same calls.  Not for __new__, whose ``___new__:kw:'' the
					allocator looks for."
					(def isSimplePositionalArgs
						and: [def compilesAsVarargs not
						and: [def isSmalltalkForwarder not
						and: [def name asString ~= '__new__']]]) ifTrue: [
						staticMethodSources add: { (CallAst varargsSelectorForName: def ___mangledName___) asString.
							def generateStaticVarargsForwarderSource. nil }].
					"The class-side fixed-arity entry points a @classmethod gets
					(above), counted over EVERY parameter: a static strips none.
					``@staticmethod def maketrans(x, y=None, z=None)'' in a str
					subclass compiled only ``_maketrans:kw:'', and ``cls.maketrans(a,
					b)'' found str's own ``maketrans:_:''."
					def compilesAsVarargs ifTrue: [
						(def fixedArityForwarderAritiesStrippingFirst: false) do: [:n |
							classFixedArityForwarderSources
								add: (def fixedAritySelectorFor: n)
									-> (def generateInstanceFixedArityForwarderSource: n)]].
					"IR seam for @staticmethods (cut 67): the module-form build onto
					the metaclass, judged and registered here with selfParameterName
					nil as the text has it; keyed ``class>>'' + selector like the
					classmethods, since both loops install class-side."
					importlib ___irCensusOn___ ifTrue: [
						importlib ___irCensusNote___:
								('cm:' , ([def ___irIneligibilityReason___ ifNil: [#eligible]]
									on: Error do: [:ex | ex return: #'invariant:reasonProbeRaised']) asString) asSymbol
							module: (CallAst moduleNameBeingCompiled ifNil: ['?'])
							def: name asString , '.' , def name asString count: 1].
					(importlib ___irClassSeamEnabled___
						and: [importlib ___irAdmits___: def])
							ifTrue: [importlib ___irRegisterDef: def forClass: self
								name: 'class>>' , def ___irSelector___ asString
								classSide: true]
							ifFalse: [self ___irNoteUnregistered___: def].
				]
			] ensure: [
				CallAst selfParameterName: savedSelfForSM.
			].
		].
	] ensure: [
		CallAst ___restoreScopeDepth___: savedScopeForMethods.
		CallAst inClassBodyValueEmit: savedMethodBodyEmit.
		CallAst classBodyDynamicLocals: savedMethodDynamicLocals.
		CallAst classBeingCompiled: savedClass.
		CallAst classFunctionNames: savedFuncNames.
		CallAst classStaticFunctionNames: savedStaticFuncNames.
		CallAst classDefIsModuleScope: savedIsModuleScope.
		CallAst moduleClassCellKey: savedModuleCellKey.
		CallAst localClassCellKey: savedLocalCellKey.
		CallAst moduleReceiver: savedModuleReceiver.
		CallAst classVarargsFunctionNames: savedVarargsFuncNames.
		CallAst classDecoratedFunctionNames: savedDecoratedFuncNames.
		CallAst classPropertyNames: savedPropertyFuncNames.
		CallAst classAttrNames: savedClassAttrNames.
		CallAst selfParameterName: savedSelfParam.
		CallAst classInferredSlotNames: savedInferredSlotNames.
		CallAst classBackingInstVarNames: savedBackingInstVars.
	].

	"Emit the GemStone subclass: call inline.  The encoded class name is
	computed now (a pure function of the Python name) and embedded as a literal
	symbol; ``inDictionary: nil'' keeps the class out of any SymbolDictionary --
	the variable being assigned is the sole handle.  Free-name resolution inside
	this class's methods goes through CallAst moduleClassBeingCompiled at
	codegen time (see NameAst >> isModuleScopeName:), so no per-class module
	reference needs to be stored on the new class.

	NO classInstVar per class attribute.  Every class attribute lives in the
	per-class ___dynInstVars___ holder and its accessor pair (compiled further
	below) reads and writes that, so the metaclass declares only the synthetic
	slots requested next.  A constant metaclass shape is what lets a rebuild
	reuse the class identity whatever attributes the edit added -- a metaclass
	can never grow a slot (docs/Class_Attribute_Single_Home.md).  The call goes
	through Class>>___subclass___:instVarNames:classInstVarNames:, which
	filters both name arrays against the parent's hierarchy so a slot the
	parent already declares is never a duplicate (rtErrAddDupInstvar)."
	allClassInstVars := OrderedCollection new.
	"The ONE classInstVar every generated class declares: ``___dynInstVars___'',
	holding the per-class attribute store (an Object whose dynamic instVars are
	the class dict; a Class refuses dynamicInstVarAt:put: itself).  Every class
	attribute -- the body's own, and the synthetic ``__module__'', ``__doc__'',
	``___bareAnnotatedFields___'', ``___annotatedFields___'' and ``__annotations__'' -- is an
	entry in it behind an accessor pair, so the metaclass shape is the SAME for
	every class from every creation site (here, type(), the functional Enum
	API), and a rebuild can always reuse the class identity.  See
	docs/Class_Attribute_Single_Home.md.  ___subclass___: filters the name when
	a Python parent already declares it; the subclass still has its own
	per-class slot, as any classInstVar is per-class storage."
	(allClassInstVars includes: #'___dynInstVars___') ifFalse: [
		allClassInstVars add: #'___dynInstVars___'].
	"Emit a single send to the ``___subclass___:...'' helper on Class.
	The helper filters the instVar and classInstVar name arrays
	against the parent's hierarchy before calling subclass:..., so the
	codegen here doesn't need to inline the block / temps / reject:
	expressions any more.  See Class >> ___subclass___:instVarNames:
	classInstVarNames: for the full filtering rationale (Python single
	instance __dict__ vs. Smalltalk per-class instVar slots).

	Wrap the parent expression in parentheses: when the parent is a
	keyword send like ``Typing @env1:___pyAttrLoad___: #'NamedTuple'''
	the unparenthesized form would merge the keywords with ours into
	one big selector (``___pyAttrLoad___:___subclass___:...'')."
	"Phase A: when this class def lands at module scope, the Python
	name has no static instVar to hold the class object — wrap the
	entire emit in a block that declares ``<name>'' as a Smalltalk
	temp, performs all class setup against that temp, and at the end
	stores the (possibly decorator-wrapped) class into the module
	instance via dynamicInstVarAt:put:.  For non-module-scope class
	defs (nested inside a function or another class) the existing
	bare-assignment emit works because the parser declares the
	enclosing scope's variable."
	"...and the SAME block is what declares the class body's codegen helper
	temps (``___t_N'').  A class body is a scope with a BlockAst of its own,
	so allocateTemp lands its temps there -- but ClassDefAst emits the body's
	statements one at a time, straight into the enclosing method, and never
	calls BlockAst >> printSmalltalkOn:, which is the only thing that declares
	them.  Every class-body construct needing a temp therefore named an
	undefined symbol and took the WHOLE module's compile down with it
	(CompileError 1001, uncatchable from Python): a chained comparison
	``1 < x < 10'', a comprehension filtered by one, a conditional expression
	over one.  So the block is opened whenever there are helper temps to
	declare, even when the class name itself needs no temp -- a class nested
	in a function or in another class body reaches this the same way, and
	Smalltalk block temps are visible to the nested blocks the body emits."
	"A class bound to a local of the enclosing def is built in a block temp of
	its own too, and bound only at the end (___buildsIntoBlockTemp___)."
	"Not for a ``global''-declared class whose caller decorates and binds it:
	the helper then builds it in its own method temp, which it answers."
	(bindsModuleHere or: [self ___classBlockNeedsTemps___
		or: [self ___buildsIntoBlockTemp___]]) ifTrue: [
		| temps |
		temps := OrderedCollection new.
		(bindsModuleHere or: [self ___buildsIntoBlockTemp___]) ifTrue: [
			temps add: self ___stVarName___].
		temps addAll: self ___classBodyHelperTemps___.
		temps addAll: self ___classHeaderTemps___.
		self ___keepsExecutionRecord___ ifTrue: [
			temps add: self ___executionRecordExpression___].
		e openValueBlock: temps.
	].
	(self isModuleScopeClassDef and: [callerGuards not]) ifTrue: [
		"Canonical-class fast path (docs/Persistent_Modules_and_Classes.md):
		probe the committed registry first -- a hit binds the final
		(post-decorator) object with ZERO compiles, so a warm import never
		touches the committed class.  The probe returns nil unless the
		feature flag is on AND this session verified the module's source
		hash, so with the flag off the guard body always runs and the emit
		is behaviour-neutral.  Living INSIDE the (possibly conditional)
		statement position keeps ``if cond: class C`` semantics: the probe
		only fires when the definition would have executed."
		e newline.
		e statement: [
			e assign: self ___stVarName___ from: [
				e send: #'___canonicalClassProbe___:name:' env: 0
					to: [e var: '___importlib___']
					with: {[e string: self ___enclosingModuleName___]. [e string: name asString]}]].
		e openIfTrue: [e send: #'==' env: nil to: clsVar with: {[e nilLiteral]}].
	].
	"Phase B: instance attributes live in dynamic-instVar storage on
	each instance (created on first write via ``dynamicInstVarAt:put:'').
	Instance instVarNames is therefore empty — no pre-declaration
	needed.  Class attributes (``class C: X = 1'') still allocate
	classInstVar slots because GemStone prohibits dynamic instVars on
	Behavior / Class receivers (error 2484); accessor/setter pairs
	keep the read/write path working for class-side attrs."
	"THE HEADER FIRST, once, before the class exists -- which is also where
	CPython evaluates it.  Inside the canonical guard, so a warm import that
	binds the committed class evaluates nothing, as before."
	self printClassHeaderOn: e.
	"Phase-1 canonical classes: a module-scope class definition mints
	through importlib ___canonicalSubclassOf: so a stale-source rebuild can
	reuse the committed class's IDENTITY (recompiling its methods in place;
	see docs/Persistent_Modules_and_Classes.md).  The helper falls back to
	___subclass___ when its feature flag is off, so this is behaviour-neutral
	by default.  Nested / method-local classes keep the direct ___subclass___
	path (minted fresh per execution, matching CPython)."
	"The BASES expression evaluates INLINE in the enclosing scope at
	classdef time -- a sibling method-local class (``class BaseEnum:
	... class MainEnum(BaseEnum):`` in a setUp) is a plain Smalltalk
	temp there.  classBeingCompiled is already pushed, so NameAst's
	closure-cell branch would otherwise hijack the base name into a
	___classCell___ read that was never stored (539 test_enum setUp
	errors, incl. ``class enum_type(date, Enum)`` on ``date``).  The
	DEDICATED inBasesEmit flag suppresses ONLY that branch -- flipping
	inClassBodyValueEmit here instead broke twilio (module-level base
	names took the class-body value branches)."
	superclass := [e paren: [
		| savedBasesFlag |
		savedBasesFlag := CallAst inBasesEmit.
		CallAst inBasesEmit: true.
		[self printSuperclassOn: e]
			ensure: [CallAst inBasesEmit: (savedBasesFlag == true)]]].
	"A header with bases asks the runtime which class to build on: a metaclass
	that is only called is handed the bases as written, and a base that is no
	class must not be subclassed (importlib class >>
	___storageBase:metaclass:bases:).  Every header with bases, not only one
	that names a metaclass: with no keyword, CPython takes the metaclass from
	the first base, and a first base that is no class can name a class that is
	only called (#3039).  The same bases __prepare__ is handed."
	bases notEmpty ifTrue: [
		| written |
		written := superclass.
		superclass := [e paren: [
			e send: #'___storageBase:metaclass:bases:' env: 0
				to: [self ___emitImportlibOn___: e]
				with: {
					written.
					[self ___emitHeaderMetaclassOn___: e].
					[e var: ((bases size = 1 and: [self ___hasStarredBase___ not])
						ifTrue: ['___hdrBases___']
						ifFalse: ['___hdrResolved___'])]}]]].
	"``___subclass___:'' is an env-1 method on Class (see Class.gs).
	The bare send used to work for built-in classes whose metaclass
	chain reached Class via env-0 dispatch, but Grail-built parents
	(e.g. ``click.UsageError'') have a metaclass chain that requires
	env-1 dispatch to find the inherited method."
	"The mangled ``__slots__'' names (see above).  ___subclass___: DROPS them
	for a PythonInstance-rooted class, whose declared slots are positions in
	the indexed part; for a kernel-rooted class they become named instVars, and
	it filters any the parent already declares so an inherited / re-declared
	slot reuses the parent's rather than duplicating it."
	e statement: [e assign: self ___stVarName___ from: [
		self isModuleScopeClassDef
			ifTrue: [
				"The parent expression becomes the first argument to
				___canonicalSubclassOf:; the Python dotted module name keys the
				registry (same key the probe and register epilogue use)."
				e paren: [
					e send: #'___canonicalSubclassOf:name:module:instVarNames:classInstVarNames:' env: 0
						to: [e var: '___importlib___']
						with: {
							superclass.
							[e symbol: (importlib ___asSmalltalkClassName___: name) asString].
							[e string: self ___enclosingModuleName___].
							[e symbolArray: allMangledSlotNames].
							[e symbolArray: allClassInstVars]}]]
			ifFalse: [
				e send: #'___subclass___:instVarNames:classInstVarNames:' env: 1
					to: superclass
					with: {
						[e symbol: (importlib ___asSmalltalkClassName___: name) asString].
						[e symbolArray: allMangledSlotNames].
						[e symbolArray: allClassInstVars]}]]].

	"Every class that declares __slots__ (in any form, even ``()'') gets an
	instance-side ``___pyHasSlots___'' marker.  The runtime attribute probes
	gate on it — by selector, so it works from any receiver including
	subclasses of built-ins (Exception, dict, ...) that are NOT
	PythonInstances, and is inherited so a subclass of a slotted class is
	covered too."
	"Marks a class as PYTHON-DEFINED.  The strictness walk needs to tell a
	Python class that declared no __slots__ -- which gives its instances a
	__dict__ and so forbids strictness below it -- from a Grail BUILTIN
	base such as property or a numbers ABC, whose instances carry no Python
	__dict__ and which CPython spells with __slots__ = () anyway."
	self
		emitCompileMethodOn: self ___stVarName___
		source: '___pyDefinedClass___
	^ true'
		category: 'Grail-Slots'
		env: 1
		classSide: false
		emitter: e.
	"The module instance a function-local class's methods read their module's
	names on, recorded before the first of them is installed: every
	generation of one binds it (___emitDefiningModuleRecordOn___:)."
	self ___emitDefiningModuleRecordOn___: e.

	"A body that ``del''s a name needs the dynamic-attr holder to EXIST before
	its attribute stores run.  The pair is compiled further down, after the
	attribute-value section, and that is normally fine: a store only reaches the
	holder when the accessor pair is missing, which for an ordinary class it is
	not.  A del removes the pair, so the re-assignment after it lands on the
	holder -- and found no ___dynInstVars___ accessor to store through, because
	the accessor had not been compiled yet.  ``class C: x = 1; del x; x = 2''
	failed with a doesNotUnderstand naming Grail's own internal selector.

	Emitted HERE as well, not moved: a class whose body has a runtime statement
	(a loop, try, with, or if) already gets the holder early through that path,
	so moving the single site would reorder every other class's emit for no
	reason.  Compiling the same method twice is idempotent and the initialiser
	is nil-guarded, so the later site is a no-op when this one has run -- which
	is what makes duplicating it safe (an UNGUARDED overwrite there is what once
	made a nested Outer.A vanish)."
	self ___classBodyDeletedNames___ isEmpty ifFalse: [
		self
			emitCompileMethodOn: self ___stVarName___
			source: '___dynInstVars___
	^ ___dynInstVars___'
			category: 'Grail-Class Attrs'
			env: 1
			classSide: true
			emitter: e.
		self
			emitCompileMethodOn: self ___stVarName___
			source: '___dynInstVars___: ___1
	___dynInstVars___ := ___1.'
			category: 'Grail-Class Attrs'
			env: 1
			classSide: true
			emitter: e.
		self ___emitHolderInitOn___: e].

	"...and for INFERRED slots too: the marker only gates value visibility
	(___pyAttrLoad___ / ___pyAttrStore___ / ___pyAttrDelete___ / __getstate__
	ask the slot index table); strictness is the separate ___pySlotsStrict___
	marker below, driven by the declaration alone."
	(self slotsValueAst notNil or: [inferredSlotNames isEmpty not]) ifTrue: [
		self
			emitCompileMethodOn: self ___stVarName___
			source: '___pyHasSlots___
	^ true'
			category: 'Grail-Slots'
			env: 1
			classSide: false
			emitter: e.
		"The per-class slot index table the runtime probes use (object >>
		___pySlotIndexFor___:), compiled once the class exists so the indices
		are the built class's own.  The installer line further down recompiles
		it once the layout holds this class's declared and inferred names; this
		early one serves a kernel-rooted class's named instVars."
		e statement: [e send: #'___grailCompileSlotIndexTable___' env: nil to: clsVar].
	].
	"A class that DECLARES __slots__ (in any form) says so separately: the
	strictness walk (object class >> ___pyStrictSlotsAllowed___) must not
	take a class whose slots are merely inferred for a slotted one."
	self slotsValueAst notNil ifTrue: [
		| declared |
		self
			emitCompileMethodOn: self ___stVarName___
			source: '___pyDeclaresSlots___
	^ true'
			category: 'Grail-Slots'
			env: 1
			classSide: false
			emitter: e.
		"...and which names, class-side, so a declared slot that shadows an
		ancestor's INFERRED attribute of the same name is reported as a slot
		(object class >> ___pyInferredSlotNames___ subtracts these)."
		declared := WriteStream on: String new.
		declared nextPutAll: '___pyDeclaredSlotNames___'; lf; nextPutAll: '	^ #('.
		slotNamesOrdered do: [:n | declared nextPutAll: ' #'''; nextPutAll: n asString; nextPutAll: ''''].
		declared nextPutAll: ' )'.
		self
			emitCompileMethodOn: self ___stVarName___
			source: declared contents
			category: 'Grail-Slots'
			env: 1
			classSide: true
			emitter: e.
		"...and whether they name ``__dict__'', which the list above leaves out
		(object class >> ___pyDeclaresDictSlot___)."
		self slotsDeclareDict ifTrue: [
			self
				emitCompileMethodOn: self ___stVarName___
				source: '___pyDictSlotDeclared___
	^ true'
				category: 'Grail-Slots'
				env: 1
				classSide: true
				emitter: e].
	].

	"Strict __slots__: when the class declares __slots__ as a recognized
	literal without a ``__dict__'' member, instances forbid any non-slot
	attribute and have no __dict__ (CPython semantics).  Emit an
	instance-side marker the runtime store / __dict__ paths consult via
	``self class whichClassIncludesSelector:'' (self is the instance there);
	subclasses inherit it so strictness propagates down a slotted chain."
	"Gated at CLASS-CREATION time on ___pyStrictSlotsAllowed___, not just on
	this class's own declaration: CPython drops the __dict__ only when the
	WHOLE mro declares __slots__, so a slotted class with a plain base still
	has one.  The base may live in another module, so only the runtime can
	answer that -- see PythonInstance class>>___pyStrictSlotsAllowed___."
	"With more than one base the Smalltalk chain names only the first, and a
	plain SECONDARY base gives instances a __dict__ just as a plain superclass
	does (``class C(Slotted, Plain): __slots__ = ()'', test_descr's
	test_slots_multiple_inheritance).  The secondary bases are merged in after
	this, so the resolved header bases are handed over instead."
	self slotsDeclaredStrict ifTrue: [
		| allowed |
		allowed := [
			(bases notNil and: [bases size > 1 or: [self ___hasStarredBase___]])
				ifTrue: [e send: #'___pyStrictSlotsAllowedOver___:' env: nil to: clsVar
					with: {[e var: '___hdrResolved___']}]
				ifFalse: [e send: #'___pyStrictSlotsAllowed___' env: nil to: clsVar]].
		e openIfTrue: [e paren: allowed].
		self
			emitCompileMethodOn: self ___stVarName___
			source: '___pySlotsStrict___
	^ true'
			category: 'Grail-Slots'
			env: 1
			classSide: false
			emitter: e.
		e closeIfTrue.
		"NOT allowed over a STRICT base: the base's true marker would be
		inherited, so this class says false itself -- ``class C(Slotted,
		Plain): __slots__ = ()'' has a __dict__ from Plain."
		e openIfTrue: [e paren: [
			e send: #'and:' env: 0
				to: [e paren: [e send: #'not' env: 0 to: [e paren: allowed]]]
				with: {[e block: [e send: #'___pyInheritsStrictSlots___' env: nil to: clsVar]]}]].
		self
			emitCompileMethodOn: self ___stVarName___
			source: '___pySlotsStrict___
	^ false'
			category: 'Grail-Slots'
			env: 1
			classSide: false
			emitter: e.
		e closeIfTrue.
	].

	"...and the MIRROR of that rule, which strictness-by-INHERITANCE got
	wrong in the other direction.  CPython gives a class a __dict__ unless
	the class ITSELF declares __slots__; inheriting from a slotted base
	does not suppress it.  Grail emitted ___pySlotsStrict___ once, on the
	slotted ancestor, and every descendant inherited the marker -- so a
	subclass declaring no __slots__ of its own was strict and could not be
	given an attribute at all:

	    class Base:
	        __slots__ = ()
	    class Sub(Base):
	        def __init__(self): self.x = 1   # AttributeError in Grail

	which is what stopped CPython's ipaddress.py, whose IPv4Network
	descends from a base spelled ``__slots__ = ()''.  A class that declares
	NO __slots__ therefore OVERRIDES the inherited marker with false.  The
	slot instVars themselves stay reachable -- ___pyHasSlots___ is still
	inherited, so an inherited slot name keeps writing the named instVar,
	as CPython's inherited slot DESCRIPTOR does -- only the ``no __dict__,
	reject everything else'' half is dropped.

	Gated at class-creation time on whether anything above actually
	implements the marker, so the ordinary class (nothing slotted anywhere
	in its chain) pays one selector lookup and compiles no extra method."
	"So does a class whose own __slots__ NAMES ``__dict__'': it asks for the
	__dict__ outright.  It declared __slots__, so the test above skipped it,
	and over a slotted base (``class Empty: __slots__ = ()'') it inherited the
	strict marker and had no __dict__ after all (#1658)."
	(self slotsValueAst isNil or: [self slotsDeclareDict]) ifTrue: [
		e openIfTrue: [e paren: [e send: #'___pyInheritsStrictSlots___' env: nil to: clsVar]].
		self
			emitCompileMethodOn: self ___stVarName___
			source: '___pySlotsStrict___
	^ false'
			category: 'Grail-Slots'
			env: 1
			classSide: false
			emitter: e.
		e closeIfTrue.
	].

	"Compile each instance method as a real env-1 method on the new
	class.  The source is embedded as a Smalltalk string literal.

	Each side's sources are emitted by ___emitClassBodySource___:key:at:last:
	classSide:emitter:, which applies the last-source rule for a key some def
	registered (P4.6 D2): lastByKey answers, per registration key, the position
	of the last source carrying it -- on the class side over the @classmethod
	sources and then the @staticmethod ones, the order they are emitted in."
	lastByKey := self ___lastSourceByKeyIn___: methodSources tag: 1 classSide: false
		into: Dictionary new.
	classLastByKey := self ___lastSourceByKeyIn___: classMethodSources tag: 2 classSide: true
		into: Dictionary new.
	self ___lastSourceByKeyIn___: staticMethodSources tag: 3 classSide: true
		into: classLastByKey.
	methodSources doWithIndex: [:src :i |
		self ___emitClassBodySource___: src key: (src at: 1) at: { 1. i } last: lastByKey
			classSide: false emitter: e].
	"The registration map's release moves past the @classmethod loop below
	(cut 61): forgetting the map here, as before, left every registered
	classmethod's install statement unemitted -- the text compiled and
	nothing counted the miss.

	The copiers no longer read an IR method's text (P2.3b): every one
	regenerates the method from its IR builder, so the class-side
	___irTextSources___ table this loop used to feed is gone.  (The install
	statement's own fallback literal stays until P4.6.)"

	"Fixed-arity forwarders into a varargs body (see §9.36), each GATED on the
	superclass actually implementing that selector -- which is the only case
	where one is needed, and the only case where it is safe.  Emitting them
	unconditionally cost 114 SUnit errors and 22 CPython-suite regressions
	through three unrelated mechanisms: the property getter/setter pair test,
	UnboundMethod's selector-by-arity lookup, and plain name collisions.  The
	gate is a RUNTIME test because the base class is a runtime object that
	codegen cannot see.

	Their own category as well, for readers that want the def and not its
	trampolines (UnboundMethod class >> ___isFixedArityForwarder___:on:).  That ``m:'' is
	no property SETTER is what the pragma in their source says: object >>
	___grailIsCallForwarder___:or:in:."
	fixedArityForwarderSources do: [:assoc |
		e openIfTrue: [e paren: [
			e send: #'___grailSuperImplements___:' env: nil to: clsVar
				with: {[e symbol: assoc key]}]].
		self
			emitCompileMethodOn: self ___stVarName___
			source: assoc value
			category: 'Grail-Fixed Arity Forwarders'
			env: 1
			classSide: false
			emitter: e.
		e closeIfTrue.
	].

	"Compile sibling-method aliases (``__lt__ = __eq__'') as real delegating
	instance methods, so operator dispatch and normal sends find them.  A
	class-attribute BoundMethod is invisible to ``a < b''s #__lt__: send and
	mis-binds when called through an instance (test_heapq test_cmp_err)."
	self ___classBodyMethodAliases___ do: [:assoc |
		{ self ___methodAliasSourceFor___: assoc key def: assoc value.
			self ___methodAliasKeywordSourceFor___: assoc key def: assoc value } do: [:src |
				self
					emitCompileMethodOn: self ___stVarName___
					source: src
					category: 'Grail-Method Aliases'
					env: 1
					classSide: false
					emitter: e]].

	"Compile each @classmethod onto the metaclass.  ``self`` inside
	the body refers to the class (matches Python's ``cls``), so the
	source generated for class methods is identical in shape to the
	instance-method source — only the compile target differs."
	"The class-side twin of the instance loop's IR install (cut 61):
	``importlib ___irInstallDef: <id> on: <cls> class or: ...''."
	classMethodSources doWithIndex: [:src :i |
		self ___emitClassBodySource___: src key: 'class>>' , (src at: 1) at: { 2. i }
			last: classLastByKey classSide: true emitter: e].
	"The @classmethods' and @staticmethods' fixed-arity forwarders, gated on the
	METACLASS: its superclass is the base class's metaclass, so the question is
	whether the base answers that selector on its class side."
	classFixedArityForwarderSources do: [:assoc |
		e openIfTrue: [e paren: [
			e send: #'___grailSuperImplements___:' env: nil
				to: [e paren: [e send: #'class' env: 0 to: clsVar]]
				with: {[e symbol: assoc key]}]].
		self
			emitCompileMethodOn: self ___stVarName___
			source: assoc value
			category: 'Grail-Fixed Arity Forwarders'
			env: 1
			classSide: true
			emitter: e.
		e closeIfTrue.
	].
	"Compile each @staticmethod onto the metaclass.  Body has no
	implicit ``self`` — generateModuleMethodSourceOn: (module form, no
	first-param strip) is what was used to build the source."
	"The IR install for a @staticmethod (cut 67) is class-side, like a
	classmethod's, and shares its keys: ``class>>'' + selector."
	staticMethodSources doWithIndex: [:src :i |
		self ___emitClassBodySource___: src key: 'class>>' , (src at: 1) at: { 3. i }
			last: classLastByKey classSide: true emitter: e].
	"After the LAST method loop (instance, class, static): the registration
	map is released only once every loop has read it (cut 61's lesson,
	extended to statics)."
	importlib ___irForgetClassDefIds___: self.

	"A @staticmethod / @classmethod that shadows a BASE's ordinary method needs
	an instance-side entry point too, or the base's own ``self.m(...)'' -- a
	plain Smalltalk send -- never reaches it (Behavior >>
	___grailInstallClassSideForwarders___).  Whether a base defines the name is
	a RUNTIME question, as for the fixed-arity forwarders above, so the call is
	emitted only for a body that has such defs and decides there."
	(staticMethodSources notEmpty or: [classMethodSources notEmpty]) ifTrue: [
		e statement: [e send: #'___grailInstallClassSideForwarders___' env: nil to: clsVar]].
	"And a def that overrides one taking other arguments answers for the argument
	counts of its base too."
	(staticMethodSources notEmpty or: [classMethodSources notEmpty
		or: [methodSources notEmpty]]) ifTrue: [
			e statement: [e send: #'___grailCoverInheritedSpellings___' env: nil to: clsVar]].

	"Compile a class-side unary accessor + 1-arg setter for each class
	attribute (``class Color: RED = 1'').  The pair is the PROTOCOL, not the
	storage: ___pyAttrLoad___ tells a value attribute (paired getter+setter,
	category Grail-Class Attrs) from a method (wrapped as a BoundMethod) by it,
	and so do ___classBodyValueAt___, the __set_name__ walk and the class
	__dict__ view.  Both halves go through the per-class ___dynInstVars___
	holder, so a class attribute needs NO classInstVar: an edit that adds one
	compiles a pair and stores into the holder on the reused class identity,
	where a per-attribute slot could not be grown on the metaclass and forced a
	re-mint that stranded every persisted instance
	(docs/Class_Attribute_Single_Home.md).

	That also retires the ``___cattr_<name>___'' backing-slot mangling: with no
	slot there is nothing for a reserved kernel class-object name (``name'',
	``format'') or a Smalltalk pseudo-variable (``true'', ``nil'') to coalesce
	with or to fail to declare -- the SELECTOR ``name'' lives in env 1 and never
	collided with Behavior>>name.

	The getter answers the RAW stored value, own holder first and then each
	superclass's (object >> ___classAttrOwnOrInherited___:), so an attribute a
	subclass does not redeclare reads the parent's CURRENT value -- CPython's
	one-dict-per-class MRO walk -- instead of a build-time copy.  Raw, because
	every reader of a pair applies the descriptor protocol itself.  The setter
	stores into the receiver's OWN holder through ___classHolderAttrStore___,
	the same door a decorator's rebinding and a conditional binding use.

	NOT FOR A BARE ANNOTATION.  ``x: int'' with no value binds nothing in
	CPython -- ``C.x'' is an AttributeError and ``hasattr(C, 'x')'' is
	False -- but a pair made it a class attribute holding Smalltalk nil, and
	every reader of a pair answered that nil: ``C.x'' was a raw
	UndefinedObject, hasattr was True, and typing's runtime protocols found
	an ``x'' on every instance of an annotated class.  The name still reaches
	___bareAnnotatedFields___, which is what NamedTuple and dataclasses read.

	NOR FOR A NAME A LATER DEF TAKES.  ``b = None'' and then ``def b(self)''
	leaves the class with the method alone, and a pair would answer for the
	name in its place (___defsTakingABoundName___).

	NOR FOR ``__name__'' OR ``__qualname__'', which the class reads from type
	whatever its body binds, NOR FOR ``__new__'', whose two selectors are the
	allocator's (ClassDefAst class >> ___hasNoAccessorPair___:)."
	defsTakingANameInOrder := self ___defsTakingABoundName___.
	namesTakenByDefs := (defsTakingANameInOrder collect: [:def | def ___mangledName___ asSymbol]) asIdentitySet.
	(classAttrs reject: [:pair |
		pair value isNil or: [(namesTakenByDefs includes: pair key asSymbol)
			or: [self class ___hasNoAccessorPair___: pair key]]]) do: [:pair |
		| attrName lf accessorSrc setterSrc |
		attrName := pair key asString.
		lf := Character lf asString.
		accessorSrc := attrName , lf
			, '	^ self ___classAttrOwnOrInherited___: #''' , attrName , ''''.
		self
			emitCompileMethodOn: self ___stVarName___
			source: accessorSrc
			category: 'Grail-Class Attrs'
			env: 1
			classSide: true
			emitter: e.
		"GRAIL_DIRECT_CALLS: the setter's selector ``attr:'' is also what a Python
		call ``Cls.attr(x)'' compiles to when the compiler cannot see that the
		receiver is a class.  On entry the setter asks whether this send is such a
		call (no Grail store in progress -- object class >>
		___grailClassAttrSetterDiverts___, whatever the flag says in the session)
		and then does what Python does: load the attribute and call it with the
		argument."
		setterSrc := attrName , ': ___1' , lf.
		"A PROTOCOL DUNDER's setter selector is also the PROTOCOL's own send:
		``__eq__ = object.__eq__'' compiles ``C class >> __eq__:'', and ``C == x''
		is exactly the send ``C __eq__: x''.  So comparing the CLASS stored x into
		C.__eq__ and answered C -- starlette's HTTPConnection binds that name, and
		typing then refused every subclass of Request (``Cannot inherit from plain
		Generic'') while every ABC check against Mapping went wrong.  Every real
		store arrives MARKED (object class >> ___grailPerformClassAttrSetter___:
		on:with:), so an unmarked send is the protocol acting on the class object,
		and it gets what the class would answer without this pair.

		This test comes BEFORE the GRAIL_DIRECT_CALLS divert below, and must:
		an unmarked protocol-dunder send is never a Python CALL, because
		CallAst keeps an explicit dunder call (``C.__eq__(x)'') on load-then-call
		(___directCallSelector___, exclusion 8).  With the divert first, ``C ==
		int'' was read as ``C.__eq__(int)'' and called object.__eq__ unbound,
		raising its arity TypeError (fastapi_walls' class_eq_assigned)."
		(self ___isProtocolDunderAttr___: attrName) ifTrue: [
			setterSrc := setterSrc
				, '	(___object___ @env0:___grailClassAttrStoring___) ifFalse: [^ super '
				, attrName , ': ___1].' , lf].
		setterSrc := setterSrc
			, '	(___object___ @env0:___grailClassAttrSetterDiverts___) ifTrue: [^ (self @env1:___pyAttrLoad___: #'''
			, attrName , ''') @env1:value: { ___1 } value: nil].' , lf
			, '	self ___classHolderAttrStore___: #''' , attrName , ''' put: ___1.'.
		self
			emitCompileMethodOn: self ___stVarName___
			source: setterSrc
			category: 'Grail-Class Attrs'
			env: 1
			classSide: true
			emitter: e.
	].
	"PUBLISH THE ENCLOSING CLASS before the re-push below overwrites the two
	slots that describe it.  Right here -- after the earlier restore and before
	line ``classBeingCompiled: name asSymbol'' -- classBeingCompiled and
	classDefIsModuleScope still name the class this one is nested in, and
	savedCapturedNames is that class's own captured set.  Nothing else in the
	body emit can recover them, which is why NameAst gets them from here.
	Needed because ``__class__'' in a class BODY is the ENCLOSING class, not the
	class being defined; see CallAst >> enclosingClassContext."
	savedEnclosingClassCtx := CallAst enclosingClassContext.
	"Only when a FUNCTION separates the two classes.  ``__class__'' is a free
	variable of the enclosing SCOPE, and a class body is not a scope names
	resolve through -- so a class body nested DIRECTLY inside another class body
	does not see the outer class and CPython raises NameError:
	    class Outer:
	        class Inner:
	            x = __class__          # NameError, not Outer
	inClassBodyValueEmit is still the OUTER value here (the re-push below sets
	it), so it answers exactly that question: true means we got here from a
	class body rather than through a method."
	CallAst enclosingClassContext: ((CallAst classBeingCompiled == nil
		or: [CallAst inClassBodyValueEmit == true])
		ifTrue: [nil]
		ifFalse: [Array
			with: CallAst classBeingCompiled
			with: (CallAst classDefIsModuleScope ~~ false)
			with: savedCapturedNames]).
	"Re-push the class compile context around the class-attribute
	value emit so NameAst can resolve in-body references like
	``def get_data(...); data = property(get_data)'' or
	``def first(); pair = (first,)'' to a BoundMethod whose receiver
	will be supplied as positional[1] at call time.  Without this
	push, ``first'' falls through to module-scope lookup and raises
	NameError at class-init time."
	CallAst classBeingCompiled: name asSymbol.
	"A function-local class's body runs as the code the statement stands in,
	and reaches its module as that code does (bodyModuleReceiver, #2586):
	classBeingCompiled alone would send it to the session's instance of the
	module class."
	savedBodyModuleReceiver := CallAst moduleReceiver.
	self ___recordsDefiningModule___ ifTrue: [
		CallAst moduleReceiver: bodyModuleReceiver].
	"...and the matching scope frame, so a class nested DIRECTLY in this body
	(emitted below, in the attribute-value section) reads ``Outer.Inner'' -- and
	the full chain, not just one level, when Outer is itself nested."
	savedScopeForBody := CallAst ___pushScope___: self kind: #class name: name.
	CallAst classFunctionNames: funcNames.
	"A SIBLING-METHOD ALIAS (``wrapped = m'') binds a class-body name like any
	other statement, but it is neither a class ATTRIBUTE (classBodyAttributes
	drops it on purpose) nor a def -- so a LATER class-body statement reading
	that name matched none of NameAst's class-body branches and fell all the
	way through to the module, raising NameError at class-init time:

	    class C:
	        def m(self): ...
	        wrapped = m
	        wrapper = staticmethod(wrapped)   -- name 'wrapped' is not defined

	That is what kept test_reprlib from importing at all.

	Published as alias -> ORIGINAL name rather than as a bare name set, so the
	read can answer the original's function object: in CPython both names hold
	one object, and reading the alias's own compiled forwarder instead would
	call correctly but compare unequal (``C.in_tuple[0] is C.m'')."
	savedAliasTargets := CallAst classMethodAliasTargets.
	CallAst classMethodAliasTargets:
		(IdentityKeyValueDictionary new
			addAll: (self ___classBodyMethodAliases___
				collect: [:a | a key -> a value ___mangledName___ asSymbol]);
			yourself).
	savedStaticFuncNames := CallAst classStaticFunctionNames.
	CallAst classStaticFunctionNames: staticFuncNames.
	CallAst classVarargsFunctionNames: varargsFuncNames.
	savedDecoratedFuncNames := CallAst classDecoratedFunctionNames.
	CallAst classDecoratedFunctionNames: decoratedFuncNames.
	savedPropertyFuncNames := CallAst classPropertyNames.
	CallAst classPropertyNames: propertyFuncNames.
	CallAst classAttrNames: ((IdentitySet withAll: (classAttrs collect: [:p | p key]))
		addAll: self ___standingNestedClassNames___;
		yourself).
	CallAst selfParameterName: selfParam.
	CallAst classInferredSlotNames: inferredSlotNameSet.
	"The instVar set the method sources emitted below must not shadow
	with a method temp.  See CallAst >> classBackingInstVarNames."
	CallAst classBackingInstVarNames: self ___backingInstVarNames___.
	savedInBodyEmit := CallAst inClassBodyValueEmit.
	savedBoundNames := CallAst classBodyBoundNames.
	savedNestedNames := CallAst classNestedClassNames.
	"Under the name each nested class BINDS, which is mangled for a private one
	 (``class __Inner'' in C binds _C__Inner) -- NameAst probes this set with
	 ___mangledId___, so a raw entry could never match a reference to it."
	CallAst classNestedClassNames: self ___standingNestedClassNames___.
	savedConditionalNames := CallAst classBodyConditionalNames.
	CallAst classBodyConditionalNames: self ___classBodyConditionalNames___.
	savedDynamicLocals := CallAst classBodyDynamicLocals.
	CallAst classBodyDynamicLocals: self ___classBodyCanBindDynamically___.
	CallAst inClassBodyValueEmit: true.
	"NESTED CLASSES (``class Outer: class A: ...``) store into the per-class
	holder, at their own source position in the attribute section (see
	emitNestedClass:on:), so the holder must exist before that section runs."
	"...and a class body that can bind DYNAMICALLY needs it just as much: a
	``locals()['x'] = 43'' for a name no statement mentions has no accessor pair
	to store through, so ___classBodyDefinitionalStore___ falls back to the
	holder -- which must already exist by the time the attribute section runs,
	not be compiled at the end of it."
	"...and so does a class-body WALRUS, for the same reason: ``z = (n := 7) + n''
	binds ``n'' from inside an attribute VALUE expression, where no accessor pair
	was ever declared for it, so the store lands in the holder."
	"The per-class ___dynInstVars___ holder is the ONE home of every class
	attribute (docs/Class_Attribute_Single_Home.md): the accessor pairs
	compiled below read and write it, a nested class / class-body ``if'' /
	locals() write / walrus stores into it directly, and a decorator's
	rebinding lands in it.  So the holder pair and the holder itself must exist
	BEFORE the first attribute value is evaluated -- unconditionally, and first.
	The pair is recompiled identically at the end of the emit (harmless).  The
	holder is created only when ABSENT: on a rebuild that reuses the class
	identity, ___grailResetClassNamespace___ has already emptied it, and an
	earlier part of the same rebuild may have stored into it."
	self
		emitCompileMethodOn: self ___stVarName___
		source: '___dynInstVars___
	^ ___dynInstVars___'
		category: 'Grail-Class Attrs'
		env: 1
		classSide: true
		emitter: e.
	self
		emitCompileMethodOn: self ___stVarName___
		source: '___dynInstVars___: ___1
	___dynInstVars___ := ___1.'
		category: 'Grail-Class Attrs'
		env: 1
		classSide: true
		emitter: e.
	self ___emitHolderInitOn___: e.
	"PRIVATE METHOD NAMES, for __name__ / __qualname__.  A private def binds
	 under its mangled selector and must still report the name it was written
	 with (``def __m'' -> C._C__m, __name__ '__m') -- see UnboundMethod class
	 >> ___pyDisplayNameOf___:forClass:, which reads this table.  Only defs that
	 were ACTUALLY mangled are listed, so a def written as ``_C__lit'' keeps its
	 spelling.  Emitted only when there is at least one."
	[ | pairs |
		pairs := OrderedCollection new.
		(self instanceMethodDefs , self classMethodDefs , self staticMethodDefs) do: [:def |
			def ___mangledName___ asString = def name asString ifFalse: [
				pairs add: def ___mangledName___ asString; add: def name asString]].
		pairs isEmpty ifFalse: [ | src |
			src := WriteStream on: String new.
			src nextPutAll: '___pyMangledDefNames___'; lf; tab; nextPutAll: '^ #('.
			1 to: pairs size by: 2 do: [:i |
				src nextPutAll: ' #'''; nextPutAll: (pairs at: i);
					nextPutAll: ''' '''; nextPutAll: (pairs at: i + 1); nextPutAll: ''''].
			src nextPutAll: ' )'.
			self
				emitCompileMethodOn: self ___stVarName___
				source: src contents
				category: 'Grail-Class Attrs'
				env: 1
				classSide: true
				emitter: e]] value.
	"___classHolderAttrStore___, not ___pyAttrStore___: this store is
	DEFINITIONAL and must land on the committed class.  ___pyAttrStore___
	diverts to the session overlay once the class is in the canonical set,
	which it already is on any REBUILD (the previous load registered it) --
	and ___resetClassAttrOverlay___, emitted just after the class-build
	guard, then wipes the overlay.  See object >> ___classHolderAttrStore___,
	whose method-decorator caller was bitten by exactly this."
	"PEP 695 TYPE PARAMETERS, as NAMES.  ``class A[T]'' must answer
	``(T,)'' from __type_params__, where T is a typing.TypeVar.

	The NAMES are stored, and the TypeVars are built on the first READ --
	which is the whole design, not an optimisation.  Materialising them here
	means importing typing while a class is being defined, and typing defines
	its own generic classes (``SupportsAbs[T]'', ``SupportsRound[T]''): the
	import re-enters itself and ForwardRef breaks, deterministically.  An
	earlier cut did it eagerly and had to be reverted for exactly that.

	Under a Grail-internal name, so it does not surface in __dict__ -- the
	holder walk excludes ``___...___''."
	(type_params notNil and: [type_params notEmpty]) ifTrue: [
		e statement: [
			e send: #'___classHolderAttrStore___:put:' env: 1 to: clsVar
				with: {[e symbol: '___typeParamNames___']. [e compactStringArray: type_params]}]].
	"Class-side ``___methodCodeTable___'' (method name -> PyCode), the __code__
	twin of the doc / signature / annotations tables.  A class-body def compiles
	to a Smalltalk METHOD and so cannot carry the def-time ``___pyCode___:''
	cascade that stamps a nested def's ExecBlock.

	Emitted HERE, before the class-attribute statements below, NOT beside its
	sibling tables at the end of the emit: a class body may READ a sibling def's
	code object while it runs -- ``callable_line =
	get_exception.__code__.co_firstlineno + 2'' is exactly the line that blocked
	test.test_traceback at import -- and the attr statements are emitted at that
	point, so a table compiled afterwards would not exist yet.  The table is a
	literal dict of compile-time constants, depending only on the class already
	existing, so it is safe this early."
	self emitMethodCodeTableOn: e className: name.
	"The ``___methodAnnotationsTable___'' (method-name -> annotate function;
	BoundMethod >> __annotations__ walks the superclass chain consulting it) is
	early for the same reason.  A class body DOES read a sibling def's
	annotations while it runs -- ``get_annotations(one, format=FORWARDREF)'' in
	test_annotationlib's GH-143831 test -- and compiled late the read found no
	table and answered {}.  Safe this early: the annotate blocks are BUILT when
	the table method runs and evaluate their names only when called."
	"NOT under inClassBodyValueEmit, which is on for the class body's own
	values here: the table compiles as a separate CLASS-SIDE method, where the
	enclosing function's temps do not exist.  With the flag on, an annotation
	naming an enclosing local (``def m(self, o: X)'' in a class inside a def)
	emitted a bare temp read, the table failed to compile, and every method of
	the class lost its annotations (test_typing
	test_get_type_hints_annotated_refs).  Off, NameAst reads such a name
	through the class cell as a method body does, and registers it so the cell
	is stored.  For the same reason it reaches its module as the class's
	methods do, not as the body does: in a function-local class the body's
	``self'' is the enclosing def's module instance, the table's is the class
	(CallAst class >> moduleReceiver, #2586)."
	[CallAst inClassBodyValueEmit: false.
	 self ___recordsDefiningModule___ ifTrue: [CallAst moduleReceiver: #definingModule].
	 self emitMethodAnnotationsTableOn: e className: name moduleScope: ownModuleScope]
		ensure: [
			CallAst inClassBodyValueEmit: true.
			self ___recordsDefiningModule___ ifTrue: [CallAst moduleReceiver: bodyModuleReceiver]].

	"The doc / signature / receiver / type-params / static tables and the
	synthetic ``__module__'' are early too, for one reason: a class body runs
	statements that READ a sibling def's metadata, and anything compiled after
	those statements does not exist yet when they run.  reprlib's
	recursive_repr copies __module__, __doc__, __qualname__ and
	__type_params__ onto its wrapper -- ``wrapper = recursive_repr()(wrapped)''
	in a class body (test_reprlib's MyContainer3) -- and read here late it
	copied the class NAME as __module__ and None as __doc__.  CPython's class
	body likewise opens with ``__module__ = __name__''.  Every table is a
	literal of compile-time constants, needing only the class to exist."
	"Same shape for inspect.signature: a class-side ``___methodSignatureTable___''
	(method-name -> parameter spec) that BoundMethod >> __signature_spec__ walks
	the superclass chain consulting.  A method compiles to a Smalltalk METHOD, not
	a block, so it cannot carry the def-time cascade a nested def does."
	self emitMethodSignatureTableOn: e className: name.
	"...and the default VALUES' store keys, for __defaults__ / __kwdefaults__."
	self emitMethodDefaultKeysTableOn: e className: name.
	"And the receiver name that table drops, so the UNBOUND read can put it
	back -- CPython's signature(Cls.method) shows ``self''."
	self emitMethodReceiverTableOn: e className: name.
	"And the same for docstrings.  A class-body def compiles to a Smalltalk
	METHOD, so it cannot carry the def-time ``___pyNamed___:doc:'' stamp a
	nested def does -- which left every method inheriting Object's own
	__doc__ and claiming to be documented as ``The base class of the class
	hierarchy...''."
	self emitMethodDocTableOn: e className: name.
	self emitMethodTypeParamsTableOn: e className: name.
	self emitStaticMethodTableOn: e className: name.

	"Compile the synthetic ``__module__'' accessor + setter on every
	class (unless the user already declared ``__module__'' in the
	class body — re._constants's PatternError sets ``__module__ =
	're''').  Holder-backed, like every class attribute.

	Nor when a def takes the name (``def __module__'', an ``@property'' of
	it; ___defsTakingABoundName___).  The pair answered for the name in the
	def's place, so the class's ``__dict__'' read the module name, and a
	metaclass's ``__module__'' property never reached its classes (#3252)."
	((classAttrs anySatisfy: [:p | p key == #'__module__'])
		or: [namesTakenByDefs includes: #'__module__'])
		ifFalse: [
			self
				emitCompileMethodOn: self ___stVarName___
				source: '__module__
	^ self ___classAttrOwnOrInherited___: #''__module__'''
				category: 'Grail-Class Attrs'
				env: 1
				classSide: true
				emitter: e.
			self
				emitCompileMethodOn: self ___stVarName___
				source: '__module__: ___1
	self ___classHolderAttrStore___: #''__module__'' put: ___1.'
				category: 'Grail-Class Attrs'
				env: 1
				classSide: true
				emitter: e.
			e statement: [e send: #'__module__:' env: nil to: clsVar with: {[
				self ___emitModuleNameValueWith___: e]}]]
		ifTrue: [
			"A body that rebinds ``__module__'' still starts with CPython's own
			``__module__ = __name__'', which a read before the rebinding sees
			(``m0 = __module__; __module__ = m0 + '.sub''', #2346).  Into the
			holder directly: the body's own accessor pair reads it from there,
			and a def that takes the name drops it (___classBodyDefTakesName___:)."
			e statement: [
				e send: #'___classHolderAttrStore___:put:' env: 1 to: clsVar
					with: {[e symbol: '__module__']. [self ___emitModuleNameValueWith___: e]}]].
	"A body that declares ``__module__'' global or nonlocal sends CPython's
	``__module__ = __name__'' to that binding (#3333).  The class still gets
	the module name above: type.__new__ supplies it from the caller's globals
	when the namespace has none, which is the same string."
	(self ___classBodyDeclaresElsewhere___: #'__module__') ifTrue: [
		self ___emitImplicitStoreElsewhere___: #'__module__'
			value: self ___moduleNameValueAst___
			on: e].


	"``___receiverlessMethods___'' is early for the SAME reason, and it is a
	call rather than a read that needs it: a class body may CALL a sibling
	zero-parameter def while it runs --

	    class _C:
	        def inner():
	            return 7
	        x = inner()

	-- and that call reaches UnboundMethod >> value:value:, which asks the
	table whether a receiverless invocation is allowed.  Compiled after the
	attribute statements, the table did not exist yet; an absent table answers
	false by design, so the call was refused with ``unbound method 'inner'
	must be called with an instance as the first argument'' even though the
	very same call SUCCEEDS from outside the body once the table lands
	(test_listcomps test_shadows_outer_cell and three siblings).  Like the
	code table it is a literal of compile-time constants and depends only on
	the class existing."
	self emitReceiverlessMethodTableOn: e className: name.

	"PEP 3115's ``__prepare__'': ask the metaclass for the mapping the body is to
	be executed in, BEFORE the attribute statements below run, because a
	namespace that watches the writes has to see them as they happen.  Answers
	nil -- every store then goes straight through -- unless the metaclass really
	supplies one.

	Emitted for EVERY class statement, not only one naming a metaclass: Grail's
	own metaclasses are Smalltalk, and an enum's namespace comes from ``Enum
	class'' rather than from a ``metaclass='' keyword.  The helper answers nil
	unless something really supplies a namespace, so an ordinary class pays one
	send and stores exactly what it did before.  A class that INHERITS a PYTHON
	metaclass is still not reached -- Grail does not install one as the Smalltalk
	metaclass, so there is nothing to ask.  See docs/Class_Body_Namespace.md.

	The metaclass expression evaluates in the scope ENCLOSING the class
	statement, like the boundary keyword and the decorators, so it is emitted
	under inDecoratorEmit."
	metaclassKw := keywords isNil
		ifTrue: [nil]
		ifFalse: [keywords detect: [:kw |
			kw name notNil and: [kw name asString = 'metaclass']] ifNone: [nil]].
	[ | savedDeco |
	savedDeco := CallAst inDecoratorEmit.
	CallAst inDecoratorEmit: true.
	"MARK THE BUILD, after the class is minted and before the body stores
	anything.  Closed beside ___canonicalClassRegister___.  For the whole
	cold-build region a store on this class then counts as DEFINITIONAL: on a
	FIRST build that is already true, because the class joins the canonical set
	only at registration, but on a REBUILD it is not -- the previous build put it
	there, which is how @dataclass's setattr ended up in a session overlay that
	___resetClassAttrOverlay___ wiped moments later."
	"UNCONDITIONAL, unlike the ___grailEndClassBuild___ that closes it, which
	sits in the module-scope-only guard-close block: ``isModuleScopeClassDef''
	is not yet true this early in the emit, so pairing on it here emitted
	nothing at all.

	An unpaired mark on a NESTED or local class is harmless by construction:
	___classAttrOverlayStore___ answers false before ever consulting the mark
	unless the class is in GrailCanonicalClassSet, and only a module-scope class
	is ever registered there.  So a leak cannot change any behaviour."
	e statement: [e send: #'___grailBeginClassBuild___' env: 1 to: clsVar].
	"THE ``__class__'' CELL of a module-scope class whose methods read it
	(moduleCellKey, decided with the methods above): the class itself, stored
	once, here -- after the mint and the build mark, so a rebuild's store is
	definitional and survives the overlay reset; before the body, the metaclass
	and __init_subclass__, any of which may call a method that reads it.  Not a
	``[C]'' block, as a method-local class's cell is: a canonical class's
	holder is committed, and a block would commit its home context.  Never
	stored again after the decorators: CPython's ``__class__'' is the class
	type.__new__ built, not what the decorators answer (#2388)."
	moduleCellKey isNil ifFalse: [
		e statement: [
			e send: #'___grailStoreClassCell___:' env: 1 to: clsVar
				with: {[e symbol: moduleCellKey]}]].
	"...and a METHOD-LOCAL class's, under its own statement key (localCellKey),
	when its methods read it.  Here a block over the class variable, as its
	name-binding cell is, so a method run during the body, the metaclass or
	__init_subclass__ reads the class being built -- and a metaclass that
	answers something other than a class (test_super's
	test___class___delayed) leaves a non-class here, which sends ``__class__''
	on to the injected cell, as before.  Replaced by the class itself once the
	metaclass has run (beside ___grailBindClassCell___ below), so the
	decorators, which assign the same variable, never reach it."
	(localCellKey notNil and: [CallAst classNeedsClassCell == true]) ifTrue: [
		e statement: [
			e send: #'___grailStoreClassCell___:put:' env: 1 to: clsVar
				with: {[e symbol: localCellKey]. [e block: clsVar]}]].
	"The record of which annotations ran starts empty with the body, as CPython's
	__conditional_annotations__ cell does (Python/codegen.c:1566-1569)."
	self ___keepsExecutionRecord___ ifTrue: [
		e statement: [e assign: self ___executionRecordExpression___ from: [
			e send: #'perform:env:' env: nil to: [e var: '___set___']
				with: {[e plainSymbol: 'new']. [e integer: 0]}]]].
	"CLOSURE CELLS, EARLIEST EMIT -- before the body runs.  A def in the class
	body that the body itself CALLS (``def mk(): return A'' then ``f = mk()'')
	reads the enclosing function's locals through these cells, as any method
	does, and the stores used to come only after the body: CPython answers the
	local, Grail raised ``cannot access free variable''.  The methods are
	compiled above, so the captured set is complete here.  PEP 695 needs it: a
	parameterised type alias in a class body is a scope function the body
	calls, reading the class's own type parameters."
	self
		___emitClosureCellStoresOn: e
		className: self ___stVarName___
		saved: savedCapturedNames
		savedWrite: savedCapturedWriteNames.
	"The names this class declares as @property, as a
	class-side method so the record is committed with the class -- a session
	stamp would not survive deployment.  A property compiles to an accessor
	pair that looks, from outside, exactly like a method with a default
	argument (both answer unary ``x'' and keyword ``x:''), so nothing else at
	run time can tell ``super().x'' -- a property, whose getter must run --
	from ``super().m'', a method to bind.  Super >> ___pyAttrLoad___: asks the
	nearest parent defining the name.

	Emitted BEFORE THE BODY RUNS, not with the other class-side records after
	it: ___grailNsBind___: reads it while the body executes, to hand a
	metaclass's namespace a property object for a @property def rather than
	the getter function.  It depends on the AST alone, so nothing it needs is
	missing this early."
	[:propNames |
	self instanceMethodDefs do: [:def |
		((def ___isPropertyDef___ or: [self ___startsAnAccessorChain___: def])
			and: [(propNames includes: def ___mangledName___ asSymbol) not])
			ifTrue: [propNames add: def ___mangledName___ asSymbol]].
	propNames isEmpty ifFalse: [
		| src |
		src := WriteStream on: String new.
		src nextPutAll: '___grailOwnPropertyNames___'; lf.
		src nextPutAll: '	^ #('.
		propNames do: [:nm |
			src nextPutAll: ' #'''; nextPutAll: nm asString; nextPut: $'].
		src nextPutAll: ' )'.
		self
			emitCompileMethodOn: self ___stVarName___
			source: src contents
			category: 'Grail-Class Attrs'
			env: 1
			classSide: true
			emitter: e]] value: OrderedCollection new.
	"The subset declared with the BUILTIN property (FunctionDefAst >>
	___isBuiltinPropertyDef___).  These get a property object, the rest a
	DynamicClassAttribute (UnboundMethod >> ___grailDeclaredDescriptorClass___):
	an ``@enum.property'' def compiles to the same accessor pair, but its
	__dict__ entry in CPython is no ``property''.

	Emitted before the body, beside ___grailOwnPropertyNames___, for the same
	reason: ___grailNsBind___: builds the namespace's descriptor while the body
	runs."
	[:builtinNames |
	self instanceMethodDefs do: [:def |
		((def ___isBuiltinPropertyDef___ or: [self ___startsAnAccessorChain___: def])
			and: [(builtinNames includes: def ___mangledName___ asSymbol) not])
			ifTrue: [builtinNames add: def ___mangledName___ asSymbol]].
	builtinNames isEmpty ifFalse: [
		| src |
		src := WriteStream on: String new.
		src nextPutAll: '___grailBuiltinPropertyNames___'; lf.
		src nextPutAll: '	^ #('.
		builtinNames do: [:nm |
			src nextPutAll: ' #'''; nextPutAll: nm asString; nextPut: $'].
		src nextPutAll: ' )'.
		self
			emitCompileMethodOn: self ___stVarName___
			source: src contents
			category: 'Grail-Class Attrs'
			env: 1
			classSide: true
			emitter: e]] value: OrderedCollection new.

	"__firstlineno__ and __static_attributes__, the two entries CPython 3.13's
	compiler adds to every class statement's namespace: the first line of the
	definition (its first DECORATOR's, when it has one) and the sorted names of
	``self.X'' stores in the body's functions (___staticAttributeNames___).
	Stored as the class's own attributes, which is what makes them readable,
	inheritable through the class chain and listed in __dict__; a type() class
	gets neither, as in CPython.  A body that declares ``__firstlineno__''
	global or nonlocal gets no entry either: the line goes to that binding
	(___emitFirstLinenoStoreElsewhere___:on:)."
	[ | firstLine attrs |
	firstLine := self beginLine.
	decorator_list isNil ifFalse: [
		decorator_list do: [:deco |
			((deco isKindOf: AbstractLocationNode) and: [deco beginLine notNil])
				ifTrue: [firstLine := firstLine min: deco beginLine]]].
	(self ___classBodyDeclaresElsewhere___: #'__firstlineno__')
		ifTrue: [self ___emitFirstLinenoStoreElsewhere___: firstLine on: e]
		ifFalse: [
			e statement: [
				e send: #'___classHolderAttrStore___:put:' env: 1 to: clsVar
					with: {[e symbol: '__firstlineno__']. [e integer: firstLine]}]].
	attrs := self ___staticAttributeNames___.
	e statement: [
		e send: #'___classHolderAttrStore___:put:' env: 1 to: clsVar
			with: {[e symbol: '__static_attributes__']. [
				e paren: [attrs isEmpty
					ifTrue: [
						e send: #'perform:env:' env: nil to: [e var: '___tuple___']
							with: {[e plainSymbol: 'new']. [e integer: 0]}]
					ifFalse: [
						e send: #'perform:env:withArguments:' env: nil to: [e var: '___tuple___']
							with: {[e plainSymbol: 'withAll:']. [e integer: 0]. [
								e compactBraceArray: {[
									e compactBraceArray: (attrs collect: [:nm | [e string: nm]])]}]}]]]}]] value.
	self ___emitQualnameStoreOn___: e.
	"__prepare__(name, bases, **kwds) is handed the header: the RESOLVED bases
	when there are several (the list the storage-base choice saw), the sole base
	as written (its substitution happens in ___subclass___, and the runtime
	reads the result back rather than asking the hook again), and every keyword
	but ``metaclass''."
	[e statement: [
		e send: #'___grailPrepareNamespace___:bases:keywords:' env: 1 to: clsVar with: {
			[self ___hasKeywordSplat___
				ifTrue: [
					e paren: [
						e send: #'___classKeyword___:in:' env: 0
							to: [self ___emitImportlibOn___: e]
							with: {[e string: 'metaclass']. [e var: '___hdrKwAll___']}]]
				ifFalse: [
					metaclassKw
						ifNil: [e nilLiteral]
						ifNotNil: [e var: (self ___hdrTempForKeyword___: metaclassKw)]]].
			[bases isEmpty
				ifTrue: [e emptyArray]
				ifFalse: [e var: ((bases size = 1 and: [self ___hasStarredBase___ not])
					ifTrue: ['___hdrBases___']
					ifFalse: ['___hdrResolved___'])]].
			[self printClassKeywordsDictOn: e withholding: #('metaclass')]}]]
		ensure: [CallAst inDecoratorEmit: (savedDeco == true)]] value.
	[
		"Python executes a class body top-to-bottom: a name is class-
		local only once its binding statement has run.  Build each
		body name's first binding position, then emit every attr value
		with classBodyBoundNames = the names bound strictly before it,
		so NameAst falls back to module scope for later siblings
		(``empty_values = list(validators.EMPTY_VALUES)'' before
		``def validators'' — django's Field)."
		| firstBinding storePositions storesSeen pendingStmts flushPendingBefore defaultsEmitted
		  pendingDefaults flushDefaultsBefore methodAttributeAssigns decoratedPropNames valueBindings |
		firstBinding := IdentityKeyValueDictionary new.
		valueBindings := self ___classBodyValueBindings___.
		defaultsEmitted := IdentitySet new.
		storePositions := IdentityKeyValueDictionary new.
		storesSeen := IdentityKeyValueDictionary new.
		"Each statement ANNOUNCES what it binds (___boundTargetNames___) and
		which attribute values it yields (classBodyAttributePairs); this scan
		only assigns positions.  A new binding form therefore becomes visible
		to later siblings by implementing those methods -- it does not have to
		be added to a list of isKindOf: tests here."
		body body doWithIndex: [:stmt :pos |
			"A BARE annotation (``x: int'', no value) binds nothing: CPython only
			records it in __annotations__, and a later read of ``x'' in the body
			or in an annotation goes past the class to the enclosing scope.
			Counted here, ``class C: bytes: int; x: bytes'' sent #bytes to a class
			that has no such accessor -- an uncatchable doesNotUnderstand on
			importing asgiref.typing (test___all__)."
			"Nor does a def the body binds as a VALUE (___classBodyValueBindings___):
			a read of its name is the dynamic read of a name a runtime statement
			binds, and counted here a call of it below took a later def of the
			name, the method, for it -- ``def f ...; first = f(None); del f; def f
			...'' called the second f."
			(((stmt isKindOf: AnnAssignAst) and: [stmt value isNil])
				or: [valueBindings includes: stmt]) ifFalse: [
				stmt ___boundTargetNames___ do: [:nm |
					(firstBinding includesKey: nm) ifFalse: [
						firstBinding at: nm put: pos]]].
			"EVERY store's position, in source order, so each one goes out at
			its own statement (``args_check = staticmethod(args_check)''
			rebinding a sibling def must see the def as already bound).
			Driven by the attribute pairs, not by the bound names, because a
			``def'' or a nested ``class'' binds a name but yields no attribute
			value and so must not move the position.

			One position per name -- the LAST store's -- is what this kept
			until #1677, and it emitted every store of a name assigned twice
			together, at the second one: ``D = 9; print(D); D = 10'' ran the
			print before either store and raised NameError.  classAttrs is
			collected from these same statements in this same order, so the
			Nth pair for a name is the Nth position recorded here
			(___storePositionOf___:in:seen:)."
			(self ___classBodyAttributePairsOf___: stmt) do: [:pair |
				(storePositions at: pair key asSymbol ifAbsentPut: [OrderedCollection new])
					add: pos].
		].
		"emittedChainValues: value-AST object -> the FIRST target key that
		emitted it.  A class-body chained assignment ``a = b = expr'' makes
		classBodyAttributes yield several pairs that all point at ONE value AST;
		emitting it once per target re-evaluates the RHS per name, which is wrong
		for an RHS with identity/side effects.  Block-wrapped only to add the
		temp without touching the method-level declaration."
		"The class-body statements the structural compile has no attribute pair
		for and yet CPython executes -- a ``global''-declared assignment, an
		assignment through a subscript, a ``del'' -- each emitted through its OWN
		printSmalltalkOn: (see ___classBodyOrderedRuntimeStatements___ for what
		qualifies and why).  Dropping them was silent in all three cases.

		Emitted in SOURCE ORDER, interleaved with the attribute stores below
		rather than in a pass after them.  A pass afterwards is what the
		``nonlocal'' writes use and it is wrong here: a later attribute that
		READS the name would see the pre-statement value.  ``global g; g = 2; y
		= g'' in a class body must leave y == 2 (test_listcomps
		test_explicit_global), and with a trailing pass it answered 1."
		pendingStmts := self ___classBodyOrderedRuntimeStatements___.
		deletedNames := self ___classBodyDeletedNames___.
		methodAttributeAssigns := self ___methodAttributeAssigns___.
		"Defs whose decorators run AT THE DEF, below -- see
		___defsDecoratedAtTheirPosition___."
		earlyDecorated := self ___defsDecoratedAtTheirPosition___.
		"A DECORATED property's accessors, each at its def too -- see
		___printDecoratedPropertyStep___:on:siblingNames:."
		decoratedPropNames := self ___decoratedPropertyNames___.
		"PARAMETER DEFAULTS, AT THE DEF -- where CPython evaluates them, once.  A
		class body that CALLS its own helper needs them stored by then: pygments'
		``def _make_begin_state(compound, _core_token=_core_token, ...)'' followed
		by ``root = _make_begin_state(False)'' (#1426).  Stored at the end of the
		body, as they were, the call found nothing, and the inline fallback --
		evaluated in the METHOD's scope -- raised NameError for the class-body name.

		Half a position on from the def, so after that statement and before the
		next.  Every attribute store goes out at its own statement, so by then each
		store above the def has run and none below it has: ``v = 1; def f(x, d=v);
		v = 2'' stores 1 as the default, as CPython does.  (While a name's stores
		all went out together at its last assignment, a default reading it had to
		wait for that one and read 2 -- #1677.)"
		pendingDefaults := OrderedCollection new.
		body body doWithIndex: [:stmt :pos |
			(self ___storesDefaultsFor___: stmt) ifTrue: [
				pendingDefaults add: (pos + (1/2)) -> (pos -> stmt)]].
		pendingDefaults := (pendingDefaults asSortedCollection: [:a :b | a key <= b key])
			asOrderedCollection.
		flushDefaultsBefore := [:limit |
			[pendingDefaults notEmpty and: [pendingDefaults first key < limit]]
				whileTrue: [
					| entry bound |
					entry := pendingDefaults removeFirst.
					bound := IdentitySet new.
					firstBinding keysAndValuesDo: [:nm :p |
						p < entry value key ifTrue: [bound add: nm]].
					CallAst classBodyBoundNames: bound.
					self ___emitDefaultStoresFor___: entry value value on: e className: name.
					defaultsEmitted add: entry value value]].
		flushPendingBefore := [:limit |
			[pendingStmts notEmpty and: [pendingStmts first key < limit]]
					whileTrue: [
						| entry stmt bound savedRuntimeClass |
						flushDefaultsBefore value: pendingStmts first key.
						entry := pendingStmts removeFirst.
						stmt := entry value.
						bound := IdentitySet new.
						firstBinding keysAndValuesDo: [:nm :p |
							p < entry key ifTrue: [bound add: nm]].
						CallAst classBodyBoundNames: bound.
						"``del x'' takes the class it unbinds from this flag, and so
						does every statement emitted VERBATIM here -- it is what
						makes AssignAst route a bare-NAME binding inside a class-body
						loop to the per-class definitional store instead of an
						undeclared block temp.  A global-declared ASSIGNMENT must NOT
						see it: it would route the store to the class instead of the
						module, which is the opposite of what the declaration asked
						for.  ``if'' has its own emit and sets nothing."
						savedRuntimeClass := CallAst classBodyRuntimeClass.
						(((stmt isKindOf: DeleteAst)
							or: [self ___isClassBodyRuntimeStatement___: stmt])
							and: [(valueBindings includes: stmt) not])
								ifTrue: [CallAst classBodyRuntimeClass: self ___stVarName___].
						[ | nonlocalTargets |
						nonlocalTargets := self ___classBodyNonlocalTargetNames___: stmt.
						(valueBindings includes: stmt)
							ifTrue: [
								"A def or class the body binds as a VALUE (#2402,
								#2430): built where it stands, and stored on the
								class through the definitional store, or for a name
								the body declared ``global'' or ``nonlocal'' in the
								module or the enclosing function."
								self ___emitClassBodyValueBinding___: stmt on: e]
							ifFalse: [
						nonlocalTargets isEmpty not
							ifTrue: [
								"A write to a name the body declared ``nonlocal'': it binds the
								ENCLOSING function's variable, not a class attribute, so the
								structural compile has nothing for it and dropped it whole --
								``nonlocal x; x += 1'' in a class body left the outer x untouched
								and produced no code at all (test_scope testNonLocalClass).

								Emitted through the statement's OWN printSmalltalkOn: in THIS
								enclosing scope, where the name is a real Smalltalk temp and
								``x := ...'' compiles.  classBodyRuntimeClass is deliberately not
								set for it -- the guard above sets that only for a delete or a
								runtime statement, and the flag routes bare-NAME bindings to the
								per-class store, which is the opposite of what a nonlocal wants.

								``__class__'' is not an ordinary nonlocal: CPython's is the implicit
								CLASS CELL of the enclosing scope's class, and writing it changes
								what every method of that class reads.  Grail has no temp for it --
								that is what ___nonlocalTargetIsAssignableHere___ refuses -- so the
								write is emitted against the cell instead."
								(nonlocalTargets allSatisfy: [:t | t id asSymbol == #'__class__'])
									ifTrue: [self ___emitNonlocalClassCellWrite___: stmt on: e]
									ifFalse: [
										(nonlocalTargets allSatisfy: [:t |
											self ___nonlocalTargetIsAssignableHere___: t id asSymbol])
											ifTrue: [
												e statementNode: stmt.
												self ___emitCarriedNonlocalWriteBack___: nonlocalTargets
													on: e]]]
							ifFalse: [
								(self ___isClassBodyNamespaceBinding___: stmt)
									ifTrue: [
										"A def is already compiled, so only its namespace
										binding goes out here.  A nested class is BUILT here,
										then bound: both at this name's own source position,
										so its header and a mapping see the body in order."
										(stmt isKindOf: ClassDefAst) ifTrue: [
											self emitNestedClass: stmt on: e.
											e newline].
										"A def over a name the body has bound takes it: what the
										name held goes now, once the def's own defaults have read
										it (``def b(self, x=b)'')."
										(defsTakingANameInOrder includesIdentical: stmt) ifTrue: [
											flushDefaultsBefore value: entry key + 1.
											CallAst classBodyBoundNames: bound.
											e statement: [
												e send: #'___classBodyDefTakesName___:' env: 1 to: clsVar
													with: {[e symbol: stmt ___mangledName___ asString]}]].
										e statementWithoutNewline: [
											e send: #'___grailNsBind___:' env: 1 to: clsVar
												with: {[e string: stmt ___mangledName___ asString]}].
										"A def a later statement reads gets its decorators
										here, as CPython applies them at the def (#1580)."
										(earlyDecorated includes: stmt) ifTrue: [
											e newline.
											stmt
												printMethodDecoratorsOn: e
												decorators: stmt applicableMethodDecorators
												className: self ___stVarName___
												siblingNames: (self ___decoratorScopeFor___: stmt
													base: (self ___classBodyDecoratorScopeWith___: classAttrs))].
										((stmt isKindOf: FunctionDefAst)
											and: [decoratedPropNames includes: stmt ___mangledName___ asSymbol]) ifTrue: [
												e newline.
												self ___printDecoratedPropertyStep___: stmt on: e
													siblingNames: (self ___decoratorScopeFor___: stmt
														base: (self ___classBodyDecoratorScopeWith___: classAttrs))]]
									ifFalse: [((stmt isKindOf: IfAst)
											and: [(self ___isClassBodyDeclaredNameStatement___: stmt) not])
										ifTrue: [self emitClassBodyIf: stmt on: e]
										ifFalse: [(methodAttributeAssigns includesIdentical: stmt)
											ifTrue: [self emitMethodAttributeAssign: stmt on: e]
											ifFalse: [e statementNode: stmt]]]]]]
							ensure: [CallAst classBodyRuntimeClass: savedRuntimeClass].
						e newline].
			flushDefaultsBefore value: limit].
		[:emittedChainValues |
		classAttrs do: [:pair | | pairPos |
			"Any pending statement that stands BEFORE this attribute in the
			source goes out first, so the attribute's value expression reads
			what that statement left.  An attribute whose position is unknown
			flushes nothing -- the ordering can only be honoured against a
			position."
			pairPos := (self ___storePositionOf___: pair key asSymbol in: storePositions
				seen: storesSeen) ifNil: [firstBinding at: pair key asSymbol ifAbsent: [nil]].
			pairPos ifNotNil: [:attrPos | flushPendingBefore value: attrPos].
			"pair value is nil for bare annotations (``x: int'' with no
			assignment) — skip the init emit; the slot stays nil until
			some later assignment fills it.  A plain unpack's pairs carry
			no value either: the statement itself runs, from the flush, and
			stores every name (#2365)."
			(pair value notNil and: [(self ___isClassBodyRuntimeUnpackAt___: pairPos) not]) ifTrue: [
				(emittedChainValues includesKey: pair value)
					ifTrue: [
						"A later target of a class-body chained assignment
						(``first = primero = auto()'').  Read the FIRST target's
						already-stored class attribute rather than re-emitting the
						RHS, so every name shares the single evaluation -- one
						GrailEnumAuto marker, which the enum builder then aliases.
						A name a later def takes has no accessor to read it with, nor
						does ``__name__'', ``__qualname__'' or ``__new__''."
						| readFirstTarget |
						readFirstTarget := [:name |
							((namesTakenByDefs includes: name asSymbol)
								or: [self class ___hasNoAccessorPair___: name])
								ifTrue: [e send: #'___classBodyDynamicRead___:' env: 1 to: clsVar with: {[e symbol: name asString]}]
								ifFalse: [e send: name env: nil to: clsVar]].
						(deletedNames includes: pair key asSymbol)
							ifTrue: [
								e statement: [
									e send: #'___classBodyDefinitionalStore___:put:' env: 1 to: clsVar
										with: {[e symbol: pair key asString]. [e paren: [
											readFirstTarget value: (emittedChainValues at: pair value)]]}]]
							ifFalse: [
								"Through the marked store helper, not a bare ``Cls attr: v'' send:
								under GRAIL_DIRECT_CALLS the class-attr setter treats an unmarked
								send as a Python call (see ___grailClassAttrSetterDiverts___)."
								self ___emitClassAttrStore___: pair key with: [e paren: [
									e send: #'___grailNsStore___:value:' env: 1 to: clsVar
										with: {[e string: pair key asString]. [e paren: [
											readFirstTarget value: (emittedChainValues at: pair value)]]}]]
									on: e]]
					ifFalse: [
						| myPos bound |
						emittedChainValues at: pair value put: pair key.
						myPos := pairPos.
						bound := IdentitySet new.
						myPos ifNotNil: [
							firstBinding keysAndValuesDo: [:nm :pos |
								pos < myPos ifTrue: [bound add: nm]]].
						CallAst classBodyBoundNames: (myPos isNil ifTrue: [nil] ifFalse: [bound]).
						"Through the class-body namespace, when there is one: the
						value is offered to the mapping and READ BACK, so a
						namespace may refuse the write (enum.EnumDict on a reused
						member name) or transform it.  With no namespace the helper
						answers the value untouched, so this is what it always was."
						"A name the body also ``del''s has no accessor pair to send to
						after the del ran -- route it through the definitional
						store, which asks at runtime which home it has.  See
						___classBodyDeletedNames___."
						(deletedNames includes: pair key asSymbol)
							ifTrue: [
								e statement: [
									e send: #'___classBodyDefinitionalStore___:put:' env: 1 to: clsVar
										with: {[e symbol: pair key asString]. [e paren: [e parenthesizedNode: pair value]]}]]
							ifFalse: [
								"Through the marked store helper, not a bare ``Cls attr: v'' send:
								under GRAIL_DIRECT_CALLS the class-attr setter treats an unmarked
								send as a Python call (see ___grailClassAttrSetterDiverts___)."
								"...EXCEPT a docstring-less class's __doc__.  That None is
								Grail's stamp (see the __doc__ injection in this method's
								caller), not a binding the body made: CPython's body binds
								__doc__ only when there IS a docstring, so a watching
								namespace must not be offered one."
								((pair key asSymbol == #'__doc__')
									and: [(pair value isKindOf: ConstantAst)
									and: [pair value value isNil]])
									ifTrue: [
										self ___emitClassAttrStore___: pair key
											with: [e paren: [e parenthesizedNode: pair value]] on: e]
									ifFalse: [
								self ___emitClassAttrStore___: pair key with: [e paren: [
									e send: #'___grailNsStore___:value:' env: 1 to: clsVar
										with: {[e string: pair key asString]. [e paren: [e parenthesizedNode: pair value]]}]]
									on: e]]]
			].
		]] value: IdentityKeyValueDictionary new.
		"Whatever is left stands after the last attribute in the body.

		Which is where the class-body ``if'' and the try/for/while/with/
		augassign/bare-expression statements END UP when nothing reads what they
		bind -- but they are flushed ABOVE, at their own source position, rather
		than in a pass of their own here.  Two behaviours ride on that emit and
		are unchanged by where it happens: an ``if'' becomes a runtime
		conditional whose branch assignments store per-class DYNAMIC attrs, so
		the attribute exists exactly when its branch ran (the C-vs-Python
		dual-module pattern -- ``if c_functools: partial = c_functools.partial''
		guards 30+ attributes in test_functools; only simple NAME = value
		assignments and nested ifs are honoured inside one).  The rest go out
		through their OWN printSmalltalkOn:, so try/except/finally and loop
		codegen is not re-derived here."
		flushPendingBefore value: body body size + 1.
		"The nonlocal writes used to be a THIRD pass here, after every class
		attribute was initialised.  They are now flushed at their own source
		position by flushPendingBefore, with the global writes and the other
		order-sensitive statements -- see ___classBodyOrderedRuntimeStatements___,
		which explains why position is the algorithm and not a refinement."
		"PARAMETER DEFAULTS, LAST IN THE BODY AND STILL INSIDE IT.  A default is
		evaluated once, at def time, in the ENCLOSING scope -- and for a method that
		scope is this class body.  So the store is emitted here rather than beside the
		other per-class tables in printSmalltalkRuntimeOn:, which is where it was
		first written and why it could not work: that code runs after this block's
		``ensure'' has torn the body context down, so a default expression naming a
		class-body local resolved as a MODULE name and raised at import time --

		    class M:
		        __marker = object()
		        def pop(self, key, default=__marker): ...
		    => NameError: name '__marker' is not defined

		which collections/abc.py's Mapping.pop does verbatim, so every shard of the
		SUnit suite crashed (0 run) rather than merely failing a test.  Emitted HERE,
		the expression resolves through the same class-body branches an attribute
		VALUE uses (inClassBodyValueEmit is still true), and it is a READ, so
		classBodyRuntimeClass stays nil -- that flag routes bare-name BINDINGS to the
		per-class store, which a default must not do.

		ONLY THE DEFS NOT ALREADY DONE.  A def standing directly in the body has its
		defaults stored at its own source position, by flushPendingBefore above, which
		is where CPython evaluates them: a class body that CALLS its helper --
		pygments' ``root = _make_begin_state(False)'' with
		``def _make_begin_state(compound, _core_token=_core_token, ...)'' (#1426) --
		used to find nothing stored, and the inline fallback, evaluated in the
		method's own scope, raised NameError for the class-body name.  What remains
		for here is a def nested in a class-body ``if'' or ``try'', which the
		positional flush does not reach; for those the store stays LAST, the old
		compromise.  Each def is stored once: evaluating a default twice would
		replace a mutable one the body had already used."
		self emitMethodDefaultStoresOn: e className: name except: defaultsEmitted.
		"INSIDE the body-emit window, like the default stores above and for the
		 same reason: the annotate block is built INLINE here, and its names must
		 resolve through the class-body branches an attribute VALUE uses.  Emitted
		 after the window closed, ``class C: U = int; x: U'' in a function with its
		 own U read the FUNCTION's U, and in a METHOD an enclosing local became a
		 class-cell load on the method's receiver -- ``free variable referenced
		 before assignment'' (test_annotationlib test_nonlocal_in_annotation_scope).
		 And with EVERY class-body name bound: classBodyBoundNames is
		 position-gated per statement and is left holding whatever the last one
		 set, but an annotation is evaluated lazily, after the whole body ran --
		 class namespace first, then the enclosing scope.  EVERY name except one
		 that only a bare annotation mentions, which is not in the namespace at
		 all (___annotateScopeBoundNames___)."
		CallAst classBodyBoundNames: self ___annotateScopeBoundNames___.
		"PEP 649 ``__annotate__'' for a class with class-body annotations: ONE
		annotate block, stored in the class's own holder under CPython's class-dict
		key ``__annotate_func__''.  The generic class-side accessors on object
		(``__annotate__'' / ``__annotations__'') read it, call it with
		Format.VALUE on the first ``__annotations__'' read, and cache the result.

		This replaces a per-class accessor answering a dict of PEP 563 SOURCE
		STRINGS, built at class creation in an unordered dictionary: CPython 3.14
		answers the evaluated types, lazily, in declaration order.  The block is
		CREATED here, inside the class build, so its annotation expressions resolve
		in the class body's scope; it is not CALLED until the annotations are read,
		so a forward reference in a class annotation no longer has to resolve at
		class creation.  An explicit ``__annotations__'' in the class body keeps
		its own store and suppresses this, as before."
		((self ___scopeAnnotations___ notEmpty)
			and: [(classAttrs anySatisfy: [:p | p key == #'__annotations__']) not])
				ifTrue: [
			"Under ``from __future__ import annotations'' a class keeps PEP 563: an
			 EAGER dict of source strings, and no annotate function at all (measured:
			 K.__annotate__ is None there)."
			CallAst futureAnnotations
				ifTrue: [
					"The UNPARSED expression, quotes and all -- see
					 FunctionDefAst >> emitOneAnnotation:on:.  In emitStringLiteral:on:'s
					 spelling (stringIndentedByStream:): it writes the literal a character
					 at a time, so the PrettyWriteStream indents a newline inside it,
					 which string: does not."
					e statement: [
						e send: #'___classHolderAttrStore___:put:' env: 1 to: clsVar
							with: {[e symbol: '__annotations__']. [e paren: [
								e cascadeTo: [e paren: [e send: #new env: 0 to: [e var: 'PyDict']]]
									sends: ((body body select: [:stmt |
											(stmt isKindOf: AnnAssignAst) and: [stmt target isKindOf: NameAst]])
										collect: [:stmt |
											{#'at:put:'.
											{[e string: (NameAst ___writtenSpellingOf___: stmt target id)].
											[e stringIndentedByStream: (stmt annotation ___unparse___: 4)]}.
											0}])
										, {{#yourself. #(). 0}}]]}]]
				ifFalse: [
					"With a __code__, as every function in a class __dict__ has in
					 CPython: dataclasses' slots=True walks the dict reading
					 ``f.__code__.co_freevars'' for each one, and this was the only
					 entry without it (AttributeError from @dataclass(slots=True))."
					e statement: [
						e send: #'___classHolderAttrStore___:put:' env: 1 to: clsVar
							with: {[e symbol: '__annotate_func__']. [e paren: [
								e send: #'___pyCode___:' env: 0
									to: [e paren: [self ___emitAnnotateBlockWith___: e]]
									with: {[e paren: [
										e send: #'name:qualname:filename:firstlineno:argcount:posonlyargcount:kwonlyargcount:' env: 0
											to: [e var: 'PyCode']
											with: {
												[e string: '__annotate__'].
												[e string: self ___annotateQualname___].
												[e string: AbstractNode ___sourceFilename___].
												[e integer: self beginLine].
												[e integer: 1]. [e integer: 1]. [e integer: 0]}]]}]]}].
					"...and into the class-body NAMESPACE, when a metaclass prepared
					 one: CPython's ``__annotate_func__'' is a class-body binding, so a
					 metaclass __new__ reads it from ns --
					 annotationlib.get_annotate_from_class_namespace exists for that.
					 A no-op when no namespace is pending."
					e statement: [
						e send: #'___grailNsStore___:value:' env: 1 to: clsVar
							with: {[e symbol: '__annotate_func__']. [e paren: [
								e send: #'___classBodyDynamicRead___:' env: 1 to: clsVar
									with: {[e symbol: '__annotate_func__']}]]}]]].
		"The body has run, and CPython's ends with one more store of its own:
		``__static_attributes__'', which a namespace from __prepare__ sees as its
		last write (object class >> ___grailNsStoreImplicit___:, test_metaclass).
		A no-op for the class with no namespace, which is nearly every class."
		e statement: [
			e send: #'___grailNsStoreImplicit___:' env: 1 to: clsVar
				with: {[e symbol: '__static_attributes__']}].
		"The body has run.  One that can leave ``__module__'' unbound gets it
		back from the globals' ``__name__'' when it did, as type.__new__ does
		(#2354) -- before the metaclass, __init_subclass__ and the decorators
		see the class."
		self ___classBodyCanUnbindModule___ ifTrue: [
			e statement: [
				e send: #'___classBodyRestoreModule___:' env: 1 to: clsVar
					with: {[self ___emitModuleNameValueWith___: e]}]].
	] ensure: [
		"RESTORE (not hardcode-off) the body-emit flags: a NESTED class
		emits inside the OUTER class's attr-value section, and clearing
		the flags here killed the outer prior-class-attr resolution
		(``a = A()`` after ``class A:`` emitted a bare undeclared A)."
		CallAst ___restoreScopeDepth___: savedScopeForBody.
		CallAst classBeingCompiled: savedClass.
		CallAst moduleReceiver: savedBodyModuleReceiver.
		CallAst classFunctionNames: savedFuncNames.
		CallAst classStaticFunctionNames: savedStaticFuncNames.
		CallAst classVarargsFunctionNames: savedVarargsFuncNames.
		CallAst classDecoratedFunctionNames: savedDecoratedFuncNames.
		CallAst classPropertyNames: savedPropertyFuncNames.
		CallAst classAttrNames: savedClassAttrNames.
		CallAst selfParameterName: savedSelfParam.
		CallAst classInferredSlotNames: savedInferredSlotNames.
		CallAst classBackingInstVarNames: savedBackingInstVars.
		CallAst inClassBodyValueEmit: (savedInBodyEmit == true).
		CallAst enclosingClassContext: savedEnclosingClassCtx.
		CallAst classBodyBoundNames: savedBoundNames.
		CallAst classNestedClassNames: savedNestedNames.
		CallAst classBodyConditionalNames: savedConditionalNames.
		CallAst classMethodAliasTargets: savedAliasTargets.
		CallAst classBodyDynamicLocals: (savedDynamicLocals == true).
	].
	"Every class with a BARE annotation (``x: int'', no value) gets a
	``___bareAnnotatedFields___'' accessor/setter pair on the metaclass,
	initialised to a tuple of those names in declaration order -- which
	typing.NamedTuple and dataclasses read to tell a required field from a
	defaulted one.

	It used to be called ``_fields'', a real Python name, and that leaked:
	every annotated class answered ``C._fields'', listed it in dir() and
	__dict__, and typing.Protocol counted it as a protocol member -- so
	``class HasX(Protocol): x: int'' demanded ``_fields'' of anything claiming
	to implement it.  An internal name is hidden by the same ``___'' rule
	that hides every other piece of Grail scaffolding.  Holder-backed like every class attribute; the getter walks own
	holder then superclasses, so ``class Sub(SomeNamedTuple): pass'' reads the
	parent's fields without the copy ___inheritClassAttrs___ used to make."
	((classAttrs anySatisfy: [:p | p value isNil])
		and: [(classAttrs anySatisfy: [:p | p key == #'___bareAnnotatedFields___']) not])
			ifTrue: [
		| lf accessorSrc setterSrc bareNames |
		lf := Character lf asString.
		accessorSrc := '___bareAnnotatedFields___' , lf , '	^ self ___classAttrOwnOrInherited___: #''___bareAnnotatedFields___'''.
		self
			emitCompileMethodOn: self ___stVarName___
			source: accessorSrc
			category: 'Grail-NamedTuple'
			env: 1
			classSide: true
			emitter: e.
		setterSrc := '___bareAnnotatedFields___: ___1' , lf , '	self ___classHolderAttrStore___: #''___bareAnnotatedFields___'' put: ___1.'.
		self
			emitCompileMethodOn: self ___stVarName___
			source: setterSrc
			category: 'Grail-NamedTuple'
			env: 1
			classSide: true
			emitter: e.
		bareNames := (classAttrs select: [:p | p value isNil])
			collect: [:p | p key].
		e statement: [
			e send: #'___bareAnnotatedFields___:' env: nil to: clsVar with: {[e paren: [
				e send: #'withAll:' env: 0 to: [e var: '___tuple___']
					with: {[e stringArray: bareNames]}]]}].
	].
	"``___annotatedFields___`` accessor/setter + init — every annotated
	field name in declaration order (see the slot registration above).
	Mirrors the ``___bareAnnotatedFields___'' emission but includes annotated-with-value
	lines, so dataclasses can recover defaulted fields, and
	typing.NamedTuple the ordered field layout of a class with defaults."
	((self annotatedFieldNames notEmpty)
		and: [(classAttrs anySatisfy: [:p | p key == #'___annotatedFields___']) not])
			ifTrue: [
		| lf accessorSrc setterSrc |
		lf := Character lf asString.
		accessorSrc := '___annotatedFields___' , lf , '	^ self ___classAttrOwnOrInherited___: #''___annotatedFields___'''.
		self
			emitCompileMethodOn: self ___stVarName___
			source: accessorSrc
			category: 'Grail-Dataclass'
			env: 1
			classSide: true
			emitter: e.
		setterSrc := '___annotatedFields___: ___1' , lf , '	self ___classHolderAttrStore___: #''___annotatedFields___'' put: ___1.'.
		self
			emitCompileMethodOn: self ___stVarName___
			source: setterSrc
			category: 'Grail-Dataclass'
			env: 1
			classSide: true
			emitter: e.
		e statement: [
			e send: #'___annotatedFields___:' env: nil to: clsVar with: {[e paren: [
				e send: #'withAll:' env: 0 to: [e var: '___tuple___']
					with: {[e stringArray: self annotatedFieldNames]}]]}].
	].
	"Compile the ``___dynInstVars___'' accessor + setter pair on every class.
	The slot holds an Object new whose dynamic instVars serve as the
	per-class dictionary for dynamically-set Python attributes
	(``C.brand_new = 42'').  See [[class-side-dynamic-attrs]] —
	GemStone classes don't support ``dynamicInstVarAt:put:'' directly,
	so this Object proxy gives us the same dict semantics."
	self
		emitCompileMethodOn: self ___stVarName___
		source: '___dynInstVars___
	^ ___dynInstVars___'
		category: 'Grail-Class Attrs'
		env: 1
		classSide: true
		emitter: e.
	self
		emitCompileMethodOn: self ___stVarName___
		source: '___dynInstVars___: ___1
	___dynInstVars___ := ___1.'
		category: 'Grail-Class Attrs'
		env: 1
		classSide: true
		emitter: e.
	"Conditional: a NESTED class (or a class-body ``if'' binding) stored
	during the attr-value section already forced the holder into existence
	-- an unconditional overwrite here wiped it (Outer.A vanished)."
	self ___emitHolderInitOn___: e.

	"``__qualname__'' is stamped BEFORE THE BODY RUNS, beside __firstlineno__
	-- see ___emitQualnameStoreOn___."
	"A class made by exec() records the namespace it was made in: its methods'
	__globals__ is that dict in CPython, and get_type_hints resolves a string
	annotation there (test_typing test_default_globals).  The dict itself,
	not the doit's scope (builtins >> ___doitGlobalsMapping___:, #2783).
	Module-built classes need nothing -- their methods resolve __globals__
	through __module__."
	self ___readsModuleNameAtRunTime___ ifTrue: [
		e statement: [
			e send: #'___classHolderAttrStore___:put:' env: 1 to: clsVar
				with: {[e symbol: '___grailDoitGlobals___']. [e paren: [
					e send: #'___doitGlobalsMapping___:' env: nil
						to: [self ___emitBuiltinsInstanceOn___: e]
						with: {[e var: '___pyGlobals___']}]]}]].

	"For each @property method, compile a 1-arg
	setter that signals AttributeError.  Pairing the getter with a
	setter makes it look like an instVar to ``___pyAttrLoad___:`` so
	attribute reads INVOKE the method (returning its value) instead of
	being wrapped in a BoundMethod.  Python @property without an
	explicit @setter is read-only; signalling AttributeError on
	assignment matches that.

	A bare ``@cached_property'' gets no pair.  It used to, recognised by its
	NAME, but the pair never cached -- every read ran the method, so Flask
	built a new jinja_env and recompiled every template per request (#1444)
	-- and the name says nothing about which cached_property it is
	(functools', Werkzeug's, Django's, a user's).  It is applied at run time
	like any other decorator, as ``@functools.cached_property'' always was;
	the descriptor caches in the instance's own slot, which
	___pyAttrLoad___ probes before the class.

	With an explicit ``@<name>.setter'' def the generated setter stores
	through that def instead of raising (___propertySetterStubSourceFor___:),
	and is emitted just after these.  Detect @x.setter by an AttributeAst
	decorator whose attr is 'setter' and whose value is a NameAst matching
	the property name."

	settersByName := IdentitySet new.
	methodDefs do: [:def |
		def decoratorList isNil ifFalse: [
			def decoratorList do: [:deco |
				((deco isKindOf: AttributeAst)
					and: [deco attr asString = 'setter'
					and: [(deco value isKindOf: NameAst)
					and: [def ___isNamed___: deco value id]]])
					ifTrue: [settersByName add: deco value id asSymbol]
			]
		]
	].
	"...and skip it for a DECORATED property, which is a property object in
	the class holder rather than a pair: a stub here would re-create the pair
	that object has to win against (___decoratedPropertyNames___).  Its
	read-only-ness is the property object's own -- no fset."
	decoratedProps := self ___decoratedPropertyNames___.
	methodDefs do: [:def |
		((def decoratorList notNil
			and: [def decoratorList includes: #'property'])
			and: [(settersByName includes: def ___mangledName___ asSymbol) not
			and: [(decoratedProps includes: def ___mangledName___ asSymbol) not]]) ifTrue: [
			| propSetterSrc lf2 property |
			lf2 := Character lf asString.
			property := def ___mangledName___ asString.
			"Plain @property with no explicit @x.setter is read-only —
			match CPython by signalling AttributeError on assignment.
			The message is built at RAISE time, not baked in here: it
			names the owner (``property 'x' of 'C' object has no
			setter''), which the class body does not yet know.  It used
			to be an env-0 ``AttributeError signal:'' with a partial
			text, which reached Python as an AttributeError whose str()
			was EMPTY -- so test_property's message assertions could
			never pass.  ___raiseReadOnlyProperty___: is the same text
			AbstractPropertyDescriptor raises for the call form."
			"GRAIL_DIRECT_CALLS: ``obj.prop(x)'' compiles to the same ``prop:''
			send this synthesized setter answers to; on entry the setter asks
			whether the send is a Python CALL (flag on, no Grail store in
			progress -- object class>>___grailClassAttrSetterDiverts___) and
			then calls the property's value with the argument, as CPython does."
			propSetterSrc := property , ': ___1' , lf2 ,
				'	(___object___ @env0:___grailClassAttrSetterDiverts___) ifTrue: [^ (self @env1:___pyAttrLoad___: #''' , property , ''') @env1:value: { ___1 } value: nil].' , lf2 ,
				'	^ self ___raiseReadOnlyProperty___: ''',
				property , ''''.
			self
				emitCompileMethodOn: self ___stVarName___
				source: propSetterSrc
				category: 'Grail-Property-ReadOnly'
				env: 1
				classSide: false
				emitter: e.
		].
	].
	methodDefs do: [:def |
		(def ___propertyAccessorKind___ == #setter
			and: [(self ___isMarkedByCompiledAccessor___: def)
			and: [(decoratedProps includes: def ___mangledName___ asSymbol) not]]) ifTrue: [
				self
					emitCompileMethodOn: self ___stVarName___
					source: (self ___propertySetterStubSourceFor___: def)
					category: 'Grail-Property-Setter'
					env: 1
					classSide: false
					emitter: e]].

	"Slot accessors: the DECLARED __slots__ (always) and the INFERRED names
	(GRAIL_INFERRED_SLOTS / GRAIL_ATTR_ACCESSORS).  One runtime line; the
	helper lays the names out as positions in the indexed part and decides per
	name whether to compile the indexed pair, the named-instVar pair (a
	kernel-rooted class's declared slot), the dynamic pair (a byte-format
	kernel root), or nothing (an ancestor's pair at the same position -- or a
	property forwarder -- wins), and forwards this class's own @property names
	and __setattr__ / __getattribute__ hooks over any INHERITED slot.  Placed
	after the body's defs and the property setter stubs, which the helper's
	ownership questions depend on.  Also emitted when this class infers
	nothing but declares properties or an attribute hook, for the forwarder
	cases."
	renamedPairsOrdered := self renamedNamePairs.
	"Class-level __transient__ (docs/App_Namespaces_Design.md §6.3) and
	__session_local__ (docs/Persistent_Modules_and_Classes.md D15): record the
	names and route them BEFORE the slot installer, which keeps them out of
	the indexed layout -- and runs whenever the body declares them, so a name
	an ANCESTOR inferred as a slot gets this class's dynamic pair even when
	this body infers nothing."
	declaresTransient := self transientValueAst notNil
		or: [self sessionLocalValueAst notNil].
	declaresTransient ifTrue: [
		e statement: [e send: #'___grailInstallTransientAttrs___' env: 1 to: clsVar]].
	(slotNamesOrdered isEmpty not
		or: [declaresTransient
		or: [renamedPairsOrdered isEmpty not
		or: [accessorPairsWanted
		and: [accessorInferredNames isEmpty not
			or: [slotPropertyNames isEmpty not
			or: [self instanceMethodDefs anySatisfy: [:def |
				#('__setattr__' '__getattribute__') includes: def name asString]]]]]]]) ifTrue: [
		"The fifth keyword only when the body declares __renamed__, so an
		ordinary class body generates byte-identical source to before."
		e statement: [
			| args |
			args := OrderedCollection new.
			args
				add: [e symbolArray: (accessorPairsWanted ifTrue: [accessorInferredNames] ifFalse: [#()])];
				add: [e symbolArray: slotNamesOrdered];
				add: [e symbolArray: (accessorPairsWanted ifTrue: [slotPropertyNames] ifFalse: [#()])];
				add: [e boolean: inferredSlotNames isEmpty not].
			renamedPairsOrdered isEmpty ifFalse: [
				args add: [e symbolPairArray: renamedPairsOrdered]].
			e send: (renamedPairsOrdered isEmpty
					ifTrue: [#'___grailInstallInferredSlots___:declared:properties:indexed:']
					ifFalse: [#'___grailInstallInferredSlots___:declared:properties:indexed:renamed:'])
				env: nil to: clsVar with: args]]
	ifFalse: [
		"A body that assigns nothing of its own (``class Dog(Animal): def
		speak(self): ...'') still has its parent's positions, and the parent's
		indexed pairs answer only for the parent's own instances (the owner
		guard, object class >> ___grailCompileIndexedPair___:).  So such a class
		takes its own copy of the layout and its own pairs -- at run time, since
		whether the parent HAS a layout is not known here.  A separate selector,
		so every body that already emitted the installer generates the same
		source as before."
		(importlib ___inferredSlotsEnabledForSource___: CallAst sourcePath) ifTrue: [
			e statement: [e send: #'___grailAdoptInheritedSlotLayout___' env: nil to: clsVar]]].

	"Read accessors for the class's METHODS and class-body DATA attributes
	(GRAIL_ATTR_ACCESSORS, stage 3): ``c.foo'' / ``c.MAX'' from anywhere
	compile to ``(c) ___pyattr_foo___'', so every name the body defines gets
	an instance-side reader that probes the instance's own storage and falls
	into ___pyAttrLoad___ (the loader keeps the override / descriptor rules);
	the helper skips dunders, sunders and any name an accessor already
	serves (an inferred pair above, or an ancestor's).  After the inferred
	pairs so the ownership question is answered."
	importlib ___attrAccessorsEnabled___ ifTrue: [
		| readNames |
		readNames := OrderedCollection new.
		accessorPairsWanted ifFalse: [accessorInferredNames do: [:n | readNames add: n]].
		(funcNames asSortedCollection: [:a :b | a asString <= b asString]) do: [:n |
			(readNames includes: n) ifFalse: [readNames add: n]].
		(staticFuncNames asSortedCollection: [:a :b | a asString <= b asString]) do: [:n |
			(readNames includes: n) ifFalse: [readNames add: n]].
		classAttrs do: [:pair | (readNames includes: pair key asSymbol) ifFalse: [readNames add: pair key asSymbol]].
		(body body select: [:stmt |
				(stmt isKindOf: ClassDefAst) and: [(self ___classBodyValueBindings___ includes: stmt) not]]) do: [:c |
			(readNames includes: c ___mangledName___ asSymbol) ifFalse: [readNames add: c ___mangledName___ asSymbol]].
		readNames isEmpty ifFalse: [
			e statement: [
				e send: #'___grailInstallAttrReadAccessors___:' env: nil to: clsVar
					with: {[e symbolArray: readNames]}]]].

	"Unhashable-by-class-body.  CPython clears tp_hash when the class is
	CREATED, so the cheapest faithful place to do it is here: a compiled
	raising __hash__ costs nothing at runtime, and every hash entry point
	(builtins hash:, PyDict >> hashFunction:, the set element gates) already
	routes through __hash__, so one emitted method covers them all.  See
	___unhashableByClassBody___ for exactly when it fires.  It hashes by the
	class ATTRIBUTE bound below, so a __hash__ assigned on the class later --
	dataclasses' unsafe_hash=True -- is the hash, as CPython's re-derived
	tp_hash is (object >> ___hashByClassAttribute___)."
	self ___unhashableByClassBody___ ifTrue: [
		self
			emitCompileMethodOn: self ___stVarName___
			source: ('__hash__' , (String with: Character lf)
				, '	^ self ___hashByClassAttribute___')
			category: 'Grail-Unhashable'
			env: 1
			classSide: false
			emitter: e.
		"Also bind __hash__ = None as a class ATTRIBUTE, because that is
		literally what CPython's class dict holds and what reads it care about:
		collections.abc.Hashable is _check_methods, which walks the MRO and
		answers ``not hashable'' on a present-and-None __hash__.  With only the
		raising method, isinstance(x, Hashable) was True for an implicitly
		unhashable class while correctly False for an explicit
		``__hash__ = None'' -- which gets this attribute from the ordinary
		class-attribute machinery, so this just gives the implicit form the same
		shape.  The raising method above is what the hash SEND finds.

		This depends on object >> ___classChainAttrLookup___ resolving in MRO
		order.  Before that fix, binding this broke a SUBCLASS that restores a
		hash: the attribute walk ran ahead of the unbound-method wrap, so the
		subclass's own __hash__ def lost to the ancestor's stored None."
		e statement: [
			e send: #'___classHolderAttrStore___:put:' env: 1 to: clsVar
				with: {[e symbol: '__hash__']. [e var: 'None']}]].

	"Multiple inheritance: aClass inherits whichever base
	printSuperclassOn: selected as the Smalltalk superclass (the
	storage base, else the first base); merge in the env-1 methods of
	the OTHER bases that aClass's chain doesn't already provide.  ALL
	bases are passed — the one that became the superclass dedups out
	(its methods are inherited, so ___primaryChainProvides___ sees
	them).  Emitted after the class's own methods are compiled so they
	take precedence.  See importlib >> ___mergeSecondaryBases___:bases:."
	(bases size > 1 or: [self ___hasStarredBase___]) ifTrue: [
		"The SAME bases the storage-base choice saw, read from the header temps
		rather than re-emitted.  Re-emitting them is what evaluated every base
		expression twice.  Both lists go: the raw one because __orig_bases__
		records what was written, the resolved one so the merge does not run
		the __mro_entries__ hooks again."
		e statement: [
			e send: #'___mergeSecondaryBases___:bases:resolved:' env: 0
				to: [e paren: [e send: #'at:' env: 0 to: [e var: 'Python'] with: {[e plainSymbol: 'importlib']}]]
				with: {clsVar. [e var: '___hdrBases___']. [e var: '___hdrResolved___']}]
	].

	"Compile the class-side value:value: method used for Python
	instantiation: Bar(x, y) maps to (Bar value: {x. y} value: kwargs)."
	initMethod := methodDefs
		detect: [:def | def name asSymbol == #'__init__']
		ifNone: [nil].
	initSelector := initMethod
		ifNotNil: [initMethod instanceMethodSelector]
		ifNil: [nil].
	self
		emitInstantiationMethodFor: self ___stVarName___
		initSelector: initSelector
		emitter: e.

	"Class-body METHOD decorators.  ``@deco def m'' rebinds m to deco(m); in
	CPython that happens while the class body executes, so the class dict only
	ever holds the wrapper.  Grail compiles the def to a real method first, so
	the decorator runs once the class exists and stores OVER the compiled
	method -- see FunctionDefAst >> printMethodDecoratorsOn:decorators:className:
	for why that store is visible and why it is definitional.

	Emitted here, after the methods are compiled but BEFORE the metaclass hook
	and the class decorators, because that is CPython's order: the class body
	is complete -- decorated methods included -- before either of them sees the
	class."
	"The names the class body BINDS -- what a decorator may legally name as a
	SIBLING.  Computed once for the loop and handed to each def; see
	CallAst >> classBodyDecoratorScope.

	Defs and ASSIGNMENTS both, because CPython's class body is one namespace
	and a decorator expression reads it as such.  Only the defs were listed,
	which covered ``@t.register(int)'' and missed the commoner shape -- a flag
	computed in the class body and read by the decorator ABOVE the def:

	    class RoundTests(unittest.TestCase):
	        linux_alpha = platform.system().startswith('Linux') and ...
	        system_round_bug = round(5e15+1) != 5e15+1
	        @unittest.skipIf(linux_alpha and system_round_bug, ...)
	        def test_round_large(self): ...

	``linux_alpha'' fell through to the module and raised NameError, which the
	application handler swallowed, so the skip silently never applied.
	test_builtin and test_warnings both do this, and neither could report it.

	The assigned names are readable off the class by the time this runs:
	classAttrs are emitted in an earlier phase, so the binding is already
	there -- which is the same reason the sibling-def alias re-pointing below
	can read them."
	siblings := IdentitySet new.
	self ___allFunctionDefs___ do: [:d | siblings add: d ___mangledName___ asSymbol].
	"A SEPARATE set for the decorator scope, because ``siblings'' has a second
	consumer below -- the alias re-pointing, which must stay DEFS ONLY.

	Widening ``siblings'' itself instead cost test_listcomps a test, and the
	mechanism is worth recording: the re-pointing rewrites ``b = a'' to read
	``a'' AFTER the class body has run, so that an alias picks up a's decorated
	value.  With attributes in the set, an ordinary ``x = y'' between two plain
	attributes matched it -- and in

	    y = 10
	    x = y
	    y = 20

	reading y after the body answers 20 where Python answers 10."
	decoratorScope := IdentitySet withAll: siblings.
	classAttrs do: [:pair | decoratorScope add: pair key asSymbol].
	"EVERY def, not just the instance-side ones.  A @classmethod or
	@staticmethod can carry a further decorator -- ``@singledispatchmethod
	@staticmethod def t'' -- and iterating only instanceMethodDefs skipped it
	silently, so the outer decorator never ran.  applicableMethodDecorators
	already answers empty for the declarative decorators themselves, so a
	plain @classmethod / @staticmethod / @property def emits nothing here
	exactly as before."
	self ___allFunctionDefs___ do: [:def |
		| decos marking |
		decos := def applicableMethodDecorators.
		"A property accessor whose remaining decorators only MARK it
		(___wrapsPropertyAccessor___ false) is served by the compiled
		accessor; its decorators run, but nothing is stored over the property
		-- see FunctionDefAst >> printMarkingDecoratorsOn:.  Storing nothing,
		it is exempt from the rebind-later rule, which exists so an earlier
		def's STORE cannot land over a later one: a getter and its @x.setter
		share the name, and skipping the getter left its @abstractmethod
		unapplied (test_abc test_descriptors_with_abstractmethod)."
		marking := decos isEmpty not and: [self ___isMarkedByCompiledAccessor___: def].
		(decos isEmpty not
			and: [(decoratedProps includes: def ___mangledName___ asSymbol) not
			and: [(earlyDecorated includes: def) not
			and: [marking or: [(self ___isRebindLaterInBody___: def) not]]]]) ifTrue: [
			marking
				ifTrue: [
					def
						printMarkingDecoratorsOn: e
						decorators: decos
						className: self ___stVarName___
						siblingNames: (self ___decoratorScopeFor___: def base: decoratorScope)]
				ifFalse: [
					def
						printMethodDecoratorsOn: e
						decorators: decos
						className: self ___stVarName___
						siblingNames: (self ___decoratorScopeFor___: def base: decoratorScope)]]].
	"A DECORATED property's accessors are not rebound one by one: together
	they are ONE property object -- see ___decoratedPropertyNames___.  It is
	built at each accessor's def, in the body's flush above
	(___printDecoratedPropertyStep___:on:siblingNames:, #2330)."

	"``b = a'' where ``a'' is a sibling DEF must see the DECORATED def.  CPython
	guarantees it by applying a decorator at the def statement, so by the time
	the assignment runs ``a'' is already the decorated object.  Grail emits
	attribute VALUES in an earlier phase than method decorators, so such an
	alias captured the undecorated method -- ``b'' answered an UnboundMethod
	where ``a'' answered a functools.cached_property.

	Re-point the alias now that the decorators have run, and BEFORE the
	__set_name__ hook below, because being bound to two names is something the
	descriptor is entitled to object to: cached_property raises
	``Cannot assign the same cached_property to two different names'', which it
	can only do if both names actually hold it.

	Scoped to a BARE sibling-def name.  Any other RHS -- a call, a subscript, a
	module-level name -- keeps its original single evaluation, so this cannot
	re-run an expression with side effects.

	Read through ___pyAttrLoad___ rather than as a bare send: the decorator
	stores its result over the compiled method in the per-class attribute
	store, and a plain ``Cls name'' send looks for a compiled metaclass method
	that is not there."
	readInOrder := self ___classBodyAliasesReadInOrder___.
	"...but not an alias of a @staticmethod or @classmethod def.  Its value
	was read AT the alias as the descriptor object the namespace holds
	(object class >> ___classBodySiblingDescriptor___:wrapper:), already
	decorated -- such a def's decorators run at the def -- and the re-point's
	class read would replace that object with what its __get__ answers, the
	bare function or a bound method (#2364)."
	descriptorDefNames := IdentitySet new.
	(self staticMethodDefs , self classMethodDefs) do: [:d |
		descriptorDefNames add: d ___mangledName___ asSymbol].
	classAttrs do: [:pair |
		(pair value notNil
			and: [(pair value isKindOf: NameAst)
			and: [(siblings includes: pair value id asSymbol)
			and: [(descriptorDefNames includes: pair value id asSymbol) not
			and: [(readInOrder includes: pair key asSymbol) not]]]]) ifTrue: [
				"Marked store helper rather than a bare setter send -- see the
				attribute-value emit above and ___grailClassAttrSetterDiverts___."
				self ___emitClassAttrStore___: pair key with: [e paren: [
					e send: #'___pyAttrLoad___:' env: 1 to: clsVar
						with: {[e symbol: pair value id asString]}]] on: e]].

	"A SIBLING-METHOD alias (``__ne__ = __eq__'', ``wrapped = m'') is compiled
	as a delegating METHOD, for the reasons ___classBodyMethodAliases___ gives
	-- and a method is a DIFFERENT function object from the one it delegates
	to, where CPython simply binds the same object twice:

	    C.alias is C.m                     -- False here, True in CPython
	    C.__dict__['alias'] is C.__dict__['m']   -- likewise
	    C.alias.__name__                   -- 'alias' here, 'm' in CPython

	No error announced any of it; ``is'' just answered the wrong way, and
	pickling such a method by reference (functools.total_ordering does exactly
	this) cannot round-trip when the name does not resolve back to the same
	object.

	Bind the alias name in the per-class attribute store to the ORIGINAL's
	function object, which ___pyAttrLoad___ consults ahead of the method
	dictionary, so all three read as CPython does.  The compiled forwarder
	stays and is what keeps this fix free: operator dispatch does not go
	through attribute lookup at all -- ``a < b'' sends #__lt__: -- so it still
	finds a real method, which is the whole reason aliases are compiled.

	The holder is written DIRECTLY rather than through
	___classBodyDefinitionalStore___: an alias name has no accessor pair by
	construction (classBodyAttributes drops it), so the dispatch would have
	nothing to choose, and it would also re-enter the class-body namespace --
	which a metaclass may refuse a second binding for.

	Emitted after the method decorators for the same reason the attribute
	re-point above is: by CPython's order the aliased def is already whatever
	its decorators made of it.  (Decorated defs are excluded from method
	aliases and stay on the attribute path, so this loop and that one do not
	overlap.)"
	self ___classBodyMethodAliases___ do: [:assoc |
		e statement: [
			e send: #'___classHolderAttrStore___:put:' env: 1 to: clsVar
				with: {[e string: assoc key asString]. [e paren: [
					e send: #'___pyAttrLoad___:' env: 1 to: clsVar
						with: {[e symbol: assoc value ___mangledName___ asString]}]]}]].

	"Declaration order of EVERY class-body binding -- defs and assignments
	alike -- for the __set_name__ walk.

	The hook below is passed the class ATTRIBUTE names only, and that is
	deliberate: a metaclass such as ``Enum class'' turns exactly those into
	members, so adding def names there would make members of methods.  But
	__set_name__ must visit in true declaration order, and a decorated def is a
	binding too: with attribute names first and the unordered holder second, a
	descriptor bound to a decorated def AND a later alias reported its two names
	backwards -- ``('b' and 'a')'' where CPython says ``('a' and 'b')''.

	Emitted as a separate class-side method so the hook's own argument, and
	therefore Enum, is untouched.  Object >> ___invokeSetNameHooks___: consults
	it when present and falls back to the old two-store walk when it is not.

	A top-level ``del x'' takes x OUT of the namespace, so a later binding of x
	puts it back at the END, as re-inserting a dict key does: ``a = 1; b = 2;
	del a; a = 3'' orders the class's __dict__ b, a (test_class
	test_definition_order_after_deletion).  Such a name still counts as bound
	twice, as it does for CPython's _EnumDict, whose member list a del does
	not touch.

	Every spelling the parser gives ``_'' is the one name ``_'' here, as in the
	class's namespace (NameAst class >> ___bindingKeyFor___:, #2613)."
	[:orderNames :repeated | | seen |
	seen := Set new.
	body body do: [:stmt |
		(stmt isKindOf: DeleteAst) ifTrue: [
			stmt targets do: [:tgt |
				(tgt isKindOf: NameAst) ifTrue: [
					orderNames remove: (NameAst ___bindingKeyFor___: tgt ___mangledId___) ifAbsent: []]]].
		(stmt ___boundTargetNames___ collect: [:each | NameAst ___bindingKeyFor___: each]) do: [:nm |
			(seen includes: nm)
				ifTrue: [(repeated includes: nm) ifFalse: [repeated add: nm]]
				ifFalse: [seen add: nm].
			(orderNames includes: nm) ifFalse: [orderNames add: nm]]].
	orderNames isEmpty ifFalse: [
		| src |
		src := WriteStream on: String new.
		src nextPutAll: '___classBodyOrder___'; lf.
		src nextPutAll: '	^ #('.
		orderNames do: [:nm |
			src nextPutAll: ' #'''; nextPutAll: nm asString; nextPut: $'].
		src nextPutAll: ' )'.
		self
			emitCompileMethodOn: self ___stVarName___
			source: src contents
			category: 'Grail-Class Attrs'
			env: 1
			classSide: true
			emitter: e].

	"Names the body binds MORE THAN ONCE, counting defs and assignments alike.

	CPython tracks this in _EnumDict.__setitem__ -- an enum class body may not
	reuse a name, however the two bindings are spelled:

	    red = 1 ... red = 4          # two assignments
	    red = 1 ... def red(self)    # assignment then def
	    @enum.property def red ... red = 1

	all three raise ``TypeError: 'red' already defined as 1''
	(test_duplicate_name_error).  Grail's class body cannot notice: each
	binding compiles to a store that simply overwrites the one before, so by
	the time the metaclass hook runs a single value is left and nothing
	records that there were two.

	Recorded for EVERY class because only codegen can see it, but acted on by
	nobody except Enum's ___grailBuildMembers:.  Rebinding a name in a class
	body is ordinary Python (``x = 1'' then ``x = f(x)'') and stays legal
	everywhere else -- CPython restricts it to enums for the same reason, the
	rule lives in _EnumDict rather than in type.__new__."
	repeated isEmpty ifFalse: [
		| src |
		src := WriteStream on: String new.
		src nextPutAll: '___classBodyDuplicates___'; lf.
		src nextPutAll: '	^ #('.
		repeated do: [:nm |
			src nextPutAll: ' #'''; nextPutAll: nm asString; nextPut: $'].
		src nextPutAll: ' )'.
		self
			emitCompileMethodOn: self ___stVarName___
			source: src contents
			category: 'Grail-Class Attrs'
			env: 1
			classSide: true
			emitter: e]]
		value: OrderedCollection new
		value: OrderedCollection new.

	"Metaclass post-population hook.  Send a class-side
	``___pyClassDefined___:`` to the freshly-populated class with its
	class-body attribute names (declaration order).  Dispatched through
	the class's metaclass: the default (object class) returns the class
	unchanged, but a metaclass such as ``Enum class`` overrides it to
	transform the body into members.  Emitted BEFORE decorators, so the
	metaclass runs first — mirroring Python's metaclass-then-decorator
	order."
	"CLOSURE CELLS, FIRST EMIT -- before the metaclass hook below.

	A method compiled into this class can RUN during class construction, not
	only afterwards: Enum's hook calls each member's __init__/__new__ while it
	builds the members.  With the cells stored only after the hook, such a
	method read a cell that did not exist yet --

	    def outer():
	        limit = 255
	        class E(Enum):
	            A = 1
	            def __init__(self, v): self.lim = limit

	raised ``free variable 'limit' referenced before assignment in enclosing
	scope'' -- test_enum's test_raise_custom_error_on_creation and
	test_init_exception, where the free variable is an exception CLASS the
	member __init__ raises."
	self
		___emitClosureCellStoresOn: e
		className: self ___stVarName___
		saved: savedCapturedNames
		savedWrite: savedCapturedWriteNames.
	"``__classcell__'', injected at the END of the body exactly as CPython's
	compiler does, and only when a method actually referenced ``__class__'' or
	used a zero-arg ``super()''.  Emitted before the metaclass hook because the
	metaclass must SEE the cell -- passing it on to type.__new__ is the contract
	the protocol exists to express."
	CallAst classNeedsClassCell ifTrue: [
		e statement: [e send: #'___grailInjectClassCell___' env: 1 to: clsVar].
		"WHICH methods close over that cell, for ``m.__closure__''.  Compiled as
		a class-side table beside the doc / signature / annotation ones, because
		like them it describes the class body and has to survive to run time --
		and, like them, it is looked up along the superclass chain so an
		inherited method reports what it closed over where it was DEFINED."
		self emitMethodClassCellNamesOn: e].
	"__slots__, validated as type() validates them, once the body has bound
	every name and before the metaclass sees the class or the name is bound
	(object class >> ___grailValidateStatementSlots___:, #1658).  Only for a
	body that assigns __slots__, so every other class pays nothing.

	The names passed are what the body BINDS, which is what ``conflicts with
	class variable'' is about.  A bare annotation binds nothing -- ``x: int''
	puts x in __annotations__, not in the namespace -- and werkzeug's
	LocalProxy declares exactly that beside a slot of the same name, so it is
	left out here although ___boundTargetNames___ (which scoping reads, where
	an annotation does make a name local) answers it.  A name the body deletes
	is left out too: the class's binding record says whether it was bound
	again."
	((self classBodyAttributes anySatisfy: [:pair | pair key asSymbol == #'__slots__'])
		or: [self ___bindsSlotsAtRunTime___]) ifTrue: [
		| bound deleted |
		bound := OrderedCollection new.
		body body do: [:stmt |
			((stmt isKindOf: AnnAssignAst) and: [stmt value isNil]) ifFalse: [
				bound addAll: stmt ___boundTargetNames___]].
		"___classBodyDeletedNames___ counts a name a later def takes, which is
		still bound."
		deleted := self ___classBodyDeletedNames___ copy.
		self ___defsTakingABoundName___ do: [:def |
			deleted remove: def ___mangledName___ asSymbol ifAbsent: [nil]].
		bound := bound reject: [:n | deleted includes: n].
		e statement: [
			e send: #'___grailValidateStatementSlots___:' env: 1 to: clsVar
				with: {[e quotedSymbolArray: bound]}]].
	"Not a name whose last binding is a def (``m = None'' and then ``def m''):
	the class holds no value of it for the hook to find."
	[ | methodNames |
	methodNames := IdentitySet new.
	self ___defsTakingABoundName___ do: [:def |
		(self ___classBodyName___: def ___mangledName___ asSymbol isReboundAfter: (body body indexOfIdentical: def))
			ifFalse: [methodNames add: def ___mangledName___ asSymbol]].
	e statement: [
		e assign: self ___stVarName___ from: [
			e send: #'___pyClassDefined___:' env: 1 to: clsVar
				with: {[e braceArray: ((self classBodyAttributes
					reject: [:pair | methodNames includes: pair key asSymbol])
					collect: [:pair | [e symbol: pair key asString]])]}]]] value.

	"The namespace is torn down by ___grailDispatchMetaclass___ below, which is
	the LAST class-construction step and so the last thing entitled to see it.
	It used to be dropped here, immediately after the metaclass hook; that
	cannot work now that a ``metaclass='' may re-bind the name to a NON-class
	(CPython lets __new__ return None or 0), because every send between here and
	the decorators would then be aimed at None."

	"CLASS KEYWORD ``boundary='': a Flag/IntFlag may override its family-default
	FlagBoundary (STRICT for Flag, KEEP for IntFlag) with
	``class E(Flag, boundary=CONFORM)''.  Emit a store onto the freshly-built
	class -- AFTER the metaclass hook (members exist) but BEFORE decorators, the
	same order CPython's EnumType.__new__ sets _boundary_ in.  The value
	expression (``enum.KEEP'' / ``CONFORM'') is evaluated in THIS enclosing scope,
	where those names resolve, exactly like a decorator.  Only enum metaclasses
	answer ___grailSetClassBoundary___:, so this is emitted solely for a
	``boundary'' keyword (never metaclass= et al.)."
	"The boundary value and the decorators below both evaluate in the scope
	ENCLOSING the class statement, so they are emitted under inDecoratorEmit --
	which suppresses NameAst's class-method closure-cell branch exactly as
	inBasesEmit does for base names.  Without it, ``@mark class C: ...'' inside a
	METHOD compiled ``mark'' as a ___classCell___ read nothing had stored and
	raised NameError for a temp the method could see perfectly well: the classdef
	is emitted inline there, and only method BODIES string-compile away from the
	enclosing temps."
	[ | savedDecoFlag |
	savedDecoFlag := CallAst inDecoratorEmit.
	CallAst inDecoratorEmit: true.
	[
	"PEP 487: type.__new__ finishes by calling
	``super(cls, cls).__init_subclass__(**kwds)'' on the class it just built, so
	a parent is told about each new subclass.  Emitted after the metaclass hook
	and before the decorators, which is where CPython fires it -- inside
	type.__new__, hence BEFORE EnumType.__new__ sets _boundary_ from a
	``boundary='' class keyword (the loop just below) and before any decorator
	sees the class.

	Sent to the class rather than folded into ___pyClassDefined___: for the same
	reason CPython puts it in type.__new__ rather than in a metaclass: every
	metaclass reaches it through super().__new__, so overriding that hook (as
	Enum class does, three times over) must not be able to lose it.

	The class KEYWORDS travel with it, which is what the protocol is mostly used
	for -- ``class Sub(Base, tag='x')'' reaches ``__init_subclass__(cls, tag)''.
	Two are withheld, the same two the loop below consumes: ``metaclass'', which
	CPython's class machinery takes for itself, and ``boundary'', which
	EnumType.__new__ declares as a named parameter and so never forwards.  Every
	other keyword is passed on, and object.__init_subclass__ rejects whatever no
	one in the chain accepted -- an unconsumed class keyword is a typo, and
	CPython says so rather than dropping it.

	Values are ordinary expressions in the scope ENCLOSING the class statement,
	so this sits inside the inDecoratorEmit guard alongside the boundary value
	and the decorators."
	e statement: [
		e send: #'___grailInitSubclass___:' env: 1 to: clsVar
			with: {[self printClassKeywordsDictOn: e]}].

	"With a ``**splat'', whether either keyword is there at all is known only
	at run time, so the header's one dict is asked (___hasKeywordSplat___)."
	self ___hasKeywordSplat___ ifTrue: [
		e statement: [
			e send: #'___applyClassKeywords___:to:' env: 0
				to: [self ___emitImportlibOn___: e]
				with: {[e var: '___hdrKwAll___']. clsVar}]].
	(keywords notNil and: [self ___hasKeywordSplat___ not]) ifTrue: [
		keywords do: [:kw |
			(kw name notNil and: [kw name asString = 'boundary']) ifTrue: [
				e statement: [
					e send: #'___grailSetClassBoundary___:' env: 1 to: clsVar
						with: {[e var: (self ___hdrTempForKeyword___: kw)]}]].
			"CLASS KEYWORD ``metaclass='': record it, so a metaclass-defined
			comparison can be found for ``A < B''.  See object >>
			___grailSetMetaclass___ for why it is a record, not a construction,
			and ___grailSetKeywordMetaclass___: for why a base's more derived
			metaclass is recorded in the keyword's place."
			(kw name notNil and: [kw name asString = 'metaclass']) ifTrue: [
				e statement: [
					e send: #'___grailSetKeywordMetaclass___:' env: 1 to: clsVar
						with: {[e var: (self ___hdrTempForKeyword___: kw)]}]]]].

	"RUN THE METACLASS.  Last of the class-construction steps and the one that
	can re-bind the name: CPython evaluates ``class A(metaclass=M)'' as
	``M(name, bases, ns)'', so M's __new__ decides what A is -- and is entitled
	to answer something that is not a class at all (test_super returns None,
	test_subclassinit returns 0).

	Placed AFTER __init_subclass__ and the class keywords rather than at the
	metaclass hook, so that every one of those still addresses the real class.
	Placed BEFORE the decorators because CPython runs the metaclass first, which
	is the same reason the ___pyClassDefined___ hook sits where it does.

	Answers the receiver untouched unless a ``metaclass='' overriding __new__ or
	__init__ is in effect, so an ordinary class pays one send."
	e statement: [
		e assign: self ___stVarName___ from: [
			e send: #'___grailDispatchMetaclass___' env: 1 to: clsVar]].

	"Bind the class cell on the FINISHED class.  The injection above only fires
	when a metaclass is watching -- there is no namespace to inject into
	otherwise -- so an ordinary class whose methods read ``__class__'' had no
	cell for ``m.__closure__'' to report.  Here rather than at the injection
	point because the cell must hold the class type.__new__ produced; BEFORE the
	decorator loop below because CPython's cell holds the UNDECORATED class,
	which is what the method bodies close over."
	CallAst classNeedsClassCell ifTrue: [
		"GUARDED on the result still being a class.  ___grailDispatchMetaclass___
		hands back whatever the metaclass __new__ returned, and a metaclass is
		entitled to return something that is not a class at all -- test_super's
		test___class___delayed returns None, test_subclassinit returns 0.  The
		unguarded send raised an UNCATCHABLE Smalltalk MessageNotUnderstood
		(``a NoneType class does not understand ___grailBindClassCell___''),
		turning a plain assertion failure into an ST error.

		``@env0:isBehavior'' rather than the obvious ``isKindOf: Behavior'', which
		cannot be used here: this is emitted into env-1 module code, where the
		name ``Behavior'' does not resolve (CompileError 1001, which scored the
		whole module IMPORTERROR on the first attempt).  isBehavior is an env-0
		predicate on Object, total over every receiver (``nil isBehavior'' and
		``3 isBehavior'' are both false), and names no global -- so the guard is
		exactly the bare send for every real class and a no-op for anything
		else."
		e
			ifTrue: [e paren: [e send: #isBehavior env: 0 to: clsVar]]
			inline: [e send: #'___grailBindClassCell___' env: 1 to: clsVar].
		"A METHOD-LOCAL class's statement cell (localCellKey) now holds the
		class itself, the one the metaclass answered: the decorators below
		assign the class variable the early block reads, and CPython's
		``__class__'' is the undecorated class.  The class itself, not a block,
		is also what Object class >> ___grailRepointClassCell___:to: looks for
		when dataclasses re-points the cell at a slots class."
		localCellKey isNil ifFalse: [
			e
				ifTrue: [e paren: [e send: #isBehavior env: 0 to: clsVar]]
				inline: [e send: #'___grailStoreClassCell___:put:' env: 1 to: clsVar
					with: {[e symbol: localCellKey]. clsVar}]]].
	"``__classdict__'' read from a lambda / genexp in the body: the mapping it
	answered is filled with the finished namespace, so a reference taken during
	the body sees every binding once the class exists (CPython's is the
	namespace dict itself)."
	CallAst classNeedsClassDict ifTrue: [
		e
			ifTrue: [e paren: [e send: #isBehavior env: 0 to: clsVar]]
			inline: [e send: #'___grailFillClassDict___' env: 1 to: clsVar]].

	"Apply class decorators bottom-up.  Python's ``@A @B class C:``
	rebinds C to ``A(B(C))`` — the decorator closest to the class
	(B, last in source order) runs first, then its result is passed
	to the next one out (A).  Iterating decorator_list in REVERSE
	order yields that semantics: each iteration evaluates one
	decorator and re-assigns the result to the class name."
	"Not when the helper's caller applies them (callerDecorates): CPython
	applies a class decorator from the frame the class statement runs in, after
	the class body's frame has returned (#2387)."
	callerDecorates ifFalse: [
	decorator_list size to: 1 by: -1 do: [:___i | | deco |
		deco := decorator_list at: ___i.
		"At the decorator's own line (#1406) -- the class line was used."
		(self ___curPosStoreAvailable___ ifTrue: [self ___decoratorLineAt___: ___i]) ifNotNil: [:___line |
			e curPos: ___line].
		e statement: [
			e assign: self ___stVarName___ from: [
				e mapDecorator: (self ___decoratorNodeAt___: ___i) of: self do: [
					e send: #'value:value:' env: nil
						to: [e parenthesizedNode: deco]
						with: {[e braceArray: {clsVar}]. [e nilLiteral]}]]].
	]]
	] ensure: [CallAst inDecoratorEmit: (savedDecoFlag == true)]] value.
	"No closure cells after the decorators: the two emits above stored every
	cell on the class the statement built, each reading its variable by
	reference, so what the decorators answered needs none of its own (#2400;
	___emitClosureCellStoresOn:className:saved:savedWrite: says why).  A name
	the decorators themselves read from beyond an enclosing class is that
	class's capture, though, and is forwarded to it."
	self
		___forwardCapturesBeyondClassTo: savedCapturedNames
		writes: savedCapturedWriteNames.
	CallAst classCapturedNames: savedCapturedNames.
	CallAst classCapturedWriteNames: savedCapturedWriteNames.
	CallAst classNeedsClassCell: savedNeedsClassCell.
	CallAst classNeedsClassDict: savedNeedsClassDict.
	CallAst classCellMethodNames: savedCellMethodNames.
	CallAst classCellRebindable: savedCellRebindable.

	"Phase A: close the wrapping block (opened at the top of this
	method) and store the final class object into the module
	instance's dynamic-instVar storage.  The canonical-class guard
	(opened beside the block) closes FIRST, after registering the final
	post-decorator object under the module.class key -- the store into
	the module instance stays OUTSIDE the guard because a fresh session's
	module instance needs the binding whether the class was probed or
	built.

	Decorators, the metaclass hook, and ___canonicalClassRegister___ all
	live INSIDE the guard (cold path): under canonical reuse the class is a
	stable object that was fully built + decorated ONCE, and a warm probe
	hit binds that same decorated object -- re-running a decorator such as
	``@dataclass'' on the reused class would re-process it against a fresh
	module load's singletons (e.g. a second ``MISSING'' sentinel) and
	corrupt it.  The ONE per-import side effect a warm reuse must still run
	is dropping this class's stale session-local attr overlay, so a re-run
	of the module body does not inherit the previous run's ``Cls.x = v''
	state; emitted OUTSIDE the guard (no-op with the flag off).

	Not in an IR helper whose caller guards (callerGuards): the statement
	makes all of this, around the helper send, after the decorators."
	(self isModuleScopeClassDef and: [callerGuards not]) ifTrue: [
		"Still INSIDE the canonical guard: register the final (post-metaclass,
		post-decorator) object under (module, qualname), then close the guard."
		"END OF THE BUILD, and it must come after the decorators: from here on a
		store on this class is post-definition mutation and belongs in the
		session overlay.  Paired with the ___grailBeginClassBuild___ emitted as
		the guard opens -- see object >> ___classAttrOverlayStore___ for why a
		REBUILD needs the mark that a first build gets from the registration
		ordering alone."
		e statement: [e send: #'___grailEndClassBuild___' env: 1 to: clsVar].
		e statement: [
			e send: #'___canonicalClassRegister___:name:value:' env: 0
				to: [e var: '___importlib___']
				with: {[e string: self ___enclosingModuleName___]. [e string: name asString]. clsVar}].
		e closeIfTrue.
		"OUTSIDE the guard (runs on both cold build and warm probe hit): drop
		this class's stale session-local attr overlay, then bind the class
		into the module instance."
		e statement: [
			e send: #'___resetClassAttrOverlay___:' env: 0 to: [e var: '___importlib___']
				with: {clsVar}].
		"...and, for a body declaring __transient__, give this session its own
		copy of each transient CLASS attribute in the overlay just reset
		(docs/Persistent_Modules_and_Classes.md §8.2).  After the reset, or
		the reset would drop it."
		self transientValueAst notNil ifTrue: [
			e statement: [e send: #'___grailSeedTransientClassAttrs___' env: 1 to: clsVar]].
	].
	"The module BINDING closes the block, so it runs for the
	global-declared case too -- where no canonical guard was opened.  Not
	when the caller decorates the class: it binds it too, after them."
	bindsModuleHere ifTrue: [
		"NOT a bare ``self'': inside a user class METHOD self is the Python
		instance, not the module, so a method declaring ``global C'' would
		hang the class off the instance.  ___moduleStoreReceiverExpr___
		reaches the module singleton explicitly there."
		e statementWithoutNewline: [
			e send: #'dynamicInstVarAt:put:' env: 0
				to: [self ___emitModuleStoreReceiverOn___: e]
				with: {[e symbol: (NameAst ___bindingKeyFor___: name) asString]. clsVar}].
		e closeValueBlock.
	] ifFalse: [
		self ___buildsIntoBlockTemp___
			ifTrue: [
				"The class is complete: bind the enclosing def's local, and only
				now, so a body, metaclass or decorator that raised left it as it
				was."
				bindsCellHere
					ifTrue: [
						e statementWithoutNewline: [
							e send: #'value:' env: nil
								to: [e paren: [
									e classCellSetter: (self ___manglePrivate___: name)]]
								with: {clsVar}]]
					ifFalse: [
						e statementWithoutNewline: [e assign: self ___stBindName___ from: clsVar]].
				e closeValueBlock]
			ifFalse: [
				"No binding of its own, but the block was still opened above to
				declare this body's codegen helper temps -- close it."
				self ___classBlockNeedsTemps___ ifTrue: [e closeValueBlock]].
	].
	e assertDepth: entryDepth

]

{ #category : 'Grail-code generation' }
ClassDefAst >> printSuperclassOn: e [
	"Emit a runtime expression for this class's superclass.  No
	bases → PythonInstance (the Grail-only base class that provides
	the __dict__ fallback for dynamic Python attributes that aren't
	pre-discovered from __init__).

	Single base → that base.  Multiple bases → pick the one whose
	Smalltalk class chain reaches a built-in storage collection
	(dict / list / set) so the new class keeps that storage; e.g.
	``ImmutableMultiDict(ImmutableMultiDictMixin, MultiDict)'' subclasses
	``MultiDict'' (dict-backed) rather than the storage-less mixin.  The
	other bases' methods are merged in by ___mergeSecondaryBases___.
	When no base has built-in storage the first base wins (unchanged) —
	see importlib >> ___selectStorageBase___:."

	bases isEmpty ifTrue: [^ e var: 'PythonInstance'].
	(bases size = 1 and: [self ___hasStarredBase___ not]) ifTrue: [
		| only |
		only := bases first.
		"``class C(object):`` is identical to ``class C:`` in Python 3.
		The bare name would resolve to GemStone Object, silently
		dropping the class out of the PythonInstance chain — every
		``isKindOf: PythonInstance`` gate in ___pyAttrLoad___ (property
		pair-reads, class-attr fallbacks) then misfires (twilio's
		``ClientBase(object)`` wrapped its @property getters as
		BoundMethods instead of invoking them)."
		((only isKindOf: NameAst) and: [only id asString = 'object'])
			ifTrue: [^ e var: 'PythonInstance'].
		"``class M(type):'' -- a metaclass.  Rooted at type, the class that
		IS Python's ``type'' (Python.gs dictionary entry ``type'').

		This used to root at PythonInstance, and the reason it had to is worth
		keeping: there was no ``type'' OBJECT at all.  ``builtins >> type:''
		answers a canonical BoundMethod for any class, and nothing was bound to
		the NAME, so the bare name raised NameError and the definition never ran.
		PythonInstance at least made the class exist with its methods, which is
		what a metaclass-defined comparison needs.

		What the real base buys is ancestry: a metaclass now HAS ``type'' above
		it, so ``super().__new__(cls, name, bases, ns)'' has something to reach
		and ``issubclass(Meta, type)'' is true.  That second one is load-bearing
		beyond metaclasses -- object >> ___pyMetaclass___ deliberately declines
		to report a declared ``metaclass='' because copy() tests a class with
		``issubclass(type(x), type)'', which was false while Meta rooted at
		PythonInstance.  Rooting here is what makes reporting it safe.

		It does NOT by itself make class creation route through the metaclass;
		type carries no construction protocol yet.  See type's comment."
		((only isKindOf: NameAst) and: [only id asString = 'type'])
			ifTrue: [^ e var: 'type'].
		"``class X(str):`` subclasses Unicode32, not the Unicode7 that the
		name ``str'' resolves to.  GemStone migrates a Unicode string to
		the canonical wider class IN PLACE when it is handed a character
		out of range, which silently stripped the Python subclass off any
		instance holding non-ASCII.  See importlib >>
		___widenStrBase___: for the measured migration table and why
		Unicode16 is not enough."
		((only isKindOf: NameAst) and: [only id asString = 'str'])
			ifTrue: [^ e var: 'Unicode32'].
		"The value printClassHeaderOn: evaluated, not the expression again --
		widened as the literal ``str'' above is, since a base held in a
		variable (``base = str; class K(base)'') is the same Unicode7, and a
		subclass of it lost its identity on the first non-ASCII value (#1706)."
		^ e paren: [
			e send: #'___widenStrBase___:' env: 0
				to: [self ___emitImportlibOn___: e]
				with: {[e paren: [e send: #'at:' env: 0 to: [e var: '___hdrBases___'] with: {[e integer: 1]}]]}]].
	"The bases were evaluated and resolved ONCE by printClassHeaderOn:; this
	reads the result.  Handing the storage-base choice the RESOLVED list is
	exactly what it computed for itself before: its own resolve step is a no-op
	on a list of classes, because only a non-class base is asked for
	__mro_entries__."
	e paren: [
		e send: #'___selectStorageBase___:' env: 0
			to: [self ___emitImportlibOn___: e]
			with: {[e var: '___hdrResolved___']}]

]

{ #category : 'Grail-code generation' }
ClassDefAst >> printSymbolArray: names on: aStream [
	"Emit a literal symbol array #( a b c ) for the given collection
	of strings/symbols -- ClassBuildTextEmitter >> symbolArray:."

	(ClassBuildTextEmitter on: aStream) symbolArray: names

]

{ #category : 'Grail-code generation' }
ClassDefAst >> printSymbolPairArray: pairs on: aStream [
	"Emit a literal array of two-element symbol arrays, #( #( old new ) ... ),
	the shape object class >> ___grailApplyDeclaredRenames___:assigning: reads
	a __renamed__ declaration in -- ClassBuildTextEmitter >> symbolPairArray:."

	(ClassBuildTextEmitter on: aStream) symbolPairArray: pairs

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> renamedNamePairs [
	"Python ``__renamed__ = {'old': 'new', ...}'', Grail's declaration that a
	STORED attribute changed its name: an ordered collection of
	{ oldSymbol . newSymbol } pairs in source order, empty when the class
	declares none.  docs/Schema_Evolution.md.

	Only a dict DISPLAY of string literals is accepted.  A computed dict, a
	non-string key or value, a ``**'' unpacking -- each is a SyntaxError rather
	than a silent skip, because this declaration's whole job is to keep stored
	data reachable: a __renamed__ Grail quietly ignored would strand the values
	it was written to carry.  (__slots__ is lenient about the same shapes, and
	can afford to be: a __slots__ Grail cannot read costs an optimisation, not
	data.)

	Entries are private-name mangled exactly as __slots__ entries are, so
	``__renamed__ = {'__x': '__y'}'' in class C names _C__x and _C__y, which is
	what the body's own ``self.__x'' compiled to."

	| valueAst pairs badShape |
	valueAst := self renamedValueAst.
	valueAst ifNil: [^ OrderedCollection new].
	badShape := [:what |
		SyntaxError @env1:___signal___:
			'__renamed__ must be a dict of string literals, as in ',
			'__renamed__ = {''phone'': ''phones''} (', what, ')'].
	(valueAst isKindOf: DictAst) ifFalse: [^ badShape value: 'not a dict display'].
	pairs := OrderedCollection new.
	1 to: valueAst keys size do: [:i | | k v |
		k := valueAst keys at: i.
		v := valueAst values at: i.
		k isNil ifTrue: [^ badShape value: 'a ** unpacking'].
		((k isKindOf: ConstantAst) and: [k value isKindOf: String])
			ifFalse: [^ badShape value: 'a key that is not a string literal'].
		((v isKindOf: ConstantAst) and: [v value isKindOf: String])
			ifFalse: [^ badShape value: 'a value that is not a string literal'].
		pairs add: (Array
			with: (self ___mangleSlotName___: k value) asSymbol
			with: (self ___mangleSlotName___: v value) asSymbol)].
	^ pairs

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> renamedValueAst [
	"Return the value-expression AST of the class body's ``__renamed__''
	assignment -- plain or annotated -- or nil when the class declares none.
	A later assignment wins, as slotsValueAst has it for __slots__."

	| result |
	result := nil.
	body body do: [:stmt |
		((stmt isKindOf: AssignAst)
			and: [stmt targets size = 1
			and: [(stmt targets first isKindOf: NameAst)
			and: [stmt targets first id asString = '__renamed__']]])
				ifTrue: [result := stmt value].
		((stmt isKindOf: AnnAssignAst)
			and: [(stmt target isKindOf: NameAst)
			and: [stmt target id asString = '__renamed__'
			and: [stmt value notNil]]])
				ifTrue: [result := stmt value].
	].
	^ result

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> selfParameterName [
	"Return the self parameter name from __init__ (or the first
	non-__new__ instance method).  Conventionally `self`, but
	classes that override only __new__ would otherwise pick up
	`cls` here and turn every `self` reference in their other
	methods into a UnboundLocal access."

	| initMethod fallback paramNames |
	"Prefer __init__ explicitly when present."
	initMethod := body body detect: [:stmt |
		(stmt isKindOf: InstanceFunctionDefAst)
			and: [stmt name asString = '__init__']
	] ifNone: [nil].
	initMethod ifNotNil: [
		paramNames := initMethod allParameterNames.
		paramNames isEmpty ifFalse: [^ paramNames first asSymbol]
	].
	"No __init__: fall back to the first instance method whose first
	parameter is `self`, ignoring __new__ (whose first parameter is
	`cls` by convention)."
	fallback := body body detect: [:stmt |
		(stmt isKindOf: InstanceFunctionDefAst)
			and: [stmt name asString ~= '__new__'
			and: [stmt allParameterNames notEmpty
			and: [stmt allParameterNames first asSymbol == #self]]]
	] ifNone: [nil].
	fallback ifNotNil: [^ #self].
	"No method literally takes ``self''.  Fall back to the first
	non-__new__ instance method's first parameter — but never to
	``cls'': that's a decorated classmethod-alike the parser didn't
	re-class (django's @classproperty), and adopting it would make
	every plain ``self'' method in the class miscompile (Expression
	in django.db.models.expressions)."
	fallback := body body detect: [:stmt |
		(stmt isKindOf: InstanceFunctionDefAst)
			and: [stmt name asString ~= '__new__'
			and: [stmt allParameterNames notEmpty
			and: [stmt allParameterNames first asSymbol ~~ #cls]]]
	] ifNone: [nil].
	fallback ifNotNil: [
		paramNames := fallback allParameterNames.
		paramNames isEmpty ifFalse: [^ paramNames first asSymbol]
	].
	^ #self

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> sessionLocalValueAst [
	"Return the value-expression AST of the class body's ``__session_local__''
	assignment -- plain or annotated -- or nil when the class declares none
	(docs/Persistent_Modules_and_Classes.md D15).  As for transientValueAst,
	only its presence is read here: the value is evaluated with the body and
	parsed at run time by object class >> ___grailInstallTransientAttrs___."

	| result |
	result := nil.
	body body do: [:stmt |
		((stmt isKindOf: AssignAst)
			and: [stmt targets size = 1
			and: [(stmt targets first isKindOf: NameAst)
			and: [stmt targets first id asString = '__session_local__']]])
				ifTrue: [result := stmt value].
		((stmt isKindOf: AnnAssignAst)
			and: [(stmt target isKindOf: NameAst)
			and: [stmt target id asString = '__session_local__'
			and: [stmt value notNil]]])
				ifTrue: [result := stmt value].
	].
	^ result

]

{ #category : 'Grail-other' }
ClassDefAst >> setBlock: aBlockAst [

	body := aBlockAst.

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> slotNames [
	"Python ``__slots__'' declared attribute names, as an ordered,
	de-duplicated OrderedCollection of Symbols — the names that become
	GemStone named instance variables on the backing class.

	Accepts the common literal forms:
	  __slots__ = 'x'            single string  → (x)
	  __slots__ = ('x', 'y')     tuple of strs
	  __slots__ = ['x', 'y']     list of strs
	  __slots__ = ()             empty (no instance attrs, still no __dict__)

	``__dict__'' and ``__weakref__'' are Python directives (they request a
	dict / weakref slot), not real attribute slots, so they are dropped
	from the instVar set.  A non-constant or non-string element (a
	computed __slots__) can't map to a static instVar and is skipped; the
	class statement lays those slots out when it runs (object class >>
	___grailLayOutSlots___:bases:, #2722).
	Returns an empty collection when the class declares no __slots__."

	| valueAst names addName |
	valueAst := self slotsValueAst.
	valueAst ifNil: [^ OrderedCollection new].
	names := OrderedCollection new.
	addName := [:s |
		| sym |
		"Apply CPython private-name mangling (``__x'' → ``_<class>__x'').
		Grail does not auto-mangle attribute access, so stdlib code that
		declares such a slot reaches it via the explicit mangled name
		(e.g. weakref's _Proxy declares ``__slots__ = ('__ref',)'' and uses
		``_Proxy__ref''); mangling the slot to match keeps it findable."
		"A string that is not an identifier is no slot at all: the class
		statement raises CPython's ``__slots__ must be identifiers''
		TypeError when it runs (builtins >> ___isPythonIdentifier___:).  As
		an instVar name it reached the generated class definition, where one
		holding a NUL (test_descr's test_slots) is an illegal character: the
		method compiled to a codegen-gap stub on both arms, and under IR its
		build fell back first.  So it is skipped here and left to that
		runtime check."
		(self ___isSlotIdentifier___: s) ifTrue: [
			sym := (self ___mangleSlotName___: s) asSymbol.
			((sym == #'__dict__') or: [sym == #'__weakref__']) ifFalse: [
				(names includes: sym) ifFalse: [names add: sym]]]].
	(valueAst isKindOf: ConstantAst)
		ifTrue: [
			(valueAst value isKindOf: String) ifTrue: [addName value: valueAst value]]
		ifFalse: [
			((valueAst isKindOf: TupleAst) or: [valueAst isKindOf: ListAst]) ifTrue: [
				valueAst elts do: [:elt |
					((elt isKindOf: ConstantAst) and: [elt value isKindOf: String])
						ifTrue: [addName value: elt value]]].
			"``__slots__ = {'banana': 42}'' -- a dict's KEYS are the slots, its
			values their docstrings (test_typing test_parameterized_slots_dict)."
			(valueAst isKindOf: DictAst) ifTrue: [
				(valueAst keys ifNil: [#()]) do: [:k |
					((k isKindOf: ConstantAst) and: [k value isKindOf: String])
						ifTrue: [addName value: k value]]]].
	^ names

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> slotsDeclareDict [
	"True when the class declares __slots__ as a recognized literal that
	names ``__dict__'' -- the string itself, or a member of a tuple, list or
	dict of constant strings.  slotsDeclaredStrict's other half: a computed
	value answers false for both."

	| valueAst elts |
	valueAst := self slotsValueAst.
	valueAst ifNil: [^ false].
	(valueAst isKindOf: ConstantAst) ifTrue: [^ valueAst value = '__dict__'].
	((valueAst isKindOf: TupleAst) or: [(valueAst isKindOf: ListAst)
			or: [valueAst isKindOf: DictAst]]) ifFalse: [^ false].
	elts := (valueAst isKindOf: DictAst)
		ifTrue: [valueAst keys ifNil: [#()]]
		ifFalse: [valueAst elts].
	^ elts anySatisfy: [:elt |
		(elt isKindOf: ConstantAst) and: [elt value = '__dict__']]

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> slotsDeclaredStrict [
	"True when the class declares __slots__ as a recognized literal
	(string, or tuple/list of constant strings) that does NOT include a
	``__dict__'' member.  Such a class forbids non-slot attributes and
	has no per-instance __dict__ (strict CPython __slots__).  A computed /
	unrecognized __slots__ value returns false: what it names, and so whether
	the class is strict, is settled when the class statement runs (object
	class >> ___grailLayOutSlots___:bases:, #2722)."

	| valueAst hasDict |
	valueAst := self slotsValueAst.
	valueAst ifNil: [^ false].
	(valueAst isKindOf: ConstantAst) ifTrue: [
		^ valueAst value isKindOf: String].
	((valueAst isKindOf: TupleAst) or: [(valueAst isKindOf: ListAst)
			or: [valueAst isKindOf: DictAst]]) ifFalse: [
		^ false].
	hasDict := false.
	"A dict's keys name the slots; a ``**'' splat has a nil key, and a
	declaration Grail cannot read stays lenient."
	((valueAst isKindOf: DictAst) ifTrue: [valueAst keys ifNil: [#()]] ifFalse: [valueAst elts]) do: [:elt |
		((elt isKindOf: ConstantAst) and: [elt value isKindOf: String])
			ifTrue: [elt value = '__dict__' ifTrue: [hasDict := true]]
			ifFalse: [^ false]].
	^ hasDict not

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> slotsValueAst [
	"Return the value-expression AST of the class body's ``__slots__''
	assignment — plain ``__slots__ = ...'' or annotated
	``__slots__: T = ...'' — or nil when the class declares no __slots__.
	A later assignment wins if (unusually) __slots__ is assigned twice.

	Nil too for a body that also binds it some other way
	(___bindsSlotsAtRunTime___): no one value here is what the class ends up
	with, and the class statement lays the slots out when it runs."

	| result |
	self ___bindsSlotsAtRunTime___ ifTrue: [^ nil].
	result := nil.
	body body do: [:stmt |
		((stmt isKindOf: AssignAst)
			and: [stmt targets size = 1
			and: [(stmt targets first isKindOf: NameAst)
			and: [stmt targets first id asString = '__slots__']]])
				ifTrue: [result := stmt value].
		((stmt isKindOf: AnnAssignAst)
			and: [(stmt target isKindOf: NameAst)
			and: [stmt target id asString = '__slots__'
			and: [stmt value notNil]]])
				ifTrue: [result := stmt value].
	].
	^ result

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> staticMethodDefs [
	"Return all StaticFunctionDefAst nodes from the class body.
	@staticmethod-decorated functions take no implicit first arg
	(no ``self`` or ``cls``); they're compiled onto the metaclass
	exactly as written so a Python ``Cls.X(args)`` send dispatches
	to a class-side Smalltalk method with the same arity.
	``@overload''-decorated stubs skipped — see instanceMethodDefs."

	^ self ___compiledDefsOfKind___: StaticFunctionDefAst

]

{ #category : 'Grail-Class Compilation' }
ClassDefAst >> transientValueAst [
	"Return the value-expression AST of the class body's ``__transient__''
	assignment -- plain or annotated -- or nil when the class declares none
	(docs/App_Namespaces_Design.md §6.3).  Only its presence is read here:
	the value is evaluated with the body and parsed at run time by
	object class >> ___grailInstallTransientAttrs___."

	| result |
	result := nil.
	body body do: [:stmt |
		((stmt isKindOf: AssignAst)
			and: [stmt targets size = 1
			and: [(stmt targets first isKindOf: NameAst)
			and: [stmt targets first id asString = '__transient__']]])
				ifTrue: [result := stmt value].
		((stmt isKindOf: AnnAssignAst)
			and: [(stmt target isKindOf: NameAst)
			and: [stmt target id asString = '__transient__'
			and: [stmt value notNil]]])
				ifTrue: [result := stmt value].
	].
	^ result

]

{ #category : 'Grail-other' }
ClassDefAst >> type_params [
	^type_params

]

{ #category : 'Grail-other' }
ClassDefAst >> type_params: newValue [
	type_params := newValue

]

{ #category : 'Grail-other' }
ClassDefAst >> value: posArgs value: keywordArgs value: aScope [
	"args are the parameters while arguments are the values"

	self error: 'What should this do?'.
	"| obj result |
	obj := Instance new: aScope copy.
	((obj has: #'__init__') == True) ifTrue: [
		result := obj
			call: #'__init__'
			withArguments: posArgs
			keywords: keywordArgs
			scope: aScope.
	] ifFalse: [
		result := None
	].
	result == None ifFalse: [TypeError signal: '__init__() should return None, not ?'].
	^obj
	"

]
