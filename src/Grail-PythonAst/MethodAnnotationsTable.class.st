"A class's ``___methodAnnotationsTable___'' -- the class-side method answering
``method key -> annotate function'' for each annotated method -- as ONE unit
the IR class-method seam registers, builds, installs and rebuilds exactly as
it does a def (importlib ___irRegisterDef:forClass:name:classSide:).

WHY.  The table's entries are translated Python: each is a method's PEP 649
annotate block, holding the annotation expressions.  It used to be compiled
from text at every class build on both arms (ClassDefAst >>
emitMethodAnnotationsTableOn:className:moduleScope:), which the IR plan's exit gate counts
as translated Python compiled from text during a class build.  On the IR arm
it is now a class-side IR method, installed by the class build's DIRECT
install statement (``importlib ___irInstallDef: #'<id>' on: <cls> class check:
<n> category: 'Grail-Annotations'''), with no source literal: in the session
that compiled the class from this registration (deferred, or the memo for a
method-local class), in a later one rebuilt from the module's source by id,
since the class emit that registers a def registers this too.

WHAT IT KEEPS.  Who reads the table and when is unchanged: the readers
(importlib ___methodTable___:entryFor:from:) send it to the class that
compiled it when an annotation is asked for, and it builds its blocks when it
runs, as the text did.  The blocks are each def's own IR annotate block
(FunctionDefAst >> ___emitIRAnnotateBlockOn___:, the twin of the text's
emitAnnotateBlockOn:), built in the context the text is generated in --
CallAst methodAnnotationClassScope set, so a name the class body binds is
read from the class, the method's receiver (NameAst >>
___emitIRMethodAnnotationClassScopeReadOn___:).

It quacks as a FunctionDefAst only where the seam asks: a name and a position
for the id, a selector, a check value (P4.6 D8), a builder, and the text a
failed build falls back to (importlib ___irTextOfDef___:)."
Class {
	#name : 'MethodAnnotationsTable',
	#superclass : 'Object',
	#instVars : [
		'classDef',
		'entries',
		'scopeReads'
	],
	#category : 'Grail-Parser'
}

