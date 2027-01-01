"``_grail_session.SessionDict'': a view, which a module can store, of a dict
that each session has of its own.  See _grail_session.py.

Native, so that an operation on it is a direct send, as on a dict.  The Python
class took 3 to 13 microseconds for what takes a dict 0.3, and re, abc,
threading and others keep their caches in one.

``name'' is all that is committed.  The dict itself is in SessionTemps, under
the key of gemstone >> sessionDict:, which every operation looks up anew: one
view serves whichever session is using it."
Class {
	#name : 'PySessionDict',
	#superclass : 'Object',
	#instVars : [
		'name'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Private' }
PySessionDict class >> keyFor: aName [
	"The SessionTemps key of the dict registered under aName.
	importlib class >> ___clearSessionCachesFor___: relies on its form."

	^ ('___GrailSessionDict___' , aName asString) asSymbol

]

{ #category : 'Grail-Private' }
PySessionDict class >> named: aName [

	^ self new _setName: aName

]

{ #category : 'Grail-Private' }
PySessionDict >> _dict [
	"The calling session's dict."

	^ SessionTemps current at: name ifAbsent: [
		SessionTemps current at: name put: dict @env1:___new___]

]

{ #category : 'Grail-Private' }
PySessionDict >> _setName: aName [

	name := self class keyFor: aName

]
