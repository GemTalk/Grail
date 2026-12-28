"Python gc module -- the interface to CPython's cycle collector, built in.

GemStone reclaims its own object memory, so there is no cycle collector to
control: enable/disable only record a flag, the thresholds and counts are
fixed answers, and get_objects/get_referrers/get_referents enumerate nothing.
What is real is collect(), which drives the collector Grail has (a GemStone
in-memory collection, then the ephemeron finalization queue), and
is_tracked(), which answers by CPython's documented rule.

Built in, as CPython's is.  It used to be a Python module (gc.py), so
modulefinder scanned its source and found the weakref that collect()
imported: test_modulefinder's three tests whose package imports gc found
weakref and _weakref besides.  It is in sys.builtin_module_names."
Class {
	#name : 'gc',
	#superclass : 'NativeModule',
	#category : 'Grail-Modules'
}
