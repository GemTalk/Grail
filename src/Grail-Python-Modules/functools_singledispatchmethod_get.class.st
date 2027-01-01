"CPython's ``functools._singledispatchmethod_get' -- the object a
singledispatchmethod descriptor's ``__get__' answers, holding the
descriptor plus the instance and class it was read through.

Exists because the three access paths are three DIFFERENT objects in
CPython, distinguishable by repr: the descriptor itself
(``A.__dict__[""m""]'), the unbound read (``A.m'), and the bound read
(``a.m').  Grail used to answer the descriptor for both reads and a
generic MethodBinding for a bound plain method -- so ``repr(A.m)' named
a descriptor and ``type(a.m).__module__' was 'builtins' rather than
'functools'.

Metadata is read from the wrapped callable when it is asked for, not
copied: one of these is made on every read of the method.

Calling one picks the implementation by the first argument passed and
then binds THAT implementation through its own __get__, as CPython does,
so a function, a classmethod and a staticmethod each receive what they
would as a method of the class."
Class {
	#name : 'functools_singledispatchmethod_get',
	#superclass : 'PythonInstance',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Python Attribute Hook' }
functools_singledispatchmethod_get class >> ___pythonValueAttrs___ [
	"Read as values, not as methods: CPython's __getattr__ and its __wrapped__
	property answer them from the wrapped callable.  __dict__ is the object's own."

	^ IdentitySet new
		add: #'__dict__';
		add: #'__name__';
		add: #'__doc__';
		add: #'__qualname__';
		add: #'__module__';
		add: #'__annotations__';
		add: #'__isabstractmethod__';
		add: #'__type_params__';
		add: #'__wrapped__';
		add: #'__call_signature__';
		yourself

]
