Extension { #name : 'PropertyDescriptor' }

{ #category : 'Grail-Instance Creation' }
PropertyDescriptor class >> ___clsFirstTypeFor___: cls [
	"See Object class >> ___clsFirstTypeFor___:."

	^ PropertyDescriptor

]

{ #category : 'Grail-Instance Creation' }
PropertyDescriptor class >> ___newOf___: cls args: args kw: kwargs [
	"property reads its arguments in __init__ (#3323)."

	^ cls __new__

]

{ #category : 'Grail-Attribute Protocol' }
PropertyDescriptor >> ___pyAttrStore___: aName put: aValue [
	"CPython's property has no __dict__: its only writable attributes are
	``__doc__'' and ``__name__'', and any other store is ``'property' object
	has no attribute 'x' and no __dict__ for setting new attributes''.
	typing.override depends on exactly that refusal -- ``@override @property''
	tries ``prop.__override__ = True'' and swallows the AttributeError, so the
	mark lands nowhere (test_typing OverrideDecoratorTests.test_property).

	Only the builtin itself: a Python subclass of property has a __dict__, as
	it does upstream -- but fget, fset and fdel are read-only in both
	(Object >> ___refuseReadonlyAttribute___:).  Grail's internal ``___'' names pass, as they do on the
	other attribute-less objects (see NoneType >> ___pyAttrStore___:put:)."

	| s |
	self @env0:___refuseReadonlyAttribute___: aName.
	self @env0:class == PropertyDescriptor
		ifFalse: [^ super ___pyAttrStore___: aName put: aValue].
	s := aName @env0:asString.
	((s @env0:= '__doc__') @env0:or: [(s @env0:= '__name__')
		@env0:or: [s @env0:size @env0:>= 3
			@env0:and: [(s @env0:copyFrom: 1 to: 3) @env0:= '___']]])
		ifTrue: [^ super ___pyAttrStore___: aName put: aValue].
	^ AttributeError @env0:___signalNoDict___: aName on: self

]

{ #category : 'Grail-Attribute Access' }
PropertyDescriptor >> ___pyHiddenStateNames___ [
	"A property's __name__ is a field of the C object in CPython, not an entry
	of a subclass instance's __dict__.  Its __doc__ IS an entry there
	(property_init_impl stores it with PyObject_SetAttr)."

	^ #( #'__name__' )

]

{ #category : 'Grail-Introspection' }
PropertyDescriptor >> __dict__ [
	<grailSubclassInstanceDict>
	"``p.__dict__'' for an instance of a Python SUBCLASS of property: the live
	view of its attributes, as other built-ins' subclasses give.  Stores on one
	worked and nothing listed them (#3892).  A property itself has no __dict__."

	self @env0:class == PropertyDescriptor ifTrue: [
		^ AttributeError ___signal___: '''property'' object has no attribute ''__dict__'''].
	^ self ___grailInstanceDictView___

]
