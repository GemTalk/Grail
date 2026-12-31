"https://docs.python.org/3/library/ast.html#ast.Assign

An assignment.

targets is a list of nodes (Name, Tuple, List, Attribute, or Subscript).
value is a single node.

Example:
>>> print(ast.dump(ast.parse('x = y = z = 1'), indent=4))
Module(
    body=[
        Assign(
            targets=[Name(id='x', ctx=Store()), Name(id='y', ctx=Store()), Name(id='z', ctx=Store())],
            value=Constant(value=1))])

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      StatementAst
        AssignAst(targets value type_comment)"
Class {
	#name : 'AssignAst',
	#superclass : 'StatementAst',
	#instVars : [
		'targets',
		'value',
		'type_comment'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-other' }
AssignAst >> ___addClassBodyPairsFor___: aTarget value: valueAst path: aPath into: pairs [
	"Add one ``name -> <value>[i][j]...'' pair per leaf name of aTarget, where
	aPath is the chain of zero-based indices reaching aTarget from valueAst.

	Callers must have cleared ___unpacksToNamesOnly___: first, so every leaf
	here is a NameAst."

	(aTarget isKindOf: NameAst) ifTrue: [
		| expr |
		expr := valueAst.
		aPath do: [:i |
			expr := SubscriptAst new
				value: expr;
				slice: (ConstantAst new value: i; kind: nil; yourself);
				ctx: LoadAst basicNew;
				yourself].
		pairs add: aTarget ___mangledId___ asSymbol -> expr.
		^ self].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		aTarget elts doWithIndex: [:e :i |
			self ___addClassBodyPairsFor___: e
				value: valueAst
				path: (aPath copyWith: i - 1)
				into: pairs]].
	^ self

]