{ #category : 'instance creation' }
MethodAnnotationsTable class >> forClass: aClassDefAst entries: someAssociations [
	"someAssociations: ``key -> def'' for each annotated def of aClassDefAst,
	in the table's order (ClassDefAst >> ___methodTableDefs___)."

	^ self new ___setClass___: aClassDefAst entries: someAssociations

]

{ #category : 'Grail-IR Codegen' }
MethodAnnotationsTable >> ___attachSourceTo___: aBuilder [
	"Attach the Python this method's positions refer to: the module source from
	the first annotated def to the last annotation, everything but the
	annotation expressions blanked (line breaks kept), so each block's step
	points name an annotation's own line and the method answers no other."

	| module src spans begin end line slice cursor path |
	module := classDef module.
	src := [module source] on: Error do: [:ex | ex return: nil].
	src isNil ifTrue: [^ self].
	spans := OrderedCollection new.
	begin := nil.
	line := nil.
	entries do: [:assoc |
		| def nodes |
		def := assoc value.
		(def beginPosition notNil and: [begin isNil or: [def beginPosition < begin]])
			ifTrue: [begin := def beginPosition. line := def beginLine].
		nodes := (def ___annotatedArgs___ collect: [:a | a annotation]) asOrderedCollection.
		def returns ifNotNil: [:r | nodes add: r].
		nodes do: [:n |
			(n beginPosition notNil and: [n endPosition notNil]) ifTrue: [
				spans add: { n beginPosition. n endPosition min: src size }]]].
	(begin isNil or: [line isNil or: [spans isEmpty]]) ifTrue: [^ self].
	spans := spans asSortedCollection: [:x :y | (x at: 1) <= (y at: 1)].
	end := spans inject: begin into: [:acc :each | acc max: (each at: 2)].
	slice := src copyFrom: begin to: end.
	cursor := begin.
	spans do: [:each |
		(each at: 1) > cursor ifTrue: [
			((cursor - begin + 1) max: 1) to: (each at: 1) - begin do: [:i |
				| c |
				c := slice at: i.
				(c == Character lf or: [c == Character cr]) ifFalse: [slice at: i put: Character space]]].
		cursor := cursor max: (each at: 2) + 1].
	slice last == Character lf ifFalse: [slice lf].
	path := module path ifNil: [AbstractNode ___sourceFilename___].
	slice add: '# line '; add: line asString; add: ' file '; add: path asString; lf.
	aBuilder sourceString: slice fileName: (CallAst sourcePath ifNil: ['<grail>']) line: line.
	aBuilder sourceBase: begin

]

{ #category : 'Grail-IR Codegen' }
MethodAnnotationsTable >> ___irBuilderFor___: aClass [
	"The table's class-side method for aClass (the metaclass the install names),
	built through IR and answered as a REUSABLE builder, as FunctionDefAst >>
	___irBuilderFor___: answers a def's: the seam generates a method from it
	for each class (___irRegenerateOn___:).

	``^ ((KeyValueDictionary @env0:new) @env0:at: '<key>' put: <annotate
	block>; ... @env0:yourself)'' -- the text's table, send for send.  Built in
	the context the text's entries are generated in: the registration's, with
	the class namespace read first (methodAnnotationClassScope) and the class
	body's value emit off (ClassDefAst >> printSmalltalkRuntimeWith: says why)."

	| savedScope savedValueEmit b specs |
	savedScope := CallAst methodAnnotationClassScope.
	savedValueEmit := CallAst inClassBodyValueEmit.
	CallAst methodAnnotationClassScope: classDef ___annotationScopeNames___.
	CallAst inClassBodyValueEmit: false.
	^ [b := PyMethodIRBuilder class: aClass selector: self ___irSelector___ asSymbol env: 1.
		b deferInstVars.
		self ___attachSourceTo___: b.
		specs := OrderedCollection new.
		entries do: [:assoc |
			specs add: { #'at:put:'.
				{ b obj: assoc key asString. assoc value ___emitIRAnnotateBlockOn___: b }.
				0 }].
		specs add: { #yourself. #(). 0 }.
		b clearPosition.
		b add: (b return: (b
			cascade: (b send: #new to: (b globalNamed: #KeyValueDictionary) with: #() env: 0)
			specs: specs asArray)).
		b]
		ensure: [
			CallAst methodAnnotationClassScope: savedScope.
			CallAst inClassBodyValueEmit: savedValueEmit]

]

{ #category : 'Grail-IR Codegen' }
MethodAnnotationsTable >> ___irDefCheck___ [
	"The check value a direct install carries (P4.6 D8; FunctionDefAst >>
	___irDefCheck___): a SmallInteger digest of what the table is made of, so
	a rebuild by id from an edited file refuses a table that would not be the
	one the class statement was compiled with.  Two things make it:

	  * each key and the source of each of its annotations, in order;
	  * how each name those annotations read is read (scopeReads): from the
	    class namespace as a def the body binds, from the class namespace as
	    any other name the body binds, or not from the class at all.  That is
	    decided by the class BODY, not by the annotations, so an edit to the
	    body alone -- binding a name an annotation reads, or no longer binding
	    it, or binding it by a def instead of an assignment -- changes the
	    reads the table is built with.  Without it such a rebuild answered a
	    table reading the global where the running class statement binds the
	    name, or the class where it no longer does.

	An edit to a method's body, or to a class-body statement binding a name no
	annotation reads, is not the table's business."

	| ws |
	ws := WriteStream on: Unicode7 new.
	entries do: [:assoc |
		| def |
		def := assoc value.
		ws nextPutAll: assoc key asString; nextPut: $(.
		def ___annotatedArgs___ do: [:a |
			ws nextPutAll: a name asString; nextPut: $:;
				nextPutAll: a annotation ___annotationSourceString___; nextPut: $,].
		def returns ifNotNil: [:r |
			ws nextPutAll: '->'; nextPutAll: r ___annotationSourceString___].
		ws nextPut: $)].
	ws nextPut: $|.
	scopeReads do: [:each | ws nextPutAll: each; nextPut: $,].
	^ ws contents sha1Sum \\ 1152921504606846976

]

{ #category : 'accessing' }
MethodAnnotationsTable >> ___irSelector___ [

	^ '___methodAnnotationsTable___'

]

{ #category : 'Grail-IR Codegen' }
MethodAnnotationsTable >> ___loadedNamesIn___: aValue into: aSet [
	"Every name read (a NameAst in load context) in aValue, a node or a
	collection of nodes, into aSet: depth-first over each node's instVars,
	skipping the parent back-pointer."

	(aValue isKindOf: NameAst) ifTrue: [
		(aValue ctx isKindOf: LoadAst) ifTrue: [aSet add: aValue].
		^ self].
	(aValue isKindOf: AbstractNode) ifTrue: [
		aValue class allInstVarNames doWithIndex: [:nameSym :i |
			nameSym == #parent ifFalse: [
				self ___loadedNamesIn___: (aValue instVarAt: i) into: aSet]].
		^ self].
	((aValue isKindOf: SequenceableCollection) and: [(aValue isKindOf: CharacterCollection) not])
		ifTrue: [aValue do: [:each | self ___loadedNamesIn___: each into: aSet]]

]

{ #category : 'initialization' }
MethodAnnotationsTable >> ___setClass___: aClassDefAst entries: someAssociations [
	"Taken where the table is emitted, in its class's compile context -- the
	original build and a rebuild by id's harvest alike -- so scopeReads is
	what the reads are built from (NameAst >> ___readsMethodAnnotationClassScope___,
	___emitIRMethodAnnotationClassScopeReadOn___:): ``<name>:f'' for a def
	the body binds, ``<name>:c'' for another name it binds, nothing for a name
	it does not; sorted, once per name."

	| reads scope functions out |
	classDef := aClassDefAst.
	entries := someAssociations asArray.
	reads := IdentitySet new.
	entries do: [:assoc |
		| def |
		def := assoc value.
		def ___annotatedArgs___ do: [:a | self ___loadedNamesIn___: a annotation into: reads].
		def returns ifNotNil: [:r | self ___loadedNamesIn___: r into: reads]].
	scope := classDef ___annotationScopeNames___.
	functions := CallAst classFunctionNames ifNil: [#()].
	out := Set new.
	reads do: [:each |
		| sym |
		sym := ([each ___mangledId___] on: Error do: [:ex | ex return: each id]) asSymbol.
		(scope includes: sym) ifTrue: [
			out add: sym asString , ((functions includes: sym) ifTrue: [':f'] ifFalse: [':c'])]].
	scopeReads := out asSortedCollection asArray

]

{ #category : 'accessing' }
MethodAnnotationsTable >> beginLine [

	^ classDef beginLine

]

{ #category : 'accessing' }
MethodAnnotationsTable >> beginPosition [
	"The class's: the table belongs to the class statement, and its id is
	``<module>|<class offset>|<class offset>|___methodAnnotationsTable___|c''."

	^ classDef beginPosition

]

{ #category : 'accessing' }
MethodAnnotationsTable >> classDef [

	^ classDef

]

{ #category : 'accessing' }
MethodAnnotationsTable >> endPosition [

	^ classDef endPosition

]

{ #category : 'Grail-code generation' }
MethodAnnotationsTable >> generateMethodSourceOn: aStream [
	"The text a failed IR build compiles instead (importlib ___irTextOfDef___:):
	the single accessor the text arm compiles, generated now in the
	registration's context."

	aStream nextPutAll: (classDef ___methodAnnotationsTableSourceFor___: entries)

]

{ #category : 'accessing' }
MethodAnnotationsTable >> name [

	^ '___methodAnnotationsTable___'

]

{ #category : 'accessing' }
MethodAnnotationsTable >> parent [
	"The class statement, so a strict-mode error names ``C.___methodAnnotationsTable___''
	(importlib ___irDefLabel___:file:)."

	^ classDef

]
