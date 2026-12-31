Extension { #name : 'WeakRemovals' }

{ #category : 'Grail-Accessors' }
WeakRemovals >> due [
	"Is there anything to drop?"

	^ pending ~~ nil or: [session == nil]

]

{ #category : 'Grail-Weak-Python' }
WeakRemovals >> take [
	"The dead references noted since the last call, as a list; or None when the
	 container was read back from the repository, and any of its references may
	 be dead."

	| noted dead |
	noted := pending.
	pending := nil.
	session == nil ifTrue: [
		session := true.
		^ None].
	dead := list ___new___.
	[noted == nil] whileFalse: [
		dead @env0:add: (noted @env0:at: 1).
		noted := noted @env0:at: 2].
	^ dead

]
