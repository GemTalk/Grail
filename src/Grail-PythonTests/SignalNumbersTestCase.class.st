"signal's numbers are the platform's (#3628): Grail had Darwin's on Linux too.

The fixture, tests/python/signal_numbers.py, checks this platform's table;
testEachPlatformsNumbers runs _signal.py as each platform, so neither branch
waits for a machine of its kind."
Class {
	#name : 'SignalNumbersTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SignalNumbersTestCase >> fixtureCheckCount [

	^ 3

]

{ #category : 'Grail-Fixture' }
SignalNumbersTestCase >> fixtureModuleName [

	^ 'signal_numbers'

]

{ #category : 'Grail-Fixture' }
SignalNumbersTestCase >> fixturePath [

	^ 'tests/python/signal_numbers.py'

]

{ #category : 'Grail-Fixture' }
SignalNumbersTestCase >> fixtureResultsName [

	^ #'r'

]

{ #category : 'Grail-Tests' }
SignalNumbersTestCase >> testEachPlatformsNumbers [
	"_signal.py's source, run with its platform replaced."

	self assert: (self eval:
'import sys, types
sys.path.insert(0, "tests/python")
try:
    import signal_numbers
finally:
    sys.path.remove("tests/python")
with open("src/python/stdlib/_signal.py") as f:
    source = f.read()
line = "from sys import platform as _platform"
out = [source.count(line)]
for platform in ("darwin", "linux"):
    m = types.ModuleType("_signal_as_" + platform)
    exec(source.replace(line, "_platform = %r" % platform), m.__dict__)
    out.append(signal_numbers.differences(m, platform))
repr(out)
') equals: '[1, [], []]'

]
