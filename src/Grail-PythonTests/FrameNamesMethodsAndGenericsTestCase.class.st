"A method's frame is named as its code object is, and carries its receiver
(#2618); a PEP 695 generic function's frame is named for the function
(#2850).

  * a @classmethod's frame had no ``cls'' in f_locals: the receiver table was
    asked of the metaclass;
  * a private def's frame was named by its mangled selector, ``_C__p'' for
    ``def __p'', in sys._getframe, tracebacks and inspect.stack;
  * a text-path @staticmethod's f_locals listed its transport argument
    ``___1'';
  * on the IR arm a generic function's frame, and those of the defs inside
    it, read ``<nested>'' (a generic coroutine's or generator's, the scope's
    name), and a class body's last generic method was named for the method
    before it: the parser's rewrite ended the scope's span, and so the slice
    of Python the method carries, at the statement's keyword.

The test loads tests/python/frame_names_methods_and_generics.py and compares
every check with CPython's answer."
Class {
	#name : 'FrameNamesMethodsAndGenericsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
FrameNamesMethodsAndGenericsTestCase >> fixtureCheckCount [

	^ 38

]

{ #category : 'Grail-Fixture' }
FrameNamesMethodsAndGenericsTestCase >> fixtureModuleName [

	^ 'frame_names_methods_and_generics'

]

{ #category : 'Grail-Fixture' }
FrameNamesMethodsAndGenericsTestCase >> fixturePath [

	^ 'tests/python/frame_names_methods_and_generics.py'

]
