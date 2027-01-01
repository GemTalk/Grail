"What a traceback frame's f_locals is made of, until somebody reads it.

Most exceptions are caught and forgotten, and making a dict of every frame's
variables was a third of what raising and catching one cost (#1399).  The
variables have to be READ while the frame is on the stack, but naming them can
wait: which names are Python's, which are the calling convention's and what the
receiver is called are facts about the methods, not about the moment.

So this keeps what PyFrame class >> ___liveFrameContentsByLevel___: and the
raise-time snapshot read, and ___locals___ makes the dict, once.

snapshot, receiverName, receiver: the innermost frame's contents at the raise,
with its receiver under the name its def gave it.  nil when there was none.

contents: the contents of the frames merged into this one, innermost first,
read at the catch.  isLater says that they are a later reading of the same frame
as the snapshot, so their values win.  Otherwise they are used only when the
snapshot shows no variables.

bindings: what an ``except X as name'' clause did to the variables since, in
order, as { name. value } to bind and { name } to unbind.

locals: the dict, once made.  nil means that there is nothing to report."
Class {
	#name : 'PyPendingLocals',
	#superclass : 'Object',
	#instVars : [
		'snapshot',
		'receiverName',
		'receiver',
		'contents',
		'isLater',
		'bindings',
		'made',
		'locals'
	],
	#category : 'Grail-Tracebacks'
}

{ #category : 'Instance Creation' }
PyPendingLocals class >> contents: aContentsList [
	"The variables of the frames whose contents these are, innermost first."

	^ self new ___contents___: aContentsList isLater: false

]

{ #category : 'Instance Creation' }
PyPendingLocals class >> snapshot: aFrameContents receiver: anObject named: aName [
	"The variables of one frame, and its receiver when aName is not nil."

	^ self new ___snapshot___: aFrameContents receiver: anObject named: aName

]

{ #category : 'Grail-Tracebacks' }
PyPendingLocals >> ___bind___: aName to: anObject [
	"The handler bound aName."

	made == true ifTrue: [
		locals isNil ifTrue: [locals := PyFrame ___pyDictFrom___: Dictionary new].
		locals at: aName put: anObject.
		^ self].
	bindings isNil ifTrue: [bindings := OrderedCollection new].
	bindings add: { aName . anObject }

]

{ #category : 'Grail-Tracebacks' }
PyPendingLocals >> ___contents___: aContentsList isLater: aBoolean [
	"Add what the catch read.  See the class comment for isLater."

	made == true ifTrue: [^ self ___mergeContents___: aContentsList isLater: aBoolean].
	contents := aContentsList.
	isLater := aBoolean

]

{ #category : 'Grail-Tracebacks' }
PyPendingLocals >> ___locals___ [
	"The variables as a Python dict, or nil when there is nothing to report."

	| values |
	made == true ifTrue: [^ locals].
	made := true.
	snapshot isNil ifFalse: [
		values := PyFrame ___frameTempsWithoutTransports___: snapshot.
		values isNil ifFalse: [
			locals := PyFrame ___pyDictFrom___: values.
			(receiverName notNil and: [receiver notNil
				and: [(locals includesKey: receiverName asString) not]])
					ifTrue: [locals at: receiverName asString put: receiver]]].
	contents isNil ifFalse: [self ___mergeContents___: contents isLater: isLater].
	bindings isNil ifFalse: [
		locals isNil ifTrue: [locals := PyFrame ___pyDictFrom___: Dictionary new].
		bindings do: [:each |
			each size == 2
				ifTrue: [locals at: (each at: 1) put: (each at: 2)]
				ifFalse: [locals removeKey: (each at: 1) ifAbsent: [nil]]]].
	snapshot := receiverName := receiver := contents := bindings := nil.
	^ locals

]

{ #category : 'Grail-Tracebacks' }
PyPendingLocals >> ___mergeContents___: aContentsList isLater: aBoolean [
	"Add the variables of the frames whose contents these are to locals."

	| values |
	(aBoolean or: [locals isNil or: [locals isEmpty]]) ifFalse: [^ self].
	values := PyFrame ___pyLocalsFromFrameContentsList___: aContentsList.
	values isNil ifTrue: [^ self].
	(aBoolean and: [locals notNil])
		ifTrue: [values keysAndValuesDo: [:name :value | locals at: name put: value]]
		ifFalse: [locals := values]

]

{ #category : 'Grail-Tracebacks' }
PyPendingLocals >> ___snapshot___: aFrameContents receiver: anObject named: aName [
	"See the class comment."

	snapshot := aFrameContents.
	receiver := anObject.
	receiverName := aName

]

{ #category : 'Grail-Tracebacks' }
PyPendingLocals >> ___unbind___: aName [
	"The handler ended, which unbinds aName.  What it was bound to goes too, so
	that this does not keep it."

	made == true ifTrue: [
		locals isNil ifFalse: [locals removeKey: aName ifAbsent: [nil]].
		^ self].
	bindings := bindings isNil
		ifTrue: [OrderedCollection new]
		ifFalse: [bindings reject: [:each | (each at: 1) = aName]].
	bindings add: { aName }

]
