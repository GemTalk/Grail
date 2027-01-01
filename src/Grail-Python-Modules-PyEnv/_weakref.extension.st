Extension { #name : '_weakref' }

{ #category : 'Grail-Built-in Functions' }
_weakref >> _collect [
	"Grail extension: force GC + drain the ephemeron finalization queue. Used
	 by weakref tests to make ephemeron firing synchronous."

	WeakReference @env1:_collect.
	^None

]

{ #category : 'Grail-Built-in Functions' }
_weakref >> _holding_callbacks: aCallable _: arguments [
	"Grail: aCallable(*arguments), with no weak reference's callback running
	 until it returns: for a table that a callback changes too, since an object
	 can die at any message send."

	^ ClassRecordEphemeron @env0:_holdingCallbacksDo: [
		aCallable ___pyCallValue___: (arguments @env0:asArray) kw: nil]

]

{ #category : 'Grail-Built-in Functions' }
_weakref >> _proxy_ref: anObject _: aCallback _: aProxy [
	"Grail: the reference a new weakref.proxy keeps."

	^ WeakReference ___proxyReferenceTo___: anObject callback: aCallback in: aProxy

]

{ #category : 'Grail-Built-in Functions' }
_weakref >> _removals: aContainer [
	"Grail: the callback of a weak container's references (WeakRemovals)."

	^ WeakRemovals @env0:on: aContainer

]

{ #category : 'Grail-Built-in Functions' }
_weakref >> _remove_dead_weakref: aDict _: aKey [
	"CPython's ``_remove_dead_weakref(dct, key)'': delete the entry if its
	 value is a weak reference whose object has died."

	| ref |
	ref := aDict get: aKey.
	((ref @env0:isKindOf: WeakReference) and: [(ref @env0:value) == nil])
		ifTrue: [aDict __delitem__: aKey].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
_weakref >> _shared_proxy: anObject [
	"Grail: the live weakref.proxy to anObject without a callback, or None."

	| ref |
	anObject @env0:isSpecial ifTrue: [^ None].
	ref := SharedWeakReferences @env0:proxies @env0:referenceTo: anObject ifNone: [nil].
	^ ref == nil ifTrue: [None] ifFalse: [ref @env0:_ephemeron @env0:_reference]

]

{ #category : 'Grail-Built-in Functions' }
_weakref >> getweakrefcount: anObject [
	"The number of weak references and proxies to anObject."

	^ (WeakReference ___referencesTo___: anObject) @env0:size

]

{ #category : 'Grail-Built-in Functions' }
_weakref >> getweakrefs: anObject [
	"The weak references and proxies to anObject, as a list."

	| refs |
	refs := list ___new___.
	(WeakReference ___referencesTo___: anObject) @env0:do: [:each | refs @env0:add: each].
	^ refs

]

{ #category : 'Grail-Initialization' }
_weakref >> initialize [
	"No-op; `module>>instance` calls initialize on the singleton."

]

{ #category : 'Grail-Built-in Functions' }
_weakref >> ref_class [
	"Return the underlying WeakReference Smalltalk class. Used by Python
	 isinstance checks against `weakref.ref`."

	^WeakReference

]

{ #category : 'Grail-Built-in Functions' }
_weakref >> ref: anObject [
	"weakref.ref(obj) — the shared weak reference (WeakReference class >>
	 sharedOn:). Python fast-path attribute call `_weakref.ref(x)` dispatches
	 here."

	^ WeakReference @env1:__new__: anObject

]

{ #category : 'Grail-Built-in Functions' }
_weakref >> ref: anObject _: aCallback [
	"weakref.ref(obj, callback)."

	^ WeakReference @env1:__new__: anObject _: aCallback

]

{ #category : 'Grail-Accessors' }
_weakref >> ReferenceType [

	^ WeakReference

]
