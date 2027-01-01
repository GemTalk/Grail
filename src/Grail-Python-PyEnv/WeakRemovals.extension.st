Extension { #name : 'WeakRemovals' }

{ #category : 'Grail-Copying' }
WeakRemovals >> __deepcopy__: memo [
	"copy.deepcopy(aWeakSet) copies the set's whole state.  The copy has a
	table of its own, so what is noted for the original is not for it; this
	one has nothing noted and, like one read back from a commit, has its
	container look through its entries once."

	^ self @env0:class @env0:new

]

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
