Extension { #name : 'Behavior' }

{ #category : 'Grail-Known Calls' }
Behavior >> doesNotUnderstand: aSelector args: anArray envId: envId [
	"``Cls.m(x, 1)'' compiles to the send ``Cls m: x _: 1'' unless Cls is a class
	of the same module, and no class understands it: m is its instances' method.
	So every such call comes here.

	When the last full read of the class's attribute m is remembered (PyKnownCall
	class >> noteRead:of:name:in:), call what it answered.  Anything else, a
	dunder and the first call among them, goes the long way, which reads the
	attribute and so has it remembered.

	The selector's name is ___directCallRecover___:args:'s note of it, in
	session-state slot 26."

	| known entry |
	(envId = 1
		and: [(known := System __sessionStateAt: 29) ~~ nil
		and: [(known := (known at: 1) at: self class otherwise: nil) ~~ nil
		and: [(entry := System __sessionStateAt: 26) ~~ nil
		and: [(entry := entry at: aSelector otherwise: nil) ~~ nil
		and: [entry ~~ #'___noRecover___'
		and: [(entry at: 2) not
		and: [(known := known at: (entry at: 1) otherwise: nil) class == UnboundMethod]]]]]]])
			ifFalse: [^ super doesNotUnderstand: aSelector args: anArray envId: envId].
	^ (entry at: 3)
		ifTrue: [known @env1:value: (anArray at: 1) value: (anArray at: 2)]
		ifFalse: [known @env1:value: anArray value: nil]

]
