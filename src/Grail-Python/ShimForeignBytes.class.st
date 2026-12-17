"An instance of a C extension's own subtype of bytes -- numpy.bytes_ -- as
Grail holds it: a real ByteArray with the instance's bytes, which also knows
the C object it stands for.

Any other C object is a ShimForeignObject, which answers for itself by asking
C.  That is not enough for a bytes.  Grail's own code takes a Python bytes to be
a ByteArray: it tests with isKindOf:, sends it Smalltalk messages
and hands it to primitives, and a proxy failed all three -- in the last two
with an error no ``except'' can catch.  os.path.join('x', np.str_('a')) ended
the process.  ``class S(bytes)'' is a ByteArray subclass for the same reason.

The proxy (___foreignProxy___) is still what does the C type's part: its
attributes, its operators, its type.  Built by CPythonShim>>
foreignProxyForPointer:typeName:ops:value:, one per C object, and passed back
to C as that object (CPythonShim>>wrap:).

Only that one stands for the C object.  A copy is a plain bytes (shallowCopy),
and what the kernel builds in this class all the same -- copyFrom:to:, ``,'' --
answers as the plain bytes it is (___foreignSelf___).

Not instancesNonPersistent, as ShimForeignObject is: an instance that stands
for a C object refers to a proxy, which a commit refuses, and a copy is only
bytes."
Class {
	#name : 'ShimForeignBytes',
	#superclass : 'ByteArray'
}

{ #category : 'Grail-Private' }
ShimForeignBytes >> ___compareHashBits: anInteger [
	"What the C type does for == and hash -- see ShimForeignObject."

	self ___foreignProxy___ ifNotNil: [:p | p ___compareHashBits: anInteger]

]

{ #category : 'Grail-Private' }
ShimForeignBytes >> ___foreignProxy___ [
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
ShimForeignBytes >> ___foreignProxy___: aShimForeignObject [

	self dynamicInstVarAt: #'___grailForeignProxy___' put: aShimForeignObject

]

{ #category : 'Grail-Private' }
ShimForeignBytes >> ___foreignSelf___ [
	"Who answers for this object in Python: its C object's proxy, or the plain
	bytes with the same bytes when it stands for none."

	^ self ___foreignProxy___ ifNil: [ByteArray withAll: self]

]

{ #category : 'Grail-Private' }
ShimForeignBytes >> copy [
	"A plain bytes -- see shallowCopy, which the kernel's own copy of a ByteArray, a
	primitive, does not send."

	^ self shallowCopy

]

{ #category : 'Grail-Private' }
ShimForeignBytes >> deepCopy [

	^ self shallowCopy

]

{ #category : 'Grail-Private' }
ShimForeignBytes >> shallowCopy [
	"A plain bytes: the C object is not copied, and a copy is made to be
	changed.  The kernel's would keep the proxy, a dynamic instVar, and so
	could not be committed."

	^ ByteArray withAll: self

]
