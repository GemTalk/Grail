Extension { #name : 'PyKnownCall' }

{ #category : 'Grail-Known Calls' }
PyKnownCall >> value: positional value: kwargs [
	"The call itself, which BoundMethod >> value:value: would make of the same
	method."

	| i sel |
	(kwargs == nil or: [kwargs @env0:isEmpty])
		ifTrue: [
			i := positional @env0:size @env0:+ 1.
			i @env0:> 4 ifTrue: [i := (plan @env0:at: 12) ifTrue: [5] ifFalse: [nil]]]
		ifFalse: [i := 5].
	sel := i == nil ifTrue: [nil] ifFalse: [plan @env0:at: i].
	(sel ~~ nil
		and: [(System @env0:__sessionStateAt: 29) == table
		and: [(receiver @env0:class @env0:whichClassIncludesSelector: sel environmentId: 1)
			== (plan @env0:at: i @env0:+ 5)
		and: [positional @env0:class == Array]]]) ifTrue: [
			^ sel == (plan @env0:at: 5)
				ifTrue: [receiver @env0:perform: sel env: 1 withArguments: { positional. kwargs }]
				ifFalse: [receiver @env0:perform: sel env: 1 withArguments: positional]].
	^ self @env0:boundMethod value: positional value: kwargs

]
