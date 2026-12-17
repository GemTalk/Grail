"An instance of a C extension's own subtype of str -- numpy.str_ -- as
Grail holds it: a real string with the instance's characters, which also knows
the C object it stands for.

Any other C object is a ShimForeignObject, which answers for itself by asking
C.  That is not enough for a str.  Grail's own code takes a Python str to be
a CharacterCollection: it tests with isKindOf:, sends it Smalltalk messages
and hands it to primitives, and a proxy failed all three -- in the last two
with an error no ``except'' can catch.  os.path.join('x', np.str_('a')) ended
the process.  ``class S(str)'' is a Unicode32 subclass for the same reason.

The proxy (___foreignProxy___) is still what does the C type's part: its
attributes, its operators, its type.  Built by CPythonShim>>
foreignProxyForPointer:typeName:ops:value:, one per C object, and passed back
to C as that object (CPythonShim>>wrap:).

Only that one stands for the C object.  A copy is a plain str (shallowCopy),
and what the kernel builds in this class all the same -- copyFrom:to:, ``,'' --
answers as the plain str it is (___foreignSelf___).

Not instancesNonPersistent, as ShimForeignObject is: an instance that stands
for a C object refers to a proxy, which a commit refuses, and a copy is only
text."
Class {
	#name : 'ShimForeignStr',
	#superclass : 'Unicode32'
}

{ #category : 'Grail-Private' }
ShimForeignStr >> ___compareHashBits: anInteger [
	"What the C type does for == and hash -- see ShimForeignObject."

	self ___foreignProxy___ ifNotNil: [:p | p ___compareHashBits: anInteger]

]

{ #category : 'Grail-Private' }
ShimForeignStr >> ___foreignProxy___ [
	"The ShimForeignObject for the C object this stands for; nil for a copy.
	See object >> ___foreignProxy___.

	Asked of the proxy too, which knows the one object standing for it: a
	dynamic instVar is copied with its object, and a copy that then changed,
	as copyReplaceAll:with: changes one, went on answering from the C object."

	| p |
	p := self dynamicInstVarAt: #'___grailForeignProxy___'.
	^ (p ~~ nil and: [p ___standIn___ == self]) ifTrue: [p] ifFalse: [nil]

]

{ #category : 'Grail-Private' }
ShimForeignStr >> ___foreignProxy___: aShimForeignObject [

	self dynamicInstVarAt: #'___grailForeignProxy___' put: aShimForeignObject

]

{ #category : 'Grail-Private' }
ShimForeignStr >> ___foreignSelf___ [
	"Who answers for this object in Python: its C object's proxy, or the plain
	str with the same characters when it stands for none."

	^ self ___foreignProxy___ ifNil: [self @env1:___asExactStr___]

]

{ #category : 'Grail-Private' }
ShimForeignStr >> copy [
	"A plain str -- see shallowCopy, which the kernel's own copy of a string, a
	primitive, does not send."

	^ self shallowCopy

]

{ #category : 'Grail-Private' }
ShimForeignStr >> deepCopy [

	^ self shallowCopy

]

{ #category : 'Grail-Private' }
ShimForeignStr >> shallowCopy [
	"A plain str: the C object is not copied, and a copy is made to be
	changed.  The kernel's would keep the proxy, a dynamic instVar, and so
	could not be committed."

	^ self @env1:___asExactStr___

]
