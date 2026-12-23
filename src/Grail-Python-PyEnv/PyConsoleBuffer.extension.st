Extension { #name : 'PyConsoleBuffer' }

{ #category : 'Grail-Python Attribute Hook' }
PyConsoleBuffer class >> __module__ [
	"_io, so the class reprs as ``<class '_io.BufferedWriter'>'', as CPython's."

	^ '_io'

]

{ #category : 'Grail-State' }
PyConsoleBuffer >> ___stream___ [
	"The console stream this is the binary layer of."

	^ self @env0:dynamicInstVarAt: #'_stream'

]

{ #category : 'Grail-Context manager' }
PyConsoleBuffer >> __enter__ [
	^ self

]

{ #category : 'Grail-Context manager' }
PyConsoleBuffer >> __exit__: a _: b _: c [
	"close() is a no-op, as on the text stream, so leaving a ``with'' block does
	not silence the console."

	^ false

]

{ #category : 'Grail-String Representation' }
PyConsoleBuffer >> __repr__ [
	"CPython's shape: <_io.BufferedWriter name='<stdout>'>"

	^ '<_io.' @env0:, (self __class__ __name__) @env0:asString
		@env0:, ' name=''' @env0:, self name @env0:asString @env0:, '''>'

]

{ #category : 'Grail-State' }
PyConsoleBuffer >> close [
	"A no-op, for the text stream's reason: a closed console would silence every
	later write in the session."

	^ None

]

{ #category : 'Grail-State' }
PyConsoleBuffer >> closed [
	^ false

]

{ #category : 'Grail-State' }
PyConsoleBuffer >> fileno [
	"io.UnsupportedOperation, as on the text stream: there is no descriptor this
	side that is known to be the console's."

	^ UnsupportedOperation ___signal___: 'fileno'

]

{ #category : 'Grail-Writing' }
PyConsoleBuffer >> flush [
	"A no-op: each write reaches the sink as it is made."

	^ None

]

{ #category : 'Grail-State' }
PyConsoleBuffer >> isatty [
	"The text stream's answer, for its reason."

	^ false

]

{ #category : 'Grail-State' }
PyConsoleBuffer >> mode [
	"``rb'' under sys.stdin, ``wb'' under sys.stdout and sys.stderr -- CPython's."

	^ self ___stream___ ___isInput___ ifTrue: ['rb'] ifFalse: ['wb']

]

{ #category : 'Grail-State' }
PyConsoleBuffer >> name [
	"The text stream's: ``<stdin>'', ``<stdout>'' or ``<stderr>''."

	^ self ___stream___ name

]

{ #category : 'Grail-State' }
PyConsoleBuffer >> readable [
	^ false

]

{ #category : 'Grail-State' }
PyConsoleBuffer >> seekable [
	^ false

]

{ #category : 'Grail-State' }
PyConsoleBuffer >> writable [
	^ false

]
