Class {
	#name : 'PyMethodIRBuilder',
	#superclass : 'Object',
	#instVars : [
		'methNode',
		'targetClass',
		'env',
		'curOffset',
		'locals',
		'sourceBase',
		'blockStack',
		'lexLevel',
		'loopStack',
		'handlerExStack',
		'genLeaf',
		'guardedLocals',
		'nestedFnDepth',
		'closureStack',
		'positionMap',
		'attachedSource',
		'attachedMapSize',
		'pendingPos',
		'deferredInstVars',
		'instVarsResolvedFor',
		'deferredClassHelpers',
		'classHelpersInstalledFor',
		'sendCensus',
		'instVarLeaves',
		'classHelpers',
		'classHelperSends',
		'markerNode',
		'defId',
		'cacheTick',
		'classBuildEmitter',
		'definingClass',
		'definingClassLeaf',
		'definingModuleLeaf',
		'definingModuleClass',
		'doitScope',
		'doitLeaves',
		'doitLabel',
		'doitCompileList',
		'doitNames',
		'doitLeafCache'
	]
}

{ #category : 'instance creation' }
PyMethodIRBuilder class >> class: aClass selector: aSelector env: anEnvId [
	^ self new initClass: aClass selector: aSelector env: anEnvId

]

{ #category : 'accessing' }
PyMethodIRBuilder class >> defIdLiteralPrefix [
	"The prefix of the string literal an IR class method carries its def id
	under (see defId:).  importlib ___irDefIdOf___: reads it back."

	^ '___grailIRDef___:'

]

{ #category : 'accessing' }
PyMethodIRBuilder class >> definingClassName [
	"The name a method's code gives the class it was written in: the key of the
	association it holds the class in (definingClassNode; for a method compiled
	from text, Behavior >> ___grailRuntimeCompileDictionaries___:), which is
	how importlib ___definingClassOf___: finds it."

	^ #'___grailDefiningClass___'

]

{ #category : 'accessing' }
PyMethodIRBuilder class >> definingModuleName [
	"The name a method of a function-local class gives the module instance its
	class statement ran in (#2586): the key of the association it holds the
	instance in (definingModuleNode; for a method compiled from text, Behavior
	>> ___grailRuntimeCompileDictionaries___:).  CallAst class >>
	readsDefiningModule says which code reads it."

	^ #'___grailDefiningModule___'

]

{ #category : 'doit' }
PyMethodIRBuilder class >> doitLeafNameFor: aScopeKey [
	"The name a NameAst spells for the doit-scope key aScopeKey: the key,
	unless it is a Smalltalk pseudo-variable's mangled stand-in
	(``___pyresv_self___''), whose Python name is the NameAst's id
	(NameAst class >> doitScopeNameFor:).  Not doitScopeNameToPythonName:,
	which also answers ``_'' for ``___unused___'': the parser spells ``_''
	that way in the code too, so ``___unused___'' is the NameAst's id."

	| s |
	s := aScopeKey asString.
	((s beginsWith: '___pyresv_') and: [s endsWith: '___'])
		ifFalse: [^ aScopeKey asSymbol].
	^ (s copyFrom: 11 to: s size - 3) asSymbol

]

{ #category : 'capability' }
PyMethodIRBuilder class >> supportedOnThisPlatform [
	"Answer whether the direct-to-IR path can actually build methods here.  The
	builder drives the kernel GsCom* node classes and GsNMethod>>generateFromIR:
	(primitive 679); both are 4.0+ kernel machinery.  On 3.7.x the GsCom* node
	classes exist but their instance-variable layout and API differs.
	importlib caches the result per session; this need run only once.

	This is the CAPABILITY gate only.  Whether IR is REQUESTED is
	importlib>>___irCodegenFlag___ (the GRAIL_IR_CODEGEN env var), which tests
	override with ___irCodegenForce___:; reading the env var here as well would
	make a forced test silently compile through the text path.

	It answers the question by VERSION, and generates nothing.  So a 4.0 build
	older than the server commit the builder needs (e647f739 names aee5f5d51)
	answers true and then fails on the first def -- deliberately, since that same
	commit made IR errors signal normally so they can be debugged.  Do not read
	this as a promise that an under-equipped kernel is kept off the IR path; see
	importlib>>___irCodegenSupported___ for what that costs and what to do about
	it."

  ^ System _gemVersionNum >= 40000

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___bindDefiningClass___ [
	"Point the tree's defining-class leaf (definingClassNode) at the class this
	generation's method belongs to: the one a copy was told
	(___irGenerateFor___:definer:), else the class it is generated for -- and
	its defining-module leaf (definingModuleNode), if it has one, at the
	module instance that class records (___definingModuleFor___:).

	A fresh association each time.  A generated method keeps the association
	it was given, so the ones made before from this tree keep their class."

	| cls |
	(definingClassLeaf isNil and: [definingModuleLeaf isNil]) ifTrue: [^ self].
	cls := definingClass ifNil: [targetClass].
	cls isMeta ifTrue: [cls := cls thisClass].
	definingClassLeaf isNil ifFalse: [
		definingClassLeaf literalVariable:
			(SymbolAssociation newWithKey: self class definingClassName value: cls)].
	"...and the module leaf (definingModuleNode) at the module instance that
	class's statement ran in, in the same way."
	definingModuleLeaf isNil ifFalse: [
		definingModuleLeaf literalVariable:
			(SymbolAssociation newWithKey: self class definingModuleName
				value: (self ___definingModuleFor___: cls))]

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___compileClassHelper___: aSelector source: aBuilder on: aClass [
	"File one class-statement helper onto aClass, env 1, and prove it landed.
	The helper runs as part of this method, so its defining class is this
	method's (definingClassNode).

	The helper is a PyMethodIRBuilder holding the class build as IR
	(ClassDefAst >> ___irBuildClassHelper___:...), generated for aClass.
	(Until plan P3.7c it could also be the class emit's TEXT, compiled here.)

	A failure has to RAISE rather than answer: the seam's handler turns it into
	a fallback to the whole method's text, and the alternative is a method
	whose class statement sends a selector nothing implements."

	"___irRegenerateOn___: generates the finished tree for aClass and installs
	it under the helper's selector; the build names no class but the one it
	is generated for, so one tree serves every class a shared build installs
	it on."
	aBuilder ___irRegenerateOn___: aClass definer: definingClass.
	[aClass addCategory: 'Grail-IR Class Helpers' environmentId: 1]
		on: Error do: [:ex | ex return: nil].
	aClass moveMethod: aSelector toCategory: 'Grail-IR Class Helpers' environmentId: 1.
	(aClass includesSelector: aSelector environmentId: 1) ifFalse: [
		Error signal: 'IR class helper did not compile: ' , aSelector asString].
	^ self

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___definingModuleFor___: aClass [
	"The module instance a method of aClass reads its module's names on, when
	the method reads it as a literal (definingModuleNode): the one aClass's
	class statement ran in, which that statement records on the class
	(Behavior >> ___grailDefiningModule___, #2586).

	A class with no record was not built by such a statement: the stand-in a
	memo is generated on once to prove it builds (importlib
	___irRegisterDef:forClass:name:classSide:), whose method is thrown away,
	answers nil; any other -- one an older class statement built -- the
	session's instance of the module class, which is what the read answered
	before there was a record."

	| m |
	aClass isNil ifTrue: [^ nil].
	m := aClass @env1:___grailDefiningModule___.
	m notNil ifTrue: [^ m].
	(definingModuleClass isNil
		or: [aClass == importlib ___irShareStandInClass___]) ifTrue: [^ nil].
	^ definingModuleClass ___instance___

]

{ #category : 'doit' }
PyMethodIRBuilder >> ___doitLeafFor___: aSymbol [
	"The literal-variable leaf on the doit scope's association for the Python
	name aSymbol, in a builder made while a doit is built through IR (plan
	P5.4), or nil -- outside such a build, or for a name the doit's scope does
	not carry (ModuleAst >> ___irDoitNamesIn___: decides which it does).  One
	leaf per name per builder, counted as a doit-scope leaf
	(isDoitScopeLeaf:), so a read of it is guarded as the doit's is."

	| assoc leaf |
	doitNames isNil ifTrue: [^ nil].
	doitLeafCache notNil ifTrue: [
		leaf := doitLeafCache at: aSymbol otherwise: nil.
		leaf notNil ifTrue: [^ leaf]].
	assoc := doitNames at: aSymbol otherwise: nil.
	assoc isNil ifTrue: [^ nil].
	leaf := GsComVarLeaf new literalVariable: assoc.
	doitLeafCache isNil ifTrue: [doitLeafCache := IdentityKeyValueDictionary new].
	doitLeafCache at: aSymbol put: leaf.
	doitLeaves isNil ifTrue: [doitLeaves := IdentitySet new].
	doitLeaves add: leaf.
	^ leaf

]

{ #category : 'private' }
PyMethodIRBuilder >> ___emitPythonIdentityMarker___ [
	"Declare and STORE ``___grailPython___'', so the generated method says in
	memory that it is compiled Python.

	WHY AT ALL.  ``BaseException >> ___isGeneratedPythonMethod___:'' has to
	answer that per frame -- the stack INTERLEAVES the two languages rather than
	layering them (a Python ``__lt__'' called from Smalltalk's sort, called from
	a Python ``sorted''), so there is no boundary frame to mark and every frame
	must answer for itself.  The text path answers from the ``<grailPython>''
	pragma (#880), but an IR-built method can carry no pragma: pragmas are
	created by GemStone's Smalltalk LEXER (comparse.c appendToPragmasObj, the
	only writer of cst->PragmasH) and copied into debugInfo by the generator
	(comgen.c:1721), and primitive 679 runs the generator WITHOUT the lexer.
	GsComMethNode has no pragma ivar to carry one either.  So IR methods fell
	through to the SOURCE probe -- the one read that goes back to the repository
	and can fault under concurrent shard workers.  This is the in-memory answer
	they lacked.

	WHY IT IS STORED RATHER THAN JUST DECLARED, which is the whole cost of this:
	the generator DROPS an unreferenced temp.  Measured -- a temp declared and
	never touched yields ``argsAndTemps = anArray( )'', while the same temp with
	one store yields ``anArray( #'___grailPython___')''.  So the marker cannot
	be a free declaration; it costs a frame word AND one store executed per
	call.  ``trueLit'' rather than a nil literal because the VALUE is never
	read -- argsAndTemps reports NAMES out of debugInfo -- so the cheapest
	certain literal wins.

	Emitted from ``initClass:selector:env:'' so it is the method's FIRST
	statement and every builder path gets it without knowing about it; that is
	also the only place a GsComMethNode is constructed.  It carries no source
	offset (curOffset is still nil here) and is not a send, so it adds no
	position-map entry and moves no line."

	| leaf |
	leaf := self tempNamed: #'___grailPython___'.
	markerNode := self add: (self assign: leaf from: self trueLit).
	^ self

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___installDeferredClassHelpersOn___: aClass [
	"Compile every deferred class-statement helper onto the class this
	regeneration is for.  Once per class, which is once per CALL of the
	enclosing def -- the same lifetime the class itself has, and the same
	lifetime the text path pays for the whole method."

	"An ORDINARY build's helpers went onto the class it was built for, and are
	recorded in classHelpers; regenerated onto another class they have to go
	there too (P2.1's regenerate API)."
	(deferredClassHelpers ifNil: [classHelpers]) ifNotNil: [:helpers |
		helpers do: [:entry |
			self ___compileClassHelper___: (entry at: 1) source: (entry at: 2) on: aClass.
			(entry at: 3) ifTrue: [
				self ___compileClassHelper___: (entry at: 1) source: (entry at: 2) on: aClass class]]].
	classHelpersInstalledFor := aClass.
	^ self

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irGenerateFor___: aClass as: aSelector definer: aDefiner [
	"___irGenerateFor___:definer:, the method generated under aSelector instead of the
	def's own -- a ``___grailOrig_'' or ``___grailDirect'' copy (P2.2).  The
	copy must carry the selector it is installed under, as the prefixed text
	twin's recompile gave it: UnboundMethod and the traceback read the shadow's
	original name back from its selector.  aSelector has the def's arity (a
	prefix on the first keyword).  The builder keeps its own selector."

	| original |
	original := methNode selector.
	^ [methNode selector: aSelector.
	   self ___irGenerateFor___: aClass definer: aDefiner]
		ensure: [methNode selector: original]

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irGenerateFor___: aClass definer: aDefiner [
	"Generate the already-built IR for aClass and answer the GsNMethod WITHOUT
	installing it anywhere -- the regenerate API's core (P2.1), for a consumer
	that installs the method itself (under another selector, or as a session
	method) or not at all (UnboundMethod's special-receiver form, which only
	runs it).

	The method is a COPY, so the class it was written in is another: aDefiner,
	which its closure cells and parameter defaults are read from
	(definingClassNode, importlib ___definingClassOf___:); nil for aClass.

	What of a finished IR method depends on the class it is generated for is
	exactly three things, and this rewrites all three:

	  * the method node's ``inClass'' (methNode class:);
	  * every named-instVar leaf's OFFSET, resolved by NAME against aClass --
	    every leaf, not only the deferred ones, since an ordinary build
	    resolved its leaves against the class it was built for.  (No emitter
	    makes such a leaf today: instVarNamed: has no sender since slots
	    became per-class layout POSITIONS read through accessor sends,
	    docs/Instance_Attribute_Indexed_Slots.md.  The rewrite is kept so a
	    leaf, if one comes back, cannot carry one class's offset to another.);
	  * a class statement's helper, which the method PERFORMS on its
	    receiver (___irPerformingHelpers___:do:) and which is generated for
	    aClass too.  Not installed here: a consumer that installs calls
	    ___irRegenerateOn___:, which files the helpers.

	Nothing else in the tree names a class.  super() and __class__ read the
	DEFINING class, globals are literal associations off the symbol list, and
	the position map is SmallIntegers, so a method generated for another class
	still answers as the def it came from."

	targetClass := aClass.
	definingClass := aDefiner.
	methNode class: aClass.
	self ___resolveDeferredInstVarsOn___: aClass.
	^ self
		___irPerformingHelpers___: [:entry | self ___irGenerateHelper___: entry for: aClass]
		do: [self generatedMethod]

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irGenerateHelper___: anEntry for: aClass [
	"The class-statement helper anEntry ({ selector. builder.
	alsoOnTheMetaclass }, see classHelpers) as a method of aClass, installed
	NOWHERE -- for a copy of this method generated for aClass
	(___irGenerateFor___:definer:).  Generated from its IR, so a helper's own class
	statements are handled the same way, recursively.  A failure raises: the
	consumer then keeps its old route.

	Even where aClass has a method under the helper's selector: the selector is
	a source offset and a class name, which two modules can share, so one found
	by name on an unrelated class may build a different class.

	The census counts the ones aClass has no such method for, its metaclass
	asked for a def that runs with the class as its receiver."

	| helper |
	helper := (anEntry at: 2) ___irGenerateFor___: aClass definer: definingClass.
	(importlib ___irCensusOn___
		and: [(((anEntry at: 3) ifTrue: [aClass class] ifFalse: [aClass])
			whichClassIncludesSelector: (anEntry at: 1) environmentId: 1) isNil]) ifTrue: [
				importlib ___irCensusNote___: ((anEntry at: 3)
						ifTrue: [#'cp:helper:class-performed']
						ifFalse: [#'cp:helper:performed'])
					module: importlib ___irCensusModuleName___
					def: aClass name asString , '>>' , (anEntry at: 1) asString count: 1].
	^ helper

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irInstalledHelper___: anEntry [
	"The class-statement helper anEntry ({ selector. builder.
	alsoOnTheMetaclass }, see classHelpers) as it was filed on targetClass for
	this build (___compileClassHelper___:source:on:): the metaclass's where the
	def runs with the class as its receiver.  Read from the class's own
	dictionary, so an inherited helper of the same selector cannot stand in."

	| home |
	home := (anEntry at: 3) ifTrue: [targetClass class] ifFalse: [targetClass].
	^ (home compiledMethodAt: (anEntry at: 1) environmentId: 1 otherwise: nil)
		ifNil: [Error signal: 'PyMethodIRBuilder: ' , home name asString
			, ' has no class-statement helper ' , (anEntry at: 1) printString]

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irNoteClassHelper___: aSelector source: aString [
	"Take a class statement's helper (cut 76), built through IR -- installing it
	NOW for an ordinary build, DEFERRING it for a shared one.

	A shared build (see deferInstVars) has no real class at emit time:
	targetClass is importlib's stand-in, so compiling the helper there installs
	it where the method will never run.  The selector is derived from the
	class's source offset and name, so it is stable across regenerations and
	the send finds nothing on the class the method is actually installed on --
	``a MyTzInfo class does not understand #'___irClassDef_91742_MyStr___''',
	which is what test.test_datetime read under the flag once #983 removed the
	refusal that had been standing in for this.

	Deferring is sound for the same reason deferring an instVar offset is: the
	helper's build is the class body's, which does not mention the enclosing
	class at all.  Only where it is installed depends on the class,
	and ___irRegenerateOn___: knows that."

	^ self ___irNoteClassHelper___: aSelector source: aString classSide: false

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irNoteClassHelper___: aSelector source: aString classSide: aBoolean [
	"___irNoteClassHelper___:source:, also filing the helper on the METACLASS
	when aBoolean says the enclosing def runs with the class as its receiver
	(ClassDefAst >> ___irRunsWithClassReceiver___, #1424) -- where its send
	will look for it.

	aString is the PyMethodIRBuilder of the helper, built through IR (P3.2);
	until plan P3.7c it could also be a compiled-text helper's source."

	"Every helper is RECORDED, whichever way it is installed: a regeneration
	onto another class (___irGenerateFor___:definer:) has to find the class statement's
	helper where the method will look for it, and an ordinary build compiled
	it only onto the class it was built for."
	classHelpers isNil ifTrue: [classHelpers := OrderedCollection new].
	classHelpers add: (Array with: aSelector with: aString with: aBoolean).
	"A DOIT's class statement (plan P5.4), or one nested in its class body:
	there is no class to file the helper on -- the doit is an anonymous method
	of UndefinedObject -- so it is only recorded, and every generation
	performs it (generatedDoitMethod, ___irGenerateFor___:definer:)."
	self ___performsItsHelpers___ ifTrue: [^ self].
	deferredInstVars isNil ifTrue: [
		self ___compileClassHelper___: aSelector source: aString on: targetClass.
		aBoolean ifTrue: [
			self ___compileClassHelper___: aSelector source: aString on: targetClass class].
		^ self].
	deferredClassHelpers isNil ifTrue: [deferredClassHelpers := OrderedCollection new].
	deferredClassHelpers add: (Array with: aSelector with: aString with: aBoolean).
	^ self

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irNoteClassHelperSend___: aSendNode selector: aSelector [
	"Remember aSendNode as a send of the class-statement helper aSelector, and
	answer it.  ClassDefAst >> ___emitIRStatementOn___: notes every helper send
	it emits, and each generation turns the send into a perform of the helper
	that belongs to the method it generates (___irPerformingHelpers___:do:).
	Recording writes nothing into the tree."

	classHelperSends isNil ifTrue: [classHelperSends := OrderedCollection new].
	classHelperSends add: (Array with: aSelector with: aSendNode).
	^ aSendNode

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irPerformingHelpers___: aHelperBlock do: aBlock [
	"Evaluate aBlock -- a generation -- with every send of a class-statement
	helper turned into a perform of the helper METHOD that aHelperBlock
	answers for the helper's entry (see classHelpers), and answer its value.

	A method never SENDS a helper: a send is looked up on the receiver, and the
	receiver need not be an instance of the class the def was written in.
	Python's functions take any first argument, and Grail runs the one compiled
	method for all of them -- ``C.m(other)'', ``D.m = C.m'', the class
	dataclass(slots=True) rebuilds from C's namespace, super() in a class whose
	base is a merged copy -- so the send reached a class with no such helper
	and died with a MessageNotUnderstood no Python ``except'' can see.  It
	could also find the wrong one: the selector is a source offset and a class
	name, which two modules can share.  The method therefore holds its helper
	as a literal and runs it on its own receiver
	(___irWithHelperSend___:performing:do:), whatever that is.

	The helper is still FILED on the class (___irNoteClassHelper___:...), where
	a rebuild replaces it and the module's bookkeeping finds it.

	Each selector is taken once, with every send of it: a second entry under
	the same selector would rewrite sends that are already performs.

	A helper whose send was not recorded raises: the method would be left with
	a send nothing here can fix.  The consumer then refuses the copy, or the
	def falls back to text."

	| retargets seen run |
	classHelpers isNil ifTrue: [^ aBlock value].
	retargets := OrderedCollection new.
	seen := IdentitySet new.
	classHelpers do: [:entry |
		(seen includes: (entry at: 1)) ifFalse: [ | sends helper |
			seen add: (entry at: 1).
			sends := (classHelperSends ifNil: [#()])
				select: [:pair | (pair at: 1) == (entry at: 1)].
			sends isEmpty ifTrue: [
				Error signal: 'PyMethodIRBuilder: no send recorded for the class-statement helper '
					, (entry at: 1) printString].
			helper := aHelperBlock value: entry.
			sends do: [:pair | retargets add: (Array with: (pair at: 2) with: helper)]]].
	run := aBlock.
	retargets do: [:r |
		| inner |
		inner := run.
		run := [self ___irWithHelperSend___: (r at: 1) performing: (r at: 2) do: inner]].
	^ run value

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irRegenerateOn___: aClass [
	"Generate the ALREADY-BUILT IR again, for a DIFFERENT class, and install the
	result in that class's env-`env` dictionary; answer the GsNMethod.

	This is what makes a method-local class's method reusable (cut 79).  Such a
	class is built afresh on every call of its enclosing def, so a method cannot
	simply be built once and shared: a GsNMethod carries an `inClass`, and
	`whichClassIncludesSelector:environmentId:` -- which is a CACHING PRIMITIVE,
	not a dictionary walk -- answers that class rather than the one whose
	dictionary holds the entry.  Sharing therefore made the class-body
	@property's getter/setter pair look like it came from two different classes
	and `___grailPyDefinedAccessorPair___:setter:` declined it, so `T().p`
	answered the BoundMethod (measured, and the reason this method exists).

	Regenerating is sound because the IR node tree is COMPLETE and
	self-contained: `class:` is the only thing in it that names the target, the
	position map holds SmallIntegers, and `attachPositionMap` recomputes the
	attached source from `attachedSource` each time, so it is idempotent.
	Measured: two generations of one methNode for two classes answer two
	GsNMethods, each with its own correct `inClass`, both running and both
	carrying the same Python source.

	It is also CHEAPER than what it replaces -- primitive 679 over a finished
	node tree, against the source compile of the whole method text that the
	flag-off path does on every one of those calls."

	^ self ___irRegenerateOn___: aClass definer: nil

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irRegenerateOn___: aClass definer: aDefiner [
	"___irRegenerateOn___:, for a method whose defining class is aDefiner: a
	copy of one written in another class's body (___irGenerateFor___:definer:),
	or a helper of such a copy.  nil for aClass."

	targetClass := aClass.
	definingClass := aDefiner.
	methNode class: aClass.
	self ___resolveDeferredInstVarsOn___: aClass.
	self ___installDeferredClassHelpersOn___: aClass.
	^ self install

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irReleaseClass___ [
	"Let go of the class this builder last generated a method for, when the
	session made it and has not committed it, so that gc.collect() can free it
	(ClassRecordEphemeron).  Every generation names its class first
	(___irRegenerateOn___:definer:, ___irGenerateFor___:definer:) and binds the
	defining-class leaf to it (___bindDefiningClass___), so nothing is lost.
	The builders of its class-statement helpers let go too."

	(targetClass ~~ nil and: [targetClass isCommitted not]) ifTrue: [
		targetClass := nil.
		methNode class: nil].
	(definingClass ~~ nil and: [definingClass isCommitted not]) ifTrue: [
		definingClass := nil].
	instVarsResolvedFor := nil.
	classHelpersInstalledFor := nil.
	(targetClass == nil and: [definingClassLeaf ~~ nil]) ifTrue: [
		definingClassLeaf literalVariable:
			(SymbolAssociation newWithKey: self class definingClassName value: nil)].
	{ classHelpers. deferredClassHelpers } do: [:helpers |
		helpers == nil ifFalse: [
			helpers do: [:each | (each at: 2) ___irReleaseClass___]]]

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___irWithHelperSend___: aSendNode performing: aMethod do: aBlock [
	"Evaluate aBlock -- a generation -- with aSendNode, a send of a class-
	statement helper to self, turned into ``self with: ... performMethod:
	aMethod'' (env 0, the kernel-native variants for 0 to 3 arguments, which
	covers every helper arity); the node is restored afterwards, so the tree
	stays the one every other generation uses.

	The receiver is unchanged.  Run against a special receiver, aMethod must
	be compiled for that receiver's class, as the method itself is (primitive
	2027; UnboundMethod >> ___methodForSpecialReceiver___:class:), which is
	what ___irGenerateHelper___:for: gives.

	Every instance variable of the node is saved and put back; ``arguments''
	is replaced by a copy before the extra argument is appended, because
	appendArgument: adds to the collection in place."

	| n saved argsIndex perform |
	n := aSendNode class instSize.
	saved := (1 to: n) collect: [:i | aSendNode instVarAt: i].
	argsIndex := aSendNode class allInstVarNames indexOf: #'arguments'.
	argsIndex = 0 ifTrue: [Error signal: 'PyMethodIRBuilder: GsComSendNode has no arguments'].
	perform := #(#'performMethod:' #'with:performMethod:' #'with:with:performMethod:'
		#'with:with:with:performMethod:')
			at: (saved at: argsIndex) size + 1
			ifAbsent: [Error signal: 'PyMethodIRBuilder: no performMethod: for '
				, (saved at: argsIndex) size printString , ' arguments'].
	^ [aSendNode instVarAt: argsIndex put: (saved at: argsIndex) copy.
	   aSendNode selector: perform env: 0.
	   aSendNode appendArgument: (GsComLiteralNode newObject: aMethod).
	   aBlock value]
		ensure: [1 to: n do: [:i | aSendNode instVarAt: i put: (saved at: i)]]

]

{ #category : 'building' }
PyMethodIRBuilder >> ___noteInstVarLeaf___: aLeaf named: aSymbol [
	"Remember aLeaf under its instVar name and answer it, so a regeneration can
	rewrite its offset for another class (___resolveInstVarLeavesOn___:).
	Every leaf, in a list rather than keyed by name: the local table is swapped
	out around a parameter default (withoutLocalsDo:), so one name can be given
	two leaves, and each of them has to be rewritten."

	instVarLeaves isNil ifTrue: [instVarLeaves := OrderedCollection new].
	instVarLeaves add: aSymbol -> aLeaf.
	^ aLeaf

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___performsItsHelpers___ [
	"Does this build only PERFORM its class statements' helpers, never file
	them on a class?  A doit's does (plan P5.4), and so does the helper of a
	class statement in a doit: both are methods of UndefinedObject, which
	nothing may be installed on."

	^ self isDoit or: [targetClass == UndefinedObject]

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___resolveDeferredInstVarsOn___: aClass [
	"Rewrite every deferred named-instVar leaf (see deferInstVars) to aClass's
	own offset, and record that the tree is now generation-ready for aClass.

	Signals when aClass lacks one of the names, which is the caller's signal to
	take the text path -- importlib's ___irRegenerateMethod___:selector:on:category:
	answers false on any Error and the class-build statement compiles the source
	instead.  That is not a theoretical arm: a slot read compiles against the
	class the emit CONTEXT named, and a helper whose base turns out not to carry
	the inherited slot has no instVar to resolve to."

	| names |
	deferredInstVars isNil ifTrue: [^ self ___resolveInstVarLeavesOn___: aClass].
	names := aClass allInstVarNames.
	deferredInstVars keysAndValuesDo: [:sym :leaf |
		| idx |
		idx := names indexOf: sym.
		idx = 0 ifTrue: [
			Error signal: 'PyMethodIRBuilder: ' , aClass name asString
				, ' has no instVar named ' , sym printString].
		leaf instanceVariable: sym ivOffset: idx].
	self ___resolveInstVarLeavesOn___: aClass.
	instVarsResolvedFor := aClass.
	^ self

]

{ #category : 'generation' }
PyMethodIRBuilder >> ___resolveInstVarLeavesOn___: aClass [
	"Rewrite EVERY named-instVar leaf this build made to aClass's own offset
	for its name.  ___resolveDeferredInstVarsOn___: rewrites the deferred ones
	(a shared build's stand-in has no slots); an ordinary build resolved its
	leaves against the class it was built for, and a regeneration onto a class
	with another layout -- a subclass whose base declares slots of its own, a
	Smalltalk class under @smalltalk_class -- must not inherit those offsets.
	A name aClass does not carry raises, as a deferred one does."

	| names |
	instVarLeaves isNil ifTrue: [^ self].
	names := aClass allInstVarNames.
	instVarLeaves do: [:assoc |
		| idx |
		idx := names indexOf: assoc key.
		idx = 0 ifTrue: [
			Error signal: 'PyMethodIRBuilder: ' , aClass name asString
				, ' has no instVar named ' , assoc key printString].
		assoc value instanceVariable: assoc key ivOffset: idx].
	^ self

]

{ #category : 'building' }
PyMethodIRBuilder >> add: aNode [
	"Append aNode as a statement in the current (innermost) block/method context."

	self setSourcePosition: aNode.
	blockStack last appendStatement: aNode.
	^ aNode

]

{ #category : 'control' }
PyMethodIRBuilder >> andValue: condNode then: aThenBlock [
	"``(cond) and: [ ... ]'' as an un-added VALUE node, inlined (controlOp
	COMPAR_AND_SELECTOR) exactly as source compilation inlines ``and:'' with a
	literal block argument (oracle: the compiled IR of ``a isNil not and: [b
	includesKey: 1]'' is an ``and:'' send with controlOp 8 over a block).  What
	the argument-binding prologue's ``(kwargs isNil not and: [kwargs
	includesKey: 'p'])'' gate lowers through."

	| s |
	s := self send: #and: to: condNode with: { self inBlockDo: aThenBlock }.
	^ s

]

{ #category : 'building' }
PyMethodIRBuilder >> argNamed: aSymbol [
	^ self argNamed: aSymbol leafName: aSymbol

]

{ #category : 'building' }
PyMethodIRBuilder >> argNamed: aSymbol leafName: aLeafSymbol [
	"A method argument registered under the PYTHON name aSymbol (what leafFor:
	answers for a Name) but named aLeafSymbol in the compiled method -- the
	text's transport identifier for a parameter spelled like a Smalltalk
	pseudo-variable (``self'' -> ``_self'', cut 70)."

	| leaf |
	leaf := GsComVarLeaf new
		methodArg: aLeafSymbol
		argNumber: methNode arguments size + 1.
	methNode appendArg: leaf.
	locals at: aSymbol put: leaf.
	^ leaf

]

{ #category : 'nodes' }
PyMethodIRBuilder >> arrayOf: nodeCollection [
	"A ``{ e1 . e2 . ... }'' array-builder expression (GsComArrayBuilderNode):
	evaluates the element nodes in order and answers a new Array.  What Python
	tuple/list literals lower through."

	| arr |
	arr := GsComArrayBuilderNode new.
	nodeCollection do: [:n | arr appendElement: n].
	^ self setSourcePosition: arr

]

{ #category : 'nodes' }
PyMethodIRBuilder >> assign: aVarLeaf from: aNode [
	"aVarLeaf := aNode.  aVarLeaf is a registered local/temp leaf (leafFor:)."

	^ self setSourcePosition: (GsComAssignmentNode new dest: aVarLeaf source: aNode)

]

{ #category : 'building' }
PyMethodIRBuilder >> at: aModuleOffset [
	"Set the current Python position from a node's ABSOLUTE beginPosition (into
	the module source).  Rebased into the attached source slice by sourceBase, so
	it lines up with methNode srcOffset = 1 and the VM's adjustSrcOffset."

	curOffset := ((aModuleOffset - sourceBase + 1) max: 1).
	^ self

]

{ #category : 'building' }
PyMethodIRBuilder >> at: aModuleOffset span: anEntry [
	"Stamp aModuleOffset AND arm an EXPLICIT position-map entry, given as
	``{ beginOffset. endOffset. beginLine. beginColumn. endLine. endColumn }''
	in module offsets.

	atNode: derives the entry from a node's own extent, which covers every case
	but one: a range that no node has.  CPython blames a re-raise on the whole
	``except*'' CLAUSE -- keyword through the end of its body -- and neither the
	handler nor its last statement answers that extent, so TryAst works it out
	from the source text and hands it here.  The text path does the same thing
	by storing a literal PEP 657 span in ___curPos___.

	Everything after the stamp mirrors atNode: exactly -- the same clamp into
	the attached slice, the same ``outside the slice earns no entry'' rule, and
	the same ARMED-not-recorded discipline, so commitPendingPosition writes it
	only if a send follows."

	| start endPos |
	self at: aModuleOffset.
	attachedSource isNil ifTrue: [^ self].
	start := (((anEntry at: 1) - sourceBase + 1) max: 1).
	endPos := (((anEntry at: 2) - sourceBase + 1) max: start) min: attachedSource size.
	start > attachedSource size ifTrue: [^ self].
	pendingPos := { start. endPos.
		anEntry at: 3. anEntry at: 4. anEntry at: 5. anEntry at: 6 }.
	^ self

]

{ #category : 'building' }
PyMethodIRBuilder >> atNode: aNode [
	"Set the current Python position from aNode AND record aNode's extent in the
	position map.  The stamping half is exactly ``at: aNode beginPosition''; the
	recording half is what lets a traceback name the OPERATION rather than the
	statement.

	WHY THE EXTENT AND NOT JUST THE START.  The VM keeps one source offset per
	step point (``_numSourceOffsets''/``_sourceOffsetsAt:''), and
	``setSourcePosition:'' fills it with the offset set here -- so an ip resolves to a Python OFFSET
	natively, with no Smalltalk-offset half to cross.  But an offset alone
	cannot name a node: nested nodes routinely share a beginPosition.  Measured
	on ``return [(1, 2 + 1 / 0)][0]'', the seven step points carry offsets for
	the division, the addition, the tuple, the list AND the subscript -- and the
	last two are the same offset, because both begin at the same ``[''.  So the
	map records each node's RANGE, and the reader takes the smallest range
	containing the step point's offset, which is the innermost node.  That is
	precisely the rule BaseException>>___mapSpanForMethod___:ip: already applies
	to the text path's map, so this table is read by that method UNCHANGED.

	FLAT, six SmallIntegers per entry rather than a six-element Array per node,
	for the reason the text's map records: SmallIntegers are immediate, so the
	whole table allocates once per method instead of once per node."

	| start endPos lead stampAt |
	aNode isNil ifTrue: [^ self].
	"A node codegen SYNTHESISED has no source position -- the NameAst read of
	each name in a class-body locals() snapshot (CallAst class >>
	___freeVariableReadNode___:parent:, plan P3.6).  Like the text path, which
	does not map such a node (___recordingPrintSmalltalkOn___:), leave the
	enclosing position in place."
	aNode beginPosition isNil ifTrue: [^ self].
	"AN F-STRING REPLACEMENT FIELD IS PARSED BY A CHILD PARSER over ``(expr)''
	 alone, so every node inside it claims line 1, column 1 -- see
	 AbstractNode>>___markFragmentPositions___.  Such a node must neither be
	 recorded (a line-1 range nests inside the true one and would win the
	 innermost contest, blaming line 1 of the file) nor STAMPED (a step point at
	 offset 1 would put the frame on line 1 outright, which is worse than the
	 coarse answer).  Leaving the enclosing position in place degrades to the
	 whole f-string: the right line with a wider caret, which is the same trade
	 the text path's map makes."
	aNode ___hasFragmentPositions___ ifTrue: [^ self].
	"WHERE THE STAMP GOES, which is not always where the node begins.
	 A compound node and its LEADING child begin at the same character --
	 ``_bad + _other'' and ``_bad'', ``f(x)'' and ``f'', ``a[i]'' and ``a'' --
	 so stamping both at that character makes their step points
	 indistinguishable, and the narrower child then wins every lookup.  The
	 text path never had this problem: a step point there lands on the
	 SELECTOR of the Smalltalk send, which for ``a ___binOpAdd___: b'' sits
	 between the operands.  So put the stamp in the same place -- just past the
	 leading child -- while the recorded RANGE stays the node's own.  The line
	 is unaffected, because the operator is on the leading child's last line."
	lead := aNode ___irStampChild___.
	stampAt := aNode beginPosition.
	(lead notNil
		and: [lead beginPosition = aNode beginPosition
		and: [lead endPosition notNil
		and: [aNode endPosition notNil
		and: [lead endPosition < aNode endPosition]]]])
			ifTrue: [stampAt := lead endPosition + 1].
	self at: stampAt.
	attachedSource isNil ifTrue: [^ self].
	start := ((aNode beginPosition - sourceBase + 1) max: 1).
	endPos := aNode endPosition
		ifNil: [aNode beginPosition]
		ifNotNil: [:e | e].
	endPos := ((endPos - sourceBase + 1) max: start) min: attachedSource size.
	"A node outside the attached slice describes nothing this method can be
	 executing, so it earns no entry."
	start > attachedSource size ifTrue: [^ self].
	"ARMED, not recorded: setSourcePosition: commits it if -- and only if -- a send follows.

	 GUARDED, because asking a node for its COLUMNS can raise.  ``column'' and
	 ``endColumn'' scan the module source backwards from the node's position
	 (AbstractLocationNode), and a node whose source or position is not what
	 that scan assumes fails there -- linecache's big module body and a nested
	 __init__ both did, and an IR compile that raises is a silent fallback to
	 the text path, so an unguarded read here costs COVERAGE rather than
	 precision.  Every other reader of these accessors guards them the same way
	 (AbstractNode>>___emitCurPosBefore:on:, BoolOpAst); a node that cannot say
	 where it is simply gets no entry, and the enclosing node's range still
	 covers the step point."
	pendingPos := [{ start. endPos.
		aNode ___tracebackBeginLine___. aNode ___tracebackColumn___.
		aNode endLine. aNode endColumn }]
			on: Error do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: nil].
	^ self

]

{ #category : 'accessing' }
PyMethodIRBuilder >> attachedSource [
	"The Python source slice attached to the method (sourceString:fileName:line:)
	-- the generated method's sourceString up to its position-map trailer -- or
	nil when none was attached."

	^ attachedSource

]

{ #category : 'building' }
PyMethodIRBuilder >> attachPositionMap [
	"Re-attach the source with the position map appended, just before generation.

	IT CANNOT BE ATTACHED EARLIER: the map is only complete once the whole body
	has been emitted, and the source has to be attached before that, because
	every node's offset is rebased against it.  Appending is safe precisely
	because it is an append -- it moves no offset the map describes -- and
	endSrcOffset has to cover the comment or ``sourceString'' would stop short
	of it and the reader would never see it."

	| full name |
	(attachedSource isNil or: [positionMap isNil]) ifTrue: [^ self].
	"ATTACHED ONCE PER SOURCE AND MAP.  A memoized build is generated again for
	every class its class statement makes (___irRegenerateOn___:), and only
	``class:'' changes between those generations: the source and the map do
	not.  Writing the map's comment and re-deriving the node's offsets was 100
	microseconds of each such generation (P4.6c, measured over namedtuple), so
	it is skipped while the map is the size it was attached at.  Every setter of
	the node's source sets attachedSource too, and clears this."
	attachedMapSize = positionMap size ifTrue: [^ self].
	full := attachedSource , self positionMapComment.
	"source: NOT fileName:source: -- only source: re-derives endSrcOffset (and
	srcOffset/sourceInfo) from the new string, which is the whole point of
	re-attaching: fileName:source: assigns source alone, leaving endSrcOffset at
	the pre-append size, and then ``sourceString'' stops short of the comment and
	the reader above never sees the map.  fileName is preserved by hand because
	source: does not carry it."
	name := methNode fileName.
	methNode source: full.
	methNode fileName: name.
	attachedMapSize := positionMap size.
	^ self

]

{ #category : 'doit' }
PyMethodIRBuilder >> beDoitOver: aSymbolDictionary label: aString [
	"Make this the build of a DOIT (plan P5.1): exec / eval / compile code,
	one anonymous method run against aSymbolDictionary, the doit's scope
	(ModuleAst >> ensureModuleScope:), as its text is compiled against a
	symbol list headed by that dictionary.  aString is how the frame-size
	guard names it (``the exec of 'mod'''), the text's label.

	What it changes: frameLimitKind answers ``doit'', so the method and every
	block of it are only counted; and withDoitScopeDo: registers the scope's
	names as literal-variable leaves on its associations, which
	isDoitScopeLeaf: tells from the temps of the defs and comprehensions the
	doit holds."

	doitScope := aSymbolDictionary.
	doitLabel := aString.
	doitLeaves := IdentitySet new.
	"The doit's own names are its registered leaves (withDoitScopeNames:do:),
	not the lazy ones a method or class helper inside it takes (leafFor:)."
	doitNames := nil.
	doitLeafCache := nil.
	^ self

]

{ #category : 'control' }
PyMethodIRBuilder >> blockWithArg: argSymbol do: aOneArgBlock [
	"Open a GsComBlockNode with ONE block argument, run aOneArgBlock passing
	the argument's GsComVarLeaf (reads via var:), close it; answer the block
	node.  Statements are appended via add:, as in inBlockDo:.  The arg is a
	block arg only -- never registered as a method local."

	| blk leaf |
	lexLevel := lexLevel + 1.
	blk := GsComBlockNode new lexLevel: lexLevel.
	self setSourcePosition: blk.
	leaf := GsComVarLeaf new
		blockArg: argSymbol argNumber: 1 forBlock: blk.
	blk appendArg: leaf.
	blockStack addLast: blk.
	aOneArgBlock value: leaf.
	blockStack removeLast.
	lexLevel := lexLevel - 1.
	^ blk

]

{ #category : 'control' }
PyMethodIRBuilder >> blockWithArg: argSymbol temp: tempSymbol do: aTwoArgBlock [
	"A block with one argument AND one block temp -- ``[:arg | | temp | ...]''.
	aTwoArgBlock receives both leaves; statements via add:.  Neither name is
	registered as a method local."

	| blk argLeaf tempLeaf |
	lexLevel := lexLevel + 1.
	blk := GsComBlockNode new lexLevel: lexLevel.
	self setSourcePosition: blk.
	argLeaf := GsComVarLeaf new
		blockArg: argSymbol argNumber: 1 forBlock: blk.
	blk appendArg: argLeaf.
	tempLeaf := GsComVarLeaf new
		blockTemp: tempSymbol sourceLexLevel: lexLevel.
	blk appendTemp: tempLeaf.
	blockStack addLast: blk.
	aTwoArgBlock value: argLeaf value: tempLeaf.
	blockStack removeLast.
	lexLevel := lexLevel - 1.
	^ blk

]

{ #category : 'control' }
PyMethodIRBuilder >> blockWithArgs: argSymbols do: aBlock [
	"A GsComBlockNode with SEVERAL block arguments -- ``[:a :b | ...]'' -- the
	shape an inject:into: takes.  aBlock receives the argument leaves as an
	Array (reads via var:); statements via add:.  None is registered as a
	method local.  blockWithArg:do: is the one-argument case."

	| blk leaves |
	lexLevel := lexLevel + 1.
	blk := GsComBlockNode new lexLevel: lexLevel.
	self setSourcePosition: blk.
	leaves := argSymbols collect: [:sym |
		| leaf |
		leaf := GsComVarLeaf new
			blockArg: sym argNumber: (argSymbols indexOfIdentical: sym) forBlock: blk.
		blk appendArg: leaf.
		leaf].
	blockStack addLast: blk.
	aBlock value: leaves.
	blockStack removeLast.
	lexLevel := lexLevel - 1.
	^ blk

]

{ #category : 'control' }
PyMethodIRBuilder >> blockWithArgs: argSymbols temps: tempSymbols do: aTwoArgBlock [
	"A GsComBlockNode with SEVERAL block arguments AND block temps --
	``[:a :b | | t1 t2 | ...]'' -- the shape of a nested def's closure block
	(cut 64: ``[:___positional___ :___kwargs___ | | a b ... | ...]'').
	aTwoArgBlock receives the argument leaves and the temp leaves, each as an
	Array in order; statements via add:.  None is registered as a method local:
	the nested def's Python-named parameters and locals are bound into the
	local table for the body's duration by withLocals:do:, so a read inside
	the block resolves to its temp and an enclosing local of the same name is
	shadowed, not overwritten -- blockWithTemps:do:'s rule."

	| blk argLeaves tempLeaves |
	lexLevel := lexLevel + 1.
	blk := GsComBlockNode new lexLevel: lexLevel.
	self setSourcePosition: blk.
	argLeaves := argSymbols collect: [:sym |
		| leaf |
		leaf := GsComVarLeaf new
			blockArg: sym argNumber: (argSymbols indexOfIdentical: sym) forBlock: blk.
		blk appendArg: leaf.
		leaf].
	tempLeaves := tempSymbols collect: [:sym |
		| leaf |
		leaf := GsComVarLeaf new
			blockTemp: sym sourceLexLevel: lexLevel.
		blk appendTemp: leaf.
		leaf].
	blockStack addLast: blk.
	aTwoArgBlock value: argLeaves value: tempLeaves.
	blockStack removeLast.
	lexLevel := lexLevel - 1.
	^ blk

]

{ #category : 'control' }
PyMethodIRBuilder >> blockWithTemps: tempSymbols do: aBlock [
	"A zero-argument GsComBlockNode declaring block TEMPS -- ``[| t1 t2 | ...]''
	-- the shape a comprehension's accumulator, source, iterator and target
	temps take in the text (cut 57).  aBlock receives the temp leaves as an
	Array, in order; statements via add:.  None is registered as a method
	local: a Python-named target is bound into the local table for the body's
	duration by withLocals:do:, so a read resolves to the block temp and an
	enclosing method temp of the same name is shadowed, not overwritten."

	| blk leaves |
	lexLevel := lexLevel + 1.
	blk := GsComBlockNode new lexLevel: lexLevel.
	self setSourcePosition: blk.
	leaves := tempSymbols collect: [:sym |
		| leaf |
		leaf := GsComVarLeaf new
			blockTemp: sym sourceLexLevel: lexLevel.
		blk appendTemp: leaf.
		leaf].
	blockStack addLast: blk.
	aBlock value: leaves.
	blockStack removeLast.
	lexLevel := lexLevel - 1.
	^ blk

]

{ #category : 'control' }
PyMethodIRBuilder >> break [
	| brk |
	loopStack isEmpty ifTrue: [Error signal: 'break outside a loop'].
	brk := GsComGotoNode new.
	brk localBreak: loopStack last key.
	brk argNode: self nilLit.
	^ self add: brk

]

{ #category : 'accessing' }
PyMethodIRBuilder >> cacheTick [
	"When importlib's builder cache last used this builder (a session counter),
	or nil while it is not in the cache -- see importlib
	___irCacheBuilder___:forMethod:, which evicts the least recently used."

	^ cacheTick

]

{ #category : 'accessing' }
PyMethodIRBuilder >> cacheTick: anIntegerOrNil [
	cacheTick := anIntegerOrNil

]

{ #category : 'nodes' }
PyMethodIRBuilder >> cascade: rcvrNode sends: sendSpecs env: anEnvId [
	"A cascade ``rcvr sel1: a; sel2: b; yourself'' -- GsComCascadeNode over
	sends whose rcvr is nil.  sendSpecs is a collection of (selector -> args
	Array) associations, in order.  What a keyword-argument dict literal lowers
	through: (PyDict new) at: 'k' put: v; ...; yourself."

	^ self cascade: rcvrNode specs: (sendSpecs collect: [:spec | { spec key. spec value. anEnvId }])

]

{ #category : 'nodes' }
PyMethodIRBuilder >> cascade: rcvrNode specs: sendSpecs [
	"cascade:sends:env: with a per-send environment: each spec is
	{ selector. args Array. envId }.  A keyword dict with a ``**splat'' mixes
	env-0 ``at:put:'' with the env-1 ``___pyUpdate___:'' the text emits for the splat
	(cut 56)."

	| casc |
	casc := GsComCascadeNode new.
	casc rcvr: rcvrNode.
	sendSpecs do: [:spec | | snd |
		sendCensus ifNotNil: [:c | c add: { spec at: 1. spec at: 3 }].
		snd := GsComSendNode new.
		snd rcvr: nil.
		snd selector: (spec at: 1) env: (spec at: 3).
		(spec at: 2) do: [:a | snd appendArgument: a].
		self setSourcePosition: snd.
		casc appendSend: snd].
	^ self setSourcePosition: casc

]

{ #category : 'accessing' }
PyMethodIRBuilder >> classBuildEmitter [
	"The ClassBuildIREmitter building a method-local class helper on this
	builder (plan P3.2), or nil for every other method.  A class-body value
	expression's IR emit reaches the class build through it: NameAst >>
	___emitIRValueOn___: writes a class-body read through this emitter, as
	the text writes it through ClassBuildTextEmitter (plan P3.3)."

	^ classBuildEmitter

]

{ #category : 'accessing' }
PyMethodIRBuilder >> classBuildEmitter: aClassBuildIREmitter [

	classBuildEmitter := aClassBuildIREmitter

]

{ #category : 'nodes' }
PyMethodIRBuilder >> classCell: aName [
	"The read of aName, a variable of a function enclosing the class whose
	method this is: ``self ___classCell___: #'___cell_<aName>___' of:
	<defining class>''.  The text arm's is CallAst class >>
	___classCellReadOf___:."

	^ self
		send: #'___classCell___:of:'
		to: self selfNode
		with: { self obj: ('___cell_' , aName asString , '___') asSymbol. self definingClassNode }
		env: 1

]

{ #category : 'nodes' }
PyMethodIRBuilder >> classCellSetter: aName [
	"The one-argument block that writes aName, a variable classCell: reads."

	^ self
		send: #'___classCellSetter___:of:'
		to: self selfNode
		with: { self obj: ('___cellSetter_' , aName asString , '___') asSymbol. self definingClassNode }
		env: 1

]

{ #category : 'accessing' }
PyMethodIRBuilder >> classHelpers [
	"Every class-statement helper this build noted, as { selector. helper
	builder. alsoOnTheMetaclass } -- installed now for an ordinary build,
	deferred for a shared one, and recorded either way (see
	___irNoteClassHelper___:source:classSide:)."

	^ classHelpers ifNil: [#()]

]

{ #category : 'building' }
PyMethodIRBuilder >> clearPosition [
	"Forget the current Python position, and any armed map entry: the nodes
	built next carry no source offset until the next at: / atNode:.  A step
	point with no offset resolves to no Python line, so a frame paused there
	is not reported as a Python frame -- what a class-statement helper wants
	for the class-build machinery that runs outside the class body (CPython
	runs it in __build_class__, with no class-body frame;
	ClassBuildIREmitter)."

	curOffset := nil.
	pendingPos := nil.
	^ self

]

{ #category : 'control' }
PyMethodIRBuilder >> closeOpenBlock: aBlockNode [
	"Close the block openBlockWithTemps: opened and answer it.  Refuses one that
	is not the innermost open block, so a mismatched close fails where it
	happened rather than appending statements to the wrong block."

	blockStack last == aBlockNode ifFalse: [
		^ Error signal: 'PyMethodIRBuilder: close of a block that is not the innermost'].
	blockStack removeLast.
	lexLevel := lexLevel - 1.
	^ aBlockNode

]

{ #category : 'private' }
PyMethodIRBuilder >> commitPendingPosition [
	"Append the armed entry to the position map, once."

	| e |
	pendingPos isNil ifTrue: [^ self].
	e := pendingPos.
	pendingPos := nil.
	positionMap isNil ifTrue: [positionMap := OrderedCollection new].
	"One node commonly emits several sends and re-arms between them; every
	 repeat would write an identical entry, and dropping a repeat of the last
	 one removes them all, since they are adjacent by construction."
	(positionMap size >= 6
		and: [(positionMap at: positionMap size - 5) = (e at: 1)
		and: [(positionMap at: positionMap size - 4) = (e at: 2)]])
			ifTrue: [^ self].
	1 to: 6 do: [:i | positionMap add: (e at: i)].
	^ self

]

{ #category : 'control' }
PyMethodIRBuilder >> continue [
	| cont |
	loopStack isEmpty ifTrue: [Error signal: 'continue outside a loop'].
	cont := GsComGotoNode new.
	cont localNext: loopStack last value argForValue: false.
	^ self add: cont

]

{ #category : 'control' }
PyMethodIRBuilder >> currentHandlerEx [
	"The innermost open except handler's ___ex leaf, or nil outside any."

	^ handlerExStack isEmpty ifTrue: [nil] ifFalse: [handlerExStack last]

]

{ #category : 'building' }
PyMethodIRBuilder >> deferInstVars [
	"Build named-instVar leaves WITHOUT resolving their offsets.

	Set by the shared method-local class build, whose target class does not
	exist at emit time: FunctionDefAst>>___irMethodBodyOn___:install: passes
	install:false exactly when importlib will regenerate the finished IR once
	per class the enclosing def's helper creates, and each of those classes has
	its own instVar layout -- a subclass's ``__slots__'' sit above whatever the
	BASE declares, and the base is a run-time expression, so two calls of one
	def can put the same slot at two different offsets.

	An offset is the only thing in a built method that names its class, which is
	why this was the last refusal in ___irMethodLocalClassMethodReason___.
	Deferring it is sound because the leaf is data, not code: generation reads
	the offset out of the node tree at generateFromIR: time, so rewriting it
	before each regeneration gives each class a method with its own layout, and
	a method already generated is unaffected."

	deferredInstVars isNil ifTrue: [deferredInstVars := IdentityKeyValueDictionary new].
	^ self

]

{ #category : 'building' }
PyMethodIRBuilder >> defersInstVars [
	"Whether this is a SHARED build (deferInstVars): one that is generated for
	a class later, so nothing it builds may be filed on its target class now
	-- a class-statement helper included (___irNoteClassHelper___:source:
	classSide:)."

	^ deferredInstVars notNil

]

{ #category : 'accessing' }
PyMethodIRBuilder >> defId [
	"The class-method registration id this build was made for (importlib
	___irDefIdFor___:inClass:name:classSide:), or nil for a build that has
	none (a module-level def, a doit)."

	^ defId

]

{ #category : 'accessing' }
PyMethodIRBuilder >> defId: aString [
	"Record the def's registration id IN THE METHOD: the identity marker's
	store becomes ``___grailPython___'' is assigned the string ___grailIRDef___:<id> instead
	of true.

	This is what lets a method be rebuilt from its Python source in a later
	session (importlib ___irRebuildBuilderFor___:): the id is deterministic and
	self-identifying -- module, class offset, def offset, name, side -- and,
	being in the tree, it is in every method regenerated from it too, so a copy
	the MI merge made onto another class names the same def as the original.
	A per-class table could not follow such a copy, whose inClass is the class
	it was copied to.

	The marker's VALUE is read by nothing else (___isIRPythonMethod___: tests
	the temp's NAME), so a string costs one literal slot and changes no
	behaviour.  Set before generation; a method already generated keeps what it
	had."

	defId := aString.
	markerNode isNil ifTrue: [^ self].
	markerNode
		dest: (self leafFor: #'___grailPython___')
		source: (GsComLiteralNode newString: self class defIdLiteralPrefix , aString asString).
	^ self

]

{ #category : 'nodes' }
PyMethodIRBuilder >> definingClassNode [
	"The class whose body this method was written in, as a literal of the
	method: a variable bound to an association the generation makes
	(___bindDefiningClass___), so one tree serves every class the statement
	builds and every copy.

	What a def closes over and its defaults belong to the function in CPython.
	Grail keeps them on the class, and the method has to say which class
	without asking its receiver, which can be an instance of a subclass with
	cells of the same names (Object >> ___classCell___:of:)."

	definingClassLeaf isNil ifTrue: [
		definingClassLeaf := GsComVarLeaf new literalVariable:
			(SymbolAssociation newWithKey: self class definingClassName value: nil)].
	^ self setSourcePosition: (GsComVariableNode new leaf: definingClassLeaf)

]

{ #category : 'nodes' }
PyMethodIRBuilder >> definingModuleNode [
	"The module instance a method of a function-local class reads its module's
	names on (CallAst class >> readsDefiningModule, #2586), as a literal of the
	method: a variable bound to an association the generation makes
	(___bindDefiningClass___), as definingClassNode is, so one tree serves
	every class the statement builds and every copy.

	That instance is the one the class statement ran in -- the enclosing
	def's own module instance -- so a local class's method reads the globals
	a nested def in the same function reads, in any session, rather than
	those of the session's instance of the module class.  A literal is also
	cheaper than the ``<Mod> @env0:___instance___'' send it replaces."

	definingModuleLeaf isNil ifTrue: [
		definingModuleClass := CallAst moduleClassBeingCompiled.
		definingModuleLeaf := GsComVarLeaf new literalVariable:
			(SymbolAssociation newWithKey: self class definingModuleName value: nil)].
	^ self setSourcePosition: (GsComVariableNode new leaf: definingModuleLeaf)

]

{ #category : 'doit' }
PyMethodIRBuilder >> doitCompileList: aSymbolList [
	"The compile list this doit's globals resolve in (globalNamed:): the
	doit's own symbol list without its scope, which the doit composed when it
	started, so its build does not compose another."

	doitCompileList := aSymbolList

]

{ #category : 'doit' }
PyMethodIRBuilder >> doitGlobalsVar [
	"A read of the doit's ``___pyGlobals___'' handle -- the scope itself, which
	the text names by that bare identifier -- or nil outside a doit that has
	one.  The association is looked up on ModuleAst compilingDoitScope rather
	than this builder's leaves, so it is found inside a def's body too, where
	withoutLocalsNamed:do: or a same-named temp may hide a leaf."

	^ ModuleAst compilingDoitGlobalsAssociation ifNotNil: [:assoc |
		self var: (GsComVarLeaf new literalVariable: assoc)]

]

{ #category : 'doit' }
PyMethodIRBuilder >> doitScope [
	"The SymbolDictionary a doit build runs against (beDoitOver:label:), or nil."

	^ doitScope

]

{ #category : 'generation' }
PyMethodIRBuilder >> ensureEnvDict [
	"The persistent method dict for `env` must exist before at:put:.
	persistentMethodDictForEnv:put: is a protected primitive; the pre-pass in
	___buildModuleClassBody:name: has already compiled an arity stub into env 1,
	so the dict exists.  Guard anyway for standalone callers."

	(targetClass persistentMethodDictForEnv: env) ifNil: [
		"Create the dict the way Behavior>>___compileMethod:category: does -- the
		plain compileMethod:dictionaries:category:environmentId: form.  The
		intoMethodDict: nil / intoCategories: nil variant used here before made
		a dict a LATER ordinary compile on the same class replaced wholesale: a
		class-body method installed first through IR (Counter.__init__, the
		first method of a class the class-method seam ever built) vanished
		when the text-compiled forwarder that followed it created the real
		dict.  The stub is removed again; it exists only to create the dict."
		[targetClass
			compileMethod: '___irStub___ ^ nil'
			dictionaries: importlib ___grailCompileSymbolList___
			category: 'Grail-IR Stub'
			environmentId: env] on: CompileWarning do: [:w | w resume].
		[targetClass @env1:___removeSelector: #'___irStub___' environmentId: env]
			on: Error do: [:e | e return: nil]].
	^ targetClass persistentMethodDictForEnv: env

]

{ #category : 'nodes' }
PyMethodIRBuilder >> falseLit [
	^ self setSourcePosition: GsComLiteralNode newFalse

]

{ #category : 'building' }
PyMethodIRBuilder >> fileName: aName source: aString [
	"Attach the Python source text; node srcOffsets index into it.  The method's
	own source begins at offset 1 of this string, so the methNode's srcOffset MUST
	be 1: codegen's initSrcOffsets reads it as startSrcOffset and rebases every
	step point by adjustSrcOffset(ofs) = ofs - startSrcOffset + 1.  A nil methNode
	srcOffset is read as garbage and mangles every send/return line."

	"The kernel's source: IS this initialization -- it sets srcOffset := 1,
	sourceInfo := 1 and endSrcOffset := size -- so it replaces the hand-poked
	ivars that used to stand in for it.  Two reasons that matters beyond tidiness:
	sourceInfo was never among them, and 4.0 codegen wants it too; and reaching
	into a kernel node by instVarAt:put: is exactly what this builder should not
	be doing.  fileName is set separately because source: does not carry it."
	attachedSource := aString.
	attachedMapSize := nil.
	methNode source: (aString ifNil: ['']).
	methNode fileName: aName.
	^ self

]

{ #category : 'building' }
PyMethodIRBuilder >> firstLine: aLineNumber [
	"The absolute (1-based) module line the attached source slice starts on --
	the def's beginLine.  codegen's initSrcOffsets seeds firstSrcLine from the
	methNode's lineNumber, then reports each step point as firstSrcLine + the
	newlines before its offset, so this is what makes _lineNumberForIp: answer
	ABSOLUTE module lines instead of slice-relative ones."

	methNode lineNumber: aLineNumber.
	^ self

]

{ #category : 'generation' }
PyMethodIRBuilder >> frameLimitKind [
	"The census row suffix the frame-size guard counts this build under
	(importlib ___checkFrameLimitOf___:kind:label:): a module-body statement
	helper (ModuleBodySeam), a class statement's helper (ClassDefAst >>
	___irHelperSelector___:), or a def."

	| s |
	"A DOIT (plan P5.1): exec / eval code, only counted, as its text is
	(importlib ___frameLimitCountOnlyKinds___).  Its defs, lambdas and
	comprehensions are blocks of this one method, so they are checked, and
	counted, as the doit's."
	self isDoit ifTrue: [^ 'doit'].
	s := methNode selector asString.
	((s beginsWith: ModuleBodySeam helperPrefix) or: [s = 'initialize'])
		ifTrue: [^ 'moduleBody'].
	(s beginsWith: '___irClassDef_') ifTrue: [^ 'classHelper'].
	^ 'def'

]

{ #category : 'generation' }
PyMethodIRBuilder >> frameLimitLabel [
	"How the frame-size guard names this build in its error and warning:
	``def 'f' (<file>, line <n>)'', ``the class statement of 'C' (...)'' or
	``module statements (...)''.  The name is read off the attached slice's
	first ``def'' (``class'') line, the file and line off the ``# line <n> file
	<path>'' comment that FunctionDefAst, ClassDefAst and ModuleBodySeam end
	the slice with.  Evaluated only for a method over the limit."

	| kind lines name file line tail head where |
	kind := self frameLimitKind.
	"A doit is named as its text is (ModuleAst >> executeWithScope:as:): ``the
	exec of '<module>''', not by the first def in its source."
	kind = 'doit' ifTrue: [^ doitLabel ifNil: ['a doit']].
	lines := attachedSource isNil
		ifTrue: [#()]
		ifFalse: [attachedSource asString subStrings: (String with: Character lf)].
	"The trailer: the last non-blank line, when it is ``# line <n> file <path>''."
	tail := lines reverse detect: [:ln | ln trimSeparators notEmpty] ifNone: [nil].
	(tail notNil and: [tail trimSeparators beginsWith: '# line ']) ifTrue: [
		| t k |
		t := tail trimSeparators.
		k := t indexOfSubCollection: ' file '.
		line := [(t copyFrom: 8 to: (k > 0 ifTrue: [k - 1] ifFalse: [t size])) trimSeparators asNumber]
			on: Error do: [:ex | ex return: nil].
		k > 0 ifTrue: [file := t copyFrom: k + 6 to: t size]].
	file isNil ifTrue: [file := [methNode fileName] on: Error do: [:ex | ex return: nil]].
	"The name: the identifier after the first ``def'' (``async def'', ``class'')."
	head := kind = 'classHelper' ifTrue: ['class '] ifFalse: ['def '].
	lines do: [:ln |
		| t |
		t := ln trimSeparators.
		(t beginsWith: 'async ') ifTrue: [t := (t copyFrom: 7 to: t size) trimSeparators].
		(name isNil and: [t beginsWith: head]) ifTrue: [
			| rest end |
			rest := (t copyFrom: head size + 1 to: t size) trimSeparators.
			end := rest findFirst: [:c | (c isAlphaNumeric or: [c = $_]) not].
			name := end = 0 ifTrue: [rest] ifFalse: [rest copyFrom: 1 to: end - 1]]].
	name isNil ifTrue: [name := methNode selector asString].
	where := (file ifNil: ['<unknown file>']) asString.
	(line isKindOf: Integer) ifTrue: [where := where , ', line ' , line printString].
	kind = 'moduleBody' ifTrue: [^ 'module statements (' , where , ')'].
	kind = 'classHelper' ifTrue: [^ 'the class statement of ''' , name asString , ''' (' , where , ')'].
	^ 'def ''' , name asString , ''' (' , where , ')'

]

{ #category : 'generation' }
PyMethodIRBuilder >> generatedDoitMethod [
	"generatedMethod for a DOIT (plan P5.4): the class statements it holds
	send helpers filed nowhere (___irNoteClassHelper___:source:classSide:), so
	each send is turned into a perform of the helper generated for the doit's
	class, as a copy of a method generates its helpers
	(___irGenerateFor___:definer:).  A doit with no class statement is
	generatedMethod."

	classHelpers isNil ifTrue: [^ self generatedMethod].
	^ self
		___irPerformingHelpers___: [:entry | self ___irGenerateHelper___: entry for: targetClass]
		do: [self generatedMethod]

]

{ #category : 'generation' }
PyMethodIRBuilder >> generatedMethod [
	"Generate the method from the built IR (primitive 679) and answer it WITHOUT
	installing it anywhere -- used by the capability probe, which must have no side
	effect on any method dictionary.  With WARNINGS (e.g. ``statement with no
	effect'' from a docstring expression statement) generateFromIR: answers an
	Array whose first element is the method -- warnings are non-fatal, exactly
	as they are for a source compile.

	THE ONE generateFromIR: SITE, so it is where the IR arm's frame-size guard
	sits (P4.6d, importlib ___checkFrameLimitOf___:kind:label:): every def,
	class method, regenerated copy, module-body statement helper, class
	statement helper and rebuild comes through here.  Over the limit it raises
	a SystemError in strict mode and otherwise warns and answers the method;
	a module-body statement helper (or ``initialize'') is only counted."

	| result meth |
	self attachPositionMap.
	self ___bindDefiningClass___.
	result := GsNMethod generateFromIR: methNode.
	(result isKindOf: GsNMethod) ifTrue: [meth := result].
	((result isKindOf: Array)
		and: [result size >= 1
		and: [(result at: 1) isKindOf: GsNMethod]])
			ifTrue: [meth := result at: 1].
	meth isNil ifTrue: [
		^ Error signal: 'PyMethodIRBuilder generateFromIR failed: ' , result printString].
	^ importlib ___checkFrameLimitOf___: meth kind: self frameLimitKind label: [self frameLimitLabel]

]

{ #category : 'control' }
PyMethodIRBuilder >> genLeaf [
	"The ``___gen___'' block-argument leaf of the generator / coroutine wrapper
	block whose body is being emitted -- the PythonGenerator (PythonCoroutine,
	PythonAsyncGenerator) the runtime hands the body -- or nil outside a
	wrapped body.  A ``yield'' / ``yield from'' / ``await'' sends to it; a
	``return'' inside one signals PythonReturn instead of returning from home,
	because the home method has already answered the wrapper by the time the
	body runs (cut 53; FunctionDefAst>>___emitIRWrappedBodyOn___:)."

	^ genLeaf

]

{ #category : 'control' }
PyMethodIRBuilder >> genLeaf: aLeafOrNil [
	genLeaf := aLeafOrNil.
	^ self

]

{ #category : 'nodes' }
PyMethodIRBuilder >> globalNamed: aSymbol [
	"Reference a Python-dictionary global (e.g. #None, #Ellipsis) via its
	association on the Grail compile symbol list."

	| assoc |
	"The module instance of a function-local class's method (#2586), which the
	class build writes as a name (CallAst class >> ___emitModuleInstanceOn___:)."
	aSymbol == self class definingModuleName ifTrue: [^ self definingModuleNode].
	"A doit's build composes the compile list once, not per global: a doit is
	built while it runs, often in a loop, and composing the list is a fixed
	cost the text's one compile pays once (plan P5.2, design section 5.3)."
	assoc := (self isDoit
		ifTrue: [doitCompileList ifNil: [doitCompileList := importlib ___grailCompileSymbolList___]]
		ifFalse: [importlib ___grailCompileSymbolList___]) resolveSymbol: aSymbol.
	assoc ifNil: [
		Error signal: 'PyMethodIRBuilder: unknown global ' , aSymbol printString].
	^ self setSourcePosition: (GsComVariableNode new
		leaf: (GsComVarLeaf new literalVariable: assoc))

]

{ #category : 'building' }
PyMethodIRBuilder >> guardLocals: aCollectionOfSymbols [
	"The locals whose READS must carry the text's unbound guard ``(x ifNil:
	[UnboundLocalError ___signalUnbound___: #x])'' (cut 72): set by the def
	build when the flow analysis could not prove every body-local bound before
	every read.  Empty (the default) means bare reads."

	guardedLocals := aCollectionOfSymbols asIdentitySet

]

{ #category : 'building' }
PyMethodIRBuilder >> guardsLocal: aSymbol [
	^ guardedLocals notNil and: [guardedLocals includes: aSymbol]

]

{ #category : 'control' }
PyMethodIRBuilder >> handlerBlockNamed: aSymbol [
	"``[:aSymbol | nil]'' -- a one-argument handler block answering nil, the
	shape the text path emits for its PythonBreak / PythonContinue handlers.
	The arg is declared on the block only (never registered as a method local)."

	^ self handlerBlockNamed: aSymbol answering: self nilLit

]

{ #category : 'control' }
PyMethodIRBuilder >> handlerBlockNamed: aSymbol answering: aValueNode [
	"``[:aSymbol | aValueNode]'' -- a one-argument handler block answering
	aValueNode.  A loop with an else clause answers true from its PythonBreak
	handler, so the else clause can run only when no break ended the loop."

	| blk leaf |
	lexLevel := lexLevel + 1.
	blk := GsComBlockNode new lexLevel: lexLevel.
	self setSourcePosition: blk.
	leaf := GsComVarLeaf new blockArg: aSymbol argNumber: 1 forBlock: blk.
	blk appendArg: leaf.
	blk appendStatement: aValueNode.
	lexLevel := lexLevel - 1.
	^ blk

]

{ #category : 'control' }
PyMethodIRBuilder >> if: condNode then: aThenBlock [
	"add:  (cond) ifTrue: [ ...aThenBlock... ]"

	| ifSend |
	ifSend := self send: #ifTrue: to: condNode with: { self inBlockDo: aThenBlock }.
	^ self add: ifSend

]

{ #category : 'control' }
PyMethodIRBuilder >> if: condNode then: aThenBlock else: anElseBlock [
	"add:  (cond) ifTrue: [ ...aThenBlock... ] ifFalse: [ ...anElseBlock... ]"

	^ self add: (self ifValue: condNode then: aThenBlock else: anElseBlock)

]

{ #category : 'control' }
PyMethodIRBuilder >> ifNilValue: aNode then: aNilBlock [
	"``(x) ifNil: [ ... ]'' as an un-added VALUE node, inlined (controlOp
	COMPAR_IF_NIL): x when non-nil, else the block's value.  The **kwargs
	binding's ``(kwargs ifNil: [PyDict new]) copy'' shape."

	| s |
	s := self send: #ifNil: to: aNode with: { self inBlockDo: aNilBlock }.
	^ s

]

{ #category : 'control' }
PyMethodIRBuilder >> ifNilValue: aNode then: aNilBlock else: aNotNilBlock [
	"``(x) ifNil: [ ... ] ifNotNil: [ ... ]'' as an un-added VALUE node, inlined
	(controlOp COMPAR_IF_NIL_IF_NOTNIL, the zero-argument ifNotNil: form) as
	source compilation inlines it.  The keyword-only binding's ``kwargs ifNil:
	[default] ifNotNil: [kwargs at: 'k' ifAbsent: [default]]'' shape."

	| nilBlk notNilBlk s |
	nilBlk := self inBlockDo: aNilBlock.
	notNilBlk := self inBlockDo: aNotNilBlock.
	s := self send: #ifNil:ifNotNil: to: aNode with: { nilBlk. notNilBlk }.
	^ s

]

{ #category : 'control' }
PyMethodIRBuilder >> ifValue: condNode then: aThenBlock else: anElseBlock [
	"(cond) ifTrue: [ ... ] ifFalse: [ ... ] as an un-added VALUE node (inlined,
	COMPAR_IF_TRUE_IF_FALSE) -- for expression positions (Python's ternary).
	if:then:else: below is the statement form."

	| thenBlk elseBlk ifSend |
	thenBlk := self inBlockDo: aThenBlock.
	elseBlk := self inBlockDo: anElseBlock.
	ifSend := self send: #ifTrue:ifFalse: to: condNode with: { thenBlk. elseBlk }.
	^ ifSend

]

{ #category : 'control' }
PyMethodIRBuilder >> inBlockDo: aZeroArgBlock [
	"Open a GsComBlockNode context, run aZeroArgBlock (which appends statements
	via add:), close it; answer the block node."

	| blk |
	lexLevel := lexLevel + 1.
	blk := GsComBlockNode new lexLevel: lexLevel.
	self setSourcePosition: blk.
	blockStack addLast: blk.
	aZeroArgBlock value.
	blockStack removeLast.
	lexLevel := lexLevel - 1.
	^ blk

]

{ #category : 'initialization' }
PyMethodIRBuilder >> initClass: aClass selector: aSelector env: anEnvId [
	methNode := GsComMethNode newSmalltalk.
	methNode selector: aSelector;
          bodyEnv: anEnvId selectorEnv: anEnvId;
	  class: aClass.
	"``source:'' NOT ``fileName:source:'': only source: initializes the node's
	source-offset info (srcOffset := 1, sourceInfo := 1, endSrcOffset := size),
	and 4.0 codegen REQUIRES it -- generating a node without it raises Error
	2710, ``In ComGenStateSType::initSrcOffsets, a GsComMethNode has no source
	offset info''.  fileName:source: assigns fileName and source and nothing
	else, so passing a nil source here left every offset unset and the
	capability probe below could never generate its throwaway method: IR
	codegen read as UNSUPPORTED on every 4.0 build, silently, and the seam ran
	the text path while the IR tests passed vacuously.
	An empty string is enough (measured); real source arrives later."
	methNode source: ''.
	methNode fileName: 'PyMethodIRBuilder'.
	targetClass := aClass.
	env := anEnvId.
	curOffset := nil.
	locals := IdentityKeyValueDictionary new.
	deferredInstVars := nil.
	instVarsResolvedFor := nil.
	sourceBase := 1.
	"statement context: methNode, then nested GsComBlockNodes; add: appends to
	the innermost.  lexLevel and loopStack drive block nesting + break/continue."
	blockStack := { methNode } .
	lexLevel := 0.
	loopStack := OrderedCollection new.
	handlerExStack := OrderedCollection new.
	genLeaf := nil.
	nestedFnDepth := 0.
	closureStack := OrderedCollection new.
	sendCensus := importlib ___irSendCensus___ ifNotNil: [:census |
		census add: { aClass. aSelector. OrderedCollection new }.
		census last at: 3].
	"A builder made while a DOIT is built through IR (plan P5.4) -- a class
	statement's helper, a method of a class the doit defines -- reads the
	doit's names as the doit does (leafFor:)."
	doitNames := ModuleAst ___irDoitLeafAssociations___.
	doitLeafCache := nil.
	self ___emitPythonIdentityMarker___.
	^ self

]

{ #category : 'control' }
PyMethodIRBuilder >> inNestedFunction [
	"True while the body of a NESTED def or lambda -- a closure block inside
	the method, not the method's own body -- is being emitted (cut 64).  A
	``return'' there cannot be a home return: the block is the Python
	function, and ``^'' would leave the ENCLOSING method (the text's reason for
	its #exception return mode), so ReturnAst signals PythonReturn for the
	block's own ``on: PythonReturn do:'' handler instead, as it does inside a
	generator's wrapper block (genLeaf)."

	^ nestedFnDepth > 0

]

{ #category : 'generation' }
PyMethodIRBuilder >> install [
	"Generate the method (primitive 679, warnings tolerated -- see
	generatedMethod) and install it in the target class's env-`env` method
	dictionary, replacing the arity stub.  Answer the GsNMethod."

	| meth dict sel old |
	"A deferred build (see deferInstVars) carries named-instVar leaves whose
	offsets are placeholders until ___resolveDeferredInstVarsOn___: rewrites them for the
	class actually being installed on.  Generating before that would bake the
	WRONG offset into the method -- a silently wrong slot read, not an error --
	so refuse rather than trust the caller's ordering."
	(deferredInstVars notNil
		and: [deferredInstVars notEmpty
		and: [instVarsResolvedFor ~~ targetClass]]) ifTrue: [
		Error signal: 'PyMethodIRBuilder: deferred instVar offsets not resolved for '
			, targetClass name asString].
	"The same refusal for a deferred CLASS HELPER, and for the same reason:
	installing the method while its class statement's helper sits on the
	stand-in gives a method that generates cleanly and then raises a DNU the
	first time the class statement runs."
	(deferredClassHelpers notNil
		and: [deferredClassHelpers notEmpty
		and: [classHelpersInstalledFor ~~ targetClass]]) ifTrue: [
		Error signal: 'PyMethodIRBuilder: deferred class helpers not installed for '
			, targetClass name asString].
	meth := self
		___irPerformingHelpers___: [:entry | self ___irInstalledHelper___: entry]
		do: [self generatedMethod].
	dict := self ensureEnvDict.
	sel := methNode selector.
	old := dict at: sel otherwise: nil.
	dict at: sel put: meth.
	"Refresh the lookup caches for THIS selector of THIS class (and the classes
	below it), as a source compile does, not every cache in the VM.  This used
	to be ``Behavior _clearLookupCaches:'' for env and env 0, which invalidates
	every method lookup cache and every send-site cache of the session: after
	each install every send anywhere had to look its method up again.  An IR
	install runs for every def of every class a method-local class statement
	makes, so a namedtuple paid for it some twenty times over, spread across
	whatever ran next (#2587).
	Only env's caches: a lookup in env 0 never reads an env-1 dictionary, and
	a source compile into env 1 does not touch env 0's.  The env-0 refresh
	this did as well cost twice the env-1 one (0.09 against 0.05 ms,
	measured), a millisecond per namedtuple."
	targetClass _refreshLookupCache: sel oldMethod: old env: env.
	^ meth

]

{ #category : 'building' }
PyMethodIRBuilder >> instVarNamed: aSymbol [
	"The VarLeaf for a NAMED INSTANCE VARIABLE of the target class -- a
	Python ``__slots__'' entry, which ClassDefAst declares as the mangled
	instVar ``___slot_x___'' (cut 51).  Resolved by offset against the class
	the method is being built ON (targetClass allInstVarNames), which is why
	the slot classes had to wait for the deferred build: the class exists by
	then.  One leaf per name, cached with the locals (a mangled slot name can
	collide with no Python local)."

	| leaf idx |
	(locals at: aSymbol otherwise: nil) ifNotNil: [:l | ^ l].
	idx := targetClass _instVarNames indexOfIdentical: aSymbol.
	idx == 0 ifTrue: [
		"A DEFERRED build has no real class yet -- targetClass is importlib's
		stand-in -- so the offset cannot be known here.  Record the
		leaf and give it a placeholder; ___irRegenerateOn___: rewrites it
		against the class the method is actually installed on, and install
		refuses to generate while any leaf is still unresolved."
		deferredInstVars isNil ifTrue: [
			Error signal: 'PyMethodIRBuilder: ' , targetClass name asString
				, ' has no instVar named ' , aSymbol printString].
		leaf := GsComVarLeaf new
			instanceVariable: aSymbol ivOffset: 1.
		deferredInstVars at: aSymbol put: leaf.
		locals at: aSymbol put: leaf.
		^ self ___noteInstVarLeaf___: leaf named: aSymbol].
	leaf := GsComVarLeaf new
		instanceVariable: aSymbol ivOffset: idx.
	locals at: aSymbol put: leaf.
	^ self ___noteInstVarLeaf___: leaf named: aSymbol

]

{ #category : 'doit' }
PyMethodIRBuilder >> isDoit [
	"Is this the build of a doit (beDoitOver:label:)?"

	^ doitScope notNil

]

{ #category : 'doit' }
PyMethodIRBuilder >> isDoitScopeLeaf: aLeaf [
	"Is aLeaf one of the doit scope's literal-variable leaves (withDoitScopeDo:)
	-- a name the doit's scope binds, rather than a temp of a def, lambda or
	comprehension inside it that happens to share the spelling?"

	^ aLeaf notNil and: [doitLeaves notNil and: [doitLeaves includes: aLeaf]]

]

{ #category : 'doit' }
PyMethodIRBuilder >> isLocalNamed: aSymbol [
	"Is aSymbol registered on this builder as a parameter or local -- a doit's
	own scope leaf included -- rather than answered by leafFor:'s lazy doit
	leaf (plan P5.4)?"

	^ locals includesKey: aSymbol

]

{ #category : 'building' }
PyMethodIRBuilder >> leafFor: aSymbol [
	"The VarLeaf for a registered parameter or local, or nil.

	In a builder made while a DOIT is built through IR (plan P5.4: a class
	statement's helper, a method of a class the doit defines), a name no
	local of its own answers is the doit's: a literal-variable leaf on the
	doit scope's association, made on first use (___doitLeafFor___:).  That
	is the doit's own leaf, and what the text's method, compiled against a
	symbol list headed by the doit's scope, reads for a bare identifier.
	It is not a local: localNameSet and pythonLocalNames leave it out, so
	what an emitter judges a capture of an enclosing def is unchanged."

	^ (locals at: aSymbol otherwise: nil) ifNil: [self ___doitLeafFor___: aSymbol]

]

{ #category : 'building' }
PyMethodIRBuilder >> localNamed: aSymbol sharing: anExistingSymbol [
	"Register the Python name aSymbol for the leaf already registered as
	anExistingSymbol: one temp, two names.  A method-local class helper's
	capture spelled like a Smalltalk pseudo-variable is seeded into the
	transport temp (``_super''), and a read of the Python name must find it
	as a def's own builder lets it (ClassDefAst >>
	___irBuildClassHelper___:carrying:pre:on:nested:)."

	^ locals at: aSymbol put: (self leafFor: anExistingSymbol)

]

{ #category : 'accessing' }
PyMethodIRBuilder >> localNameSet [
	"The Python names currently registered as parameters / locals -- the set an
	emitter must judge a free variable against, and the one that is live at
	THIS point of the walk (withLocals:do: adds and removes a nested scope's
	names around its body).  A method-local class statement (cut 77) needs it
	to decide which of its captures name an enclosing local."

	| names |
	names := Set new.
	locals keysDo: [:k | names add: k asString].
	^ names

]

{ #category : 'accessing' }
PyMethodIRBuilder >> localNameSetPastDoitScope [
	"localNameSet without the names that are a DOIT's scope (its literal-variable
	leaves, withDoitScopeNames:do:) where they are in force here: a doit's
	globals, not an enclosing def's locals.  What a class statement in a def of
	a doit carries as captures is judged against this (plan P5.4).  Its helper
	reads a doit name through a leaf of its own (leafFor:), so a ``global y;
	y = 1'' in its body stores to the exec's globals, as CPython's does, rather
	than to a cell over a carried capture, which never reached them."

	| names |
	names := Set new.
	locals keysAndValuesDo: [:k :leaf |
		(self isDoitScopeLeaf: leaf) ifFalse: [names add: k asString]].
	^ names

]

{ #category : 'nodes' }
PyMethodIRBuilder >> localVar: aSymbol [
	"A variable node reading a registered parameter/local by Python name."

	| leaf |
	leaf := self leafFor: aSymbol.
	leaf isNil ifTrue: [
		Error signal: 'PyMethodIRBuilder: no local named ' , aSymbol printString].
	^ self var: leaf

]

{ #category : 'accessing' }
PyMethodIRBuilder >> methNode [
	"The GsComMethNode being built -- what a debug capture prints (ModuleAst
	>> ___irDoitRun:as:, as the text's capture prints the compiler's)."

	^ methNode

]

{ #category : 'control' }
PyMethodIRBuilder >> nestedFunctionDo: aBlock [
	"Run aBlock -- which emits a nested function's BODY, and must be called
	from inside that function's closure block (blockStack last) -- with
	inNestedFunction true and the closure open for helper temps: tempNamed:
	allocates on the closure block for the duration, and every inherited
	helper binding (a ``___''-prefixed name that is not one of the def-time
	default temps ``___default_...'' / ``___lamdef_...'' / ``___kwdefaults___''
	the wrapper bound just outside) is hidden so the emitters make their own --
	see tempNamed:.  ``___kwdefaults___'' is exempt for exactly the reason the
	other two are: it is a DEF-TIME temp of the wrapper block, and the closure's
	keyword-only binding has to read the very cell the wrapper built and stamped
	on the function object.  Hiding it made every keyword-only parameter of a
	nested def bind to nil -- a silently wrong VALUE, not an error.  The local table is restored whole afterwards, so nothing
	registered inside leaks out to the enclosing frame.

	A Python ``_'' is exempt too: the parser spells it ``___unused___'' (or a
	numbered ``___unusedN___'') because ``_'' is no Smalltalk identifier, so
	the rule took it for a helper, and a nested def or lambda reading an
	enclosing ``_'' raised NameError (NameAst class >> ___isUnderscoreBinding___:)."

	| saved |
	saved := locals copy.
	closureStack addLast: { blockStack last. lexLevel. saved }.
	nestedFnDepth := nestedFnDepth + 1.
	(locals keys select: [:k |
		| name |
		name := k asString.
		(name size > 3 and: [(name copyFrom: 1 to: 3) = '___'])
			and: [((name size >= 11 and: [(name copyFrom: 1 to: 11) = '___default_'])
				or: [(name size >= 10 and: [(name copyFrom: 1 to: 10) = '___lamdef_'])
				or: [name = '___kwdefaults___'
				or: [NameAst ___isUnderscoreBinding___: name]]]) not]])
		do: [:k | locals removeKey: k ifAbsent: []].
	^ aBlock ensure: [
		nestedFnDepth := nestedFnDepth - 1.
		closureStack removeLast.
		locals := saved]

]

{ #category : 'nodes' }
PyMethodIRBuilder >> nilLit [
	^ self setSourcePosition: GsComLiteralNode newNil

]

{ #category : 'nodes' }
PyMethodIRBuilder >> obj: anObject [
	"A literal reference to any Smalltalk object (Integer, Float, String,
	ByteArray, ...)."

	^ self setSourcePosition: (GsComLiteralNode newObject: anObject)

]

{ #category : 'control' }
PyMethodIRBuilder >> openBlockWithTemps: tempSymbols [
	"Open a zero-argument GsComBlockNode declaring block TEMPS and leave it open:
	statements added until the matching closeOpenBlock: go into it.  Answer
	{ block. temp leaves }.  blockWithTemps:do: with the body's two ends apart --
	the shape of ClassBuildEmitter's open/close pairs (the block a class is
	built in, the canonical guard), whose bodies are hundreds of lines of the
	emitter apart.  None of the temps is registered as a method local."

	| blk leaves |
	lexLevel := lexLevel + 1.
	blk := GsComBlockNode new lexLevel: lexLevel.
	self setSourcePosition: blk.
	leaves := tempSymbols collect: [:sym |
		| leaf |
		leaf := GsComVarLeaf new
			blockTemp: sym sourceLexLevel: lexLevel.
		blk appendTemp: leaf.
		leaf].
	blockStack addLast: blk.
	^ { blk. leaves }

]

{ #category : 'control' }
PyMethodIRBuilder >> orValue: condNode then: aThenBlock [
	"``(cond) or: [ ... ]'' as an un-added VALUE node, inlined (controlOp
	COMPAR_OR_SELECTOR) as source compilation inlines ``or:'' with a literal
	block -- andValue:then:'s twin."

	| s |
	s := self send: #or: to: condNode with: { self inBlockDo: aThenBlock }.
	^ s

]

{ #category : 'control' }
PyMethodIRBuilder >> popHandlerEx [

	^ handlerExStack removeLast

]

{ #category : 'building' }
PyMethodIRBuilder >> positionMapComment [
	"The position map as the trailing Smalltalk COMMENT that carries it into the
	compiled method -- BYTE FOR BYTE the form PrettyWriteStream>>mapCommentShiftedBy:
	writes for a text-compiled method, so one reader serves both paths.

	Answers '' when nothing was recorded.  Holds digits and spaces only, so
	nothing in it can close the comment early, and it is appended AFTER all
	source, so it shifts no offset it describes."

	| out |
	positionMap isNil ifTrue: [^ ''].
	positionMap isEmpty ifTrue: [^ ''].
	out := WriteStream on: String new.
	out nextPut: Character lf.
	out nextPutAll: '"___GRAILPOS___'.
	1 to: positionMap size by: 6 do: [:i |
		0 to: 5 do: [:k |
			out nextPut: $ .
			out nextPutAll: (positionMap at: i + k) printString]].
	out nextPutAll: ' "'.
	^ out contents

]

{ #category : 'control' }
PyMethodIRBuilder >> pushHandlerEx: anExLeaf [
	"Enter an except handler whose block arg is anExLeaf: a bare ``raise''
	emitted inside the handler body names it (``___reRaise___: ___ex''), the
	way the text path names the textually enclosing handler's ___ex.  Paired
	with popHandlerEx; TryAst brackets the handler-body emit with the two."

	handlerExStack addLast: anExLeaf.
	^ anExLeaf

]

{ #category : 'building' }
PyMethodIRBuilder >> pythonLocalNames [
	"The PYTHON names currently registered in the local table, as Strings --
	at the point a nested def is emitted, exactly the enclosing scope's
	parameters and body locals.

	``___''-prefixed entries are excluded: those are emitter helper temps (loop
	iterators, the unpack holder, the def-time default and kwdefaults cells),
	not names any Python code can read, and letting one through would make a
	bare name resolve as a local that does not exist.  Except a Python ``_'',
	which the parser spells ``___unused___'' (NameAst class >>
	___isUnderscoreBinding___:)."

	^ (locals keys reject: [:k |
		| n |
		n := k asString.
		(n size > 3 and: [(n copyFrom: 1 to: 3) = '___'])
			and: [(NameAst ___isUnderscoreBinding___: n) not]]) collect: [:k | k asString]

]

{ #category : 'nodes' }
PyMethodIRBuilder >> return: aNode [
	"A Python ``return'' -- ALWAYS a home (method) return, exactly what source
	compilation emits for ``^'' anywhere (oracle: returnKind 1 both at method
	top level and inside blocks).  ``new return:'' (returnKind 0) is a
	block-LOCAL return: indistinguishable at method level and in INLINED blocks
	(cuts 1-13 never noticed), but inside a REAL block -- a while body under its
	on: PythonContinue do: handler -- it ends only the block, so ``return''
	inside a loop re-entered the loop forever."

	^ self setSourcePosition: (GsComReturnNode new returnFromHome: aNode)

]

{ #category : 'nodes' }
PyMethodIRBuilder >> returnNone [
	"Python ``return'' with no value / a fall-off-the-end return: ^ None."

	^ self return: (self globalNamed: #None)

]

{ #category : 'accessing' }
PyMethodIRBuilder >> selector [
	"The selector of the method being built."

	^ methNode selector

]

{ #category : 'nodes' }
PyMethodIRBuilder >> selfNode [
	"A read of ``self'' (varKind SELF, lexLevel 0)."

	| leaf |
	leaf := GsComVarLeaf new.
	leaf initializeSelf.
	^ self var: leaf

]

{ #category : 'nodes' }
PyMethodIRBuilder >> send: aSelector to: rcvrNode with: argNodes [
	"A send in ENV 1 (where Grail's Python protocol methods live)."
	^ self send: aSelector to: rcvrNode with: argNodes env: 1

]

{ #category : 'nodes' }
PyMethodIRBuilder >> send: aSelector to: rcvrNode with: argNodes env: anEnvId [
	"A send dispatched in anEnvId.  ``selector:env:'' is the kernel's own
	setter -- it includes the special-selector optimization (value:/value:value:
	get the real ExecBlock-invoke leaf the text compiler would attach) so this
	builder never has to hand-assemble a GsComSelectorLeaf or reach into the
	node by instVarAt:put:.  ___pyCallValue___:kw: (see
	CallAst>>___emitIRGeneralCallOn___:) means most Python calls no longer even
	spell value:/value:value: here, but the kernel setter handles either way."

	| sendNode isOptimized |
	sendCensus ifNotNil: [:c | c add: { aSelector. anEnvId }].
	sendNode := GsComSendNode new.
	sendNode rcvr: rcvrNode ;
    selector: aSelector env: anEnvId .  "includes special selectors optimization"
	argNodes do: [:a | sendNode appendArgument: a] .
	self setSourcePosition: sendNode .
  "optimize must be sent after setting rcvr, selector and all args."

	isOptimized := sendNode optimize .  "isOptimized method temp is for ease of debugging"
	^ sendNode

]

{ #category : 'private' }
PyMethodIRBuilder >> setSourcePosition: aNode [
	"Record the current Python position on aNode when a source offset is set,
	and COMMIT the pending position-map entry when aNode is a send.

	WHY THE COMMIT LIVES HERE.  An entry earns its place in the map only if a
	step point can land inside it, which on this path means only if the node
	actually emitted a SEND -- the text path's rule (PrettyWriteStream>>
	sendFreeFrom:to:), reached structurally instead of by re-reading the
	generated text.  It matters more here than there, because the map resolves
	by SMALLEST containing range: an operand of ``1 / 0'' is a literal that
	emits no send, but its range (one character) is narrower than the
	division's, so recording it would win every lookup the division should win
	and every traceback would underline ``1'' instead of ``1 / 0''.  Measured
	exactly that way before the commit was made conditional.

	Every send is built through this method (send:to:with:env: and
	cascade:specs: both finish with ``self setSourcePosition:''), so the test is
	on the node's class rather than on the call site, and a send constructor
	added later is covered without knowing about this."

	curOffset ifNotNil: [aNode sourceOffset: curOffset].
	(aNode isKindOf: GsComSendNode)
		ifTrue: [self commitPendingPosition].
	^ aNode

]

{ #category : 'building' }
PyMethodIRBuilder >> sourceBase: aModuleOffset [
	"The absolute (module-source) offset at which the method's attached source
	slice begins.  ``at:'' is then given ABSOLUTE node positions and rebases them
	into the slice, so callers pass a node's beginPosition verbatim.  Default 1
	means offsets are already slice-relative."

	sourceBase := aModuleOffset.
	^ self

]

{ #category : 'building' }
PyMethodIRBuilder >> sourceString: aString [ 
  "install the string that is copied out of the overall source of the module"
  methNode source: aString 

]

{ #category : 'building' }
PyMethodIRBuilder >> sourceString: aString fileName: pathString line: anInt [ 
  "Install the slice copied out of the module's source, the file name, and the
   ABSOLUTE module line the slice starts on (the def's beginLine).

   ORDER MATTERS.  ``methNode source:'' is the kernel's initializer -- it sets
   srcOffset := 1, sourceInfo := 1 and endSrcOffset := size, the source-offset
   info 4.0 codegen requires (without it ComGenStateSType::initSrcOffsets
   raises Error 2710) -- whereas ``fileName:source:'' assigns those two ivars
   and nothing else.  So source: goes FIRST and the other two setters after it;
   never reach for fileName:source: as a shortcut.

   lineNumber does NOT make reported lines absolute, whatever firstLine:'s
   comment claimed: it is set here for the method's own debug info, but nothing
   on this build carries it through to the generated method.  Measured on a def
   whose body spans module lines 11-14, _lineNumberForIp: answers 1 and 2 with
   lineNumber set.  The ABSOLUTE line comes from the position map instead --
   atNode: records aNode beginLine from the AST -- which is why arming that map
   is the load-bearing half of this method.  See
   BaseException>>___irPythonLineForMethod___:ip:.

   attachedSource is the builder's own copy of that slice, and setting it is
   what ARMS the position map: atNode: bails when it is nil, so leaving it
   unset silently costs every column a traceback would otherwise refine, and
   attachPositionMap has nothing to append."

  attachedSource := aString.
  attachedMapSize := nil.
  methNode source: aString ; fileName: pathString; lineNumber: anInt  .
  ^ self

]

{ #category : 'accessing' }
PyMethodIRBuilder >> targetClass [
	"The class this method is being built onto.  A method-local class statement
	(cut 76) installs its helper onto the SAME class, so that Smalltalk
	``self'' means inside the helper what it means in this method."

	^ targetClass

]

{ #category : 'building' }
PyMethodIRBuilder >> tempNamed: aSymbol [
	^ self tempNamed: aSymbol leafName: aSymbol

]

{ #category : 'building' }
PyMethodIRBuilder >> tempNamed: aSymbol leafName: aLeafSymbol [
	"A temp registered under the Python name aSymbol and named aLeafSymbol in
	the compiled method -- the text's transport identifier for a local spelled
	like a Smalltalk pseudo-variable (cut 70).

	A temp of the METHOD -- or, while a CLOSURE body is being emitted
	(nestedFunctionDo:, cut 64), a temp of the innermost closure block instead.
	The emitters allocate their helpers lazily and reuse them by name
	(``___iter0___'', ``___item0___'', ``___unpack___''), which
	is sound within ONE frame; a nested def's block runs in the MIDDLE of the
	enclosing frame's statements -- its ``for'' inside the enclosing ``for'' --
	so a helper shared with the enclosing method would be clobbered mid-loop
	(EventLoopTestCase: the iterator of the enclosing async for became the
	closure's range_iterator).  The text declares those helpers as block temps
	per use; a per-closure temp is the same isolation."

	| leaf |
	closureStack isEmpty
		ifTrue: [
			leaf := GsComVarLeaf new methodTemp: aLeafSymbol.
			methNode appendTemp: leaf]
		ifFalse: [
			| frame |
			frame := closureStack last.
			leaf := GsComVarLeaf new
				blockTemp: aLeafSymbol sourceLexLevel: (frame at: 2).
			(frame at: 1) appendTemp: leaf].
	locals at: aSymbol put: leaf.
	^ leaf

]

{ #category : 'nodes' }
PyMethodIRBuilder >> trueLit [
	^ self setSourcePosition: GsComLiteralNode newTrue

]

{ #category : 'control' }
PyMethodIRBuilder >> unless: condNode then: aThenBlock [
	"``cond ifFalse: [ ... ]'' as an inlined statement (controlOp
	COMPAR__IF_FALSE) -- what ``assert'' lowers through."

	| ifSend |
	ifSend := self send: #ifFalse: to: condNode with: { self inBlockDo: aThenBlock }.
	^ self add: ifSend

]

{ #category : 'nodes' }
PyMethodIRBuilder >> var: aVarLeaf [
	^ self setSourcePosition: (GsComVariableNode new leaf: aVarLeaf)

]

{ #category : 'control' }
PyMethodIRBuilder >> while: aCondNodeBlock do: aBodyBlock [
	"add a Python-shaped while loop.  aCondNodeBlock answers the condition node;
	aBodyBlock appends the body statements.  break / continue inside aBodyBlock
	target THIS loop (see break / continue)."

	| breakLab contLab condBlk bodyBlk whileSend loop |
	breakLab := GsComLabelNode new lexLevel: lexLevel argForValue: true.
	contLab := GsComLabelNode new lexLevel: lexLevel + 1 argForValue: false.
	loopStack addLast: breakLab -> contLab.
	condBlk := self inBlockDo: [ self add: aCondNodeBlock value ].
	bodyBlk := self inBlockDo: [ aBodyBlock value. self add: contLab ].
	loopStack removeLast.
	whileSend := self send: #whileTrue: to: condBlk with: { bodyBlk }.
	loop := GsComLoopNode new.
	loop send: whileSend; breakLabel: breakLab.
	^ self add: loop

]

{ #category : 'control' }
PyMethodIRBuilder >> whileTrue: condBlockNode do: bodyBlockNode [
	"An INLINED ``[cond] whileTrue: [body]'' send (COMPAR_WHILE_TRUE), answered
	un-added so the caller can place it.  This is the TEXT-SHAPED loop (the
	caller wraps body/loop in PythonContinue / PythonBreak on:do: handlers);
	while:do: below is the goto-based alternative kept for later optimization."

	| w |
	w := self send: #whileTrue: to: condBlockNode with: { bodyBlockNode }.
	^ w

]

{ #category : 'doit' }
PyMethodIRBuilder >> withDoitScopeDo: aBlock [
	"withDoitScopeNames:do: over EVERY association of the doit's scope."

	| all |
	all := OrderedCollection new.
	doitScope associationsDo: [:assoc | all add: assoc].
	^ self withDoitScopeNames: all do: aBlock

]

{ #category : 'doit' }
PyMethodIRBuilder >> withDoitScopeNames: someAssociations do: aBlock [
	"Run aBlock with each of someAssociations -- associations of the doit's
	scope -- registered as a local whose leaf is a LITERAL VARIABLE on that
	association: a read or a store of it is the association's value, exactly
	what the text's bare identifier compiles to against a symbol list headed
	by the scope.

	A leaf is registered under the name a NameAst spells: the scope key itself
	(``___unused___'' is how the parser spells ``_'', and the key
	ensureModuleScope: makes for it), except a Smalltalk pseudo-variable's
	mangled key, ``___pyresv_self___'', which a NameAst spells ``self''
	(NameAst class >> doitScopeNameFor:).

	The doit passes only the associations its source names (ModuleAst >>
	___irDoitNamesIn___:, plan P5.2): a leaf for every key of an exec's
	globals would cost the build in proportion to the globals, not the code."

	| bindings |
	bindings := OrderedCollection new.
	someAssociations do: [:assoc |
		| leaf |
		leaf := GsComVarLeaf new literalVariable: assoc.
		doitLeaves add: leaf.
		bindings add: (self class doitLeafNameFor: assoc key) -> leaf].
	^ self withLocals: bindings do: aBlock

]

{ #category : 'building' }
PyMethodIRBuilder >> withGuardedLocals: aCollectionOfSymbols do: aBlock [
	"Run aBlock with aCollectionOfSymbols ADDED to the guarded set, then restore
	what it was -- the scoped form of guardLocals:, for a NESTED def whose own
	flow analysis failed inside an enclosing def whose did not.

	A union rather than a replacement, and restored rather than left: the
	closure reads the enclosing def's locals too, and those keep whatever guard
	the enclosing build gave them; statements emitted AFTER the closure belong
	to the enclosing def again and must not inherit the closure's guards."

	| saved |
	saved := guardedLocals.
	guardedLocals := (saved ifNil: [IdentitySet new] ifNotNil: [saved copy]).
	aCollectionOfSymbols do: [:each | guardedLocals add: each asSymbol].
	^ aBlock ensure: [guardedLocals := saved]

]

{ #category : 'building' }
PyMethodIRBuilder >> withLocals: bindings do: aBlock [
	"Run aBlock with each binding (a Python-name Symbol -> VarLeaf association)
	in force in the local table, then restore what each name resolved to
	before -- a SCOPED shadow, for a comprehension's target temps (cut 57):
	inside the comprehension a bare read or store of the name is the block
	temp, after it the enclosing method temp (or parameter) again, exactly the
	text's block-temp scoping.  Restored under ensure: so a failed emit leaves
	the table as it found it."

	| saved |
	saved := bindings collect: [:assoc |
		assoc key -> (locals at: assoc key otherwise: nil)].
	bindings do: [:assoc | locals at: assoc key put: assoc value].
	^ aBlock ensure: [
		saved do: [:assoc |
			assoc value isNil
				ifTrue: [locals removeKey: assoc key ifAbsent: []]
				ifFalse: [locals at: assoc key put: assoc value]]]

]

{ #category : 'building' }
PyMethodIRBuilder >> withoutLocalsDo: aBlock [
	"Run aBlock with the local table EMPTY, then restore it -- so every bare
	name emitted inside resolves the way it would at module scope, through the
	module / builtins global path, rather than to a parameter or temp of the
	method being built.

	The one caller is a parameter DEFAULT (FunctionDefAst>>___irDefTimeDefault___:node:on:).
	A default is evaluated at def time in the scope ENCLOSING the def, so a name
	in it never sees the parameter it collides with -- `def f(self, name,
	getattr=getattr)' pins the BUILTIN into a fast local, four times in `codecs'
	alone.  The text generates the default expression with module name
	resolution for exactly that reason; emitting it under the method's own table
	would answer the temp the binding is about to fill, which is the one wrong
	shape a correct-looking default can take.

	Emptying rather than filtering by name: the table also holds the emitter's
	own helper temps and any named-instVar leaf, and none of those is reachable
	from a default either."

	| saved |
	saved := locals.
	locals := IdentityKeyValueDictionary new.
	^ aBlock ensure: [locals := saved]

]

{ #category : 'building' }
PyMethodIRBuilder >> withoutLocalsNamed: aCollectionOfNames do: aBlock [
	"Run aBlock with the NAMED locals removed from the table, then restore
	them -- so a bare read or store of one of those names inside resolves the
	way it would at module scope instead of finding an enclosing scope's temp.

	The one caller is a nested def that declares ``global x''
	(FunctionDefAst>>___emitIRNestedBlockOn___:), and this is the emit half of
	what the PARSER already does one lexical level up: it strips a declared
	global from the DECLARING scope's variables, which is why a top-level def
	or a method needs nothing here -- no leaf for the name exists in the first
	place.  A nested def compiles to a BLOCK, so the leaf that must not win
	belongs to the ENCLOSING scope's table and is still registered.

	Named rather than emptied, unlike withoutLocalsDo:.  The closure's own
	parameters and locals must keep resolving normally; only the declared names
	move to module scope, which is Python's rule for the declaring scope and
	for every scope nested inside it."

	| saved |
	saved := IdentityKeyValueDictionary new.
	aCollectionOfNames do: [:each |
		| sym leaf |
		sym := each asSymbol.
		leaf := locals at: sym otherwise: nil.
		leaf ifNotNil: [
			saved at: sym put: leaf.
			locals removeKey: sym ifAbsent: []]].
	^ aBlock ensure: [saved keysAndValuesDo: [:k :v | locals at: k put: v]]

]
