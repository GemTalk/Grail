Extension { #name : 'PyConsoleBufferedWriter' }

{ #category : 'Grail-State' }
PyConsoleBufferedWriter >> writable [
	^ true

]

{ #category : 'Grail-Writing' }
PyConsoleBufferedWriter >> write: data [
	"CPython's BufferedWriter.write(b): write the bytes, answer how many.  Any
	buffer is taken, as CPython's ``y*'' converter takes one, and anything else
	-- a str included -- is its TypeError.  The bytes go to the channel the text
	stream writes to: the error channel under sys.stderr."

	| bytes |
	bytes := (data @env0:isKindOf: ByteArray)
		ifTrue: [data]
		ifFalse: [ByteArray ___bytesOfBuffer___: data].
	bytes @env0:isEmpty ifTrue: [^ 0].
	(builtins @env0:___instance___) ___consoleWriteBytes___: bytes
		error: self ___stream___ ___isError___.
	^ bytes @env0:size

]

{ #category : 'Grail-Writing' }
PyConsoleBufferedWriter >> writelines: lines [
	"Write each element in order, with nothing between them.  Iterated through
	the Python protocol, as the text stream's writelines is, so a non-iterable
	argument is a catchable TypeError."

	| it |
	it := lines __iter__.
	[true] @env0:whileTrue: [ | line |
		line := [it __next__] @env0:on: StopIteration do: [:ex | ^ None].
		self write: line]

]
