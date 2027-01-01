Extension { #name : 'PySessionDict' }

{ #category : 'Grail-Introspection' }
PySessionDict class >> __module__ [
	^ '_grail_session'

]

{ #category : 'Grail-Introspection' }
PySessionDict class >> __name__ [
	^ 'SessionDict'

]

{ #category : 'Grail-Instantiation' }
PySessionDict class >> __new__: aName [
	^ self @env0:named: aName

]

{ #category : 'Grail-Introspection' }
PySessionDict class >> __qualname__ [
	^ 'SessionDict'

]

{ #category : 'Grail-Dict' }
PySessionDict >> __contains__: key [
	^ (self @env0:_dict) __contains__: key

]

{ #category : 'Grail-Dict' }
PySessionDict >> __delitem__: key [
	^ (self @env0:_dict) __delitem__: key

]

{ #category : 'Grail-Dict' }
PySessionDict >> __getitem__: key [
	^ (self @env0:_dict) __getitem__: key

]

{ #category : 'Grail-Dict' }
PySessionDict >> __iter__ [
	^ (self @env0:_dict) __iter__

]

{ #category : 'Grail-Dict' }
PySessionDict >> __len__ [
	^ (self @env0:_dict) __len__

]

{ #category : 'Grail-Dict' }
PySessionDict >> __setitem__: key _: value [
	^ (self @env0:_dict) __setitem__: key _: value

]

{ #category : 'Grail-Dict' }
PySessionDict >> clear [
	^ (self @env0:_dict) clear

]

{ #category : 'Grail-Dict' }
PySessionDict >> get: key [
	^ (self @env0:_dict) get: key

]

{ #category : 'Grail-Dict' }
PySessionDict >> get: key _: default [
	^ (self @env0:_dict) get: key _: default

]

{ #category : 'Grail-Dict' }
PySessionDict >> items [
	^ (self @env0:_dict) items

]

{ #category : 'Grail-Dict' }
PySessionDict >> keys [
	^ (self @env0:_dict) keys

]

{ #category : 'Grail-Dict' }
PySessionDict >> pop: key [
	"None for a key that is absent, where a dict raises KeyError: what the
	Python class did, and re relies on."

	^ (self @env0:_dict) pop: key _: None

]

{ #category : 'Grail-Dict' }
PySessionDict >> pop: key _: default [
	^ (self @env0:_dict) pop: key _: default

]

{ #category : 'Grail-Dict' }
PySessionDict >> setdefault: key [
	^ (self @env0:_dict) setdefault: key

]

{ #category : 'Grail-Dict' }
PySessionDict >> setdefault: key _: default [
	^ (self @env0:_dict) setdefault: key _: default

]

{ #category : 'Grail-Dict' }
PySessionDict >> values [
	^ (self @env0:_dict) values

]