{ #category : 'Grail-Class Body' }
AssignAst >> ___boundTargetNames___ [
	"Symbols bound by this assignment's simple Name targets (tuple
	targets contribute each element, at any nesting depth).  Used by
	ClassDefAst's source-order class-body name resolution.

	Private-name mangled, matching classBodyAttributePairs -- and recursive
	for the same reason it is: ``(func, c), = ...'' nests, and stopping at one
	level reported the statement as binding nothing."

	| names add |
	names := OrderedCollection new.
	add := nil.
	add := [:tgt |
		(tgt isKindOf: NameAst)
			ifTrue: [names add: tgt ___mangledId___ asSymbol]
			ifFalse: [
				((tgt isKindOf: TupleAst) or: [tgt isKindOf: ListAst]) ifTrue: [
					tgt elts ifNotNil: [:es | es do: [:e | add value: e]]].
				(tgt isKindOf: StarredAst) ifTrue: [
					tgt value ifNotNil: [:v | add value: v]]]].
	targets do: [:tgt | add value: tgt].
	^ names

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___emitIRChainOn___: aBuilder [
	"printSmalltalkOn:'s chained branch:
	    [| ___chain___ | ___chain___ := (value). <store>. <store>. ...] value.
	-- bind once, store to each target from the temp.  The text's block temp is
	a method temp here (registered once per method); the
	stores are the chain branch's own spellings: ``x := ___chain___'', the
	slot or dynamic-instVar write for ``self.x'', ``(obj) @env1:__setattr__:
	'x' _: ___chain___'', ``(obj) __setitem__: (i) _: ___chain___'', and the
	tuple-unpack emitter reading the chain temp."

	| chainLeaf v |
	chainLeaf := self ___irChainLeafOn___: aBuilder.
	v := value ___emitIRValueOn___: aBuilder.
	aBuilder atNode: self.
	aBuilder add: (aBuilder assign: chainLeaf from: v).
	targets do: [:t |
		(t isKindOf: NameAst) ifTrue: [
			aBuilder atNode: t.
			"A name the store routes to the MODULE has no temp to assign --
			``<Mod> ___instance___ @env0:dynamicInstVarAt: #n put: ___chain___'',
			which is character for character what the text's chained branch
			emits.  ___emitIRModuleStoreOf___:to:on: is the already-emitted-value
			twin, so it stores the chain temp without re-deciding the route that
			___irChainTargetKind___:locals: already decided.  It ANSWERS the node
			and does not append it, hence the add:."
			(self isModuleScopeStoreTarget: t)
				ifTrue: [aBuilder add: (self
					___emitIRModuleStoreOf___: (aBuilder var: chainLeaf) to: t on: aBuilder)]
				ifFalse: [(self isClassBodyRuntimeStoreTarget: t)
					ifTrue: [
						"A name a class-body loop, ``try'' or ``with'' binds (plan
						P3.7): the class's definitional store, the chained
						branch's printSmalltalkClassBodyRuntimeStoreOn:target:."
						aBuilder add: (self
							___emitIRClassBodyRuntimeStoreOf___: t id
							from: (aBuilder var: chainLeaf) on: aBuilder)]
					ifFalse: [(t ___nameStoreRoutesToClassCell___: t id asSymbol)
						ifTrue: [
							"``nonlocal x; x = y = v'' past a method-local class:
							the setter cell, from the chain temp (#2332)."
							aBuilder add: (self
								___emitIRClassCellStoreOf___: t id
								from: (aBuilder var: chainLeaf) on: aBuilder)]
						ifFalse: [aBuilder add: (self
							___emitIRLocalStoreOf___: t id from: (aBuilder var: chainLeaf) on: aBuilder)]]]].
		(t isKindOf: AttributeAst) ifTrue: [
			t ___irIsClassChangeTarget___
				ifTrue: [
					| recv |
					recv := t value ___emitIRValueOn___: aBuilder.
					aBuilder atNode: t.
					aBuilder add: (aBuilder
						send: #'___pyChangeClassOf:to:' to: (aBuilder globalNamed: #object)
						with: { recv. aBuilder var: chainLeaf } env: 1)]
				ifFalse: [
			((t value isKindOf: NameAst) and: [t value ___irIsSelfReceiver___])
				ifTrue: [
					aBuilder atNode: t.
					(t ___irSelfInferredSlotAccessor___)
						ifNotNil: [:acc |
							"A slot (declared or inferred): the accessor send ``self ___pyattr_x___: v''."
							aBuilder add: (aBuilder
								send: (acc , ':') asSymbol to: aBuilder selfNode
								with: { aBuilder var: chainLeaf } env: 1)]
						ifNil: [
							"__setattr__, as the text emit and the single target --
							a classmethod's self is a class (see the text emit)."
							aBuilder add: (aBuilder
								send: #'__setattr__:_:' to: aBuilder selfNode
								with: { aBuilder obj: t ___mangledAttr___ asString. aBuilder var: chainLeaf })]]
				ifFalse: [
					| recv |
					recv := t value ___emitIRValueOn___: aBuilder.
					aBuilder atNode: t.
					aBuilder add: (aBuilder
						send: #'__setattr__:_:' to: recv
						with: { aBuilder obj: t ___mangledAttr___ asString. aBuilder var: chainLeaf })]]].
		(t isKindOf: SubscriptAst) ifTrue: [
			| obj idx |
			obj := t value ___emitIRValueOn___: aBuilder.
			idx := t slice ___emitIRValueOn___: aBuilder.
			aBuilder atNode: t.
			aBuilder add: (aBuilder send: #'__setitem__:_:' to: obj with: { idx. aBuilder var: chainLeaf })].
		((t isKindOf: TupleAst) or: [t isKindOf: ListAst]) ifTrue: [
			aBuilder atNode: t.
			self ___emitIRUnpack___: t from: (aBuilder var: chainLeaf) holder: '___unpack___' on: aBuilder]].
	"Released once every target has it, as ___emitIRUnpack___ releases its
	holder: the text's chain temp is a BLOCK temp, garbage when the block
	returns, and this METHOD temp would keep the value reachable until the
	method does."
	aBuilder add: (aBuilder assign: chainLeaf from: aBuilder nilLit).
	^ self

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___emitIRClassCellStoreOn___: aBuilder name: nm [
	"<PyMethodIRBuilder >> classCellSetter: x> value: (v)

	``value:'' is env 0: the setter is a Smalltalk one-argument block the
	enclosing frame handed to the class, and an env-1 value: cannot exist on
	ExecBlock."

	| v setter |
	CallAst addCapturedWriteName: nm.
	v := value ___emitIRValueOn___: aBuilder.
	aBuilder atNode: self.
	setter := aBuilder classCellSetter: nm.
	aBuilder add: (aBuilder send: #value: to: setter with: { v } env: 0).
	^ self

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___emitIRDunderClassCellStoreOn___: aBuilder [
	"``(<class object>) @env1:___grailSetClassCell___: (v)'' -- the IR twin of
	printSmalltalkOn:'s ``nonlocal __class__; __class__ = v'' branch, send for
	send.

	___emitIRClassObjectOn___: and not the ___grailClassCellValue___-wrapped
	read, for the reason the text branch carries at length: the write targets
	the CONTAINER.  Reach it through the wrapper and, once anything has put a
	non-class in the cell, the setter goes to that value instead."

	| v cls |
	v := value ___emitIRValueOn___: aBuilder.
	cls := self ___emitIRClassObjectOn___: aBuilder.
	aBuilder atNode: self.
	aBuilder add: (aBuilder
		send: #'___grailSetClassCell___:' to: cls with: { v } env: 1).
	^ self

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___emitIRReleaseStoredValueOn___: aBuilder [
	"End the chain temp's hold on the value ___emitIRStoredValueOn___: bound
	there, as ___emitIRUnpack___ ends its holder's: the text binds it in a
	BLOCK temp, garbage when the block returns, while this METHOD temp would
	keep the value reachable until the method does -- ``o.s = slice(o)''
	then kept o alive past ``o = None'' (test_slice's test_cycle)."

	self ___storeOrderIsObservable___ ifFalse: [^ self].
	aBuilder add: (aBuilder assign: (self ___irChainLeafOn___: aBuilder) from: aBuilder nilLit)

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___emitIRStatementOn___: aBuilder [
	"Four store shapes, matching printSmalltalkOn:'s target dispatch:
	* ``name := value.'' -- a body-local temp registered on the builder
	  (leafFor:); its bound-before-read safety is guaranteed by
	  FunctionDefAst>>___irAssignFlowSafe___:, so no nil-guard is emitted.
	* ``(obj) __setitem__: (idx) _: (value).''
	* ``(obj) @env1:__setattr__: 'attr' _: (value).'' -- the attribute name is
	  a Smalltalk STRING, not a Symbol: user __setattr__ overrides compare
	  ``name == 'x''' str-vs-str, and a Symbol would fail that __eq__.
	* a tuple / list target: printSmalltalkTupleStoreOn:target:'s holder +
	  coercion + per-element stores (___emitIRUnpack___), holder ___unpack___."

	| tgt v objV idxV |
	targets size > 1 ifTrue: [^ self ___emitIRChainOn___: aBuilder].
	tgt := targets first.
	"``nonlocal x; x = v'' inside a method of a METHOD-LOCAL class: the name is
	an enclosing function's local reached PAST the class, so the store goes
	through the setter cell ClassDefAst emits at definition time.  Checked
	BEFORE the module-store branch below, which would otherwise catch the same
	leafless NameAst and bind a module attribute instead."
	"``nonlocal __class__; __class__ = v'' -- the class's shared cell, BEFORE the
	ordinary-name cell branch below: ``__class__'' is not an enclosing
	function's local reached past the class, it is the class's own implicit
	cell, and the two are written through different setters.  Only when the
	nearest function declares it nonlocal, as printSmalltalkOn:'s twin says:
	a method that merely assigns ``__class__'' has a local of that name (#3282)."
	((tgt isKindOf: NameAst)
		and: [tgt id asSymbol == #'__class__'
		and: [CallAst classBeingCompiled notNil
		and: [CallAst moduleClassBeingCompiled notNil
		and: [CallAst inClassBodyValueEmit ~~ true
		and: [CallAst inBasesEmit ~~ true
		and: [tgt ___nearestEnclosingFunctionDeclaresNonlocal___: #'__class__']]]]]])
		ifTrue: [^ self ___emitIRDunderClassCellStoreOn___: aBuilder].
	(self ___irClassCellTargetName___: tgt) ifNotNil: [:nm |
		^ self ___emitIRClassCellStoreOn___: aBuilder name: nm].
	"A bare name bound by a class-body RUNTIME statement (P3.4): the class's
	definitional store, as printSmalltalkClassBodyRuntimeStoreOn:target:
	writes it -- after the module route, which the text tests first."
	((tgt isKindOf: NameAst)
		and: [(self isModuleScopeStoreTarget: tgt) not
		and: [self ___irIsClassBodyRuntimeStore___: tgt]]) ifTrue: [
			v := value ___emitIRValueOn___: aBuilder.
			aBuilder atNode: self.
			aBuilder add: (self ___emitIRClassBodyRuntimeStoreOf___: tgt id from: v on: aBuilder).
			^ self].
	((tgt isKindOf: NameAst)
		and: [(aBuilder leafFor: tgt id asSymbol) isNil
			or: [((tgt ___classBodyScopeDeclares___: tgt id)
				and: [self isModuleScopeStoreTarget: tgt])
			or: [tgt ___nameStoreRoutesToDoitGlobals___: tgt id]]]) ifTrue: [
		"A module-scope store (cut 69): the target has no leaf on the builder
		because it is not a local of this def -- or it is a name a class body
		declared ``global'' that the enclosing def ALSO binds as a local, whose
		leaf is that def's and not this store's (#2353).  Or it is a name exec'd
		source declares ``global'' at its top level, whose leaf is the slot its
		locals share (#3793), or a name the body of a class in a def of exec'd
		source declares ``global'' (plan P5.4)."
		v := value ___emitIRValueOn___: aBuilder.
		aBuilder atNode: self.
		aBuilder add: (self ___emitIRModuleStoreOf___: v to: tgt on: aBuilder).
		^ self].
	(tgt isKindOf: SubscriptAst) ifTrue: [
		v := self ___emitIRStoredValueOn___: aBuilder.
		objV := tgt value ___emitIRValueOn___: aBuilder.
		idxV := tgt slice ___emitIRValueOn___: aBuilder.
		"Every store below is stamped at its TARGET, as the chained branch's
		are: CPython blames STORE_SUBSCR and STORE_ATTR there, and stamped at
		the statement it underlined the whole line (#3086)."
		aBuilder atNode: tgt.
		aBuilder add: (aBuilder send: #'__setitem__:_:' to: objV with: { idxV. v }).
		^ self ___emitIRReleaseStoredValueOn___: aBuilder].
	(tgt isKindOf: AttributeAst) ifTrue: [
		"``obj.__class__ = X'' is an in-place TYPE CHANGE, not an attribute
		store -- printSmalltalkOn:'s own branch for it, reproduced send for
		send.  The target travels as an ARGUMENT: GemStone's changeClassTo:
		refuses an object that is self on the stack, which is why the text does
		not spell it ``(obj) __setattr__: '__class__' _: (X)''.  A self
		reference takes the text's default path instead -- the __setattr__
		below -- because self is on the stack whatever the spelling.

		Tested FIRST, before the slot branch below, as the text tests it: no
		__slots__ entry is ever named ``__class__'', so the order is the text's
		rather than a precedence this path needs."
		tgt ___irIsClassChangeTarget___ ifTrue: [
			v := self ___emitIRStoredValueOn___: aBuilder.
			objV := tgt value ___emitIRValueOn___: aBuilder.
			aBuilder atNode: tgt.
			aBuilder add: (aBuilder
				send: #'___pyChangeClassOf:to:'
				to: (aBuilder globalNamed: #object)
				with: { objV. v }
				env: 1).
			^ self ___emitIRReleaseStoredValueOn___: aBuilder].
		"``self.x = v'' for a slot -- declared in __slots__, or inferred under
		GRAIL_INFERRED_SLOTS: the accessor send ``self ___pyattr_x___: (v)'' the
		text emits.  (Cut 51's named-instVar assign for a declared slot went with
		the named instVars.)"
		(((tgt value isKindOf: NameAst) and: [tgt value ___irIsSelfReceiver___])
			ifTrue: [tgt ___irSelfInferredSlotAccessor___] ifFalse: [nil]) ifNotNil: [:acc |
				v := value ___emitIRValueOn___: aBuilder.
				aBuilder atNode: tgt.
				aBuilder add: (aBuilder send: (acc , ':') asSymbol to: aBuilder selfNode with: { v } env: 1).
				^ self].
		v := self ___emitIRStoredValueOn___: aBuilder.
		objV := tgt value ___emitIRValueOn___: aBuilder.
		aBuilder atNode: tgt.
		aBuilder add: (aBuilder
			send: #'__setattr__:_:'
			to: objV
			with: { aBuilder obj: tgt ___mangledAttr___ asString. v }).
		^ self ___emitIRReleaseStoredValueOn___: aBuilder].
	((tgt isKindOf: TupleAst) or: [tgt isKindOf: ListAst]) ifTrue: [
		v := value ___emitIRValueOn___: aBuilder.
		aBuilder atNode: self.
		self ___emitIRUnpack___: tgt from: v holder: '___unpack___' on: aBuilder.
		^ self].
	v := value ___emitIRValueOn___: aBuilder.
	aBuilder atNode: self.
	aBuilder add: (self ___emitIRLocalStoreOf___: tgt id from: v on: aBuilder).
	^ self

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___emitIRStoredValueOn___: aBuilder [
	"The value node an attribute or subscript store writes, emitted BEFORE the
	target's receiver and index.  Where the order is observable
	(___storeOrderIsObservable___) it is bound to the chain temp first and the
	store reads the temp, as printSmalltalkValueFirstStoreOn: does; otherwise
	the node itself, placed in the store's send as before."

	| v chainLeaf |
	v := value ___emitIRValueOn___: aBuilder.
	self ___storeOrderIsObservable___ ifFalse: [^ v].
	chainLeaf := self ___irChainLeafOn___: aBuilder.
	aBuilder atNode: self.
	aBuilder add: (aBuilder assign: chainLeaf from: v).
	^ aBuilder var: chainLeaf

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irAttributeStoreTarget___: localNames [
	"The target AttributeAst when this is a single ``obj.attr = value'' store
	the text path would emit in its FOREIGN-receiver __setattr__ form, else
	nil.  In a module def CallAst>>isSelfReference: is always false
	(classBeingCompiled is nil), so the only text branch to exclude is the
	``__class__'' type-change special case."

	| tgt |
	targets size == 1 ifFalse: [^ nil].
	tgt := targets first.
	(tgt isKindOf: AttributeAst) ifFalse: [^ nil].
	"``obj.__class__ = X'' USED TO REFUSE OUTRIGHT.  It is not a __setattr__ at
	all: printSmalltalkOn: routes it to ``object @env1:___pyChangeClassOf: (obj)
	to: (X)'', an in-place type change -- and it passes the target as an
	ARGUMENT rather than as the receiver on purpose, because GemStone's
	changeClassTo: refuses an object that is self on the stack.  The IR emit
	reproduces that spelling (___emitIRChangeClassOn___:target:), so the shape
	is admitted here.

	A SELF receiver is admitted too, and takes the text's default path --
	``self @env1:__setattr__: '__class__' _: (X)'' -- for the reason the text
	records: ``self'' is on the stack however it is spelled, so the argument
	form cannot rescue it.  It used to refuse, which was the census's
	``AssignAst:target-AttributeAst'' (test_descr's A.__del__, ``self.__class__
	= O'').  The two foreign-receiver corpus sites are werkzeug's
	Response.force_type and test_super's
	test___class___modification_multithreaded."
	(tgt value ___irEligibleValueLocals___: localNames) ifFalse: [^ nil].
	^ tgt

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irChainEligible___: localNames [
	"``a = b = c = value'' (cut 63): every target takes an emitted chain branch.
	The chain temp's name need not be free: ___irChainLeafOn___: picks one that
	is (that was ``AssignAst:chained-holder'')."

	targets size > 1 ifFalse: [^ false].
	^ targets allSatisfy: [:t | (self ___irChainTargetKind___: t locals: localNames) notNil]

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irChainLeafOn___: aBuilder [
	"The method (or closure) temp that holds a chained or value-first store's
	value -- the text's block temp ``___chain___''.

	Registered under a key no Python name can spell, so a user local that
	happens to be called ``___chain___'' is never mistaken for it: the old
	``leafFor: #'___chain___''' found the USER's temp and the chain clobbered
	it, which is why a def with such a local refused
	(``AssignAst:chained-holder'').  The temp's own name is the first of
	``___chain___'', ``___chain_2___'', ... that no registered local holds."

	| key n leafName |
	key := #'___chain___ (helper)'.
	(aBuilder leafFor: key) ifNotNil: [:leaf | ^ leaf].
	leafName := #'___chain___'.
	n := 1.
	[(aBuilder leafFor: leafName) notNil] whileTrue: [
		n := n + 1.
		leafName := ('___chain_' , n printString , '___') asSymbol].
	^ aBuilder tempNamed: key leafName: leafName

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irChainTargetKind___: aTarget locals: localNames [
	"For a CHAINED assignment (cut 63), the printSmalltalkOn: chain branch a
	target takes, as a Symbol, or nil when the text's branch is one the IR
	does not emit: #local (a body-local / parameter name), #moduleStore (a name
	bound to the MODULE -- ``global n'' or a module-level chain -- stored
	through ___emitIRModuleStoreOf___:to:on:), #classBodyRuntime,
	#classCell (a ``nonlocal'' name past a method-local class, #2332), #attrSelf,
	#attrForeign (a receiver that is an emittable value), #subscript, #unpack (a tuple / list target the
	unpack emitter handles, from the chain temp), #attrClass (``o.__class__'',
	the type change)."

	(aTarget isKindOf: NameAst) ifTrue: [
		((aTarget ctx) isKindOf: StoreAst) ifFalse: [^ nil].
		"THE CLOSURE-CELL STORE IS ASKED FIRST: ``nonlocal x'' reached past a
		class writes the class's setter cell, which is neither a module route
		nor a temp (#2332).  Anything else reached past a class -- a module
		route among them -- still refuses and stays on text."
		(CallAst classBeingCompiled notNil
			and: [(aTarget ___enclosingFunctionLocalBeyondClass___: aTarget id)
			and: [(aTarget ___classBodyScopeDeclares___: aTarget id) not]]) ifTrue: [
				^ ((self isModuleScopeStoreTarget: aTarget) not
					and: [aTarget ___nameStoreRoutesToClassCell___: aTarget id asSymbol])
						ifTrue: [#classCell]
						ifFalse: [nil]].
		"...but a CLASS BODY's ``nonlocal x'' is not that: the class body is
		built in the enclosing frame's own helper, where x is the carried
		capture's leaf (___emitIRLocalStoreOf___:from:on:, #2353)."
		"``global n; a = n = expr'' -- and a module-level chain, where the
		targets are module variables rather than locals.  Both used to die on
		the localNames test below, which a name bound to the module never
		passes; that was the whole of AssignAst:chained-target-NameAst, in the
		class-method corpus (test_builtin's ``builtins.all = all = ...'' under
		``global all, any, tuple'') and the top-level one (test_xml_etree's
		``ET = pyET = None'') alike.

		ASKED WITH THE TEXT'S OWN PREDICATE, not with ___nameStoreRoutesToModule___:.
		The two differ on a class body's ``global x'' -- isModuleScopeStoreTarget:
		asks the nearest enclosing SCOPE, the other the nearest enclosing
		FUNCTION -- and the text's chained branch is the oracle this emit
		mirrors, so the emit below asks the same question and gets the same
		answer."
		(self isModuleScopeStoreTarget: aTarget) ifTrue: [^ #moduleStore].
		"A class-body runtime store is a THIRD spelling the chain emit does not
		have; it keeps refusing rather than silently taking the local branch."
		(self isClassBodyRuntimeStoreTarget: aTarget) ifTrue: [^ #classBodyRuntime].
		(localNames includes: aTarget id asString) ifFalse: [^ nil].
		^ #local].
	(aTarget isKindOf: AttributeAst) ifTrue: [
		"``a = o.__class__ = X'': the type change, as the single target makes
		it; a self reference's ``__class__'' falls through to the self branch,
		the text's default path."
		aTarget ___irIsClassChangeTarget___ ifTrue: [
			^ (aTarget value ___irEligibleValueLocals___: localNames)
				ifTrue: [#attrClass] ifFalse: [nil]].
		((aTarget value isKindOf: NameAst) and: [aTarget value ___irIsSelfReceiver___])
			ifTrue: [^ #attrSelf].
		^ (aTarget value ___irEligibleValueLocals___: localNames) ifTrue: [#attrForeign] ifFalse: [nil]].
	(aTarget isKindOf: SubscriptAst) ifTrue: [
		^ ((aTarget value ___irEligibleValueLocals___: localNames)
			and: [aTarget slice ___irEligibleValueLocals___: localNames])
				ifTrue: [#subscript] ifFalse: [nil]].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		(self ___irUnpackTargetEligible___: aTarget locals: localNames) ifFalse: [^ nil].
		(self ___irUnpackHoldersFree___: '___unpack___'
			depth: (self ___irUnpackDepth___: aTarget) locals: localNames) ifFalse: [^ nil].
		^ #unpack].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irChainWriteNamesInto___: aSet locals: localSet [
	"The locals a chained assignment binds: every Name target, every leaf of a
	tuple target."

	targets do: [:t |
		((t isKindOf: NameAst) and: [localSet includes: t id asString])
			ifTrue: [aSet add: t id asString].
		((t isKindOf: TupleAst) or: [t isKindOf: ListAst])
			ifTrue: [self ___irUnpackLeafNamesInto___: aSet target: t locals: localSet]].
	^ aSet

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irClassCellTargetName___: tgt [
	"tgt's name when this assignment writes an enclosing function's local from
	inside a method-local class's method, else nil -- printSmalltalkOn:'s own
	guard for its class-cell branch."

	^ ((tgt isKindOf: NameAst)
		and: [(CallAst classBeingCompiled notNil
			and: [CallAst inClassBodyValueEmit ~~ true
			and: [CallAst inBasesEmit ~~ true
			and: [tgt ___enclosingFunctionLocalBeyondClass___: tgt id]]])
		or: [tgt ___classBodyNonlocalBeyondClass___: tgt id]])
			ifTrue: [tgt id]
			ifFalse: [nil]

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irEligibleStatementLocals___: localNames [
	"A class-cell write needs no local: the name is the ENCLOSING function's."
	(targets size = 1 and: [(self ___irClassCellTargetName___: targets first) notNil])
		ifTrue: [^ value ___irEligibleValueLocals___: localNames].
	((self ___irSingleLocalTarget: localNames) notNil
		or: [(self ___irSubscriptStoreTarget___: localNames) notNil
		or: [(self ___irAttributeStoreTarget___: localNames) notNil
		or: [(self ___irTupleTarget___: localNames) notNil
		or: [(self ___irModuleStoreTarget___: localNames) notNil
		or: [self ___irChainEligible___: localNames]]]]])
			ifFalse: [^ false].
	^ value ___irEligibleValueLocals___: localNames

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irLocalWriteTarget___: localSet [
	^ self ___irSingleLocalTarget: localSet

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irModuleStoreTarget___: localNames [
	"The target NameAst when this is a single store to a MODULE-scope name --
	a ``global''-declared name, or in a module def a module variable no
	enclosing function shadows -- the text's printSmalltalkModuleStoreOn:target:
	route (cut 69).  A class-body runtime store and a doit-scope store stay on
	text (method-mode eligibility already refuses the class body and the doit)."

	| tgt |
	targets size == 1 ifFalse: [^ nil].
	tgt := targets first.
	(tgt isKindOf: NameAst) ifFalse: [^ nil].
	((tgt ctx) isKindOf: StoreAst) ifFalse: [^ nil].
	(localNames includes: tgt id asString) ifTrue: [^ nil].
	"...or, in a DOIT, a ``global''-declared name, which goes to the exec's
	globals (___emitIRModuleStoreOf___:to:on:, plan P5.1)."
	((self isModuleScopeStoreTarget: tgt)
		or: [tgt ___nameStoreRoutesToDoitGlobals___: tgt id]) ifFalse: [^ nil].
	^ tgt

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	"The RHS is read; so are a subscript target's receiver and index, an
	attribute target's receiver, and the same pieces inside a tuple target.
	A bare-name target is a write only."

	| tgt |
	value ___irReadLocalNamesInto___: aSet locals: localSet.
	targets size > 1 ifTrue: [
		"A chain (cut 63) reads each attribute / subscript target's pieces and
		whatever a tuple target's unpack reads."
		targets do: [:t |
			(t isKindOf: SubscriptAst) ifTrue: [
				t value ___irReadLocalNamesInto___: aSet locals: localSet.
				t slice ___irReadLocalNamesInto___: aSet locals: localSet].
			(t isKindOf: AttributeAst) ifTrue: [
				t value ___irReadLocalNamesInto___: aSet locals: localSet].
			((t isKindOf: TupleAst) or: [t isKindOf: ListAst]) ifTrue: [
				self ___irUnpackReadsInto___: aSet target: t locals: localSet]]].
	targets size == 1 ifTrue: [
		tgt := targets first.
		(tgt isKindOf: SubscriptAst) ifTrue: [
			tgt value ___irReadLocalNamesInto___: aSet locals: localSet.
			tgt slice ___irReadLocalNamesInto___: aSet locals: localSet].
		(tgt isKindOf: AttributeAst) ifTrue: [
			tgt value ___irReadLocalNamesInto___: aSet locals: localSet].
		((tgt isKindOf: TupleAst) or: [tgt isKindOf: ListAst]) ifTrue: [
			self ___irUnpackReadsInto___: aSet target: tgt locals: localSet]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irRefusalDetail___: localSet [
	targets size > 1 ifTrue: [
		targets do: [:t |
			(self ___irChainTargetKind___: t locals: localSet) isNil
				ifTrue: [^ ('AssignAst:chained-target-' , t class name asString) asSymbol]].
		^ #'AssignAst:chained'].
	^ ('AssignAst:target-' , targets first class name asString) asSymbol

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irSingleLocalTarget: localSet [
	"The target NameAst if this is a single bare store to a name in localSet
	(a parameter or body-local), else nil.  Tuple/attribute/subscript targets
	and chained assignment fall through to nil (text path)."

	targets size == 1 ifFalse: [^ nil].
	(targets first isKindOf: NameAst) ifFalse: [^ nil].
	((targets first ctx) isKindOf: StoreAst) ifFalse: [^ nil].
	"...or one a class-body runtime statement binds into the class (P3.4)."
	((localSet includes: targets first id asString)
		or: [self ___irIsClassBodyRuntimeStore___: targets first]) ifFalse: [^ nil].
	^ targets first

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irSubscriptStoreTarget___: localNames [
	"The target SubscriptAst when this is a single ``obj[idx] = value'' store
	with an emittable receiver and index, else nil.  A slice index (a SliceAst)
	is an emittable value since cut 27 (the ``slice __new__:'' object), so
	``xs[i:j] = v'' qualifies too."

	| tgt |
	targets size == 1 ifFalse: [^ nil].
	tgt := targets first.
	(tgt isKindOf: SubscriptAst) ifFalse: [^ nil].
	(tgt value ___irEligibleValueLocals___: localNames) ifFalse: [^ nil].
	(tgt slice ___irEligibleValueLocals___: localNames) ifFalse: [^ nil].
	^ tgt

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irTopLevelWriteNames___: localSet [
	"A tuple target binds every Name leaf when the statement completes."

	| names |
	(self ___irTupleTarget___: localSet) ifNotNil: [:tgt |
		names := Set new.
		self ___irUnpackLeafNamesInto___: names target: tgt locals: localSet.
		^ names].
	targets size > 1 ifTrue: [^ self ___irChainWriteNamesInto___: Set new locals: localSet].
	^ super ___irTopLevelWriteNames___: localSet

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irTupleTarget___: localNames [
	"The target Tuple/List when this is a single ``a, b = value'' unpacking
	store the IR unpack emitter handles (___irUnpackTargetEligible___:locals:),
	whose holder temps collide with no user local, else nil."

	| tgt |
	targets size == 1 ifFalse: [^ nil].
	tgt := targets first.
	((tgt isKindOf: TupleAst) or: [tgt isKindOf: ListAst]) ifFalse: [^ nil].
	(self ___irUnpackTargetEligible___: tgt locals: localNames) ifFalse: [^ nil].
	(self ___irUnpackHoldersFree___: '___unpack___'
		depth: (self ___irUnpackDepth___: tgt) locals: localNames) ifFalse: [^ nil].
	^ tgt

]

{ #category : 'Grail-IR Codegen' }
AssignAst >> ___irWriteLocalNamesInto___: aSet locals: localSet [
	(self ___irSingleLocalTarget: localSet)
		ifNotNil: [:tgt | aSet add: tgt id asString].
	(self ___irTupleTarget___: localSet)
		ifNotNil: [:tgt | self ___irUnpackLeafNamesInto___: aSet target: tgt locals: localSet].
	targets size > 1 ifTrue: [self ___irChainWriteNamesInto___: aSet locals: localSet].
	^ self

]

{ #category : 'Grail-other' }
AssignAst >> ___storeOfTemp___: aTempName [
	"This store, writing the value an emitter has already bound to aTempName.
	Parented under this node, as AnnAssignAst >> ___plainAssign___ parents its
	AssignAst, so every scope walk from it still passes through here."

	| store |
	store := self class new
		targets: targets;
		value: (RawSmalltalkAst source: aTempName);
		yourself.
	store
		beginLine: self beginLine;
		beginPosition: self beginPosition;
		endLine: self endLine;
		endPosition: self endPosition.
	store setParent: self.
	^ store

]

{ #category : 'Grail-other' }
AssignAst >> ___storeOrderIsObservable___ [
	"Whether this single attribute or subscript store would be told apart from
	CPython's by evaluating its value LAST, as the store's own send does.
	CPython evaluates the value first and the target's receiver and index
	after it (Python/codegen.c:3009, Assign_kind visits the value before the
	target), so ``no_name[k] = 1/0'' raises ZeroDivisionError rather than
	NameError, and ``f().x = g()'' calls g before f.  Unobservable when either
	side is inert -- ``self.x = v'', ``d[k] = 0'' -- which keeps the plain
	store for the common shapes."

	value ___evaluationIsInert___ ifTrue: [^ false].
	^ (targets first ___storeOperands___ allSatisfy: [:each | each ___evaluationIsInert___]) not

]

{ #category : 'Grail-code generation' }
AssignAst >> ___textChainTempName___ [
	"The block temp the text's chained and value-first stores bind the value
	to: ``___chain___'', or -- when an enclosing function has a Python local of
	that name, which the block temp would shadow -- the first free
	``___chain_N___''.  The IR twin is ___irChainLeafOn___:."

	| name n |
	name := '___chain___'.
	n := 1.
	[self ___pythonLocalInEnclosingFunctions___: name asSymbol] whileTrue: [
		n := n + 1.
		name := '___chain_' , n printString , '___'].
	^ name

]

{ #category : 'Grail-other' }
AssignAst >> ___unpacksToNamesOnly___: aTarget [
	"True when aTarget is a nest of tuples/lists whose every leaf is a plain
	NameAst -- the shape classBodyAttributePairs can express as one subscript
	chain per leaf.

	A STARRED leaf is deliberately excluded: ``head, *tail = xs'' binds tail to
	a SLICE whose length depends on the RHS, which no fixed index can name.  An
	attribute or subscript leaf is excluded because it binds nothing on the
	class -- it mutates an object reached by an expression."

	(aTarget isKindOf: NameAst) ifTrue: [^ true].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		aTarget elts isNil ifTrue: [^ false].
		^ aTarget elts allSatisfy: [:e | self ___unpacksToNamesOnly___: e]].
	^ false

]

{ #category : 'Grail-Class Body' }
AssignAst >> classBodyAttributePairs [
	"``name -> valueAst'' pairs for an assignment written in a CLASS BODY.

	Every target that is a bare NameAst yields a pair; a chained
	``A = B = expr'' yields one pair per target, all pointing at the SAME
	value AST (ClassDefAst emits that value once and aliases the rest).
	Attribute and subscript targets bind nothing on the class, so a
	statement with any such target contributes nothing.

	Sibling-method aliases (``__lt__ = __eq__'') are deliberately NOT
	filtered here: which names are aliases is cross-statement knowledge, so
	ClassDefAst applies that rule to the collected pairs."

	"PRIVATE-NAME MANGLING.  ``__x = 1'' in class C declares _C__x, exactly as
	``self.__x'' reads _C__x and ``def __helper'' compiles to _C__helper --
	AttributeAst and FunctionDefAst already mangle, and this binding form was
	the one that did not, so a private class attribute was declared under a
	name nothing could ever read back."

	| pairs |
	pairs := OrderedCollection new.
	(targets allSatisfy: [:t | t isKindOf: NameAst]) ifTrue: [
		targets do: [:t | pairs add: t ___mangledId___ asSymbol -> value]].
	"Tuple-target class-body assignment: ``__add__, __radd__ =
	_operator_fallbacks(_add, operator.add)'' (vendored fractions.py builds
	every binary operator this way).  Each leaf name becomes a class attribute
	whose value is a synthetic ``<value>[i]'' subscript.  The PAIRS give each
	name its accessor and its store position; they are not how the value is
	computed.  The class build emits the statement itself, at its position,
	as a runtime statement (ClassDefAst >> ___isClassBodyRuntimeStatement___:):
	it evaluates the value ONCE and unpacks it as an iterable, with CPython's
	length check, and each name goes through the definitional store, which
	finds the accessor these pairs made.  Emitting the pairs' values instead
	evaluated the RHS once per name, indexed rather than iterated it -- an
	iterator or a generator raised TypeError -- and never checked the length
	(#2365).

	RECURSIVE, because the target may NEST: ``(func, c), = [(1, 2)]'' is a
	one-element tuple whose element is itself a tuple, so a flat
	``every elt is a NameAst'' test rejected the whole statement and the class
	body bound NOTHING -- a later read of ``func'' in the same body was an
	undefined symbol, which is an uncatchable Smalltalk CompileError rather
	than a NameError (test_listcomps test_lambda_in_iter and
	test_nested_listcomp_in_lambda).  A leaf reached through two levels just
	takes two subscripts.  ___unpacksToNamesOnly___: keeps the shapes this
	cannot express -- a star target, an attribute or subscript leaf -- on the
	old path of declaring nothing, rather than binding them wrongly."
	self isPlainNameUnpack ifTrue: [
		self ___addClassBodyPairsFor___: targets first
			value: value
			path: #()
			into: pairs].
	^ pairs

]

{ #category : 'Grail-Class Body' }
AssignAst >> isClassBodyRuntimeStoreTarget: aNameAst [
	"True when this bare-NAME target is bound directly by a class-body
	COMPOUND statement that ClassDefAst is emitting verbatim (``try'' /
	``for'' / ``while'' / ``with'' -- see CallAst >> classBodyRuntimeClass).
	Such a binding is a class attribute, not a block temp."

	(aNameAst isKindOf: NameAst) ifFalse: [^ false].
	^ self ___isClassBodyRuntimeStoreOf___: aNameAst id

]

{ #category : 'Grail-Class Body' }
AssignAst >> isPlainNameUnpack [
	"Is this ``a, b = v'' -- one target, a tuple or list whose every leaf (at
	any depth) is a bare name?  The shape classBodyAttributePairs gives one
	accessor pair per name for; no starred, attribute or subscript leaf
	(___unpacksToNamesOnly___:)."

	^ targets size = 1
		and: [((targets first isKindOf: TupleAst) or: [targets first isKindOf: ListAst])
		and: [self ___unpacksToNamesOnly___: targets first]]

]

{ #category : 'Grail-other' }
AssignAst >> printSmalltalkAttributeStoreOn: aStream target: tgt [
	"Generate attribute store.

	Python's data model: ``obj.attr = value'' writes via
	``type(obj).__setattr__(obj, 'attr', value)'', which by default
	stores into the instance dict.  A regular class method named
	``attr'' is NOT a data descriptor — the store does NOT dispatch
	to it; subsequent reads see the instance attribute shadowing the
	method.

	So: BOTH the ``self.attr = ...'' and the foreign-receiver
	``obj.attr = ...'' cases write straight to dynamicInstVarAt:put:.
	The presence of an ``attr:'' selector on the class is irrelevant
	to the store path (it remains relevant to call sites that send
	``obj attr: x'' directly via Smalltalk-style keyword)."

	"``obj.__class__ = NewClass'' reassigns the object's Python type.  Route
	through ``object ___pyChangeClassOf: <target> to: <value>'' -- which holds
	the target only as an ARGUMENT -- instead of ``<target> __setattr__:''; the
	latter would pin the target on the stack as ``self'', and GemStone's
	changeClassTo: refuses an object that is self on the stack
	(rtErrCantBecomeSelfOnStack; test_sort test_unsafe_object_compare's mid-sort
	``elem.__class__ = ...'').  A self-reference target (``self.__class__ = ...'')
	keeps the default path -- it is self on the stack no matter how it is
	spelled, so the rename cannot help it."
	(tgt attr asString = '__class__'
		and: [((tgt value isKindOf: NameAst)
			and: [CallAst isSelfReference: tgt value id]) not]) ifTrue: [
		"Each store below is recorded against its target, up to the value
		(AbstractNode >> ___mapOperationOn___:during:)."
		tgt ___mapOperationOn___: aStream during: [
			aStream nextPutAll: '___object___ @env1:___pyChangeClassOf: ('.
			tgt value printSmalltalkWithParenthesisOn: aStream.
			aStream nextPutAll: ') to: ('].
		value printSmalltalkWithParenthesisOn: aStream.
		aStream nextPutAll: '). '.
		^ self
	].
	((tgt value isKindOf: NameAst)
		and: [(CallAst isSelfReference: tgt value id)
		and: [(tgt value ___namesNoReceiver___: tgt value id) not]]) ifTrue: [
		"A slot -- declared in __slots__, or inferred under GRAIL_INFERRED_SLOTS
		-- is the accessor SEND ``self ___pyattr_x___: (v).'' (see AttributeAst's
		load branch); the pair compiled on the class writes the slot's position
		in the indexed part.  A declared slot used to assign a named instVar
		``___slot_x___'' by bare name here."
		(CallAst ___inferredSlotAccessorFor___: tgt value attr: tgt ___mangledAttr___) ifNotNil: [:acc |
			tgt ___mapOperationOn___: aStream during: [
				aStream nextPutAll: 'self '; nextPutAll: acc; nextPutAll: ': '].
			value printSmalltalkWithParenthesisOn: aStream.
			aStream nextPut: $..
			^self
		].
		"Route through ``__setattr__:_:`` so @property setters fire when
		the class has a paired getter+setter (data-descriptor) for this
		attribute name.  Object>>__setattr__:_: detects the pair at
		runtime via ``whichClassIncludesSelector:'' and dispatches to the
		setter; otherwise falls through to the polymorphic
		``___pyAttrStore___:put:'' helper that writes to dynamic-instVar
		storage.  Foreign-receiver stores already use this entry point
		(see printSmalltalkAttributeStoreOn: foreign branch + the
		tuple-unpack path); aligning the self branch removes the
		asymmetric ``self.attr = x'' bypass.  Pre-fix, werkzeug.test
		EnvironBuilder's ``self.base_url = base_url'' silently skipped
		the @base_url.setter, leaving script_root / host / url_scheme
		unset."
		tgt ___mapOperationOn___: aStream during: [
			aStream nextPutAll: 'self @env1:__setattr__: '''.
			aStream nextPutAll: tgt ___mangledAttr___.
			aStream nextPutAll: ''' _: '].
		value printSmalltalkWithParenthesisOn: aStream.
		aStream nextPut: $..
		^self
	].
	"Foreign receiver: route through Python's ``__setattr__'' protocol
	so user overrides intercept the store (validation, conversion,
	audit, etc. — see AttributeProtocolTestCase).  Default
	``object>>__setattr__:_:'' falls through to the polymorphic
	``___pyAttrStore___:put:'' helper (instance → dynamicInstVarAt:put:;
	class → env-1 class-side setter).

	The attribute name is passed as a Smalltalk String (Python ``str''),
	NOT a Symbol — user overrides typically compare with
	``name == 'fahrenheit''' which is str-vs-str in Python, and a
	Symbol receiver would fail that ``__eq__'' check."
	tgt ___mapOperationOn___: aStream during: [
		tgt value printSmalltalkWithParenthesisOn: aStream.
		aStream nextPutAll: ' @env1:__setattr__: '''.
		aStream nextPutAll: tgt ___mangledAttr___.
		aStream nextPutAll: ''' _: '].
	value printSmalltalkWithParenthesisOn: aStream.
	aStream nextPut: $..

]

{ #category : 'Grail-Class Body' }
AssignAst >> printSmalltalkClassBodyRuntimeStoreOn: aStream target: tgt [
	"Emit ``<Cls> ___classBodyDefinitionalStore___: #name put: value'' for a
	name bound by a class-body try/for/while/with."

	aStream nextPutAll: CallAst classBodyRuntimeClass;
		nextPutAll: ' @env1:___classBodyDefinitionalStore___: #''';
		nextPutAll: tgt id;
		nextPutAll: ''' put: '.
	value printSmalltalkWithParenthesisOn: aStream.
	aStream nextPut: $.

]

{ #category : 'Grail-other' }
AssignAst >> printSmalltalkModuleStoreOn: aStream target: tgt [
	"Phase A: emit a module-global write as
	``self dynamicInstVarAt: #name put: value''.  Inside the module
	body's initialize method (and inside a top-level def compiled as
	an env-1 method on the module class), ``self'' IS the module
	instance, so the store lands in the canonical dynamic-instVar
	storage that NameAst loads probe."

	aStream nextPutAll: self ___moduleStoreReceiverExpr___;
		nextPutAll: ' @env0:dynamicInstVarAt: #''';
		nextPutAll: (NameAst ___bindingKeyFor___: tgt id);
		nextPutAll: ''' put: '.
	value printSmalltalkWithParenthesisOn: aStream.
	aStream nextPut: $..

]

{ #category : 'Grail-other' }
AssignAst >> printSmalltalkOn: aStream [
	"Emit a Python assignment.  Python supports chained assignment
	``a = b = c = expr`` where every target receives the same value,
	evaluated once.  Smalltalk's `a := b := expr` IS chained at the
	syntactic level too, but only NameAst targets fit that form —
	AttributeAst/SubscriptAst/TupleAst targets each need their own
	statement.  Handle the chain by binding `value` to a temp once,
	then assigning each target from that temp."

	| tgt chain |
	targets size = 1 ifTrue: [
		tgt := targets first.
		(((tgt isKindOf: AttributeAst) or: [tgt isKindOf: SubscriptAst])
			and: [self ___storeOrderIsObservable___])
				ifTrue: [^ self printSmalltalkValueFirstStoreOn: aStream].
		(tgt isKindOf: AttributeAst) ifTrue: [
			^self printSmalltalkAttributeStoreOn: aStream target: tgt.
		].
		(tgt isKindOf: SubscriptAst) ifTrue: [
			^self printSmalltalkSubscriptStoreOn: aStream target: tgt.
		].
		(tgt isKindOf: TupleAst) ifTrue: [
			^self printSmalltalkTupleStoreOn: aStream target: tgt.
		].
		(tgt isKindOf: ListAst) ifTrue: [
			^self printSmalltalkTupleStoreOn: aStream target: tgt.
		].
		"``global x; x = v'' inside a DOIT (exec/eval).  The read side explains
		why a bare identifier cannot name the doit's scope slot here -- an
		enclosing def's same-named temp captures it lexically -- and a STORE
		has the same problem, with the worse consequence: the assignment
		silently rebinds the enclosing local and the global keeps its old
		value.  Route it through the scope handle, as NameAst's load does.

		The NEAREST enclosing function's declaration is the right test for a
		store (unlike the read's walk): ``x = v'' binds the scope it is
		written in, so only that scope's own declaration can send it
		elsewhere."
		((tgt isKindOf: NameAst)
			and: [ModuleAst compilingDoitScope notNil
			and: [tgt ___nearestEnclosingScopeDeclaresGlobal___: tgt id]])
			ifTrue: [
				"Through NameError class >> ___storeDoitGlobal___:value:scope:, which
				 writes the exec's globals dict too: a function the exec defined may
				 run after the exec is over."
				aStream
					nextPutAll: '(NameError @env0:___storeDoitGlobal___: ''';
					nextPutAll: (NameAst ___bindingKeyFor___: tgt id) asString;
					nextPutAll: ''' value: '.
				value printSmalltalkWithParenthesisOn: aStream.
				aStream nextPutAll: ' scope: ___pyGlobals___).'.
				^ self
			].
		((tgt isKindOf: NameAst) and: [self isModuleScopeStoreTarget: tgt])
			ifTrue: [
				^ self printSmalltalkModuleStoreOn: aStream target: tgt
			].
		"``nonlocal __class__; __class__ = v'' inside a METHOD writes the class's
		SHARED CELL, not a frame-local temp.

		CPython gives every method of a class one implicit closure cell holding
		the class; that cell is what ``__class__'' and zero-argument ``super()''
		read, and a method declaring the name ``nonlocal'' writes THAT.  So the
		write is visible to every other method of the class, not just the frame
		it was written in -- test_super's tearDown repairs the damage
		test_various___class___pathologies does, and it repairs it for the whole
		class.

		Grail emitted ``__class__ := v'' against the temp popScope keeps for the
		declared name (PythonParser exempts ``__class__'' from stripping), so
		the write landed in a local nobody reads and the cell kept its old
		value.  Measured before this branch existed, against CPython:

		    class C(B):
		        def g(self): return super().f()
		        def damage(self):
		            nonlocal __class__
		            __class__ = B

		    CPython  {'before': 'B', 'after': 'A'}
		    Grail    {'before': 'B', 'after': 'B'}

		The READ side already consults the cell for such a class --
		ClassDefAst>>___classCellIsRebindable___ counts a METHOD declaring the
		name, exactly so these reads are switched on -- so only the store was
		missing.  ___grailSetClassCell___: is the same write the class-body form
		goes through (ClassDefAst>>___emitNonlocalClassCellWrite___:on:); the
		receiver is printDefiningClassOn:, the class the method was defined in,
		which is what the cell belongs to.

		ONLY for ``nonlocal''.  The test used to be
		___declaredInEnclosingFunction___:, which is true of any local the
		function binds, so a method that merely assigned a local named
		``__class__'' (CPython 3.14.8's importlib.util._LazyModule does) wrote
		the cell, and its reads, of the temp, found nothing (#3282).  The read
		side asks ___nearestEnclosingFunctionDeclaresNonlocal___: too."
		((tgt isKindOf: NameAst)
			and: [tgt id asSymbol == #'__class__'
			and: [CallAst classBeingCompiled notNil
			and: [CallAst moduleClassBeingCompiled notNil
			and: [CallAst inClassBodyValueEmit ~~ true
			and: [CallAst inBasesEmit ~~ true
			and: [tgt ___nearestEnclosingFunctionDeclaresNonlocal___: #'__class__']]]]]])
			ifTrue: [
				aStream nextPutAll: '('.
				"___printClassObjectOn___: and NOT printDefiningClassOn:.  The
				write targets the CONTAINER, not the contents -- exactly as
				``del __class__'' does (DeleteAst).  printDefiningClassOn:
				wraps the class in the rebindable-cell READ, so once anything
				has put a non-class in the cell the receiver becomes that
				value: test_super's test_various___class___pathologies puts 42
				there, and the next write answered ``a SmallInteger class does
				not understand #'___grailSetClassCell___:''' -- caught by the
				conformance gate, not by the fixture, which is why the fixture
				now carries a non-class shape of its own."
				CallAst ___printClassObjectOn___: aStream.
				aStream nextPutAll: ') @env1:___grailSetClassCell___: '.
				value printSmalltalkWithParenthesisOn: aStream.
				aStream nextPut: $..
				^ self
			].
		"``nonlocal x; x = v'' inside a class METHOD: x is an enclosing-function
		local reached past the class, so the method must write it through its
		setter closure cell (``___cellSetter_x___'', emitted by ClassDefAst) --
		a bare ``x := v'' would bind a fresh undeclared temp.  Mirrors the
		AugAssignAst closure-cell branch."
		((tgt isKindOf: NameAst)
			and: [(CallAst classBeingCompiled notNil
				and: [CallAst inClassBodyValueEmit ~~ true
				and: [CallAst inBasesEmit ~~ true
				and: [tgt ___enclosingFunctionLocalBeyondClass___: tgt id]]])
			or: [tgt ___classBodyNonlocalBeyondClass___: tgt id]]) ifTrue: [
				"...and a CLASS BODY's ``nonlocal x'' naming such a local of a
				function beyond the class whose method holds the class
				statement (#2434)."
				CallAst addCapturedWriteName: tgt id.
				aStream
					nextPutAll: (CallAst ___classCellSetterOf___: tgt id);
					nextPutAll: ' value: '.
				value printSmalltalkWithParenthesisOn: aStream.
				aStream nextPut: $..
				^ self
			].
		"A bare NAME bound by a class-body ``try'' / ``for'' / ``while'' /
		``with'' (emitted verbatim by ClassDefAst).  CPython runs the statement
		at class-definition time, so the binding is a CLASS ATTRIBUTE; a plain
		``x := v'' here would bind an undeclared block temp and vanish with the
		statement.  Route it to the same definitional store a class-body ``if''
		branch uses."
		((tgt isKindOf: NameAst) and: [self isClassBodyRuntimeStoreTarget: tgt])
			ifTrue: [
				^ self printSmalltalkClassBodyRuntimeStoreOn: aStream target: tgt
			].
		tgt printSmalltalkOn: aStream.
		aStream nextPutAll: ' := '.
		value printSmalltalkOn: aStream.
		aStream nextPut: $..
		^self
	].
	"Chained assignment: `a = b = c = value` — bind once, assign to each.
	The temp is ___textChainTempName___, not a fixed ``___chain___'': a
	block temp of that name SHADOWED a user local of the same name, so
	``___chain___ = 1'' as one of the targets bound the temp, not the local."
	chain := self ___textChainTempName___.
	aStream nextPutAll: '[| ' , chain , ' | ' , chain , ' := '.
	value printSmalltalkWithParenthesisOn: aStream.
	aStream nextPutAll: '. '.
	targets do: [:eachTgt |
		"``a = o.__class__ = X'' is the in-place type change, as the single
		target's is (printSmalltalkAttributeStoreOn:target:).  Through
		__setattr__ it changed what ``o.__class__'' reads and left ``type(o)''
		the old class."
		((eachTgt isKindOf: AttributeAst) and: [eachTgt ___irIsClassChangeTarget___])
			ifTrue: [
				"Each store is recorded against its target: the value is the
				chain temp, which sends nothing (AbstractNode >>
				___mapOperationOn___:during:)."
				eachTgt ___mapOperationOn___: aStream during: [
					aStream nextPutAll: '___object___ @env1:___pyChangeClassOf: ('.
					eachTgt value printSmalltalkWithParenthesisOn: aStream.
					aStream nextPutAll: ') to: ' , chain , '. ']]
			ifFalse: [
		(eachTgt isKindOf: AttributeAst) ifTrue: [
			"Chained ``...X = rest = value'' attribute store: the same
			routing as the single target (printSmalltalkAttributeStoreOn:)
			-- a slot accessor, else ``__setattr__:_:''.

			The self branch used to write dynamicInstVarAt:put: straight, a
			shape the single target left behind when it moved to
			__setattr__.  In a CLASSMETHOD ``cls'' is a self reference and
			self is a CLASS, which has no dynamic instVars: ``pat =
			cls.pattern = re.compile(...)'' (string.Template) died with an
			uncatchable ImproperOperation 2484.  It also skipped a @property
			setter for ``x = self.p = v''."
			((eachTgt value isKindOf: NameAst)
				and: [(CallAst isSelfReference: eachTgt value id)
					and: [(eachTgt value ___namesNoReceiver___: eachTgt value id) not]])
				ifTrue: [
					"A slot (declared __slots__, or inferred under
					GRAIL_INFERRED_SLOTS): the accessor send; else the instance's
					dynamic-instVar storage (as before)."
					eachTgt ___mapOperationOn___: aStream during: [
						(CallAst ___inferredSlotAccessorFor___: eachTgt value attr: eachTgt ___mangledAttr___)
							ifNotNil: [:acc |
								aStream nextPutAll: 'self '; nextPutAll: acc; nextPutAll: ': ' , chain , '. ']
							ifNil: [
								aStream
									nextPutAll: 'self @env1:__setattr__: ''';
									nextPutAll: eachTgt ___mangledAttr___;
									nextPutAll: ''' _: ' , chain , '. ']]
				]
				ifFalse: [
					eachTgt ___mapOperationOn___: aStream during: [
						eachTgt value printSmalltalkWithParenthesisOn: aStream.
						aStream nextPutAll: ' @env1:__setattr__: '''; nextPutAll: eachTgt ___mangledAttr___;
							nextPutAll: ''' _: ' , chain , '. ']
				]
		] ifFalse: [
			(eachTgt isKindOf: SubscriptAst) ifTrue: [
				eachTgt ___mapOperationOn___: aStream during: [
					eachTgt value printSmalltalkWithParenthesisOn: aStream.
					aStream nextPutAll: ' __setitem__: '.
					eachTgt slice printSmalltalkWithParenthesisOn: aStream.
					aStream nextPutAll: ' _: ' , chain , '. ']
			] ifFalse: [
				((eachTgt isKindOf: TupleAst) or: [eachTgt isKindOf: ListAst]) ifTrue: [
					"Chained tuple-unpack target (``ka, va = ta = expr'',
					test_dict's test_popitem): unpack from the chain temp via
					the nested-target branch of the shared per-element
					emitter -- which now routes through
					emitUnpackCoercionAndStoresOn:, so a chained target gets
					the same iterable coercion, value-count check and STAR
					support as any other (``a, *b = c = [1, 2, 3]'' used to
					emit a *-unpack TypeError signal into the left-hand
					side)."
					self emitTupleElementStoreOn: aStream target: eachTgt
						holder: chain indexExpr: nil directRhs: chain
				] ifFalse: [
				"Plain NameAst."
				((eachTgt isKindOf: NameAst)
					and: [self isModuleScopeStoreTarget: eachTgt])
					ifTrue: [
						aStream nextPutAll: self ___moduleStoreReceiverExpr___; nextPutAll: ' @env0:dynamicInstVarAt: #''';
							nextPutAll: (NameAst ___bindingKeyFor___: eachTgt id);
							nextPutAll: ''' put: ' , chain , '. '
					]
					ifFalse: [
						"Chained twin of the single-target class-body runtime
						store (``a = b = expr'' inside a class-body try/for/
						while), from the shared chain temp."
						(self isClassBodyRuntimeStoreTarget: eachTgt)
							ifTrue: [
								aStream nextPutAll: CallAst classBodyRuntimeClass;
									nextPutAll: ' @env1:___classBodyDefinitionalStore___: #''';
									nextPutAll: eachTgt id;
									nextPutAll: ''' put: ' , chain , '. '
							]
							ifFalse: [
								"``nonlocal x; x = y = v'' past a method-local
								class: the setter cell (#2332)."
								(eachTgt ___nameStoreRoutesToClassCell___: eachTgt id asSymbol)
									ifTrue: [
										self ___printClassCellStoreOf___: eachTgt id from: chain on: aStream.
										aStream nextPutAll: '. ']
									ifFalse: [
										eachTgt printSmalltalkOn: aStream.
										aStream nextPutAll: ' := ' , chain , '. ']
							]
					]
				]
			]
		]]
	].
	aStream nextPutAll: '] @env0:value.'.

]

{ #category : 'Grail-other' }
AssignAst >> printSmalltalkSubscriptStoreOn: aStream target: tgt [
	"Generate: obj __setitem__: slice _: value.  The store is recorded against
	its target, up to the value (AbstractNode >> ___mapOperationOn___:during:)."

	tgt ___mapOperationOn___: aStream during: [
		tgt value printSmalltalkWithParenthesisOn: aStream.
		aStream nextPutAll: ' __setitem__: '.
		tgt slice printSmalltalkWithParenthesisOn: aStream.
		aStream nextPutAll: ' _: '].
	value printSmalltalkWithParenthesisOn: aStream.
	aStream nextPut: $..

]

{ #category : 'other' }
AssignAst >> printSmalltalkTupleStoreOn: aStream target: tgt [
	"Tuple/list unpacking assignment: `a, b, c = expr`.  Bind `expr`
	to a temp, then unpack into each name via __getitem__.  Also
	handles a single starred target (`a, *b, c = expr`): items before
	the star bind to positive indices counting from 0, the starred
	target binds to a slice covering the middle, and items after the
	star bind to negative indices counting from the end."

	| holder |
	holder := '___unpack___'.
	aStream nextPutAll: '[| '; nextPutAll: holder; nextPutAll: ' | '; nextPutAll: holder; nextPutAll: ' := '.
	value printSmalltalkWithParenthesisOn: aStream.
	self emitUnpackCoercionAndStoresOn: aStream elts: tgt elts holder: holder.
	aStream nextPutAll: '] @env0:value.'

]

{ #category : 'Grail-other' }
AssignAst >> printSmalltalkValueFirstStoreOn: aStream [
	"A single attribute or subscript store in CPython's order (see
	___storeOrderIsObservable___): the value is bound to the chain temp, as a
	chained assignment binds it, and the store is the one a plain value takes,
	reading the temp."

	| chain |
	chain := self ___textChainTempName___.
	aStream nextPutAll: '[| ' , chain , ' | ' , chain , ' := '.
	value printSmalltalkWithParenthesisOn: aStream.
	aStream nextPutAll: '. '.
	(self ___storeOfTemp___: chain) printSmalltalkOn: aStream.
	aStream nextPutAll: '] @env0:value.'

]

{ #category : 'Grail-other' }
AssignAst >> target [

	^targets at: 1

]

{ #category : 'Grail-accessing' }
AssignAst >> targets [

	^targets

]

{ #category : 'Grail-Class Body' }
AssignAst >> targets: newValue [
	targets := newValue

]

{ #category : 'Grail-Class Body' }
AssignAst >> type_comment [
	^type_comment

]

{ #category : 'Grail-Class Body' }
AssignAst >> type_comment: newValue [
	type_comment := newValue

]

{ #category : 'Grail-accessing' }
AssignAst >> value [

	^value

]

{ #category : 'Grail-Class Body' }
AssignAst >> value: newValue [
	value := newValue

]
