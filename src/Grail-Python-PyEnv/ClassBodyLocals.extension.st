Extension { #name : 'ClassBodyLocals' }

{ #category : 'Grail-Private' }
ClassBodyLocals >> ___dictSetdefault___: key _: default [
	"``vars().setdefault(name, x)'' -- an insertion, so it binds the class
	attribute like any other.  An already-present key is answered untouched, so
	no store happens and the class is not disturbed.  Either way the answer is
	what the mapping holds afterwards, as dict's is: __setitem__ answers None."

	self ___grailClass___ @env0:isNil ifTrue: [^ super ___dictSetdefault___: key _: default].
	(self @env0:includesKey: key) ifFalse: [self __setitem__: key _: default].
	^ self @env0:at: key

]

{ #category : 'Grail-Class Namespace' }
ClassBodyLocals >> ___grailBindClass___: aClass [
	"Connect the writes, once the entries are seeded.  Until this runs every
	store is the inherited dict one, which is what lets the seeding reuse
	__setitem__ without binding a class attribute per seeded name.

	A dynamic instVar rather than a real slot: the receiver is rooted in a
	kernel collection, and PyDict's subclasses default their extra state this
	way (see EnumDict, whose every slot is lazy for the same reason)."

	self @env0:dynamicInstVarAt: #'_grail_class' put: aClass.
	^ self

]

{ #category : 'Grail-Class Namespace' }
ClassBodyLocals >> ___grailClass___ [
	"The class under construction, or nil while the instance is being seeded."

	^ self @env0:dynamicInstVarAt: #'_grail_class'

]

{ #category : 'Grail-Python Protocol' }
ClassBodyLocals >> ___pyUpdate___: other [
	"dict's own update routes (__ior__:, the varargs _update:kw:, dict.update
	called on the namespace) come here rather than to update: --
	KeyValueDictionary >> ___pyUpdate___: says why -- so send them on to the
	override that binds a class attribute per entry."

	^ self update: other

]

{ #category : 'Grail-Python Protocol' }
ClassBodyLocals >> __delitem__: key [
	"``del locals()['x']'' -- unbind the class attribute too.

	Raises out of the class delete when the name is not bound there, which is
	the NameError CPython's class-body delete raises; the mapping is left
	untouched in that case, since the inherited store below never runs."

	| cls |
	cls := self ___grailClass___.
	cls @env0:isNil ifFalse: [
		cls ___classBodyDefinitionalDelete___: key @env0:asString].
	^ super __delitem__: key

]

{ #category : 'Grail-Python Protocol' }
ClassBodyLocals >> __setitem__: key _: value [
	"``locals()['x'] = 43'' in a class body -- bind the class attribute, then
	record what was actually stored.

	The class store is FIRST so that a namespace entitled to refuse the write
	(enum.EnumDict on a reused member name) raises before this mapping records
	it, and so that a namespace that TRANSFORMS the value -- EnumDict resolving
	an auto() -- is what the mapping goes on to report.  That is the same
	read-back rule ___grailNsStore___ applies to an ordinary class-body
	assignment; a locals() write is not a second kind of write."

	| cls |
	cls := self ___grailClass___.
	cls @env0:isNil ifTrue: [^ super __setitem__: key _: value].
	^ super __setitem__: key
		_: (cls ___classBodyDefinitionalStore___: key @env0:asString put: value)

]

{ #category : 'Grail-Python Protocol' }
ClassBodyLocals >> _update: positional kw: kwargs [
	"``vars().update(mapping, **kwargs)'' -- the varargs form.  Same reason as
	update:, and the keyword half needs its own routing because dict's stores
	the kwargs with at:put: directly rather than delegating.

	The positional is merged FIRST, then the keywords, which is the order that
	makes ``update({'FOO_CAT': 'aloof'}, **{'FOO_CAT': 'small'})'' raise
	EnumDict's ``'FOO_CAT' already defined as 'aloof''' rather than quietly
	taking the last value."

	| cls |
	cls := self ___grailClass___.
	cls @env0:isNil ifTrue: [^ super _update: positional kw: kwargs].
	positional @env0:isEmpty ifFalse: [self update: (positional @env0:at: 1)].
	(kwargs @env0:isNil not and: [kwargs @env0:isEmpty not]) ifTrue: [
		kwargs @env0:keysAndValuesDo: [:key :value |
			(key @env0:isKindOf: CharacterCollection) ifFalse: [
				TypeError ___signal___: 'keywords must be strings'].
			self __setitem__: key @env0:asString _: value]].
	^ None

]

{ #category : 'Grail-Python Protocol' }
ClassBodyLocals >> clear [
	"``vars().clear()'' -- unbind every name the mapping holds, then empty it."

	| keys |
	self ___grailClass___ @env0:isNil ifTrue: [^ super clear].
	keys := OrderedCollection @env0:new.
	self @env0:keysDo: [:k | keys @env0:add: k].
	keys @env0:do: [:k | self __delitem__: k].
	^ None

]

{ #category : 'Grail-Python Protocol' }
ClassBodyLocals >> pop: key [
	"One-argument pop -- KeyError when absent, exactly as dict's does."

	| absent value |
	absent := self ___absentMarker___.
	value := self pop: key _: absent.
	value == absent ifTrue: [
		key ___requireHashableAsDictKey___.
		KeyError ___signal___: key].
	^ value

]

{ #category : 'Grail-Python Protocol' }
ClassBodyLocals >> pop: key _: default [
	"``vars().pop(name)'' -- a removal, so it unbinds the class attribute.
	Routed through __delitem__ for that; the value is read before the delete
	because the delete is what makes it unreadable."

	| absent value |
	self ___grailClass___ @env0:isNil ifTrue: [^ super pop: key _: default].
	absent := self ___absentMarker___.
	value := self get: key _: absent.
	value == absent ifTrue: [^ default].
	self __delitem__: key.
	^ value

]

{ #category : 'Grail-Python Protocol' }
ClassBodyLocals >> popitem [
	"``vars().popitem()'' -- a removal, so it unbinds the class attribute too."

	| pair |
	self ___grailClass___ @env0:isNil ifTrue: [^ super popitem].
	pair := super popitem.
	"super already removed the mapping entry; unbind the class side to match."
	self ___grailClass___
		___classBodyDefinitionalDelete___: (pair @env0:at: 1) @env0:asString.
	^ pair

]

{ #category : 'Grail-Python Protocol' }
ClassBodyLocals >> setdefault: key _: default [

	^ self ___dictSetdefault___: key _: default

]

{ #category : 'Grail-Python Protocol' }
ClassBodyLocals >> update: other [
	"``vars().update({...})'' in a class body -- bind a class attribute per
	entry, not just a mapping entry.

	dict's own mutators store with ``at:put:'' rather than through
	__setitem__, which is right for a dict (CPython's dict.update does not call
	a subclass's __setitem__ either) but wrong HERE: CPython's class-body
	vars()/locals() IS the namespace, so mutating it by any route reaches the
	class.  Grail's is a connected snapshot, so the connection has to be made
	per mutator.  Subscript assignment already went through __setitem__ and
	worked; ``.update()'' silently dropped every entry (test_enum's
	test_dynamic_members_with_static_methods, which defines its members that
	way).

	The argument shapes -- mapping, keys+__getitem__ protocol, iterable of
	pairs -- and their error messages are dict's, reused by merging into a
	scratch dict first and replaying THAT through __setitem__.  Replaying
	preserves insertion order, which the enum case needs: a later duplicate has
	to reach EnumDict to be refused."

	| scratch |
	self ___grailClass___ @env0:isNil ifTrue: [^ super ___pyUpdate___: other].
	scratch := dict ___new___.
	scratch update: other.
	scratch @env0:keysAndValuesDo: [:k :v | self __setitem__: k _: v].
	^ None

]
