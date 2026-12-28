Extension { #name : 'Metaclass3' }

{ #category : 'Grail-Self-Send Overrides' }
Metaclass3 >> ___grailValueTakesADefsCalls___: aValue name: aName [
	"A value stored on a Smalltalk METACLASS -- enum.EnumType, which is
	Enum class -- never goes over a Python def, so it takes no self-send
	dispatchers.  Object class >> ___grailValueTakesADefsCalls___:name: asks
	that question for every other class, and its last test,
	___grailHasPythonDefNamed___:, walks only Python classes, which a
	metaclass is not: it would answer false too.

	The class-attribute store sends this to every class it stores on, and a
	metaclass is an instance of Metaclass3, not of Object class, so it did
	not understand the send: ``enum.EnumType.flag = 1'' ended the script with
	an uncatchable MessageNotUnderstood (#3442)."

	^ false

]
