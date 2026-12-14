"A BytesIO refuses write, truncate, close, __setstate__ and a repeated
__init__ while a view getbuffer() answered is alive, as CPython's does, and
only then (BytesIO >> ___checkExports).  _pyio.BytesIO gets the same from its
bytearray (grail._export_while_reachable).

tests/python/bytesio_export_refusal.py holds the checks with CPython's
answers.  It is loaded under each codegen arm: a view merely dropped is found
gone by a collection, which would count one still held in a temporary of a
running method as alive, and each arm makes its own temporaries."
Class {
	#name : 'BytesioExportRefusalTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'registrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
BytesioExportRefusalTestCase >> ___summaryUnderIR___: aBoolean [
	"The fixture's SUMMARY, loaded cold with the IR arm forced on or off."

	| name fixture |
	name := aBoolean ifTrue: ['bytesio_export_refusal_ir'] ifFalse: ['bytesio_export_refusal_text'].
	(importlib @env1:modules) removeKey: name asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: name.
	registrySnapshot ifNil: [
		registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	importlib ___irCodegenForce___: aBoolean.
	importlib ___irStatsReset___.
	fixture := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/bytesio_export_refusal.py'
		name: name.
	^ (fixture @env1:___pyAttrLoad___: #SUMMARY) asString

]

{ #category : 'Grail-Setup' }
BytesioExportRefusalTestCase >> tearDown [

	importlib ___irCodegenEnabledInvalidate___.
	#('bytesio_export_refusal_ir' 'bytesio_export_refusal_text') do: [:name |
		(importlib @env1:modules) removeKey: name asSymbol ifAbsent: [].
		self ___forgetCanonicalModule___: name].
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	super tearDown

]

{ #category : 'Grail-Tests' }
BytesioExportRefusalTestCase >> testADerivedViewKeepsNoExportIsAKnownGap [
	"NOT MODELLED: CPython's slice of a getbuffer() view shares that view's
	export, so while the slice is alive the stream refuses to grow, and this
	write raises BufferError.  Grail registers the view getbuffer() answered
	and not the views derived from it, so with that view dropped the write
	goes through.  If this starts failing, the gap has closed: say so in
	BytesIO >> getbuffer and turn this test round."

	self
		assert: (self eval: 'import io
b = io.BytesIO(b"abc")
s = b.getbuffer()[1:]
b.seek(0, 2)
b.write(b"d")')
		equals: 1

]

{ #category : 'Grail-Tests' }
BytesioExportRefusalTestCase >> testAReleasedViewNeedsNoCollection [
	"A view released, by release() or by leaving a ``with'', is forgotten
	without a collection: the stream already answers that nothing is
	exported, so ___checkExports returns before it would collect."

	| stream |
	stream := self eval: 'import io
b = io.BytesIO(b"ab")
b.getbuffer().release()
with b.getbuffer() as v:
    pass
b'.
	self deny: (stream @env1:___hasExport).
	self assert: (stream @env0:dynamicInstVarAt: #'_exports') isNil

]

{ #category : 'Grail-Tests' }
BytesioExportRefusalTestCase >> testAStreamWithNoViewHasNoList [
	"A stream nobody called getbuffer() on carries no list of views, so its
	writes pay one nil test."

	| stream |
	stream := self eval: 'import io
b = io.BytesIO(b"ab")
b.write(b"cd")
b.truncate(1)
b'.
	self assert: (stream @env0:dynamicInstVarAt: #'_exports') isNil

]

{ #category : 'Grail-Tests' }
BytesioExportRefusalTestCase >> testTheFixtureAgreesWithCPythonUnderIR [
	"Every check in tests/python/bytesio_export_refusal.py, with the IR arm
	building its functions -- and the arm really built them."

	| stats |
	self
		assert: (self ___summaryUnderIR___: true)
		equals: '10 checks, 0 disagreeing [], keys match: True'.
	importlib ___irCodegenSupported___ ifFalse: [^ self].
	stats := importlib ___irStats___.
	self assert: (stats at: #fallbacks) = 0
		description: 'IR fell back to text: ' , (stats at: #fallbacks) printString
			, ' (last error: ' , (stats at: #lastError) printString , ')'.
	self assert: (stats at: #compiled) > 0

]

{ #category : 'Grail-Tests' }
BytesioExportRefusalTestCase >> testTheFixtureAgreesWithCPythonUnderText [
	"The same checks with the text arm building every function."

	self
		assert: (self ___summaryUnderIR___: false)
		equals: '10 checks, 0 disagreeing [], keys match: True'

]

{ #category : 'Grail-Tests' }
BytesioExportRefusalTestCase >> testWerkzeugSendFileReleasesItsView [
	"Bundled Werkzeug's send_file sizes a BytesIO with getbuffer(), and is
	patched to release that view at once, as CPython's refcount does.  So the
	close at the end of the response finds nothing exported and runs no
	collection, which with Flask loaded costs 25 to 30 ms."

	| stream |
	stream := self eval: 'import io
from werkzeug.test import EnvironBuilder
from werkzeug.utils import send_file
b = io.BytesIO(b"payload")
send_file(b, EnvironBuilder().get_environ(), download_name="p.bin")
b'.
	self deny: (stream @env1:___hasExport)

]
