"One memo entry of PyModuleDict class >> on:, which gives a module the same
``__dict__'' view on every read.  An ephemeron keyed by the module, so the
memo does not keep the module alive.

The memo used to be an IdentityKeyValueDictionary keyed by the module itself.
It held every module whose ``__dict__'' had ever been read, and through the
module every value bound in it, for the rest of the session.  Those modules
include a ``types.ModuleType'' that exec() ran in, a module runpy built, and
one importlib.util.module_from_spec() made.  An object whose __del__ was due
therefore never got it, and memory grew with each such module.
(test_module's test_clear_dict_in_ref_cycle checks it with a class exec()
defined, which still pins the module for another reason: #3370.)

The module is the first instVar, the ephemeron's key.  The view refers back to
it (its ``source''), but a reference from an ephemeron's own values does not
keep its key alive (Object >> mourn).  When the module is otherwise
unreachable, a mark-sweep fires the entry.  #mourn then empties the entry and
nothing else: it runs later, in the VM's finalization process, at whatever
point that process preempts, so it must not touch the memo itself.  The empty
entry stays in the memo until PyModuleDict class >> ___pruneDictViews___:
drops it.

A committed module (a native module's committed instance) is never collected
in a session, and an ephemeron whose key is committed behaves as a plain
object.  Such an entry simply lasts, as it did before."
Class {
	#name : 'PyModuleDictViewEntry',
	#superclass : 'Object',
	#instVars : [
		'module',
		'view'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Instance Creation' }
PyModuleDictViewEntry class >> module: aModule view: aView [
	"An entry remembering aView as aModule's ``__dict__'', which does not keep
	aModule alive.  If the entry cannot be made an ephemeron, it holds both
	strongly, which is the old memo's behaviour."

	| entry |
	entry := self new ___setModule: aModule view: aView.
	[entry beEphemeron: true] on: Error do: [:ex |
		BaseException ___passStackOverflow___: ex.
		ex return: nil].
	^ entry

]

{ #category : 'Grail-Private' }
PyModuleDictViewEntry >> ___setModule: aModule view: aView [

	module := aModule.
	view := aView.
	^ self

]

{ #category : 'Grail-Accessing' }
PyModuleDictViewEntry >> module [
	"The module this entry remembers the view of, or nil once it is gone."

	^ module

]

{ #category : 'Grail-Finalization' }
PyModuleDictViewEntry >> mourn [
	"The module is unreachable but for this entry.  Let it go.  This touches
	only the entry: it runs in the VM's finalization process, which may have
	preempted a session that is updating the memo."

	module := nil.
	view := nil

]

{ #category : 'Grail-Accessing' }
PyModuleDictViewEntry >> view [

	^ view

]
