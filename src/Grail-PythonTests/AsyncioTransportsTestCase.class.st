"asyncio's servers, connections and transports over real sockets (#3926)."
Class {
	#name : 'AsyncioTransportsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
AsyncioTransportsTestCase >> fixtureCheckCount [

	^ 30

]

{ #category : 'Grail-Fixture' }
AsyncioTransportsTestCase >> fixtureModuleName [

	^ 'asyncio_transports'

]

{ #category : 'Grail-Fixture' }
AsyncioTransportsTestCase >> fixturePath [

	^ 'tests/python/asyncio_transports.py'

]

{ #category : 'Grail-Tests' }
AsyncioTransportsTestCase >> testTheStateOfAProcessStaysInTheSession [
	"The task registry, the task names' counter and the coroutine type cache
	say what this process runs.  asyncio declares them __transient__, so
	running a task in a deployed asyncio leaves nothing to commit."

	#('asyncio.tasks' #(#'_task_name_counter' #'_scheduled_tasks' #'_eager_tasks' #'_current_tasks')
		'asyncio.coroutines' #(#'_iscoroutine_typecache'))
		pairsDo: [:moduleName :names | | mod |
			mod := importlib ___instance___ @env1:import_module: moduleName.
			names do: [:each |
				self deny: (mod ___transientGlobals___ at: each otherwise: nil) isNil
					description: moduleName , '.' , each , ' is kept in the session']]

]
