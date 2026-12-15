"
Reads a parsed Python module into a Rowan source module (RwSourceModule, made through Rowan sourceUnits, since this user's symbol list does not include Rowan's tools): its top-level statements in file order, each a segment holding its text, with a class's methods as segments nested in it.

The parser keeps no comments or blank lines, so a segment runs from just after the statement before it to the end of its own: the comments, blank lines and decorators above a def are part of the def. The last segment runs to the end of the file. Written back in order, the segments are the module's source exactly -- the source the parser read, whose line endings it has already made line feeds.

A def is a function, or a method inside a class; a class is a class; anything else is a statement. A statement that assigns one name (RATE = 3, RATE: int = 3) is named by it, when nothing else at the top of the module has that name, so a store to that global in the database is an edit of that statement (importlib class >> ___noteEditOf___:global:value:removed:); any other statement is named by its position among unnamed statements (statement 1, statement 2). A statement the parser wrapped to bind a reserved name is read as the statement it wraps.
"
Class {
	#name : 'GrailSourceModuleReader',
	#superclass : 'Object',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Source Registry' }
GrailSourceModuleReader class >> ___assignedNameOf___: statement [
	"The one name statement assigns -- RATE for ``RATE = 3'' and ``RATE: int = 3'' -- or nil: several targets, a target that is not a plain name, a bare annotation, or no assignment at all"

	| target |
	(statement isKindOf: AssignAst)
		ifTrue: [
			(statement targets isNil or: [ statement targets size ~= 1 ])
				ifTrue: [ ^ nil ].
			target := statement targets first ].
	(statement isKindOf: AnnAssignAst)
		ifTrue: [
			statement value isNil
				ifTrue: [ ^ nil ].
			target := statement target ].
	^ (target isKindOf: NameAst)
		ifTrue: [ target id asString ]
		ifFalse: [ nil ]
]

{ #category : 'Grail-Source Registry' }
GrailSourceModuleReader class >> ___classSegment___: classAst from: start to: stop in: source lineStarts: lineStarts [
	"A class: its own text (header, docstring, attributes) with its methods nested in it. A method runs from just after the body statement before it -- for the first, from the start of its first decorator's line, or its def's -- to its end."

	| parts cursor previousEnd |
	parts := OrderedCollection new.
	cursor := start.
	previousEnd := nil.
	(self ___statementsOf___: classAst body)
		do: [ :statement |
			| inner methodStart |
			inner := self ___unwrapped___: statement.
			((inner isKindOf: FunctionDefAst) and: [ statement endPosition notNil ])
				ifTrue: [
					methodStart := previousEnd
						ifNil: [ lineStarts at: (inner ___decoratedFirstLine___ ifNil: [ statement beginLine ]) ]
						ifNotNil: [ previousEnd + 1 ].
					methodStart > cursor
						ifTrue: [ parts add: (source copyFrom: cursor to: methodStart - 1) ].
					parts
						add:
							(Rowan sourceUnits
								segmentKind: #'method'
								name: inner name asString
								parts: {(source copyFrom: methodStart to: statement endPosition)}).
					cursor := statement endPosition + 1 ].
			statement endPosition ifNotNil: [ :end | previousEnd := end ] ].
	cursor <= stop
		ifTrue: [ parts add: (source copyFrom: cursor to: stop) ].
	^ Rowan sourceUnits segmentKind: #'class' name: classAst name asString parts: parts
]

{ #category : 'Grail-Source Registry' }
GrailSourceModuleReader class >> ___lineStartsOf___: source [
	"The position each line begins at: (lineStarts at: n) is line n's first character"

	| starts |
	starts := OrderedCollection with: 1.
	1 to: source size do: [ :i |
		(source at: i) == Character lf
			ifTrue: [ starts add: i + 1 ] ].
	^ starts
]

{ #category : 'Grail-Source Registry' }
GrailSourceModuleReader class >> ___segmentFor___: statement from: start to: stop in: source lineStarts: lineStarts uniqueNames: uniqueNames [
	| inner assigned |
	inner := self ___unwrapped___: statement.
	(inner isKindOf: ClassDefAst)
		ifTrue: [ ^ self ___classSegment___: inner from: start to: stop in: source lineStarts: lineStarts ].
	(inner isKindOf: FunctionDefAst)
		ifTrue: [
			^ Rowan sourceUnits
				segmentKind: #'function'
				name: inner name asString
				parts: {(source copyFrom: start to: stop)} ].
	assigned := self ___assignedNameOf___: inner.
	(assigned notNil and: [ uniqueNames includes: assigned ])
		ifFalse: [ assigned := nil ].
	^ Rowan sourceUnits segmentKind: #'statement' name: assigned parts: {(source copyFrom: start to: stop)}
]

{ #category : 'Grail-Source Registry' }
GrailSourceModuleReader class >> ___statementsOf___: aBlockAst [
	^ aBlockAst isNil
		ifTrue: [ #() ]
		ifFalse: [ aBlockAst body ifNil: [ #() ] ]
]

{ #category : 'Grail-Source Registry' }
GrailSourceModuleReader class >> ___uniqueTopLevelNamesOf___: statements [
	"The names exactly one of statements defines -- by def, class, or assigning that name alone. A name defined twice (a fallback in try/except, a reassignment) names neither statement, so no two segments share a name."

	| counts |
	counts := Dictionary new.
	statements
		do: [ :statement |
			| inner name |
			inner := self ___unwrapped___: statement.
			name := ((inner isKindOf: FunctionDefAst) or: [ inner isKindOf: ClassDefAst ])
				ifTrue: [ inner name asString ]
				ifFalse: [ self ___assignedNameOf___: inner ].
			name notNil
				ifTrue: [ counts at: name put: (counts at: name ifAbsent: [ 0 ]) + 1 ] ].
	^ (counts keys select: [ :name | (counts at: name) = 1 ]) asSet
]

{ #category : 'Grail-Source Registry' }
GrailSourceModuleReader class >> ___unwrapped___: statement [
	"The statement itself, or the one the parser wrapped to bind a reserved name (ModuleAst class >> ___reservedBindingWrapperFor___:)"

	^ ((statement isKindOf: IfAst) and: [ statement wrapsReservedBinding ])
		ifTrue: [ statement body body first ]
		ifFalse: [ statement ]
]

{ #category : 'Grail-Source Registry' }
GrailSourceModuleReader class >> definitionTextIn: aModuleAst named: aName line: aLine [
	"The text of the top-level def in aModuleAst named aName whose first line -- its first decorator's, or the def's own -- is aLine, as a function's code object records them (co_name, co_firstlineno); nil when there is none. From the start of that line to the end of the def, as a module's segment for it would hold, less the comments above it."

	| source lineStarts |
	source := aModuleAst source.
	lineStarts := self ___lineStartsOf___: source.
	(self ___statementsOf___: aModuleAst body)
		do: [ :statement |
			| inner first |
			inner := self ___unwrapped___: statement.
			((inner isKindOf: FunctionDefAst)
				and: [ statement endPosition notNil and: [ inner name asString = aName asString ] ])
				ifTrue: [
					first := inner ___decoratedFirstLine___ ifNil: [ statement beginLine ].
					(first = aLine or: [ statement beginLine = aLine ])
						ifTrue: [ ^ source copyFrom: (lineStarts at: first) to: statement endPosition ] ] ].
	^ nil
]

{ #category : 'Grail-Source Registry' }
GrailSourceModuleReader class >> moduleFrom: aModuleAst name: moduleName path: pathString fingerprint: aString [
	| source statements lineStarts segments previousEnd located uniqueNames |
	source := aModuleAst source.
	statements := self ___statementsOf___: aModuleAst body.
	"a statement the parser made up has no span; its text, if any, belongs to the next"
	located := statements select: [ :statement | statement endPosition notNil ].
	lineStarts := self ___lineStartsOf___: source.
	uniqueNames := self ___uniqueTopLevelNamesOf___: located.
	segments := OrderedCollection new.
	previousEnd := 0.
	located
		doWithIndex: [ :statement :index |
			| stop |
			stop := index = located size
				ifTrue: [ source size ]
				ifFalse: [ statement endPosition ].
			segments
				add:
					(self
						___segmentFor___: statement
						from: previousEnd + 1
						to: stop
						in: source
						lineStarts: lineStarts
						uniqueNames: uniqueNames).
			previousEnd := stop ].
	(located isEmpty and: [ source notEmpty ])
		ifTrue: [ segments add: (Rowan sourceUnits segmentKind: #'statement' name: nil parts: {source}) ].
	^ (Rowan sourceUnits moduleNamed: moduleName asString segments: segments)
		formatName: 'python';
		path: pathString asString;
		fingerprint: aString asString;
		yourself
]
