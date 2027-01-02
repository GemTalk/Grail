"
What one scope has done with each name so far, for the ``global x'' and
``nonlocal x'' CPython refuses because x was already used.

CPython's symbol table refuses the declaration when, earlier in the SAME scope,
x was a parameter, was read, was annotated or was bound -- the first of those, in
that order, names the error (Python/symtable.c, Global_kind and Nonlocal_kind) --
and refuses a simple annotation of a name already declared (AnnAssign_kind).  The
first holds in a module and a class body as much as in a function, and the second
in a class body.

Grail asked the question while parsing, of sets the parser kept as it went, and
only in a function.  Those sets took a keyword in a call (``f(x=1)''), an import,
an annotation and the body of a comprehension for uses of x, so legal functions
were refused, and they missed a name read in an f-string or a match pattern, so
illegal ones compiled.  And the error was raised at once, where CPython reports
a syntax error anywhere in the source first.

So the question is asked of the finished tree, walked in the order CPython's
symbol table walks it.  Each node notes what it does to a name
(AbstractNode >> ___noteNamesIn___:).  An instance of this class is one scope;
it answers a new instance for a def or class inside it.  It is asked only for a
source that declares something (ModuleAst class >> ___validateDeclarations___:).

Instance variables:
kind                 - #module, #class or #function
className            - the innermost class around the scope, which private names
                       are mangled with, or nil
parameters           - the names that are parameters
used                 - the names read
annotated            - the names with a simple annotation
bound                - the names assigned, deleted or otherwise bound, but not
                       imported: CPython lets an import come first
globals, nonlocals   - the names declared
comprehensionDepth   - how many comprehensions the walk is inside: each is a
                       scope of its own, except for what a walrus binds
