"https://docs.python.org/3/library/ast.html#ast.Attribute

Attribute access, e.g. d.keys.

value is a node, typically a Name.
attr is a bare string giving the name of the attribute.
ctx is Load, Store or Del according to how the attribute is acted on.

Example:
>>> print(ast.dump(ast.parse('snake.colour', mode='eval'), indent=4))
Expression(
    body=Attribute(
        value=Name(id='snake', ctx=Load()),
        attr='colour',
        ctx=Load()))

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionAst
        AttributeAst(value attr ctx)

"
Class {
	#name : 'AttributeAst',
	#superclass : 'ExpressionAst',
	#instVars : [
		'value',
		'attr',
		'ctx'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-Attr Accessors' }
AttributeAst >> ___attrAccessorSelector___ [
	"The read-accessor selector (a String, ``___pyattr_x___'') when this LOAD
	compiles to the direct unary send under GRAIL_ATTR_ACCESSORS -- else nil,
	and the load keeps ``(recv) ___pyAttrLoad___: #x''.  Called for the GENERAL
	receiver only (the self-receiver branch of the emitters has its own slot /
	inferred-accessor / dynamic-probe shapes).  Kept with the loader:
	  a. a dunder attribute (``x.__class__'', ``f.__name__''): the loader's
	     dunder branches -- metaclass consults, kernel synthesis -- ARE its
	     semantics;
	  b. a ``___'' name (Grail protocol read from Python);
	  c. a statically known MODULE receiver (its resolved path already);
	  d. a statically CLASS-LIKE receiver (#967's exclusions 5 and 9: the
	     ``cls'' parameter, a nested / module-level / enclosing-def class name,
	     ``type(x)'', ``x.__class__''): class attributes live in the class-side
	     'Grail-Class Attrs' pair and the loader's Behavior branches; an accessor
	     send there could only DNU back into the loader;
	  e. a ``super()'' receiver: Super>>___pyAttrLoad___: walks the MRO."

	| attrName recv |
	importlib ___attrAccessorsEnabled___ ifFalse: [^ nil].
	attrName := self ___mangledAttr___ asString.
	(attrName size >= 3 and: [(attrName copyFrom: 1 to: 3) = '___']) ifTrue: [^ nil].
	(attrName size > 4
		and: [(attrName copyFrom: 1 to: 2) = '__'
		and: [(attrName copyFrom: attrName size - 1 to: attrName size) = '__']])
			ifTrue: [^ nil].
	recv := value.
	(recv isKindOf: NameAst) ifTrue: [
		| id |
		id := recv id.
		(CallAst resolveModuleClassForName: id) ifNotNil: [^ nil].
		((CallAst isSelfReference: id)
			and: [CallAst selfParameterName == #cls]) ifTrue: [^ nil].
		(CallAst classNestedClassNames notNil
			and: [CallAst classNestedClassNames includes: id asSymbol]) ifTrue: [^ nil].
		(CallAst moduleClassNames notNil
			and: [CallAst moduleClassNames includes: id asSymbol]) ifTrue: [^ nil].
		(self ___nameIsLocalClassName___: id asSymbol) ifTrue: [^ nil]].
	((recv isKindOf: AttributeAst) and: [recv attr asString = '__class__']) ifTrue: [^ nil].
	((recv isKindOf: CallAst)
		and: [(recv function isKindOf: NameAst)
		and: [#(#'type' #'super') includes: recv function id asSymbol]]) ifTrue: [^ nil].
	^ '___pyattr_' , attrName , '___'

]

{ #category : 'Grail-IR Codegen' }
AttributeAst >> ___emitIRValueOn___: aBuilder [
	"(value) @env1:___pyAttrLoad___: #attr -- the general attribute-load emit;
	and, for ``self.attr'' inside a method (cut 36), the text's two-step
	self-receiver shape:
	  (self @env0:dynamicInstVarAt: #attr ifAbsent: [self @env1:___pyAttrLoad___: #attr])
	-- the instance's dynamic-instVar storage first, the class walk on absent.
	A slot -- declared in __slots__, or inferred under GRAIL_INFERRED_SLOTS --
	is the accessor send the text emits, ``self ___pyattr_x___''; cut 51's
	named-instVar leaf for a declared slot went with the named instVars
	(docs/Instance_Attribute_Indexed_Slots.md)."

	| recv |
	((value isKindOf: NameAst) and: [value ___irIsSelfReceiver___]) ifTrue: [
		aBuilder atNode: self.
		(self ___irSelfInferredSlotAccessor___) ifNotNil: [:acc |
			^ aBuilder send: acc to: aBuilder selfNode with: #() env: 1].
		"The text's own-@property exclusion (#1660)."
		self ___isOwnClassPropertyRead___ ifTrue: [
			^ aBuilder
				send: #'___pyAttrLoad___:' to: aBuilder selfNode
				with: { aBuilder obj: self ___mangledAttr___ asSymbol } env: 1].
		^ aBuilder
			send: #dynamicInstVarAt:ifAbsent:
			to: aBuilder selfNode
			with: { aBuilder obj: self ___mangledAttr___ asSymbol.
				aBuilder inBlockDo: [aBuilder add: (aBuilder
					send: self ___loadSelector___ to: aBuilder selfNode
					with: { aBuilder obj: self ___mangledAttr___ asSymbol } env: 1)] }
			env: 0].
	recv := value ___emitIRValueOn___: aBuilder.
	aBuilder atNode: self.
	"GRAIL_ATTR_ACCESSORS: the text's ``((recv) ___pyattr_x___)''."
	(self ___attrAccessorSelector___) ifNotNil: [:acc |
		^ aBuilder send: acc asSymbol to: recv with: #() env: 1].
	^ aBuilder
		send: self ___loadSelector___
		to: recv
		with: { aBuilder obj: self ___mangledAttr___ asSymbol }
		env: 1

]

{ #category : 'Grail-other' }
AttributeAst >> ___emitSmalltalkOn___: aStream [
	"When in class method context and value is the self parameter, emit
	an AttributeError-checked instVar read so an unset attribute raises
	a Python-shaped error instead of silently flowing nil downstream.
	(Phase C-3 — paired with Phase C-2 for unbound locals.)

	Otherwise emit ``(value) attr`` so dispatch goes through the regular
	Smalltalk message-send path; if attr is missing on a non-class-method
	receiver, the env-1 DNU backstop converts the resulting nil into a
	Python error if it reaches a message send."

	self assertContextIsLoad.
	"`self.X` inside a class method gets the instVar-read fast path,
	but only when the first parameter is literally `self` —
	conventionally an instance method.  When the method's first
	param is `cls` (e.g. `def __new__(cls, name):`), the first arg
	is the class object, NOT an instance, and `cls.X` should resolve
	through the normal attribute-load path so a class-level
	attribute (like ``Symbol.symbols`` in blinker._utilities) reaches
	the class-side accessor rather than chasing an instance instVar
	that doesn't exist."
	"The fast path applies only when ``self'' is this method's actual
	receiver.  Inside a NESTED def whose own parameter is named ``self''
	(``def outer(self): def __str__(self): return self.name ...''), that
	``self'' is the nested def's local -- transported to ``_self'' -- not
	the receiver, so it must take the general path below (LEGB-self: the
	test_enum functional-API __str__/__format__ override bug)."
	((value isKindOf: NameAst)
		and: [(CallAst isSelfReference: value id)
			and: [CallAst selfParameterName == #self
				and: [(value ___namesNoReceiver___: value id) not]]]) ifTrue: [
		"``self.<slot>'' for a DECLARED __slots__ name or an INFERRED one
		(GRAIL_INFERRED_SLOTS): an accessor SEND, not an instVar read --
		``(self ___pyattr_x___)''.  The accessor, compiled on the class at build
		time (object class >> ___grailInstallInferredSlots___:declared:...),
		reads the slot's POSITION in the instance's indexed part
		(docs/Instance_Attribute_Indexed_Slots.md), does the nil check and the
		___pyAttrLoad___ fallback; being a send, a subclass @property /
		__getattribute__ overrides it by method lookup.  A declared slot used to
		be a named instVar ``___slot_x___'' read by bare name here; the class
		then had a shape an edit could not grow."
		(CallAst ___inferredSlotAccessorFor___: value attr: self ___mangledAttr___) ifNotNil: [:acc |
			aStream nextPutAll: '(self '; nextPutAll: acc; nextPut: $).
			^self
		].
		"Phase B: ``self.attr'' inside an instance method is a Python
		attribute load.  The new model collapses all the old
		discriminators (classAttrNames / classInstVarNames /
		classFunctionNames) into a uniform two-step lookup that mirrors
		CPython's MRO walk:
		  (1) Probe the instance's dynamic-instVar storage — this is
		      the canonical home for any value the instance was bound
		      to (whether via ``self.attr = ...'', ``setattr(obj, ...)'',
		      or a class-level default migrated at class-init time).
		  (2) On absent (nil per the nil-as-absent convention), fall
		      through to ``self @env1:___pyAttrLoad___:'' which walks
		      the class method dict, wraps callables as BoundMethods,
		      handles class-level dunders, and raises AttributeError
		      on miss."
		"A name the class body declares a @property skips step (1): the property
		is a data descriptor and outranks a same-named stored value, which the
		probe would answer (#1660).  ___pyAttrLoad___ runs the getter."
		self ___isOwnClassPropertyRead___ ifTrue: [
			aStream nextPutAll: '(self @env1:___pyAttrLoad___: #''';
				nextPutAll: self ___mangledAttr___; nextPutAll: ''')'.
			^ self].
		aStream
			nextPutAll: '(self @env0:dynamicInstVarAt: #''';
			nextPutAll: self ___mangledAttr___;
			nextPutAll: ''' ifAbsent: [self @env1:'; nextPutAll: self ___loadSelector___; nextPutAll: ' #''';
			nextPutAll: self ___mangledAttr___;
			nextPutAll: '''])'.
		^self
	].
	"Dispatch attribute load through the ___pyAttrLoad___: runtime
	helper.  It returns the value if `attr` is an instVar/property
	(class has an `attr:` setter), or a BoundMethod if `attr` names a
	regular method.  This is what makes `f = obj.method; f(...)` work
	in Python idioms without prematurely calling the 0-arg method."

	"GRAIL_ATTR_ACCESSORS (stage 3): the READ has its own spelling -- the direct
	env-1 unary send ``((recv) ___pyattr_x___)''.  The accessor is compiled on
	the receiver's class at build time (inferred names, methods, class-body
	attributes: object class >> ___grailInstallInferredSlots___: /
	___grailInstallAttrReadAccessors___:); a receiver without one misses into
	its doesNotUnderstand hook, which answers through ___pyAttrLoad___.
	___attrAccessorSelector___ holds the exclusions, shared with the IR."
	(self ___attrAccessorSelector___) ifNotNil: [:acc |
		aStream nextPut: $(.
		value printSmalltalkWithParenthesisOn: aStream.
		aStream nextPut: $ ; nextPutAll: acc; nextPut: $).
		^ self].
	value printSmalltalkWithParenthesisOn: aStream.
	aStream nextPutAll: ' @env1:'; nextPutAll: self ___loadSelector___; nextPutAll: ' #'''.
	aStream nextPutAll: self ___mangledAttr___.
	aStream nextPutAll: ''''.

]

{ #category : 'Grail-IR Codegen' }
AttributeAst >> ___irEligibleValueLocals___: localNames [
	"A load of obj.attr; the general ___pyAttrLoad___ path applies since an
	eligible module def has no self/class context or __slots__ fast path."

	(ctx isKindOf: LoadAst) ifFalse: [^ false].
	^ value ___irEligibleValueLocals___: localNames

]

{ #category : 'Grail-IR Codegen' }
AttributeAst >> ___irIsClassChangeTarget___ [
	"Is this STORE target ``o.__class__'' with a receiver that is not a self
	reference -- the in-place type change every store form emits as ``object
	___pyChangeClassOf: o to: v'' rather than a __setattr__?  The text's own
	test (AssignAst >> printSmalltalkAttributeStoreOn:target:, AbstractNode >>
	emitTupleElementStoreOn:...): a self reference is on the stack however it
	is spelled, so it keeps the default __setattr__ path."

	attr asString = '__class__' ifFalse: [^ false].
	^ ((value isKindOf: NameAst) and: [CallAst isSelfReference: value id]) not

]

{ #category : 'Grail-IR Codegen' }
AttributeAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	value ___irReadLocalNamesInto___: aSet locals: localSet.
	^ self

]

{ #category : 'Grail-IR Codegen' }
AttributeAst >> ___irSelfInferredSlotAccessor___ [
	"The accessor selector (``#___pyattr_x___'', a Symbol) when this is
	``self.x'' for one of the class's slots -- declared in __slots__, or
	inferred under GRAIL_INFERRED_SLOTS (CallAst classInferredSlotNames holds
	both) -- else nil.  The setter is the same spelling with a trailing colon.
	The caller has already established the self-receiver shape; CallAst's
	helper re-applies the text's guard."

	^ (CallAst ___inferredSlotAccessorFor___: value attr: self ___mangledAttr___)
		ifNotNil: [:acc | acc asSymbol]

]

{ #category : 'Grail-IR Codegen' }
AttributeAst >> ___irStampChild___ [
	^ value

]

{ #category : 'Grail-Code Generation' }
AttributeAst >> ___isOwnClassPropertyRead___ [
	"Whether this ``self.attr'' names a @property of the class whose body is
	being compiled (CallAst classPropertyNames).  Such a read must not take the
	dynamic-instVar shortcut: a stored value of the same name -- ImportError's
	``name'' under a subclass property -- would beat the getter."

	| names |
	names := CallAst classPropertyNames.
	^ names notNil and: [names includes: self ___mangledAttr___ asSymbol]

]

{ #category : 'Grail-Direct Calls' }
AttributeAst >> ___loadSelector___ [
	"What loads this attribute: ___pyAttrLoad___:, or, for the callee of a call,
	___pyMethodToCall___:, which may answer a PyKnownCall in place of a bound
	method.  A call emits an attribute callee only to send it value:value:
	(CallAst >> ___emitIRGeneralCallOn___:, ___emitSmalltalkOn___:), so nothing
	else can get hold of the PyKnownCall.

	A dunder keeps the full load, whose own branches answer many of them, and
	so does a name starting ``___'', which is Grail's."

	| name |
	((parent isKindOf: CallAst)
		and: [parent function == self
		and: [importlib ___directCallsEnabled___]]) ifFalse: [^ #'___pyAttrLoad___:'].
	name := self ___mangledAttr___ asString.
	^ ((name at: 1 ifAbsent: [$_]) == $_ and: [(name at: 2 ifAbsent: [$_]) == $_])
		ifTrue: [#'___pyAttrLoad___:']
		ifFalse: [#'___pyMethodToCall___:']

]

{ #category : 'Grail-accessing' }
AttributeAst >> ___mangledAttr___ [
	"The attribute name AS COMPILED: private-name mangled when this node
	sits inside a class body (see AbstractNode>>___manglePrivate___:).
	Every codegen site that emits an attribute NAME must go through this
	rather than reading ``attr'' raw, or a store and its matching load
	would disagree."

	^ self ___manglePrivate___: attr

]

{ #category : 'Grail-Attr Accessors' }
AttributeAst >> ___nameIsLocalClassName___: id [
	"Is id bound by a ``class'' statement in an enclosing def or lambda?  The
	walk of CallAst>>___receiverIsLocalClassName___: (exclusion 9), from this
	node's parent chain."

	| node stmts |
	node := self parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]) ifTrue: [
			stmts := node body.
			(stmts isKindOf: Collection) ifFalse: [
				stmts := [stmts body] on: MessageNotUnderstood do: [:ex | ex return: #()]].
			(stmts isKindOf: Collection) ifTrue: [
				stmts do: [:stmt |
					((stmt isKindOf: ClassDefAst) and: [stmt name asSymbol == id])
						ifTrue: [^ true]]]].
		node := node parent].
	^ false

]

{ #category : 'Grail-traceback' }
AttributeAst >> ___startsAtItsName___ [
	"Whether a traceback position for this attribute starts at its NAME:
	when the name ends on a later line than the attribute begins.

	CPython's rule (update_start_location_to_match_attr, Python/codegen.c),
	which it applies to every attribute load, store and delete, and to the
	call of a method (CallAst >> ___startsAtMethodName___).  So
	``(None\n    .method)'' blames ``method'' on the second line, where Grail
	blamed everything from ``(None'' on and underlined both lines."

	^ beginLine notNil and: [endLine notNil and: [beginLine ~= endLine]]

]

{ #category : 'Grail-other' }
AttributeAst >> ___storeOperands___ [
	"What a store to this target evaluates before it stores, in order."

	^ { value }

]

{ #category : 'Grail-traceback' }
AttributeAst >> ___tracebackBeginLine___ [
	"The name's line when the position starts at the name
	(___startsAtItsName___), else the attribute's own first line."

	^ self ___startsAtItsName___
		ifTrue: [endLine]
		ifFalse: [beginLine]

]

{ #category : 'Grail-traceback' }
AttributeAst >> ___tracebackColumn___ [
	"The name's column when the position starts at the name: the end column
	less the name's length, as CPython computes it.  CPython takes the
	length in characters from a column in bytes, so for a non-ASCII name its
	start falls inside the name; this matches it.  A name longer than its end
	column cannot come from source; CPython drops the columns there, and this
	keeps the attribute's own."

	| end len |
	self ___startsAtItsName___ ifFalse: [^ self column].
	end := self endColumn.
	len := (NameAst ___writtenSpellingOf___: attr) size.
	(end isNil or: [len > end]) ifTrue: [^ self column].
	^ end - len

]

{ #category : 'Grail-other' }
AttributeAst >> assertContextIsLoad [

	ctx assertIsLoad.

]

{ #category : 'Grail-accessing' }
AttributeAst >> attr [

	^attr

]

{ #category : 'Grail-other' }
AttributeAst >> attr: newValue [
	attr := newValue

]

{ #category : 'Grail-other' }
AttributeAst >> ctx [
	^ctx

]

{ #category : 'Grail-other' }
AttributeAst >> ctx: newValue [
	ctx := newValue

]

{ #category : 'Grail-other' }
AttributeAst >> id [

	^attr

]

{ #category : 'Grail-other' }
AttributeAst >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: value id;
		nextPut: $.;
		nextPutAll: attr;
		nextPut: $);
		yourself.

]

{ #category : 'Grail-traceback' }
AttributeAst >> printSmalltalkOn: aStream [
	"Recorded, then emitted -- see AbstractNode >> ___recordingPrintSmalltalkOn___:."

	^ self ___recordingPrintSmalltalkOn___: aStream

]

{ #category : 'Grail-other' }
AttributeAst >> setSuperInfo: aScope [

	aScope superInfo at: #'type' put: aScope outer astNode

]

{ #category : 'Grail-accessing' }
AttributeAst >> value [

	^value

]

{ #category : 'Grail-other' }
AttributeAst >> value: newValue [
	value := newValue

]
