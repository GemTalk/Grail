"A module's copyreg registrations hold in every session that imports it (#2765).

re registers Pattern with copyreg, and typing registers ParamSpecArgs and
ParamSpecKwargs, in their module bodies.  copyreg's dispatch table is
session-local, and a deployed module is BOUND by a later session rather than
re-run, so those registrations happened only in the session that built the
module: elsewhere a compiled pattern did not pickle (protocols 0 and 1 raised
TypeError, 2 and up gave a Pattern whose use stopped the program).  Both
modules now repeat them in __session_init__.

The shards bind a deployed typing but cold-import re (deployFrameworks.gs
leaves re out), so the hook checks are what guard re here: they remove a
registration and ask __session_init__ to restore it, as a warm bind does.

See tests/python/copyreg_registrations_per_session.py."
Class {
	#name : 'CopyregRegistrationsPerSessionTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'testModule'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
CopyregRegistrationsPerSessionTestCase >> assertAll: keys [
	keys do: [:each |
		| v |
		v := self resultAt: each.
		self assert: v == true description: each , ' -> ' , v printString]

]

{ #category : 'Grail-Helpers' }
CopyregRegistrationsPerSessionTestCase >> resultAt: aKey [
	^ (testModule @env1:___pyAttrLoad___: #RESULTS) @env1:__getitem__: aKey

]

{ #category : 'Grail-Setup' }
CopyregRegistrationsPerSessionTestCase >> setUp [
	importlib @env1:modules removeKey: #'copyreg_registrations_per_session' ifAbsent: [].
	testModule := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/copyreg_registrations_per_session.py')
		name: 'copyreg_registrations_per_session'.

]

{ #category : 'Grail-Tests' }
CopyregRegistrationsPerSessionTestCase >> testARegisteredTypePickles [
	"Only attempted once registered: without it protocol 2 and up stop the
	program rather than raise."

	self assertAll: #('a_pattern_round_trips_on_every_protocol'
		'paramspec_args_and_kwargs_round_trip')

]

{ #category : 'Grail-Tests' }
CopyregRegistrationsPerSessionTestCase >> testTheRegistrationsAreThere [
	self assertAll: #('re_pattern_is_registered' 'paramspec_args_is_registered'
		'paramspec_kwargs_is_registered')

]

{ #category : 'Grail-Tests' }
CopyregRegistrationsPerSessionTestCase >> testTheSessionHookRestoresThem [
	"What a warm bind relies on: the registration is gone, and the module's
	__session_init__ puts it back."

	self assertAll: #('re_session_init_restores_the_pattern_registration'
		'typing_session_init_restores_both_registrations')

]