"
Class {
	#name : 'DeclarationCheck',
	#superclass : 'Object',
	#instVars : [
		'kind',
		'className',
		'parameters',
		'used',
		'annotated',
		'bound',
		'globals',
		'nonlocals',
		'comprehensionDepth'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-instance creation' }
DeclarationCheck class >> scope: aKind className: aName [

	^ self basicNew initializeKind: aKind className: aName

]

{ #category : 'Grail-private' }
DeclarationCheck >> ___globalAndNonlocal___ [
	"The names this scope declares both global and nonlocal."

	^ globals select: [:each | nonlocals includes: each]

]

{ #category : 'Grail-private' }
DeclarationCheck >> ___key___: aName [
	"The name aName stands for.  The parser mangles a private name wherever it
	is read, but a def, a class and a parameter keep the spelling written; and it
	renames ``_'', which Smalltalk cannot spell, everywhere, a ``global'' or
	``nonlocal'' included (PythonParser >> underscoreDefName and
	___declaredSpellingOf___:global:)."

	| text |
	text := aName asString.
	((text beginsWith: '___unused') and: [
		(text copyFrom: 10 to: text size) allSatisfy: [:each | each == $_ or: [each isDigit]]])
			ifTrue: [^ #'_'].
	^ (AbstractNode ___mangle___: aName forClass: className) asSymbol

]

{ #category : 'Grail-private' }
DeclarationCheck >> ___refusalOf___: aName declared: aKeyword [
	"Why aName, as a Symbol, cannot be declared now, or nil.  The answer is a
	block of the name as the source spells it."

	(parameters includes: aName) ifTrue: [
		^ [:written | 'name ''' , written , ''' is parameter and ' , aKeyword]].
	(used includes: aName) ifTrue: [
		^ [:written | 'name ''' , written , ''' is used prior to ' , aKeyword , ' declaration']].
	(annotated includes: aName) ifTrue: [
		^ [:written | 'annotated name ''' , written , ''' can''t be ' , aKeyword]].
	(bound includes: aName) ifTrue: [
		^ [:written | 'name ''' , written , ''' is assigned to before ' , aKeyword , ' declaration']].
	^ nil

]

{ #category : 'Grail-noting names' }
DeclarationCheck >> annotate: aTarget in: aStatement [
	"aTarget is a name with a simple annotation, ``x: int''.  A module may
	declare it global first; a function or a class body may not."

	| key keyword |
	key := self ___key___: aTarget id.
	keyword := (globals includes: key)
		ifTrue: ['global']
		ifFalse: [(nonlocals includes: key) ifTrue: ['nonlocal'] ifFalse: [nil]].
	(keyword notNil and: [kind ~~ #module]) ifTrue: [
		^ ModuleAst ___syntaxError___: 'annotated name ''' , aTarget writtenId asString
				, ''' can''t be ' , keyword
			node: aStatement].
	annotated add: key.
	bound add: key

]

{ #category : 'Grail-noting names' }
DeclarationCheck >> bind: aName [
	"aName is assigned, deleted, or bound by a def, a class, a pattern, ...
	Inside a comprehension it is that scope's own."

	comprehensionDepth = 0 ifTrue: [bound add: (self ___key___: aName)]

]

{ #category : 'Grail-noting names' }
DeclarationCheck >> bindByWalrus: aName [
	"A walrus binds in the scope around the comprehensions it is in.  In a
	module CPython records that as a global, which a later ``global'' may
	repeat (Python/symtable.c, symtable_extend_namedexpr_scope)."

	(comprehensionDepth > 0 and: [kind == #module]) ifTrue: [^ self].
	bound add: (self ___key___: aName)

]

{ #category : 'Grail-scopes' }
DeclarationCheck >> classScope: aName [

	^ self class scope: #class className: aName

]

{ #category : 'Grail-noting names' }
DeclarationCheck >> declare: aStatement as: aKeyword in: declared [
	"aStatement is a global or nonlocal statement, and declared the set its
	names belong in.  A declared name is keyed like every other: the parser
	spells a declared ``_'' as the scope's renamed one, so that the
	declaration names the same variable as the body's mentions."

	aStatement names with: aStatement writtenNames do: [:name :written |
		| key |
		key := self ___key___: name.
		(self ___refusalOf___: key declared: aKeyword) ifNotNil: [:message |
			^ ModuleAst ___syntaxError___: (message value: written asString) node: aStatement].
		declared add: key]

]

{ #category : 'Grail-noting names' }
DeclarationCheck >> declareGlobal: aStatement [

	self declare: aStatement as: 'global' in: globals

]

{ #category : 'Grail-noting names' }
DeclarationCheck >> declareNonlocal: aStatement [

	self declare: aStatement as: 'nonlocal' in: nonlocals

]

{ #category : 'Grail-scopes' }
DeclarationCheck >> functionScope [

	^ self class scope: #function className: className

]

{ #category : 'Grail-instance creation' }
DeclarationCheck >> initializeKind: aKind className: aName [

	kind := aKind.
	className := aName.
	parameters := IdentitySet new.
	used := IdentitySet new.
	annotated := IdentitySet new.
	bound := IdentitySet new.
	globals := IdentitySet new.
	nonlocals := IdentitySet new.
	comprehensionDepth := 0

]

{ #category : 'Grail-noting names' }
DeclarationCheck >> parameter: aName [

	parameters add: (self ___key___: aName)

]

{ #category : 'Grail-noting names' }
DeclarationCheck >> use: aName [
	"aName is read.  Inside a comprehension that is the comprehension's use."

	comprehensionDepth = 0 ifTrue: [used add: (self ___key___: aName)]

]

{ #category : 'Grail-walking' }
DeclarationCheck >> visit: aNode [
	"aNode is a node, a collection of them, or something a node holds that is
	neither."

	(aNode isKindOf: AbstractNode) ifTrue: [^ aNode ___noteNamesIn___: self].
	((aNode isKindOf: SequenceableCollection) and: [(aNode isKindOf: CharacterCollection) not])
		ifTrue: [aNode do: [:each | self visit: each]]

]

{ #category : 'Grail-walking' }
DeclarationCheck >> visitComprehension: aNode [
	"Only the first iterable is evaluated in the scope around a comprehension.
	The rest is a scope of its own, which can hold nothing but expressions, so
	it is walked for its walruses alone."

	self visit: aNode generators first iter.
	comprehensionDepth := comprehensionDepth + 1.
	self visitFieldsOf: aNode.
	comprehensionDepth := comprehensionDepth - 1

]

{ #category : 'Grail-walking' }
DeclarationCheck >> visitFieldsOf: aNode [
	"Every node aNode holds, in the order of its instance variables.  ``parent''
	points up and is skipped."

	aNode class allInstVarNames doWithIndex: [:name :index |
		name == #parent ifFalse: [self visit: (aNode instVarAt: index)]]

]
