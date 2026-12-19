"repr(module) as CPython's _module_repr builds it, a module __getattr__ or
__dir__ of the wrong shape refused with TypeError, slots laid out in sorted
order, ``__qualname__'' and ``__classcell__'' as slot names, and
object.__getstate__'s slots half taken from __slotnames__ or each class's own
__slots__ (test_module, test_descr).

The test loads tests/python/module_and_slot_protocols.py and compares every
check with CPython's answer."
Class {
	#name : 'ModuleAndSlotProtocolsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ModuleAndSlotProtocolsTestCase >> fixtureCheckCount [

	^ 25

]

{ #category : 'Grail-Fixture' }
ModuleAndSlotProtocolsTestCase >> fixtureModuleName [

	^ 'moduleandslotprotocols'

]

{ #category : 'Grail-Fixture' }
ModuleAndSlotProtocolsTestCase >> fixturePath [

	^ 'tests/python/module_and_slot_protocols.py'

]
