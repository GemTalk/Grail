Extension { #name : 'builtins' }

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTable___ [
	"CPython's ``__doc__'' for each builtin function, keyed by the name.
	Read by BoundMethod >> __doc__ through its superclass walk.  GENERATED --
	see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__build_class__' put: '__build_class__(func, name, /, *bases, [metaclass], **kwds) -> class

Internal helper function used by the class statement.';
		@env0:at: '__import__' put: 'Import a module.

Because this function is meant for use by the Python
interpreter and not for general use, it is better to use
importlib.import_module() to programmatically import a module.

The globals argument is only used to determine the context;
they are not modified.  The locals argument is unused.  The fromlist
should be a list of names to emulate ``from name import ...``, or an
empty list to emulate ``import name``.
When importing a module from a package, note that __import__(''A.B'', ...)
returns package A when fromlist is empty, but its submodule B when
fromlist is not empty.  The level argument is used to determine whether
to perform absolute or relative imports: 0 is absolute, while a positive
number is the number of parent directories to search relative to the
current module.';
		@env0:at: 'abs' put: 'Return the absolute value of the argument.';
		@env0:at: 'aiter' put: 'Return an AsyncIterator for an AsyncIterable object.';
		@env0:at: 'all' put: 'Return True if bool(x) is True for all values x in the iterable.

If the iterable is empty, return True.';
		@env0:at: 'anext' put: 'Return the next item from the async iterator.

If default is given and the async iterator is exhausted,
it is returned instead of raising StopAsyncIteration.';
		@env0:at: 'any' put: 'Return True if bool(x) is True for any x in the iterable.

If the iterable is empty, return False.';
		@env0:at: 'ascii' put: 'Return an ASCII-only representation of an object.

As repr(), return a string containing a printable representation of an
object, but escape the non-ASCII characters in the string returned by
repr() using \\x, \\u or \\U escapes. This generates a string similar
to that returned by repr() in Python 2.';
		@env0:at: 'bin' put: 'Return the binary representation of an integer.

   >>> bin(2796202)
   ''0b1010101010101010101010''';
		@env0:at: 'breakpoint' put: 'Call sys.breakpointhook(*args, **kws).  sys.breakpointhook() must accept
whatever arguments are passed.

By default, this drops you into the pdb debugger.';
		@env0:at: 'callable' put: 'Return whether the object is callable (i.e., some kind of function).

Note that classes are callable, as are instances of classes with a
__call__() method.';
		@env0:at: 'chr' put: 'Return a Unicode string of one character with ordinal i; 0 <= i <= 0x10ffff.';
		@env0:at: 'compile' put: 'Compile source into a code object that can be executed by exec() or eval().

The source code may represent a Python module, statement or
expression.
The filename will be used for run-time error messages.
The mode must be ''exec'' to compile a module, ''single'' to compile a
single (interactive) statement, or ''eval'' to compile an expression.
The flags argument, if present, controls which future statements
influence the compilation of the code.
The dont_inherit argument, if true, stops the compilation inheriting
the effects of any future statements in effect in the code calling
compile; if absent or false these statements do influence the
compilation, in addition to any features explicitly specified.';
		@env0:at: 'delattr' put: 'Deletes the named attribute from the given object.

delattr(x, ''y'') is equivalent to ``del x.y``';
		@env0:at: 'dir' put: 'dir([object]) -> list of strings

If called without an argument, return the names in the current scope.
Else, return an alphabetized list of names comprising (some of) the
attributes of the given object, and of attributes reachable from it.
If the object supplies a method named __dir__, it will be used;
otherwise the default dir() logic is used and returns:
  for a module object: the module''s attributes.
  for a class object:  its attributes, and recursively the attributes
    of its bases.
  for any other object: its attributes, its class''s attributes, and
    recursively the attributes of its class''s base classes.';
		@env0:at: 'divmod' put: 'Return the tuple (x//y, x%y).  Invariant: div*y + mod == x.';
		@env0:at: 'enumerate' put: 'Return an enumerate object.

  iterable
    an object supporting iteration

The enumerate object yields pairs containing a count (from start, which
defaults to zero) and a value yielded by the iterable argument.

enumerate is useful for obtaining an indexed list:
    (0, seq[0]), (1, seq[1]), (2, seq[2]), ...';
		@env0:at: 'eval' put: 'Evaluate the given source in the context of globals and locals.

The source may be a string representing a Python expression
or a code object as returned by compile().
The globals must be a dictionary and locals can be any mapping,
defaulting to the current globals and locals.
If only globals is given, locals defaults to it.';
		@env0:at: 'exec' put: 'Execute the given source in the context of globals and locals.

The source may be a string representing one or more Python statements
or a code object as returned by compile().
The globals must be a dictionary and locals can be any mapping,
defaulting to the current globals and locals.
If only globals is given, locals defaults to it.
The closure must be a tuple of cellvars, and can only be used
when source is a code object requiring exactly that many cellvars.';
		@env0:at: 'filter' put: 'Return an iterator yielding those items of iterable for which
function(item) is true.  If function is None, return the items that
are true.';
		@env0:at: 'format' put: 'Return type(value).__format__(value, format_spec)

Many built-in types implement format_spec according to the
Format Specification Mini-language. See help(''FORMATTING'').

If type(value) does not supply a method named __format__
and format_spec is empty, then str(value) is returned.
See also help(''SPECIALMETHODS'').';
		@env0:at: 'getattr' put: 'getattr(object, name[, default]) -> value

Get a named attribute from an object.

getattr(x, ''y'') is equivalent to x.y.
When a default argument is given, it is returned when the attribute
doesn''t exist; without it, an exception is raised in that case.';
		@env0:at: 'globals' put: 'Return the dictionary containing the current scope''s global variables.

NOTE: Updates to this dictionary *will* affect name lookups in the
current global scope and vice-versa.';
		@env0:at: 'hasattr' put: 'Return whether the object has an attribute with the given name.

This is done by calling getattr(obj, name) and catching AttributeError.';
		@env0:at: 'hash' put: 'Return the integer hash value for the given object.

Two objects that compare equal must also have the same hash value, but
the reverse is not necessarily true.  Hash values may differ between
Python processes.  Not all objects are hashable; calling hash() on an
unhashable object raises TypeError.';
		@env0:at: 'help' put: 'Define the builtin ''help''.

This is a wrapper around pydoc.help that provides a helpful message
when ''help'' is typed at the Python interactive prompt.

Calling help() at the Python prompt starts an interactive help session.
Calling help(thing) prints help for the python object ''thing''.
';
		@env0:at: 'hex' put: 'Return the hexadecimal representation of an integer.

   >>> hex(12648430)
   ''0xc0ffee''';
		@env0:at: 'id' put: 'Return the identity of an object.

This is guaranteed to be unique among simultaneously existing objects.
(CPython uses the object''s memory address.)';
		@env0:at: 'input' put: 'Read a string from standard input.  The trailing newline is stripped.

The prompt string, if given, is printed to standard output without a
trailing newline before reading input.

If the user hits EOF (*nix: Ctrl-D, Windows: Ctrl-Z+Return), raise
EOFError.
On *nix systems, readline is used if available.';
		@env0:at: 'isinstance' put: 'Return whether an object is an instance of a class or of a subclass thereof.

A tuple, as in ``isinstance(x, (A, B, ...))``, may be given as the
target to check against.  This is equivalent to ``isinstance(x, A) or
isinstance(x, B) or ...`` etc.';
		@env0:at: 'issubclass' put: 'Return whether ''cls'' is derived from another class or is the same class.

A tuple, as in ``issubclass(x, (A, B, ...))``, may be given as the
target to check against.  This is equivalent to ``issubclass(x, A) or
issubclass(x, B) or ...``.';
		@env0:at: 'iter' put: 'iter(iterable) -> iterator
iter(callable, sentinel) -> iterator

Get an iterator from an object.  In the first form, the argument must
supply its own iterator, or be a sequence.
In the second form, the callable is called until it returns the
sentinel.';
		@env0:at: 'len' put: 'Return the number of items in a container.';
		@env0:at: 'locals' put: 'Return a dictionary containing the current scope''s local variables.

NOTE: Whether or not updates to this dictionary will affect name
lookups in the local scope and vice-versa is *implementation
dependent* and not covered by any backwards compatibility
guarantees.';
		@env0:at: 'map' put: 'Make an iterator that computes the function using arguments from
each of the iterables.  Stops when the shortest iterable is exhausted.

If strict is true and one of the arguments is exhausted before the
others, raise a ValueError.';
		@env0:at: 'max' put: 'max(iterable, *[, default=obj, key=func]) -> value
max(arg1, arg2, *args, *[, key=func]) -> value

With a single iterable argument, return its biggest item. The
default keyword-only argument specifies an object to return if
the provided iterable is empty.
With two or more positional arguments, return the largest argument.';
		@env0:at: 'min' put: 'min(iterable, *[, default=obj, key=func]) -> value
min(arg1, arg2, *args, *[, key=func]) -> value

With a single iterable argument, return its smallest item. The
default keyword-only argument specifies an object to return if
the provided iterable is empty.
With two or more positional arguments, return the smallest argument.';
		@env0:at: 'next' put: 'next(iterator[, default])

Return the next item from the iterator.  If default is given and the
iterator is exhausted, it is returned instead of raising StopIteration.';
		@env0:at: 'oct' put: 'Return the octal representation of an integer.

   >>> oct(342391)
   ''0o1234567''';
		@env0:at: 'open' put: 'Open file and return a stream.  Raise OSError upon failure.

file is either a text or byte string giving the name (and the path
if the file isn''t in the current working directory) of the file to
be opened or an integer file descriptor of the file to be
wrapped.  (If a file descriptor is given, it is closed when the
returned I/O object is closed, unless closefd is set to False.)

mode is an optional string that specifies the mode in which the file
is opened.  It defaults to ''r'' which means open for reading in text
mode.  Other common values are ''w'' for writing (truncating the file if
it already exists), ''x'' for creating and writing to a new file, and
''a'' for appending (which on some Unix systems, means that all writes
append to the end of the file regardless of the current seek position).
In text mode, if encoding is not specified the encoding used is platform
dependent: locale.getencoding() is called to get the current locale
encoding.  (For reading and writing raw bytes use binary mode and leave
encoding unspecified.)  The available modes are:

========= ==========================================================
Character Meaning
--------- ----------------------------------------------------------
''r''       open for reading (default)
''w''       open for writing, truncating the file first
''x''       create a new file and open it for writing
''a''       open for writing, appending to the end of the file if it
          exists
''b''       binary mode
''t''       text mode (default)
''+''       open a disk file for updating (reading and writing)
========= ==========================================================

The default mode is ''rt'' (open for reading text).  For binary random
access, the mode ''w+b'' opens and truncates the file to 0 bytes, while
''r+b'' opens the file without truncation.  The ''x'' mode implies ''w'' and
raises an `FileExistsError` if the file already exists.

Python distinguishes between files opened in binary and text modes,
even when the underlying operating system doesn''t.  Files opened in
binary mode (appending ''b'' to the mode argument) return contents as
bytes objects without any decoding.  In text mode (the default, or when
''t'' is appended to the mode argument), the contents of the file are
returned as strings, the bytes having been first decoded using a
platform-dependent encoding or using the specified encoding if given.

buffering is an optional integer used to set the buffering policy.
Pass 0 to switch buffering off (only allowed in binary mode), 1 to
select line buffering (only usable in text mode), and an integer > 1 to
indicate the size of a fixed-size chunk buffer.   When no buffering
argument is given, the default buffering policy works as follows:

* Binary files are buffered in fixed-size chunks; the size of the buffer
  is max(min(blocksize, 8 MiB), DEFAULT_BUFFER_SIZE) when the device
  block size is available.
  On most systems, the buffer will typically be 128 kilobytes long.

* "Interactive" text files (files for which isatty() returns True)
  use line buffering.  Other text files use the policy described above
  for binary files.

encoding is the name of the encoding used to decode or encode the
file.  This should only be used in text mode.  The default encoding is
platform dependent, but any encoding supported by Python can be
passed.  See the codecs module for the list of supported encodings.

errors is an optional string that specifies how encoding errors are to
be handled---this argument should not be used in binary mode.  Pass
''strict'' to raise a ValueError exception if there is an encoding error
(the default of None has the same effect), or pass ''ignore'' to ignore
errors.  (Note that ignoring encoding errors can lead to data loss.)
See the documentation for codecs.register or run ''help(codecs.Codec)''
for a list of the permitted encoding error strings.

newline controls how universal newlines works (it only applies to text
mode).  It can be None, '''', ''\n'', ''\r'', and ''\r\n''.  It works as
follows:

* On input, if newline is None, universal newlines mode is enabled.
  Lines in the input can end in ''\n'', ''\r'', or ''\r\n'', and these are
  translated into ''\n'' before being returned to the caller.  If it is
  '''', universal newline mode is enabled, but line endings are returned
  to the caller untranslated.  If it has any of the other legal values,
  input lines are only terminated by the given string, and the line
  ending is returned to the caller untranslated.

* On output, if newline is None, any ''\n'' characters written are
  translated to the system default line separator, os.linesep.  If
  newline is '''' or ''\n'', no translation takes place.  If newline is any
  of the other legal values, any ''\n'' characters written are translated
  to the given string.

If closefd is False, the underlying file descriptor will be kept open
when the file is closed.  This does not work when a file name is given
and must be True in that case.

A custom opener can be used by passing a callable as *opener*.  The
underlying file descriptor for the file object is then obtained by
calling *opener* with (*file*, *flags*).  *opener* must return an open
file descriptor (passing os.open as *opener* results in functionality
similar to passing None).

open() returns a file object whose type depends on the mode, and
through which the standard file operations such as reading and writing
are performed.  When open() is used to open a file in a text mode (''w'',
''r'', ''wt'', ''rt'', etc.), it returns a TextIOWrapper.  When used to open
a file in a binary mode, the returned class varies: in read binary
mode, it returns a BufferedReader; in write binary and append binary
modes, it returns a BufferedWriter, and in read/write mode, it returns
a BufferedRandom.

It is also possible to use a string or bytearray as a file for both
reading and writing.  For strings StringIO can be used like a file
opened in a text mode, and for bytes a BytesIO can be used like a file
opened in a binary mode.';
		@env0:at: 'ord' put: 'Return the ordinal value of a character.

If the argument is a one-character string, return the Unicode code
point of that character.

If the argument is a bytes or bytearray object of length 1, return its
single byte value.';
		@env0:at: 'pow' put: 'Equivalent to base**exp with 2 arguments or base**exp % mod with 3 arguments

Some types, such as ints, are able to use a more efficient algorithm
when invoked using the three argument form.';
		@env0:at: 'print' put: 'Prints the values to a stream, or to sys.stdout by default.

  sep
    string inserted between values, default a space.
  end
    string appended after the last value, default a newline.
  file
    a file-like object (stream); defaults to the current sys.stdout.
  flush
    whether to forcibly flush the stream.';
		@env0:at: 'repr' put: 'Return the canonical string representation of the object.

For many object types, including most builtins, eval(repr(obj)) == obj.';
		@env0:at: 'reversed' put: 'Return a reverse iterator over the values of the given sequence.';
		@env0:at: 'round' put: 'Round a number to a given precision in decimal digits.

The return value is an integer if ndigits is omitted or None.
Otherwise the return value has the same type as the number.  ndigits
may be negative.';
		@env0:at: 'setattr' put: 'Sets the named attribute on the given object to the specified value.

setattr(x, ''y'', v) is equivalent to ``x.y = v``';
		@env0:at: 'sorted' put: 'Return a new list containing all items from the iterable in ascending order.

A custom key function can be supplied to customize the sort order, and the
reverse flag can be set to request the result in descending order.';
		@env0:at: 'sum' put: 'Return the sum of a ''start'' value (default: 0) plus an iterable of numbers

When the iterable is empty, return the start value.
This function is intended specifically for use with numeric values and
may reject non-numeric types.';
		@env0:at: 'type' put: 'type(object) -> the object''s type
type(name, bases, dict, **kwds) -> a new type';
		@env0:at: 'vars' put: 'vars([object]) -> dictionary

Without arguments, equivalent to locals().
With an argument, equivalent to object.__dict__.';
		@env0:at: 'zip' put: 'The zip object yields n-length tuples, where n is the number of
iterables passed as positional arguments to zip().  The i-th element
in every tuple comes from the i-th iterable argument to zip().  This
continues until the shortest argument is exhausted.

If strict is true and one of the arguments is exhausted before the
others, raise a ValueError.

   >>> list(zip(''abcdefg'', range(3), range(4)))
   [(''a'', 0, 0), (''b'', 1, 1), (''c'', 2, 2)]';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_ArithmeticError___ [
	"CPython's ``__doc__'' for each method the builtin type ArithmeticError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_AssertionError___ [
	"CPython's ``__doc__'' for each method the builtin type AssertionError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_AttributeError___ [
	"CPython's ``__doc__'' for each method the builtin type AttributeError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__getstate__' put: None;
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__reduce__' put: None;
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_BaseException___ [
	"CPython's ``__doc__'' for each method the builtin type BaseException defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__reduce__' put: None;
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__setstate__' put: None;
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:at: 'add_note' put: 'Add a note to the exception';
		@env0:at: 'with_traceback' put: 'Set self.__traceback__ to tb and return self.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_BaseExceptionGroup___ [
	"CPython's ``__doc__'' for each method the builtin type BaseExceptionGroup defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__class_getitem__' put: 'Exception groups are generic over the type of their contained exceptions';
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:at: 'derive' put: None;
		@env0:at: 'split' put: None;
		@env0:at: 'subgroup' put: None;
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_bool___ [
	"CPython's ``__doc__'' for each method the builtin type bool defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__and__' put: 'Return self&value.';
		@env0:at: '__invert__' put: '~self';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__or__' put: 'Return self|value.';
		@env0:at: '__rand__' put: 'Return value&self.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__ror__' put: 'Return value|self.';
		@env0:at: '__rxor__' put: 'Return value^self.';
		@env0:at: '__xor__' put: 'Return self^value.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_BufferError___ [
	"CPython's ``__doc__'' for each method the builtin type BufferError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_bytearray___ [
	"CPython's ``__doc__'' for each method the builtin type bytearray defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__add__' put: 'Return self+value.';
		@env0:at: '__alloc__' put: 'B.__alloc__() -> int

Return the number of bytes actually allocated.';
		@env0:at: '__buffer__' put: 'Return a buffer object that exposes the underlying memory of the object.';
		@env0:at: '__contains__' put: 'Return bool(key in self).';
		@env0:at: '__delitem__' put: 'Delete self[key].';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getitem__' put: 'Return self[key].';
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__iadd__' put: 'Implement self+=value.';
		@env0:at: '__imul__' put: 'Implement self*=value.';
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__len__' put: 'Return len(self).';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__mod__' put: 'Return self%value.';
		@env0:at: '__mul__' put: 'Return self*value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__reduce__' put: 'Return state information for pickling.';
		@env0:at: '__reduce_ex__' put: 'Return state information for pickling.';
		@env0:at: '__release_buffer__' put: 'Release the buffer object that exposes the underlying memory of the object.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__rmod__' put: 'Return value%self.';
		@env0:at: '__rmul__' put: 'Return value*self.';
		@env0:at: '__setitem__' put: 'Set self[key] to value.';
		@env0:at: '__sizeof__' put: 'Returns the size of the bytearray object in memory, in bytes.';
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:at: 'append' put: 'Append a single item to the end of the bytearray.

  item
    The item to be appended.';
		@env0:at: 'capitalize' put: 'B.capitalize() -> copy of B

Return a copy of B with only its first character capitalized (ASCII)
and the rest lower-cased.';
		@env0:at: 'center' put: 'Return a centered string of length width.

Padding is done using the specified fill character.';
		@env0:at: 'clear' put: 'Remove all items from the bytearray.';
		@env0:at: 'copy' put: 'Return a copy of B.';
		@env0:at: 'count' put: 'Return the number of non-overlapping occurrences of subsection ''sub'' in bytes B[start:end].

  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.';
		@env0:at: 'decode' put: 'Decode the bytearray using the codec registered for encoding.

  encoding
    The encoding with which to decode the bytearray.
  errors
    The error handling scheme to use for the handling of decoding
    errors.  The default is ''strict'' meaning that decoding errors
    raise a UnicodeDecodeError.  Other possible values are ''ignore''
    and ''replace'' as well as any other name registered with
    codecs.register_error that can handle UnicodeDecodeErrors.';
		@env0:at: 'endswith' put: 'Return True if the bytearray ends with the specified suffix, False otherwise.

  suffix
    A bytes or a tuple of bytes to try.
  start
    Optional start position. Default: start of the bytearray.
  end
    Optional stop position. Default: end of the bytearray.';
		@env0:at: 'expandtabs' put: 'Return a copy where all tab characters are expanded using spaces.

If tabsize is not given, a tab size of 8 characters is assumed.';
		@env0:at: 'extend' put: 'Append all the items from the iterator or sequence to the end of the bytearray.

  iterable_of_ints
    The iterable of items to append.';
		@env0:at: 'find' put: 'Return the lowest index in B where subsection ''sub'' is found, such that ''sub'' is contained within B[start:end].

  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.

Return -1 on failure.';
		@env0:at: 'fromhex' put: 'Create a bytearray object from a string of hexadecimal numbers.

Spaces between two numbers are accepted.
Example:
    bytearray.fromhex(''B9 01EF'') -> bytearray(b''\\xb9\\x01\\xef'')';
		@env0:at: 'hex' put: 'Create a string of hexadecimal numbers from a bytearray object.

  sep
    An optional single character or byte to separate hex bytes.
  bytes_per_sep
    How many bytes between separators.  Positive values count from
    the right, negative values count from the left.

Example:
>>> value = bytearray([0xb9, 0x01, 0xef])
>>> value.hex()
''b901ef''
>>> value.hex('':'')
''b9:01:ef''
>>> value.hex('':'', 2)
''b9:01ef''
>>> value.hex('':'', -2)
''b901:ef''';
		@env0:at: 'index' put: 'Return the lowest index in B where subsection ''sub'' is found, such that ''sub'' is contained within B[start:end].

  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.

Raise ValueError if the subsection is not found.';
		@env0:at: 'insert' put: 'Insert a single item into the bytearray before the given index.

  index
    The index where the value is to be inserted.
  item
    The item to be inserted.';
		@env0:at: 'isalnum' put: 'B.isalnum() -> bool

Return True if all characters in B are alphanumeric
and there is at least one character in B, False otherwise.';
		@env0:at: 'isalpha' put: 'B.isalpha() -> bool

Return True if all characters in B are alphabetic
and there is at least one character in B, False otherwise.';
		@env0:at: 'isascii' put: 'B.isascii() -> bool

Return True if B is empty or all characters in B are ASCII,
False otherwise.';
		@env0:at: 'isdigit' put: 'B.isdigit() -> bool

Return True if all characters in B are digits
and there is at least one character in B, False otherwise.';
		@env0:at: 'islower' put: 'B.islower() -> bool

Return True if all cased characters in B are lowercase and there is
at least one cased character in B, False otherwise.';
		@env0:at: 'isspace' put: 'B.isspace() -> bool

Return True if all characters in B are whitespace
and there is at least one character in B, False otherwise.';
		@env0:at: 'istitle' put: 'B.istitle() -> bool

Return True if B is a titlecased string and there is at least one
character in B, i.e. uppercase characters may only follow uncased
characters and lowercase characters only cased ones. Return False
otherwise.';
		@env0:at: 'isupper' put: 'B.isupper() -> bool

Return True if all cased characters in B are uppercase and there is
at least one cased character in B, False otherwise.';
		@env0:at: 'join' put: 'Concatenate any number of bytes/bytearray objects.

The bytearray whose method is called is inserted in between each
pair.

The result is returned as a new bytearray object.';
		@env0:at: 'ljust' put: 'Return a left-justified string of length width.

Padding is done using the specified fill character.';
		@env0:at: 'lower' put: 'B.lower() -> copy of B

Return a copy of B with all ASCII characters converted to lowercase.';
		@env0:at: 'lstrip' put: 'Strip leading bytes contained in the argument.

If the argument is omitted or None, strip leading ASCII whitespace.';
		@env0:at: 'maketrans' put: 'Return a translation table usable for the bytes or bytearray translate method.

The returned table will be one where each byte in frm is mapped to
the byte at the same position in to.

The bytes objects frm and to must be of the same length.';
		@env0:at: 'partition' put: 'Partition the bytearray into three parts using the given separator.

This will search for the separator sep in the bytearray.  If the
separator is found, returns a 3-tuple containing the part before the
separator, the separator itself, and the part after it as new
bytearray objects.

If the separator is not found, returns a 3-tuple containing the copy
of the original bytearray object and two empty bytearray objects.';
		@env0:at: 'pop' put: 'Remove and return a single item from B.

  index
    The index from where to remove the item.
    -1 (the default value) means remove the last item.

If no index argument is given, will pop the last item.';
		@env0:at: 'remove' put: 'Remove the first occurrence of a value in the bytearray.

  value
    The value to remove.';
		@env0:at: 'removeprefix' put: 'Return a bytearray with the given prefix string removed if present.

If the bytearray starts with the prefix string, return
bytearray[len(prefix):].  Otherwise, return a copy of the original
bytearray.';
		@env0:at: 'removesuffix' put: 'Return a bytearray with the given suffix string removed if present.

If the bytearray ends with the suffix string and that suffix is not
empty, return bytearray[:-len(suffix)].  Otherwise, return a copy of
the original bytearray.';
		@env0:at: 'replace' put: 'Return a copy with all occurrences of substring old replaced by new.

  count
    Maximum number of occurrences to replace.
    -1 (the default value) means replace all occurrences.

If the optional argument count is given, only the first count occurrences are
replaced.';
		@env0:at: 'resize' put: 'Resize the internal buffer of bytearray to len.

  size
    New size to resize to.';
		@env0:at: 'reverse' put: 'Reverse the order of the values in B in place.';
		@env0:at: 'rfind' put: 'Return the highest index in B where subsection ''sub'' is found, such that ''sub'' is contained within B[start:end].

  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.

Return -1 on failure.';
		@env0:at: 'rindex' put: 'Return the highest index in B where subsection ''sub'' is found, such that ''sub'' is contained within B[start:end].

  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.

Raise ValueError if the subsection is not found.';
		@env0:at: 'rjust' put: 'Return a right-justified string of length width.

Padding is done using the specified fill character.';
		@env0:at: 'rpartition' put: 'Partition the bytearray into three parts using the given separator.

This will search for the separator sep in the bytearray, starting at
the end.  If the separator is found, returns a 3-tuple containing
the part before the separator, the separator itself, and the part
after it as new bytearray objects.

If the separator is not found, returns a 3-tuple containing two
empty bytearray objects and the copy of the original bytearray
object.';
		@env0:at: 'rsplit' put: 'Return a list of the sections in the bytearray, using sep as the delimiter.

  sep
    The delimiter according which to split the bytearray.
    None (the default value) means split on ASCII whitespace
    characters (space, tab, return, newline, formfeed, vertical tab).
  maxsplit
    Maximum number of splits to do.
    -1 (the default value) means no limit.

Splitting is done starting at the end of the bytearray and working
to the front.';
		@env0:at: 'rstrip' put: 'Strip trailing bytes contained in the argument.

If the argument is omitted or None, strip trailing ASCII whitespace.';
		@env0:at: 'split' put: 'Return a list of the sections in the bytearray, using sep as the delimiter.

  sep
    The delimiter according which to split the bytearray.
    None (the default value) means split on ASCII whitespace
    characters (space, tab, return, newline, formfeed, vertical tab).
  maxsplit
    Maximum number of splits to do.
    -1 (the default value) means no limit.';
		@env0:at: 'splitlines' put: 'Return a list of the lines in the bytearray, breaking at line boundaries.

Line breaks are not included in the resulting list unless keepends
is given and true.';
		@env0:at: 'startswith' put: 'Return True if the bytearray starts with the specified prefix, False otherwise.

  prefix
    A bytes or a tuple of bytes to try.
  start
    Optional start position. Default: start of the bytearray.
  end
    Optional stop position. Default: end of the bytearray.';
		@env0:at: 'strip' put: 'Strip leading and trailing bytes contained in the argument.

If the argument is omitted or None, strip leading and trailing ASCII
whitespace.';
		@env0:at: 'swapcase' put: 'B.swapcase() -> copy of B

Return a copy of B with uppercase ASCII characters converted
to lowercase ASCII and vice versa.';
		@env0:at: 'title' put: 'B.title() -> copy of B

Return a titlecased version of B, i.e. ASCII words start with
uppercase characters, all remaining cased characters have lowercase.';
		@env0:at: 'translate' put: 'Return a copy with each character mapped by the given translation table.

  table
    Translation table, which must be a bytes object of length 256.

All characters occurring in the optional argument delete are
removed.  The remaining characters are mapped through the given
translation table.';
		@env0:at: 'upper' put: 'B.upper() -> copy of B

Return a copy of B with all ASCII characters converted to uppercase.';
		@env0:at: 'zfill' put: 'Pad a numeric string with zeros on the left, to fill a field of the given width.

The original string is never truncated.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_bytes___ [
	"CPython's ``__doc__'' for each method the builtin type bytes defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__add__' put: 'Return self+value.';
		@env0:at: '__buffer__' put: 'Return a buffer object that exposes the underlying memory of the object.';
		@env0:at: '__bytes__' put: 'Convert this value to exact type bytes.';
		@env0:at: '__contains__' put: 'Return bool(key in self).';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getitem__' put: 'Return self[key].';
		@env0:at: '__getnewargs__' put: None;
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__hash__' put: 'Return hash(self).';
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__len__' put: 'Return len(self).';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__mod__' put: 'Return self%value.';
		@env0:at: '__mul__' put: 'Return self*value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__rmod__' put: 'Return value%self.';
		@env0:at: '__rmul__' put: 'Return value*self.';
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:at: 'capitalize' put: 'B.capitalize() -> copy of B

Return a copy of B with only its first character capitalized (ASCII)
and the rest lower-cased.';
		@env0:at: 'center' put: 'Return a centered string of length width.

Padding is done using the specified fill character.';
		@env0:at: 'count' put: 'Return the number of non-overlapping occurrences of subsection ''sub'' in bytes B[start:end].

  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.';
		@env0:at: 'decode' put: 'Decode the bytes using the codec registered for encoding.

  encoding
    The encoding with which to decode the bytes.
  errors
    The error handling scheme to use for the handling of decoding
    errors.  The default is ''strict'' meaning that decoding errors
    raise a UnicodeDecodeError.  Other possible values are ''ignore''
    and ''replace'' as well as any other name registered with
    codecs.register_error that can handle UnicodeDecodeErrors.';
		@env0:at: 'endswith' put: 'Return True if the bytes ends with the specified suffix, False otherwise.

  suffix
    A bytes or a tuple of bytes to try.
  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.';
		@env0:at: 'expandtabs' put: 'Return a copy where all tab characters are expanded using spaces.

If tabsize is not given, a tab size of 8 characters is assumed.';
		@env0:at: 'find' put: 'Return the lowest index in B where subsection ''sub'' is found, such that ''sub'' is contained within B[start,end].

  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.

Return -1 on failure.';
		@env0:at: 'fromhex' put: 'Create a bytes object from a string of hexadecimal numbers.

Spaces between two numbers are accepted.
Example: bytes.fromhex(''B9 01EF'') -> b''\\xb9\\x01\\xef''.';
		@env0:at: 'hex' put: 'Create a string of hexadecimal numbers from a bytes object.

  sep
    An optional single character or byte to separate hex bytes.
  bytes_per_sep
    How many bytes between separators.  Positive values count from
    the right, negative values count from the left.

Example:
>>> value = b''\xb9\x01\xef''
>>> value.hex()
''b901ef''
>>> value.hex('':'')
''b9:01:ef''
>>> value.hex('':'', 2)
''b9:01ef''
>>> value.hex('':'', -2)
''b901:ef''';
		@env0:at: 'index' put: 'Return the lowest index in B where subsection ''sub'' is found, such that ''sub'' is contained within B[start,end].

  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.

Raise ValueError if the subsection is not found.';
		@env0:at: 'isalnum' put: 'B.isalnum() -> bool

Return True if all characters in B are alphanumeric
and there is at least one character in B, False otherwise.';
		@env0:at: 'isalpha' put: 'B.isalpha() -> bool

Return True if all characters in B are alphabetic
and there is at least one character in B, False otherwise.';
		@env0:at: 'isascii' put: 'B.isascii() -> bool

Return True if B is empty or all characters in B are ASCII,
False otherwise.';
		@env0:at: 'isdigit' put: 'B.isdigit() -> bool

Return True if all characters in B are digits
and there is at least one character in B, False otherwise.';
		@env0:at: 'islower' put: 'B.islower() -> bool

Return True if all cased characters in B are lowercase and there is
at least one cased character in B, False otherwise.';
		@env0:at: 'isspace' put: 'B.isspace() -> bool

Return True if all characters in B are whitespace
and there is at least one character in B, False otherwise.';
		@env0:at: 'istitle' put: 'B.istitle() -> bool

Return True if B is a titlecased string and there is at least one
character in B, i.e. uppercase characters may only follow uncased
characters and lowercase characters only cased ones. Return False
otherwise.';
		@env0:at: 'isupper' put: 'B.isupper() -> bool

Return True if all cased characters in B are uppercase and there is
at least one cased character in B, False otherwise.';
		@env0:at: 'join' put: 'Concatenate any number of bytes objects.

The bytes whose method is called is inserted in between each pair.

The result is returned as a new bytes object.

Example: b''.''.join([b''ab'', b''pq'', b''rs'']) -> b''ab.pq.rs''.';
		@env0:at: 'ljust' put: 'Return a left-justified string of length width.

Padding is done using the specified fill character.';
		@env0:at: 'lower' put: 'B.lower() -> copy of B

Return a copy of B with all ASCII characters converted to lowercase.';
		@env0:at: 'lstrip' put: 'Strip leading bytes contained in the argument.

If the argument is omitted or None, strip leading  ASCII whitespace.';
		@env0:at: 'maketrans' put: 'Return a translation table usable for the bytes or bytearray translate method.

The returned table will be one where each byte in frm is mapped to
the byte at the same position in to.

The bytes objects frm and to must be of the same length.';
		@env0:at: 'partition' put: 'Partition the bytes into three parts using the given separator.

This will search for the separator sep in the bytes.  If the
separator is found, returns a 3-tuple containing the part before the
separator, the separator itself, and the part after it.

If the separator is not found, returns a 3-tuple containing the
original bytes object and two empty bytes objects.';
		@env0:at: 'removeprefix' put: 'Return a bytes object with the given prefix string removed if present.

If the bytes starts with the prefix string, return
bytes[len(prefix):].  Otherwise, return a copy of the original
bytes.';
		@env0:at: 'removesuffix' put: 'Return a bytes object with the given suffix string removed if present.

If the bytes ends with the suffix string and that suffix is not
empty, return bytes[:-len(prefix)].  Otherwise, return a copy of the
original bytes.';
		@env0:at: 'replace' put: 'Return a copy with all occurrences of substring old replaced by new.

  count
    Maximum number of occurrences to replace.
    -1 (the default value) means replace all occurrences.

If the optional argument count is given, only the first count occurrences are
replaced.';
		@env0:at: 'rfind' put: 'Return the highest index in B where subsection ''sub'' is found, such that ''sub'' is contained within B[start,end].

  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.

Return -1 on failure.';
		@env0:at: 'rindex' put: 'Return the highest index in B where subsection ''sub'' is found, such that ''sub'' is contained within B[start,end].

  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.

Raise ValueError if the subsection is not found.';
		@env0:at: 'rjust' put: 'Return a right-justified string of length width.

Padding is done using the specified fill character.';
		@env0:at: 'rpartition' put: 'Partition the bytes into three parts using the given separator.

This will search for the separator sep in the bytes, starting at the
end.  If the separator is found, returns a 3-tuple containing the
part before the separator, the separator itself, and the part after
it.

If the separator is not found, returns a 3-tuple containing two
empty bytes objects and the original bytes object.';
		@env0:at: 'rsplit' put: 'Return a list of the sections in the bytes, using sep as the delimiter.

  sep
    The delimiter according which to split the bytes.
    None (the default value) means split on ASCII whitespace
    characters (space, tab, return, newline, formfeed, vertical tab).
  maxsplit
    Maximum number of splits to do.
    -1 (the default value) means no limit.

Splitting is done starting at the end of the bytes and working to
the front.';
		@env0:at: 'rstrip' put: 'Strip trailing bytes contained in the argument.

If the argument is omitted or None, strip trailing ASCII whitespace.';
		@env0:at: 'split' put: 'Return a list of the sections in the bytes, using sep as the delimiter.

  sep
    The delimiter according which to split the bytes.
    None (the default value) means split on ASCII whitespace
    characters (space, tab, return, newline, formfeed, vertical tab).
  maxsplit
    Maximum number of splits to do.
    -1 (the default value) means no limit.';
		@env0:at: 'splitlines' put: 'Return a list of the lines in the bytes, breaking at line boundaries.

Line breaks are not included in the resulting list unless keepends
is given and true.';
		@env0:at: 'startswith' put: 'Return True if the bytes starts with the specified prefix, False otherwise.

  prefix
    A bytes or a tuple of bytes to try.
  start
    Optional start position. Default: start of the bytes.
  end
    Optional stop position. Default: end of the bytes.';
		@env0:at: 'strip' put: 'Strip leading and trailing bytes contained in the argument.

If the argument is omitted or None, strip leading and trailing ASCII
whitespace.';
		@env0:at: 'swapcase' put: 'B.swapcase() -> copy of B

Return a copy of B with uppercase ASCII characters converted
to lowercase ASCII and vice versa.';
		@env0:at: 'title' put: 'B.title() -> copy of B

Return a titlecased version of B, i.e. ASCII words start with
uppercase characters, all remaining cased characters have lowercase.';
		@env0:at: 'translate' put: 'Return a copy with each character mapped by the given translation table.

  table
    Translation table, which must be a bytes object of length 256.

All characters occurring in the optional argument delete are
removed.  The remaining characters are mapped through the given
translation table.';
		@env0:at: 'upper' put: 'B.upper() -> copy of B

Return a copy of B with all ASCII characters converted to uppercase.';
		@env0:at: 'zfill' put: 'Pad a numeric string with zeros on the left, to fill a field of the given width.

The original string is never truncated.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_BytesWarning___ [
	"CPython's ``__doc__'' for each method the builtin type BytesWarning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_classmethod___ [
	"CPython's ``__doc__'' for each method the builtin type classmethod defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__class_getitem__' put: None;
		@env0:at: '__get__' put: 'Return an attribute of instance, which is of type owner.';
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_complex___ [
	"CPython's ``__doc__'' for each method the builtin type complex defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__abs__' put: 'abs(self)';
		@env0:at: '__add__' put: 'Return self+value.';
		@env0:at: '__bool__' put: 'True if self else False';
		@env0:at: '__complex__' put: 'Convert this value to exact type complex.';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__format__' put: 'Convert to a string according to format_spec.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getnewargs__' put: None;
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__hash__' put: 'Return hash(self).';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__mul__' put: 'Return self*value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__neg__' put: '-self';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__pos__' put: '+self';
		@env0:at: '__pow__' put: 'Return pow(self, value, mod).';
		@env0:at: '__radd__' put: 'Return value+self.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__rmul__' put: 'Return value*self.';
		@env0:at: '__rpow__' put: 'Return pow(value, self, mod).';
		@env0:at: '__rsub__' put: 'Return value-self.';
		@env0:at: '__rtruediv__' put: 'Return value/self.';
		@env0:at: '__sub__' put: 'Return self-value.';
		@env0:at: '__truediv__' put: 'Return self/value.';
		@env0:at: 'conjugate' put: 'Return the complex conjugate of its argument. (3-4j).conjugate() == 3+4j.';
		@env0:at: 'from_number' put: 'Convert number to a complex floating-point number.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_DeprecationWarning___ [
	"CPython's ``__doc__'' for each method the builtin type DeprecationWarning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_dict___ [
	"CPython's ``__doc__'' for each method the builtin type dict defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__class_getitem__' put: 'dicts are generic over two types, signifying (respectively) the types of their keys and values';
		@env0:at: '__contains__' put: 'True if the dictionary has the specified key, else False.';
		@env0:at: '__delitem__' put: 'Delete self[key].';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getitem__' put: 'Return self[key].';
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__ior__' put: 'Return self|=value.';
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__len__' put: 'Return len(self).';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__or__' put: 'Return self|value.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__reversed__' put: 'Return a reverse iterator over the dict keys.';
		@env0:at: '__ror__' put: 'Return value|self.';
		@env0:at: '__setitem__' put: 'Set self[key] to value.';
		@env0:at: '__sizeof__' put: 'Return the size of the dict in memory, in bytes.';
		@env0:at: 'clear' put: 'Remove all items from the dict.';
		@env0:at: 'copy' put: 'Return a shallow copy of the dict.';
		@env0:at: 'fromkeys' put: 'Create a new dictionary with keys from iterable and values set to value.';
		@env0:at: 'get' put: 'Return the value for key if key is in the dictionary, else default.';
		@env0:at: 'items' put: 'Return a set-like object providing a view on the dict''s items.';
		@env0:at: 'keys' put: 'Return a set-like object providing a view on the dict''s keys.';
		@env0:at: 'pop' put: 'D.pop(k[,d]) -> v, remove specified key and return the corresponding value.

If the key is not found, return the default if given; otherwise,
raise a KeyError.';
		@env0:at: 'popitem' put: 'Remove and return a (key, value) pair as a 2-tuple.

Pairs are returned in LIFO (last-in, first-out) order.
Raises KeyError if the dict is empty.';
		@env0:at: 'setdefault' put: 'Insert key with a value of default if key is not in the dictionary.

Return the value for key if key is in the dictionary, else default.';
		@env0:at: 'update' put: 'D.update([E, ]**F) -> None.  Update D from mapping/iterable E and F.
If E is present and has a .keys() method, then does:  for k in E.keys(): D[k] = E[k]
If E is present and lacks a .keys() method, then does:  for k, v in E: D[k] = v
In either case, this is followed by: for k in F:  D[k] = F[k]';
		@env0:at: 'values' put: 'Return an object providing a view on the dict''s values.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_EncodingWarning___ [
	"CPython's ``__doc__'' for each method the builtin type EncodingWarning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_enumerate___ [
	"CPython's ``__doc__'' for each method the builtin type enumerate defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__class_getitem__' put: '''enumerate'' objects are generic over the type of their values';
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__next__' put: 'Implement next(self).';
		@env0:at: '__reduce__' put: 'Return state information for pickling.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_EnvironmentError___ [
	"CPython's ``__doc__'' for each method the builtin type EnvironmentError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__reduce__' put: None;
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_EOFError___ [
	"CPython's ``__doc__'' for each method the builtin type EOFError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_Exception___ [
	"CPython's ``__doc__'' for each method the builtin type Exception defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_filter___ [
	"CPython's ``__doc__'' for each method the builtin type filter defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__next__' put: 'Implement next(self).';
		@env0:at: '__reduce__' put: 'Return state information for pickling.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_float___ [
	"CPython's ``__doc__'' for each method the builtin type float defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__abs__' put: 'abs(self)';
		@env0:at: '__add__' put: 'Return self+value.';
		@env0:at: '__bool__' put: 'True if self else False';
		@env0:at: '__ceil__' put: 'Return the ceiling as an Integral.';
		@env0:at: '__divmod__' put: 'Return divmod(self, value).';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__float__' put: 'float(self)';
		@env0:at: '__floor__' put: 'Return the floor as an Integral.';
		@env0:at: '__floordiv__' put: 'Return self//value.';
		@env0:at: '__format__' put: 'Formats the float according to format_spec.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getformat__' put: 'You probably don''t want to use this function.

  typestr
    Must be ''double'' or ''float''.

It exists mainly to be used in Python''s test suite.

This function returns whichever of ''unknown'', ''IEEE, big-endian'' or
''IEEE, little-endian'' best describes the format of floating-point
numbers used by the C type named by typestr.';
		@env0:at: '__getnewargs__' put: None;
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__hash__' put: 'Return hash(self).';
		@env0:at: '__int__' put: 'int(self)';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__mod__' put: 'Return self%value.';
		@env0:at: '__mul__' put: 'Return self*value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__neg__' put: '-self';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__pos__' put: '+self';
		@env0:at: '__pow__' put: 'Return pow(self, value, mod).';
		@env0:at: '__radd__' put: 'Return value+self.';
		@env0:at: '__rdivmod__' put: 'Return divmod(value, self).';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__rfloordiv__' put: 'Return value//self.';
		@env0:at: '__rmod__' put: 'Return value%self.';
		@env0:at: '__rmul__' put: 'Return value*self.';
		@env0:at: '__round__' put: 'Return the Integral closest to x, rounding half toward even.

When an argument is passed, work like built-in round(x, ndigits).';
		@env0:at: '__rpow__' put: 'Return pow(value, self, mod).';
		@env0:at: '__rsub__' put: 'Return value-self.';
		@env0:at: '__rtruediv__' put: 'Return value/self.';
		@env0:at: '__sub__' put: 'Return self-value.';
		@env0:at: '__truediv__' put: 'Return self/value.';
		@env0:at: '__trunc__' put: 'Return the Integral closest to x between 0 and x.';
		@env0:at: 'as_integer_ratio' put: 'Return a pair of integers, whose ratio is exactly equal to the original float.

The ratio is in lowest terms and has a positive denominator.  Raise
OverflowError on infinities and a ValueError on NaNs.

>>> (10.0).as_integer_ratio()
(10, 1)
>>> (0.0).as_integer_ratio()
(0, 1)
>>> (-.25).as_integer_ratio()
(-1, 4)';
		@env0:at: 'conjugate' put: 'Return self, the complex conjugate of any float.';
		@env0:at: 'from_number' put: 'Convert real number to a floating-point number.';
		@env0:at: 'fromhex' put: 'Create a floating-point number from a hexadecimal string.

>>> float.fromhex(''0x1.ffffp10'')
2047.984375
>>> float.fromhex(''-0x1p-1074'')
-5e-324';
		@env0:at: 'hex' put: 'Return a hexadecimal representation of a floating-point number.

>>> (-0.1).hex()
''-0x1.999999999999ap-4''
>>> 3.14159.hex()
''0x1.921f9f01b866ep+1''';
		@env0:at: 'is_integer' put: 'Return True if the float is an integer.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_FloatingPointError___ [
	"CPython's ``__doc__'' for each method the builtin type FloatingPointError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_frozenset___ [
	"CPython's ``__doc__'' for each method the builtin type frozenset defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__and__' put: 'Return self&value.';
		@env0:at: '__class_getitem__' put: 'frozensets are generic over the type of their elements';
		@env0:at: '__contains__' put: 'x.__contains__(y) <==> y in x.';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__hash__' put: 'Return hash(self).';
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__len__' put: 'Return len(self).';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__or__' put: 'Return self|value.';
		@env0:at: '__rand__' put: 'Return value&self.';
		@env0:at: '__reduce__' put: 'Return state information for pickling.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__ror__' put: 'Return value|self.';
		@env0:at: '__rsub__' put: 'Return value-self.';
		@env0:at: '__rxor__' put: 'Return value^self.';
		@env0:at: '__sizeof__' put: 'S.__sizeof__() -> size of S in memory, in bytes.';
		@env0:at: '__sub__' put: 'Return self-value.';
		@env0:at: '__xor__' put: 'Return self^value.';
		@env0:at: 'copy' put: 'Return a shallow copy of a set.';
		@env0:at: 'difference' put: 'Return a new set with elements in the set that are not in the others.';
		@env0:at: 'intersection' put: 'Return a new set with elements common to the set and all others.';
		@env0:at: 'isdisjoint' put: 'Return True if two sets have a null intersection.';
		@env0:at: 'issubset' put: 'Report whether another set contains this set.';
		@env0:at: 'issuperset' put: 'Report whether this set contains another set.';
		@env0:at: 'symmetric_difference' put: 'Return a new set with elements in either the set or other but not both.';
		@env0:at: 'union' put: 'Return a new set with elements from the set and all others.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_FutureWarning___ [
	"CPython's ``__doc__'' for each method the builtin type FutureWarning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_GeneratorExit___ [
	"CPython's ``__doc__'' for each method the builtin type GeneratorExit defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_ImportError___ [
	"CPython's ``__doc__'' for each method the builtin type ImportError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__reduce__' put: None;
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_ImportWarning___ [
	"CPython's ``__doc__'' for each method the builtin type ImportWarning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_IndexError___ [
	"CPython's ``__doc__'' for each method the builtin type IndexError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_int___ [
	"CPython's ``__doc__'' for each method the builtin type int defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__abs__' put: 'abs(self)';
		@env0:at: '__add__' put: 'Return self+value.';
		@env0:at: '__and__' put: 'Return self&value.';
		@env0:at: '__bool__' put: 'True if self else False';
		@env0:at: '__ceil__' put: 'Ceiling of an Integral returns itself.';
		@env0:at: '__divmod__' put: 'Return divmod(self, value).';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__float__' put: 'float(self)';
		@env0:at: '__floor__' put: 'Flooring an Integral returns itself.';
		@env0:at: '__floordiv__' put: 'Return self//value.';
		@env0:at: '__format__' put: 'Convert to a string according to format_spec.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getnewargs__' put: None;
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__hash__' put: 'Return hash(self).';
		@env0:at: '__index__' put: 'Return self converted to an integer, if self is suitable for use as an index into a list.';
		@env0:at: '__int__' put: 'int(self)';
		@env0:at: '__invert__' put: '~self';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__lshift__' put: 'Return self<<value.';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__mod__' put: 'Return self%value.';
		@env0:at: '__mul__' put: 'Return self*value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__neg__' put: '-self';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__or__' put: 'Return self|value.';
		@env0:at: '__pos__' put: '+self';
		@env0:at: '__pow__' put: 'Return pow(self, value, mod).';
		@env0:at: '__radd__' put: 'Return value+self.';
		@env0:at: '__rand__' put: 'Return value&self.';
		@env0:at: '__rdivmod__' put: 'Return divmod(value, self).';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__rfloordiv__' put: 'Return value//self.';
		@env0:at: '__rlshift__' put: 'Return value<<self.';
		@env0:at: '__rmod__' put: 'Return value%self.';
		@env0:at: '__rmul__' put: 'Return value*self.';
		@env0:at: '__ror__' put: 'Return value|self.';
		@env0:at: '__round__' put: 'Rounding an Integral returns itself.

Rounding with an ndigits argument also returns an integer.';
		@env0:at: '__rpow__' put: 'Return pow(value, self, mod).';
		@env0:at: '__rrshift__' put: 'Return value>>self.';
		@env0:at: '__rshift__' put: 'Return self>>value.';
		@env0:at: '__rsub__' put: 'Return value-self.';
		@env0:at: '__rtruediv__' put: 'Return value/self.';
		@env0:at: '__rxor__' put: 'Return value^self.';
		@env0:at: '__sizeof__' put: 'Returns size in memory, in bytes.';
		@env0:at: '__sub__' put: 'Return self-value.';
		@env0:at: '__truediv__' put: 'Return self/value.';
		@env0:at: '__trunc__' put: 'Truncating an Integral returns itself.';
		@env0:at: '__xor__' put: 'Return self^value.';
		@env0:at: 'as_integer_ratio' put: 'Return a pair of integers, whose ratio is equal to the original int.

The ratio is in lowest terms and has a positive denominator.

>>> (10).as_integer_ratio()
(10, 1)
>>> (-10).as_integer_ratio()
(-10, 1)
>>> (0).as_integer_ratio()
(0, 1)';
		@env0:at: 'bit_count' put: 'Number of ones in the binary representation of the absolute value of self.

Also known as the population count.

>>> bin(13)
''0b1101''
>>> (13).bit_count()
3';
		@env0:at: 'bit_length' put: 'Number of bits necessary to represent self in binary.

>>> bin(37)
''0b100101''
>>> (37).bit_length()
6';
		@env0:at: 'conjugate' put: 'Returns self, the complex conjugate of any int.';
		@env0:at: 'from_bytes' put: 'Return the integer represented by the given array of bytes.

  bytes
    Holds the array of bytes to convert.  The argument must either
    support the buffer protocol or be an iterable object producing
    bytes.  Bytes and bytearray are examples of built-in objects that
    support the buffer protocol.
  byteorder
    The byte order used to represent the integer.  If byteorder is
    ''big'', the most significant byte is at the beginning of the byte
    array.  If byteorder is ''little'', the most significant byte is at
    the end of the byte array.  To request the native byte order of
    the host system, use sys.byteorder as the byte order value.
    Default is to use ''big''.
  signed
    Indicates whether two''s complement is used to represent the
    integer.';
		@env0:at: 'is_integer' put: 'Returns True. Exists for duck type compatibility with float.is_integer.';
		@env0:at: 'to_bytes' put: 'Return an array of bytes representing an integer.

  length
    Length of bytes object to use.  An OverflowError is raised if
    the integer is not representable with the given number of bytes.
    Default is length 1.
  byteorder
    The byte order used to represent the integer.  If byteorder is
    ''big'', the most significant byte is at the beginning of the byte
    array.  If byteorder is ''little'', the most significant byte is at
    the end of the byte array.  To request the native byte order of
    the host system, use sys.byteorder as the byte order value.
    Default is to use ''big''.
  signed
    Determines whether two''s complement is used to represent the
    integer.  If signed is False and a negative integer is given,
    an OverflowError is raised.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_IOError___ [
	"CPython's ``__doc__'' for each method the builtin type IOError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__reduce__' put: None;
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_KeyboardInterrupt___ [
	"CPython's ``__doc__'' for each method the builtin type KeyboardInterrupt defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_KeyError___ [
	"CPython's ``__doc__'' for each method the builtin type KeyError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_list___ [
	"CPython's ``__doc__'' for each method the builtin type list defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__add__' put: 'Return self+value.';
		@env0:at: '__class_getitem__' put: 'lists are generic over the type of their contents';
		@env0:at: '__contains__' put: 'Return bool(key in self).';
		@env0:at: '__delitem__' put: 'Delete self[key].';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getitem__' put: 'Return self[index].';
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__iadd__' put: 'Implement self+=value.';
		@env0:at: '__imul__' put: 'Implement self*=value.';
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__len__' put: 'Return len(self).';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__mul__' put: 'Return self*value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__reversed__' put: 'Return a reverse iterator over the list.';
		@env0:at: '__rmul__' put: 'Return value*self.';
		@env0:at: '__setitem__' put: 'Set self[key] to value.';
		@env0:at: '__sizeof__' put: 'Return the size of the list in memory, in bytes.';
		@env0:at: 'append' put: 'Append object to the end of the list.';
		@env0:at: 'clear' put: 'Remove all items from list.';
		@env0:at: 'copy' put: 'Return a shallow copy of the list.';
		@env0:at: 'count' put: 'Return number of occurrences of value.';
		@env0:at: 'extend' put: 'Extend list by appending elements from the iterable.';
		@env0:at: 'index' put: 'Return first index of value.

Raises ValueError if the value is not present.';
		@env0:at: 'insert' put: 'Insert object before index.';
		@env0:at: 'pop' put: 'Remove and return item at index (default last).

Raises IndexError if list is empty or index is out of range.';
		@env0:at: 'remove' put: 'Remove first occurrence of value.

Raises ValueError if the value is not present.';
		@env0:at: 'reverse' put: 'Reverse *IN PLACE*.';
		@env0:at: 'sort' put: 'Sort the list in ascending order and return None.

The sort is in-place (i.e. the list itself is modified) and stable
(i.e. the order of two equal elements is maintained).

If a key function is given, apply it once to each list item and sort
them, ascending or descending, according to their function values.

The reverse flag can be set to sort in descending order.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_LookupError___ [
	"CPython's ``__doc__'' for each method the builtin type LookupError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_map___ [
	"CPython's ``__doc__'' for each method the builtin type map defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__next__' put: 'Implement next(self).';
		@env0:at: '__reduce__' put: 'Return state information for pickling.';
		@env0:at: '__setstate__' put: 'Set state information for unpickling.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_MemoryError___ [
	"CPython's ``__doc__'' for each method the builtin type MemoryError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_memoryview___ [
	"CPython's ``__doc__'' for each method the builtin type memoryview defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__buffer__' put: 'Return a buffer object that exposes the underlying memory of the object.';
		@env0:at: '__class_getitem__' put: 'memoryviews are generic over the type of their underlying data';
		@env0:at: '__delitem__' put: 'Delete self[key].';
		@env0:at: '__enter__' put: None;
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__exit__' put: 'Release the underlying buffer exposed by the memoryview object.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getitem__' put: 'Return self[key].';
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__hash__' put: 'Return hash(self).';
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__len__' put: 'Return len(self).';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__release_buffer__' put: 'Release the buffer object that exposes the underlying memory of the object.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__setitem__' put: 'Set self[key] to value.';
		@env0:at: 'cast' put: 'Cast a memoryview to a new format or shape.';
		@env0:at: 'count' put: 'Count the number of occurrences of a value.';
		@env0:at: 'hex' put: 'Return the data in the buffer as a str of hexadecimal numbers.

  sep
    An optional single character or byte to separate hex bytes.
  bytes_per_sep
    How many bytes between separators.  Positive values count from
    the right, negative values count from the left.

Example:
>>> value = memoryview(b''\xb9\x01\xef'')
>>> value.hex()
''b901ef''
>>> value.hex('':'')
''b9:01:ef''
>>> value.hex('':'', 2)
''b9:01ef''
>>> value.hex('':'', -2)
''b901:ef''';
		@env0:at: 'index' put: 'Return the index of the first occurrence of a value.

Raises ValueError if the value is not present.';
		@env0:at: 'release' put: 'Release the underlying buffer exposed by the memoryview object.';
		@env0:at: 'tobytes' put: 'Return the data in the buffer as a byte string.

Order can be {''C'', ''F'', ''A''}.  When order is ''C'' or ''F'', the data of
the original array is converted to C or Fortran order.  For
contiguous views, ''A'' returns an exact copy of the physical memory.
In particular, in-memory Fortran order is preserved.  For
non-contiguous views, the data is converted to C first.  order=None
is the same as order=''C''.';
		@env0:at: 'tolist' put: 'Return the data in the buffer as a list of elements.';
		@env0:at: 'toreadonly' put: 'Return a readonly version of the memoryview.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_NameError___ [
	"CPython's ``__doc__'' for each method the builtin type NameError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_NotImplementedError___ [
	"CPython's ``__doc__'' for each method the builtin type NotImplementedError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_object___ [
	"CPython's ``__doc__'' for each method the builtin type object defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__delattr__' put: 'Implement delattr(self, name).';
		@env0:at: '__dir__' put: 'Default dir() implementation.';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__format__' put: 'Default object formatter.

Return str(self) if format_spec is empty. Raise TypeError otherwise.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getattribute__' put: 'Return getattr(self, name).';
		@env0:at: '__getstate__' put: 'Helper for pickle.';
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__hash__' put: 'Return hash(self).';
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__init_subclass__' put: 'This method is called when a class is subclassed.

The default implementation does nothing. It may be
overridden to extend subclasses.
';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__reduce__' put: 'Helper for pickle.';
		@env0:at: '__reduce_ex__' put: 'Helper for pickle.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__setattr__' put: 'Implement setattr(self, name, value).';
		@env0:at: '__sizeof__' put: 'Size of object in memory, in bytes.';
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:at: '__subclasshook__' put: 'Abstract classes can override this to customize issubclass().

This is invoked early on by abc.ABCMeta.__subclasscheck__().
It should return True, False or NotImplemented.  If it returns
NotImplemented, the normal algorithm is used.  Otherwise, it
overrides the normal algorithm (and the outcome is cached).
';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_OSError___ [
	"CPython's ``__doc__'' for each method the builtin type OSError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__reduce__' put: None;
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_OverflowError___ [
	"CPython's ``__doc__'' for each method the builtin type OverflowError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_PendingDeprecationWarning___ [
	"CPython's ``__doc__'' for each method the builtin type PendingDeprecationWarning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_property___ [
	"CPython's ``__doc__'' for each method the builtin type property defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__delete__' put: 'Delete an attribute of instance.';
		@env0:at: '__get__' put: 'Return an attribute of instance, which is of type owner.';
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__set__' put: 'Set an attribute of instance to value.';
		@env0:at: '__set_name__' put: 'Method to set name of a property.';
		@env0:at: 'deleter' put: 'Descriptor to obtain a copy of the property with a different deleter.';
		@env0:at: 'getter' put: 'Descriptor to obtain a copy of the property with a different getter.';
		@env0:at: 'setter' put: 'Descriptor to obtain a copy of the property with a different setter.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_PythonFinalizationError___ [
	"CPython's ``__doc__'' for each method the builtin type PythonFinalizationError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_range___ [
	"CPython's ``__doc__'' for each method the builtin type range defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__bool__' put: 'True if self else False';
		@env0:at: '__contains__' put: 'Return bool(key in self).';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getitem__' put: 'Return self[key].';
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__hash__' put: 'Return hash(self).';
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__len__' put: 'Return len(self).';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__reduce__' put: None;
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__reversed__' put: 'Return a reverse iterator.';
		@env0:at: 'count' put: 'rangeobject.count(value) -> integer -- return number of occurrences of value';
		@env0:at: 'index' put: 'rangeobject.index(value) -> integer -- return index of value.
Raise ValueError if the value is not present.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_RecursionError___ [
	"CPython's ``__doc__'' for each method the builtin type RecursionError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_ReferenceError___ [
	"CPython's ``__doc__'' for each method the builtin type ReferenceError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_ResourceWarning___ [
	"CPython's ``__doc__'' for each method the builtin type ResourceWarning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_reversed___ [
	"CPython's ``__doc__'' for each method the builtin type reversed defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__length_hint__' put: 'Private method returning an estimate of len(list(it)).';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__next__' put: 'Implement next(self).';
		@env0:at: '__reduce__' put: 'Return state information for pickling.';
		@env0:at: '__setstate__' put: 'Set state information for unpickling.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_RuntimeError___ [
	"CPython's ``__doc__'' for each method the builtin type RuntimeError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_RuntimeWarning___ [
	"CPython's ``__doc__'' for each method the builtin type RuntimeWarning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_set___ [
	"CPython's ``__doc__'' for each method the builtin type set defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__and__' put: 'Return self&value.';
		@env0:at: '__class_getitem__' put: 'sets are generic over the type of their elements';
		@env0:at: '__contains__' put: 'x.__contains__(y) <==> y in x.';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__iand__' put: 'Return self&=value.';
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__ior__' put: 'Return self|=value.';
		@env0:at: '__isub__' put: 'Return self-=value.';
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__ixor__' put: 'Return self^=value.';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__len__' put: 'Return len(self).';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__or__' put: 'Return self|value.';
		@env0:at: '__rand__' put: 'Return value&self.';
		@env0:at: '__reduce__' put: 'Return state information for pickling.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__ror__' put: 'Return value|self.';
		@env0:at: '__rsub__' put: 'Return value-self.';
		@env0:at: '__rxor__' put: 'Return value^self.';
		@env0:at: '__sizeof__' put: 'S.__sizeof__() -> size of S in memory, in bytes.';
		@env0:at: '__sub__' put: 'Return self-value.';
		@env0:at: '__xor__' put: 'Return self^value.';
		@env0:at: 'add' put: 'Add an element to a set.

This has no effect if the element is already present.';
		@env0:at: 'clear' put: 'Remove all elements from this set.';
		@env0:at: 'copy' put: 'Return a shallow copy of a set.';
		@env0:at: 'difference' put: 'Return a new set with elements in the set that are not in the others.';
		@env0:at: 'difference_update' put: 'Update the set, removing elements found in others.';
		@env0:at: 'discard' put: 'Remove an element from a set if it is a member.

Unlike set.remove(), the discard() method does not raise
an exception when an element is missing from the set.';
		@env0:at: 'intersection' put: 'Return a new set with elements common to the set and all others.';
		@env0:at: 'intersection_update' put: 'Update the set, keeping only elements found in it and all others.';
		@env0:at: 'isdisjoint' put: 'Return True if two sets have a null intersection.';
		@env0:at: 'issubset' put: 'Report whether another set contains this set.';
		@env0:at: 'issuperset' put: 'Report whether this set contains another set.';
		@env0:at: 'pop' put: 'Remove and return an arbitrary set element.

Raises KeyError if the set is empty.';
		@env0:at: 'remove' put: 'Remove an element from a set; it must be a member.

If the element is not a member, raise a KeyError.';
		@env0:at: 'symmetric_difference' put: 'Return a new set with elements in either the set or other but not both.';
		@env0:at: 'symmetric_difference_update' put: 'Update the set, keeping only elements found in either set, but not in both.';
		@env0:at: 'union' put: 'Return a new set with elements from the set and all others.';
		@env0:at: 'update' put: 'Update the set, adding elements from all others.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_slice___ [
	"CPython's ``__doc__'' for each method the builtin type slice defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__hash__' put: 'Return hash(self).';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__reduce__' put: 'Return state information for pickling.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: 'indices' put: 'S.indices(len) -> (start, stop, stride)

Assuming a sequence of length len, calculate the start and stop
indices, and the stride length of the extended slice described by
S. Out of bounds indices are clipped in a manner consistent with the
handling of normal slices.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_staticmethod___ [
	"CPython's ``__doc__'' for each method the builtin type staticmethod defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__call__' put: 'Call self as a function.';
		@env0:at: '__class_getitem__' put: None;
		@env0:at: '__get__' put: 'Return an attribute of instance, which is of type owner.';
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_StopAsyncIteration___ [
	"CPython's ``__doc__'' for each method the builtin type StopAsyncIteration defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_StopIteration___ [
	"CPython's ``__doc__'' for each method the builtin type StopIteration defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_str___ [
	"CPython's ``__doc__'' for each method the builtin type str defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__add__' put: 'Return self+value.';
		@env0:at: '__contains__' put: 'Return bool(key in self).';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__format__' put: 'Return a formatted version of the string as described by format_spec.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getitem__' put: 'Return self[key].';
		@env0:at: '__getnewargs__' put: None;
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__hash__' put: 'Return hash(self).';
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__len__' put: 'Return len(self).';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__mod__' put: 'Return self%value.';
		@env0:at: '__mul__' put: 'Return self*value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__rmod__' put: 'Return value%self.';
		@env0:at: '__rmul__' put: 'Return value*self.';
		@env0:at: '__sizeof__' put: 'Return the size of the string in memory, in bytes.';
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:at: 'capitalize' put: 'Return a capitalized version of the string.

More specifically, make the first character have upper case and the
rest lower case.';
		@env0:at: 'casefold' put: 'Return a version of the string suitable for caseless comparisons.';
		@env0:at: 'center' put: 'Return a centered string of length width.

Padding is done using the specified fill character (default is
a space).';
		@env0:at: 'count' put: 'Return the number of non-overlapping occurrences of substring sub in string S[start:end].

Optional arguments start and end are interpreted as in slice
notation.';
		@env0:at: 'encode' put: 'Encode the string using the codec registered for encoding.

  encoding
    The encoding in which to encode the string.
  errors
    The error handling scheme to use for encoding errors.
    The default is ''strict'' meaning that encoding errors raise a
    UnicodeEncodeError.  Other possible values are ''ignore'', ''replace''
    and ''xmlcharrefreplace'' as well as any other name registered with
    codecs.register_error that can handle UnicodeEncodeErrors.';
		@env0:at: 'endswith' put: 'Return True if the string ends with the specified suffix, False otherwise.

  suffix
    A string or a tuple of strings to try.
  start
    Optional start position. Default: start of the string.
  end
    Optional stop position. Default: end of the string.';
		@env0:at: 'expandtabs' put: 'Return a copy where all tab characters are expanded using spaces.

If tabsize is not given, a tab size of 8 characters is assumed.';
		@env0:at: 'find' put: 'Return the lowest index in S where substring sub is found, such that sub is contained within S[start:end].

Optional arguments start and end are interpreted as in slice
notation.  Return -1 on failure.';
		@env0:at: 'format' put: 'Return a formatted version of the string, using substitutions from args and kwargs.
The substitutions are identified by braces (''{'' and ''}'').';
		@env0:at: 'format_map' put: 'Return a formatted version of the string, using substitutions from mapping.
The substitutions are identified by braces (''{'' and ''}'').';
		@env0:at: 'index' put: 'Return the lowest index in S where substring sub is found, such that sub is contained within S[start:end].

Optional arguments start and end are interpreted as in slice
notation.  Raises ValueError when the substring is not found.';
		@env0:at: 'isalnum' put: 'Return True if the string is an alpha-numeric string, False otherwise.

A string is alpha-numeric if all characters in the string are
alpha-numeric and there is at least one character in the string.';
		@env0:at: 'isalpha' put: 'Return True if the string is an alphabetic string, False otherwise.

A string is alphabetic if all characters in the string are
alphabetic and there is at least one character in the string.';
		@env0:at: 'isascii' put: 'Return True if all characters in the string are ASCII, False otherwise.

ASCII characters have code points in the range U+0000-U+007F.
Empty string is ASCII too.';
		@env0:at: 'isdecimal' put: 'Return True if the string is a decimal string, False otherwise.

A string is a decimal string if all characters in the string are
decimal and there is at least one character in the string.';
		@env0:at: 'isdigit' put: 'Return True if the string is a digit string, False otherwise.

A string is a digit string if all characters in the string are
digits and there is at least one character in the string.';
		@env0:at: 'isidentifier' put: 'Return True if the string is a valid Python identifier, False otherwise.

Call keyword.iskeyword(s) to test whether string s is a reserved
identifier, such as "def" or "class".';
		@env0:at: 'islower' put: 'Return True if the string is a lowercase string, False otherwise.

A string is lowercase if all cased characters in the string are
lowercase and there is at least one cased character in the string.';
		@env0:at: 'isnumeric' put: 'Return True if the string is a numeric string, False otherwise.

A string is numeric if all characters in the string are numeric and
there is at least one character in the string.';
		@env0:at: 'isprintable' put: 'Return True if all characters in the string are printable, False otherwise.

A character is printable if repr() may use it in its output.';
		@env0:at: 'isspace' put: 'Return True if the string is a whitespace string, False otherwise.

A string is whitespace if all characters in the string are
whitespace and there is at least one character in the string.';
		@env0:at: 'istitle' put: 'Return True if the string is a title-cased string, False otherwise.

In a title-cased string, upper- and title-case characters may only
follow uncased characters and lowercase characters only cased ones.';
		@env0:at: 'isupper' put: 'Return True if the string is an uppercase string, False otherwise.

A string is uppercase if all cased characters in the string are
uppercase and there is at least one cased character in the string.';
		@env0:at: 'join' put: 'Concatenate any number of strings.

The string whose method is called is inserted in between each given
string.  The result is returned as a new string.

Example: ''.''.join([''ab'', ''pq'', ''rs'']) -> ''ab.pq.rs''';
		@env0:at: 'ljust' put: 'Return a left-justified string of length width.

Padding is done using the specified fill character (default is
a space).';
		@env0:at: 'lower' put: 'Return a copy of the string converted to lowercase.';
		@env0:at: 'lstrip' put: 'Return a copy of the string with leading whitespace removed.

If chars is given and not None, remove characters in chars instead.';
		@env0:at: 'maketrans' put: 'Return a translation table usable for str.translate().

If there is only one argument, it must be a dictionary mapping
Unicode ordinals (integers) or characters to Unicode ordinals,
strings or None.  Character keys will be then converted to ordinals.
If there are two arguments, they must be strings of equal length,
and in the resulting dictionary, each character in x will be mapped
to the character at the same position in y.  If there is a third
argument, it must be a string, whose characters will be mapped to
None in the result.';
		@env0:at: 'partition' put: 'Partition the string into three parts using the given separator.

This will search for the separator in the string.  If the separator
is found, returns a 3-tuple containing the part before the
separator, the separator itself, and the part after it.

If the separator is not found, returns a 3-tuple containing
the original string and two empty strings.';
		@env0:at: 'removeprefix' put: 'Return a str with the given prefix string removed if present.

If the string starts with the prefix string, return
string[len(prefix):].  Otherwise, return a copy of the original
string.';
		@env0:at: 'removesuffix' put: 'Return a str with the given suffix string removed if present.

If the string ends with the suffix string and that suffix is not
empty, return string[:-len(suffix)].  Otherwise, return a copy of
the original string.';
		@env0:at: 'replace' put: 'Return a copy with all occurrences of substring old replaced by new.

  count
    Maximum number of occurrences to replace.
    -1 (the default value) means replace all occurrences.

If the optional argument count is given, only the first count occurrences are
replaced.';
		@env0:at: 'rfind' put: 'Return the highest index in S where substring sub is found, such that sub is contained within S[start:end].

Optional arguments start and end are interpreted as in slice
notation.  Return -1 on failure.';
		@env0:at: 'rindex' put: 'Return the highest index in S where substring sub is found, such that sub is contained within S[start:end].

Optional arguments start and end are interpreted as in slice
notation.  Raises ValueError when the substring is not found.';
		@env0:at: 'rjust' put: 'Return a right-justified string of length width.

Padding is done using the specified fill character (default is
a space).';
		@env0:at: 'rpartition' put: 'Partition the string into three parts using the given separator.

This will search for the separator in the string, starting at the
end.  If the separator is found, returns a 3-tuple containing the
part before the separator, the separator itself, and the part after
it.

If the separator is not found, returns a 3-tuple containing two
empty strings and the original string.';
		@env0:at: 'rsplit' put: 'Return a list of the substrings in the string, using sep as the separator string.

  sep
    The separator used to split the string.

    When set to None (the default value), will split on any
    whitespace character (including \n \r \t \f and spaces) and
    will discard empty strings from the result.
  maxsplit
    Maximum number of splits.
    -1 (the default value) means no limit.

Splitting starts at the end of the string and works to the front.';
		@env0:at: 'rstrip' put: 'Return a copy of the string with trailing whitespace removed.

If chars is given and not None, remove characters in chars instead.';
		@env0:at: 'split' put: 'Return a list of the substrings in the string, using sep as the separator string.

  sep
    The separator used to split the string.

    When set to None (the default value), will split on any
    whitespace character (including \n \r \t \f and spaces) and
    will discard empty strings from the result.
  maxsplit
    Maximum number of splits.
    -1 (the default value) means no limit.

Splitting starts at the front of the string and works to the end.

Note, str.split() is mainly useful for data that has been
intentionally delimited.  With natural text that includes
punctuation, consider using the regular expression module.';
		@env0:at: 'splitlines' put: 'Return a list of the lines in the string, breaking at line boundaries.

Line breaks are not included in the resulting list unless keepends
is given and true.';
		@env0:at: 'startswith' put: 'Return True if the string starts with the specified prefix, False otherwise.

  prefix
    A string or a tuple of strings to try.
  start
    Optional start position. Default: start of the string.
  end
    Optional stop position. Default: end of the string.';
		@env0:at: 'strip' put: 'Return a copy of the string with leading and trailing whitespace removed.

If chars is given and not None, remove characters in chars instead.';
		@env0:at: 'swapcase' put: 'Convert uppercase characters to lowercase and lowercase characters to uppercase.';
		@env0:at: 'title' put: 'Return a version of the string where each word is titlecased.

More specifically, words start with uppercased characters and all
remaining cased characters have lower case.';
		@env0:at: 'translate' put: 'Replace each character in the string using the given translation table.

  table
    Translation table, which must be a mapping of Unicode ordinals
    to Unicode ordinals, strings, or None.

The table must implement lookup/indexing via __getitem__, for
instance a dictionary or list.  If this operation raises
LookupError, the character is left untouched.  Characters mapped to
None are deleted.';
		@env0:at: 'upper' put: 'Return a copy of the string converted to uppercase.';
		@env0:at: 'zfill' put: 'Pad a numeric string with zeros on the left, to fill a field of the given width.

The string is never truncated.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_super___ [
	"CPython's ``__doc__'' for each method the builtin type super defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__get__' put: 'Return an attribute of instance, which is of type owner.';
		@env0:at: '__getattribute__' put: 'Return getattr(self, name).';
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_SyntaxError___ [
	"CPython's ``__doc__'' for each method the builtin type SyntaxError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_SyntaxWarning___ [
	"CPython's ``__doc__'' for each method the builtin type SyntaxWarning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_SystemError___ [
	"CPython's ``__doc__'' for each method the builtin type SystemError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_SystemExit___ [
	"CPython's ``__doc__'' for each method the builtin type SystemExit defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_tuple___ [
	"CPython's ``__doc__'' for each method the builtin type tuple defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__add__' put: 'Return self+value.';
		@env0:at: '__class_getitem__' put: 'Tuples are generic over the types of their contents.

For example, use ``tuple[int, str]`` for a pair whose first element
is an int and second element is a string.

Tuples also support the form ``tuple[T, ...]`` to indicate
an arbitrary length tuple of elements of type T.';
		@env0:at: '__contains__' put: 'Return bool(key in self).';
		@env0:at: '__eq__' put: 'Return self==value.';
		@env0:at: '__ge__' put: 'Return self>=value.';
		@env0:at: '__getitem__' put: 'Return self[key].';
		@env0:at: '__getnewargs__' put: None;
		@env0:at: '__gt__' put: 'Return self>value.';
		@env0:at: '__hash__' put: 'Return hash(self).';
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__le__' put: 'Return self<=value.';
		@env0:at: '__len__' put: 'Return len(self).';
		@env0:at: '__lt__' put: 'Return self<value.';
		@env0:at: '__mul__' put: 'Return self*value.';
		@env0:at: '__ne__' put: 'Return self!=value.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__rmul__' put: 'Return value*self.';
		@env0:at: 'count' put: 'Return number of occurrences of value.';
		@env0:at: 'index' put: 'Return first index of value.

Raises ValueError if the value is not present.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_type___ [
	"CPython's ``__doc__'' for each method the builtin type type defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__call__' put: 'Call self as a function.';
		@env0:at: '__delattr__' put: 'Implement delattr(self, name).';
		@env0:at: '__dir__' put: 'Specialized __dir__ implementation for types.';
		@env0:at: '__getattribute__' put: 'Return getattr(self, name).';
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__instancecheck__' put: 'Check if an object is an instance.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__or__' put: 'Return self|value.';
		@env0:at: '__prepare__' put: 'Create the namespace for the class statement';
		@env0:at: '__repr__' put: 'Return repr(self).';
		@env0:at: '__ror__' put: 'Return value|self.';
		@env0:at: '__setattr__' put: 'Implement setattr(self, name, value).';
		@env0:at: '__sizeof__' put: 'Return memory consumption of the type object.';
		@env0:at: '__subclasscheck__' put: 'Check if a class is a subclass.';
		@env0:at: '__subclasses__' put: 'Return a list of immediate subclasses.';
		@env0:at: 'mro' put: 'Return a type''s method resolution order.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_TypeError___ [
	"CPython's ``__doc__'' for each method the builtin type TypeError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_UnicodeDecodeError___ [
	"CPython's ``__doc__'' for each method the builtin type UnicodeDecodeError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_UnicodeEncodeError___ [
	"CPython's ``__doc__'' for each method the builtin type UnicodeEncodeError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_UnicodeError___ [
	"CPython's ``__doc__'' for each method the builtin type UnicodeError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_UnicodeTranslateError___ [
	"CPython's ``__doc__'' for each method the builtin type UnicodeTranslateError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__init__' put: 'Initialize self.  See help(type(self)) for accurate signature.';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__str__' put: 'Return str(self).';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_UnicodeWarning___ [
	"CPython's ``__doc__'' for each method the builtin type UnicodeWarning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_UserWarning___ [
	"CPython's ``__doc__'' for each method the builtin type UserWarning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_ValueError___ [
	"CPython's ``__doc__'' for each method the builtin type ValueError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_Warning___ [
	"CPython's ``__doc__'' for each method the builtin type Warning defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_ZeroDivisionError___ [
	"CPython's ``__doc__'' for each method the builtin type ZeroDivisionError defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___methodDocTableFor_zip___ [
	"CPython's ``__doc__'' for each method the builtin type zip defines,
	dunders included, keyed by the method's name -- None for one it leaves
	undocumented, so the walk stops there.  Read by Object >>
	___builtinMethodDocstringFor:, which walks the type's MRO for inherited
	ones.  GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: '__iter__' put: 'Implement iter(self).';
		@env0:at: '__new__' put: 'Create and return a new object.  See help(type) for accurate signature.';
		@env0:at: '__next__' put: 'Implement next(self).';
		@env0:at: '__reduce__' put: 'Return state information for pickling.';
		@env0:at: '__setstate__' put: 'Set state information for unpickling.';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___typeDocTable___ [
	"CPython's ``__doc__'' for each builtin type, keyed by the name, and None
	for a type CPython gives none.  Read by Object >> ___builtinTypeDocstring___.
	GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: 'ArithmeticError' put: 'Base class for arithmetic errors.';
		@env0:at: 'AssertionError' put: 'Assertion failed.';
		@env0:at: 'AttributeError' put: 'Attribute not found.';
		@env0:at: 'BaseException' put: 'Common base class for all exceptions';
		@env0:at: 'BaseExceptionGroup' put: 'A combination of multiple unrelated exceptions.';
		@env0:at: 'BlockingIOError' put: 'I/O operation would block.';
		@env0:at: 'BrokenPipeError' put: 'Broken pipe.';
		@env0:at: 'BufferError' put: 'Buffer error.';
		@env0:at: 'BytesWarning' put: 'Base class for warnings about bytes and buffer related problems, mostly
related to conversion from str or comparing to str.';
		@env0:at: 'ChildProcessError' put: 'Child process error.';
		@env0:at: 'ConnectionAbortedError' put: 'Connection aborted.';
		@env0:at: 'ConnectionError' put: 'Connection error.';
		@env0:at: 'ConnectionRefusedError' put: 'Connection refused.';
		@env0:at: 'ConnectionResetError' put: 'Connection reset.';
		@env0:at: 'DeprecationWarning' put: 'Base class for warnings about deprecated features.';
		@env0:at: 'EOFError' put: 'Read beyond end of file.';
		@env0:at: 'EncodingWarning' put: 'Base class for warnings about encodings.';
		@env0:at: 'EnvironmentError' put: 'Base class for I/O related errors.';
		@env0:at: 'Exception' put: 'Common base class for all non-exit exceptions.';
		@env0:at: 'ExceptionGroup' put: None;
		@env0:at: 'FileExistsError' put: 'File already exists.';
		@env0:at: 'FileNotFoundError' put: 'File not found.';
		@env0:at: 'FloatingPointError' put: 'Floating-point operation failed.';
		@env0:at: 'FutureWarning' put: 'Base class for warnings about constructs that will change semantically
in the future.';
		@env0:at: 'GeneratorExit' put: 'Request that a generator exit.';
		@env0:at: 'IOError' put: 'Base class for I/O related errors.';
		@env0:at: 'ImportError' put: 'Import can''t find module, or can''t find name in module.';
		@env0:at: 'ImportWarning' put: 'Base class for warnings about probable mistakes in module imports';
		@env0:at: 'IndentationError' put: 'Improper indentation.';
		@env0:at: 'IndexError' put: 'Sequence index out of range.';
		@env0:at: 'InterruptedError' put: 'Interrupted by signal.';
		@env0:at: 'IsADirectoryError' put: 'Operation doesn''t work on directories.';
		@env0:at: 'KeyError' put: 'Mapping key not found.';
		@env0:at: 'KeyboardInterrupt' put: 'Program interrupted by user.';
		@env0:at: 'LookupError' put: 'Base class for lookup errors.';
		@env0:at: 'MemoryError' put: 'Out of memory.';
		@env0:at: 'ModuleNotFoundError' put: 'Module not found.';
		@env0:at: 'NameError' put: 'Name not found globally.';
		@env0:at: 'NotADirectoryError' put: 'Operation only works on directories.';
		@env0:at: 'NotImplementedError' put: 'Method or function hasn''t been implemented yet.';
		@env0:at: 'OSError' put: 'Base class for I/O related errors.';
		@env0:at: 'OverflowError' put: 'Result too large to be represented.';
		@env0:at: 'PendingDeprecationWarning' put: 'Base class for warnings about features which will be deprecated
in the future.';
		@env0:at: 'PermissionError' put: 'Not enough permissions.';
		@env0:at: 'ProcessLookupError' put: 'Process not found.';
		@env0:at: 'PythonFinalizationError' put: 'Operation blocked during Python finalization.';
		@env0:at: 'RecursionError' put: 'Recursion limit exceeded.';
		@env0:at: 'ReferenceError' put: 'Weak ref proxy used after referent went away.';
		@env0:at: 'ResourceWarning' put: 'Base class for warnings about resource usage.';
		@env0:at: 'RuntimeError' put: 'Unspecified run-time error.';
		@env0:at: 'RuntimeWarning' put: 'Base class for warnings about dubious runtime behavior.';
		@env0:at: 'StopAsyncIteration' put: 'Signal the end from iterator.__anext__().';
		@env0:at: 'StopIteration' put: 'Signal the end from iterator.__next__().';
		@env0:at: 'SyntaxError' put: 'Invalid syntax.';
		@env0:at: 'SyntaxWarning' put: 'Base class for warnings about dubious syntax.';
		@env0:at: 'SystemError' put: 'Internal error in the Python interpreter.

Please report this to the Python maintainer, along with the traceback,
the Python version, and the hardware/OS platform and version.';
		@env0:at: 'SystemExit' put: 'Request to exit from the interpreter.';
		@env0:at: 'TabError' put: 'Improper mixture of spaces and tabs.';
		@env0:at: 'TimeoutError' put: 'Timeout expired.';
		@env0:at: 'TypeError' put: 'Inappropriate argument type.';
		@env0:at: 'UnboundLocalError' put: 'Local name referenced but not bound to a value.';
		@env0:at: 'UnicodeDecodeError' put: 'Unicode decoding error.';
		@env0:at: 'UnicodeEncodeError' put: 'Unicode encoding error.';
		@env0:at: 'UnicodeError' put: 'Unicode related error.';
		@env0:at: 'UnicodeTranslateError' put: 'Unicode translation error.';
		@env0:at: 'UnicodeWarning' put: 'Base class for warnings about Unicode related problems, mostly
related to conversion problems.';
		@env0:at: 'UserWarning' put: 'Base class for warnings generated by user code.';
		@env0:at: 'ValueError' put: 'Inappropriate argument value (of correct type).';
		@env0:at: 'Warning' put: 'Base class for warning categories.';
		@env0:at: 'ZeroDivisionError' put: 'Second argument to a division or modulo operation was zero.';
		@env0:at: '_IncompleteInputError' put: 'incomplete input.';
		@env0:at: 'bool' put: 'Returns True when the argument is true, False otherwise.
The builtins True and False are the only two instances of the class bool.
The class bool is a subclass of the class int, and cannot be subclassed.';
		@env0:at: 'bytearray' put: 'bytearray(iterable_of_ints) -> bytearray
bytearray(string, encoding[, errors]) -> bytearray
bytearray(bytes_or_buffer) -> mutable copy of bytes_or_buffer
bytearray(int) -> bytes array of size given by the parameter initialized with null bytes
bytearray() -> empty bytes array

Construct a mutable bytearray object from:
  - an iterable yielding integers in range(256)
  - a text string encoded using the specified encoding
  - a bytes or a buffer object
  - any object implementing the buffer API.
  - an integer';
		@env0:at: 'bytes' put: 'bytes(iterable_of_ints) -> bytes
bytes(string, encoding[, errors]) -> bytes
bytes(bytes_or_buffer) -> immutable copy of bytes_or_buffer
bytes(int) -> bytes object of size given by the parameter initialized with null bytes
bytes() -> empty bytes object

Construct an immutable array of bytes from:
  - an iterable yielding integers in range(256)
  - a text string encoded using the specified encoding
  - any object implementing the buffer API.
  - an integer';
		@env0:at: 'classmethod' put: 'Convert a function to be a class method.

A class method receives the class as implicit first argument,
just like an instance method receives the instance.
To declare a class method, use this idiom:

  class C:
      @classmethod
      def f(cls, arg1, arg2, argN):
          ...

It can be called either on the class (e.g. C.f()) or on an instance
(e.g. C().f()).  The instance is ignored except for its class.
If a class method is called for a derived class, the derived class
object is passed as the implied first argument.

Class methods are different than C++ or Java static methods.
If you want those, see the staticmethod builtin.';
		@env0:at: 'complex' put: 'Create a complex number from a string or numbers.

If a string is given, parse it as a complex number.
If a single number is given, convert it to a complex number.
If the ''real'' or ''imag'' arguments are given, create a complex number
with the specified real and imaginary components.';
		@env0:at: 'dict' put: 'dict() -> new empty dictionary
dict(mapping) -> new dictionary initialized from a mapping object''s
    (key, value) pairs
dict(iterable) -> new dictionary initialized as if via:
    d = {}
    for k, v in iterable:
        d[k] = v
dict(**kwargs) -> new dictionary initialized with the name=value pairs
    in the keyword argument list.  For example:  dict(one=1, two=2)';
		@env0:at: 'enumerate' put: 'Return an enumerate object.

  iterable
    an object supporting iteration

The enumerate object yields pairs containing a count (from start, which
defaults to zero) and a value yielded by the iterable argument.

enumerate is useful for obtaining an indexed list:
    (0, seq[0]), (1, seq[1]), (2, seq[2]), ...';
		@env0:at: 'filter' put: 'Return an iterator yielding those items of iterable for which
function(item) is true.  If function is None, return the items that
are true.';
		@env0:at: 'float' put: 'Convert a string or number to a floating-point number, if possible.';
		@env0:at: 'frozenset' put: 'Build an immutable unordered collection of unique elements.';
		@env0:at: 'int' put: 'int([x]) -> integer
int(x, base=10) -> integer

Convert a number or string to an integer, or return 0 if no arguments
are given.  If x is a number, return x.__int__().  For floating-point
numbers, this truncates towards zero.

If x is not a number or if base is given, then x must be a string,
bytes, or bytearray instance representing an integer literal in the
given base.  The literal can be preceded by ''+'' or ''-'' and be surrounded
by whitespace.  The base defaults to 10.  Valid bases are 0 and 2-36.
Base 0 means to interpret the base from the string as an integer
iteral.
>>> int(''0b100'', base=0)
4';
		@env0:at: 'list' put: 'Built-in mutable sequence.

If no argument is given, the constructor creates a new empty list.
The argument must be an iterable if specified.';
		@env0:at: 'map' put: 'Make an iterator that computes the function using arguments from
each of the iterables.  Stops when the shortest iterable is exhausted.

If strict is true and one of the arguments is exhausted before the
others, raise a ValueError.';
		@env0:at: 'memoryview' put: 'Create a new memoryview object which references the given object.';
		@env0:at: 'object' put: 'The base class of the class hierarchy.

When called, it accepts no arguments and returns a new featureless
instance that has no instance attributes and cannot be given any.
';
		@env0:at: 'property' put: 'Property attribute.

  fget
    function to be used for getting an attribute value
  fset
    function to be used for setting an attribute value
  fdel
    function to be used for del''ing an attribute
  doc
    docstring

Typical use is to define a managed attribute x:

class C(object):
    def getx(self): return self._x
    def setx(self, value): self._x = value
    def delx(self): del self._x
    x = property(getx, setx, delx, "I''m the ''x'' property.")

Decorators make defining new properties or modifying existing ones easy:

class C(object):
    @property
    def x(self):
        "I am the ''x'' property."
        return self._x
    @x.setter
    def x(self, value):
        self._x = value
    @x.deleter
    def x(self):
        del self._x';
		@env0:at: 'range' put: 'range(stop) -> range object
range(start, stop[, step]) -> range object

Return an object that produces a sequence of integers from start (inclusive)
to stop (exclusive) by step.  range(i, j) produces i, i+1, i+2, ..., j-1.
start defaults to 0, and stop is omitted!  range(4) produces 0, 1, 2, 3.
These are exactly the valid indices for a list of 4 elements.
When step is given, it specifies the increment (or decrement).';
		@env0:at: 'reversed' put: 'Return a reverse iterator over the values of the given sequence.';
		@env0:at: 'set' put: 'Build an unordered collection of unique elements.';
		@env0:at: 'slice' put: 'slice(stop)
slice(start, stop[, step])

Create a slice object.

This is used for extended slicing (e.g. a[0:10:2]).';
		@env0:at: 'staticmethod' put: 'Convert a function to be a static method.

A static method does not receive an implicit first argument.
To declare a static method, use this idiom:

     class C:
         @staticmethod
         def f(arg1, arg2, argN):
             ...

It can be called either on the class (e.g. C.f()) or on an instance
(e.g. C().f()). Both the class and the instance are ignored, and
neither is passed implicitly as the first argument to the method.

Static methods in Python are similar to those found in Java or C++.
For a more advanced concept, see the classmethod builtin.';
		@env0:at: 'str' put: 'str(object='''') -> str
str(bytes_or_buffer[, encoding[, errors]]) -> str

Create a new string object from the given object. If encoding or
errors is specified, then the object must expose a data buffer
that will be decoded using the given encoding and error handler.
Otherwise, returns the result of object.__str__() (if defined)
or repr(object).
encoding defaults to ''utf-8''.
errors defaults to ''strict''.';
		@env0:at: 'super' put: 'super() -> same as super(__class__, <first argument>)
super(type) -> unbound super object
super(type, obj) -> bound super object; requires isinstance(obj, type)
super(type, type2) -> bound super object; requires
    issubclass(type2, type)
Typical use to call a cooperative superclass method:
class C(B):
    def meth(self, arg):
        super().meth(arg)
This works for class methods too:
class C(B):
    @classmethod
    def cmeth(cls, arg):
        super().cmeth(arg)
';
		@env0:at: 'tuple' put: 'Built-in immutable sequence.

If no argument is given, the constructor returns an empty tuple.
If iterable is specified the tuple is initialized from iterable''s items.

If the argument is a tuple, the return value is the same object.';
		@env0:at: 'type' put: 'type(object) -> the object''s type
type(name, bases, dict, **kwds) -> a new type';
		@env0:at: 'zip' put: 'The zip object yields n-length tuples, where n is the number of
iterables passed as positional arguments to zip().  The i-th element
in every tuple comes from the i-th iterable argument to zip().  This
continues until the shortest argument is exhausted.

If strict is true and one of the arguments is exhausted before the
others, raise a ValueError.

   >>> list(zip(''abcdefg'', range(3), range(4)))
   [(''a'', 0, 0), (''b'', 1, 1), (''c'', 2, 2)]';
		@env0:yourself)

]

{ #category : 'Grail-Docstrings' }
builtins class >> ___typesModuleDocTable___ [
	"CPython's ``__doc__'' for each type the types module names that builtins
	does not bind, keyed by the type's ``__name__'', and None for a type CPython
	gives none.  Read by Object >> ___typesModuleTypeDocstringNamed:in:.
	GENERATED -- see the file header."

	^ ((KeyValueDictionary @env0:new)
		@env0:at: 'async_generator' put: None;
		@env0:at: 'cell' put: 'Create a new cell object.

  contents
    the contents of the cell. If not specified, the cell will be empty,
    and further attempts to access its cell_contents attribute will
    raise a ValueError.';
		@env0:at: 'code' put: 'Create a code object.  Not for the faint of heart.';
		@env0:at: 'coroutine' put: None;
		@env0:at: 'ellipsis' put: 'The type of the Ellipsis singleton.';
		@env0:at: 'frame' put: None;
		@env0:at: 'function' put: 'Create a function object.

  code
    a code object
  globals
    the globals dictionary
  name
    a string that overrides the name from the code object
  argdefs
    a tuple that specifies the default argument values
  closure
    a tuple that supplies the bindings for free variables
  kwdefaults
    a dictionary that specifies the default keyword argument values';
		@env0:at: 'generator' put: None;
		@env0:at: 'GenericAlias' put: 'Represent a PEP 585 generic type

For example, for t = list[int], t.__origin__ is list and t.__args__
is (int,).';
		@env0:at: 'mappingproxy' put: 'Read-only proxy of a mapping.';
		@env0:at: 'method' put: 'Create a bound instance method object.';
		@env0:at: 'module' put: 'Create a module object.

The name must be a string; the optional doc argument can have any type.';
		@env0:at: 'NoneType' put: 'The type of the None singleton.';
		@env0:at: 'NotImplementedType' put: 'The type of the NotImplemented singleton.';
		@env0:at: 'traceback' put: 'Create a new traceback object.';
		@env0:at: 'Union' put: 'Represent a union type

E.g. for int | str';
		@env0:yourself)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___abcAnswer___: anAbc for: aClass [
	"What this session has already found for ``issubclass(aClass, anAbc)'', or
	nil: the caches of CPython's C ABCMeta (Modules/_abc.c), in front of the
	Python-level check, which costs about 65 microseconds even when its own
	caches hold the answer (#1729).

	#GrailAbcAnswers maps an ABC to { classes that are subclasses. classes that
	are not. the invalidation counter the second set is good for. its ABCMeta }.
	A nil ABCMeta says that the class has a check of its own, which has to run
	each time.  The rules are CPython's: a True stays, and a False goes when any
	ABC registers a class.  gc.collect() takes dead classes out
	(ClassRecordEphemeron class >> _registryNames)."

	| temps entry bypass |
	temps := SessionTemps @env0:current.
	entry := (temps @env0:at: #'GrailAbcAnswers' otherwise: nil)
		@env0:ifNil: [^ nil]
		ifNotNil: [:reg | reg @env0:at: anAbc otherwise: nil].
	(entry == nil or: [(entry @env0:at: 4) == nil]) ifTrue: [^ nil].
	"type's default check is running for this class: see
	___withCheckHookBypassed___:."
	bypass := temps @env0:at: #'GrailCheckHookBypass' otherwise: nil.
	(bypass ~~ nil and: [bypass @env0:includes: anAbc]) ifTrue: [^ nil].
	((entry @env0:at: 1) @env0:includes: aClass) ifTrue: [^ true].
	((entry @env0:at: 2) @env0:includes: aClass) ifFalse: [^ nil].
	^ ((entry @env0:at: 4) ___pyAttrLoad___: #'_abc_invalidation_counter') == (entry @env0:at: 3)
		ifTrue: [false]
		ifFalse: [nil]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___abcMetaOf___: anAbc [
	"The ABCMeta whose own __instancecheck__ and __subclasscheck__ decide for
	anAbc, or nil when either is somebody else's -- typing's _ProtocolMeta has
	both.  Recognised by its name and its counter rather than by identity, for a
	copy of abc that a test imports afresh."

	| owner |
	#( #'__instancecheck__' #'__subclasscheck__' ) @env0:do: [:name | | hook found |
		hook := anAbc ___metaclassCheckHook___: name.
		(hook @env0:isKindOf: UnboundMethod) ifFalse: [^ nil].
		found := hook ___pyImplementingClass___.
		(owner ~~ nil and: [owner ~~ found]) ifTrue: [^ nil].
		owner := found].
	(owner @env0:name @env0:asString @env0:= 'ABCMeta') ifFalse: [^ nil].
	^ [owner ___pyAttrLoad___: #'_abc_invalidation_counter'. owner]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___abcNote___: aBoolean abc: anAbc for: aClass [
	"Remember what the check of anAbc said about aClass
	(___abcAnswer___:for:).  A False only when ABCMeta cached it for the
	current counter: a __subclasshook__ may have registered a class meanwhile."

	| temps reg entry counter |
	temps := SessionTemps @env0:current.
	reg := temps @env0:at: #'GrailAbcAnswers'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new].
	entry := reg @env0:at: anAbc otherwise: nil.
	entry == nil ifTrue: [
		entry := { IdentitySet @env0:new. IdentitySet @env0:new. nil. self ___abcMetaOf___: anAbc }.
		reg @env0:at: anAbc put: entry].
	(entry @env0:at: 4) == nil ifTrue: [^ self].
	aBoolean ifTrue: [
		(entry @env0:at: 1) @env0:add: aClass.
		^ self].
	counter := (entry @env0:at: 4) ___pyAttrLoad___: #'_abc_invalidation_counter'.
	(anAbc ___pyAttrLoad___: #'_abc_negative_cache_version') == counter ifFalse: [^ self].
	(entry @env0:at: 3) == counter ifFalse: [
		entry @env0:at: 2 put: IdentitySet @env0:new.
		entry @env0:at: 3 put: counter].
	(entry @env0:at: 2) @env0:add: aClass

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___abstractBases___: anObject [
	"CPython's abstract_get_bases: the object's ``__bases__'' when it is a
	TUPLE, else nil.  This is what makes something a ``class'' for the
	old-style protocol isinstance()/issubclass() still honour -- a plain
	object that exposes __bases__ (typically as a property) participates in
	subclass checks without being a type at all.

	A missing __bases__, or one that is not a tuple, answers nil (CPython
	swallows the AttributeError); so does any exception from reading it,
	because CPython's abstract_get_bases clears the error and treats the
	object as a non-class."

	| bases |
	"Catch AttributeError SPECIFICALLY, and nothing wider.

	It cannot be ``on: Error'': Grail's Python exceptions hang off Exception,
	so an Error handler misses the AttributeError a missing __bases__ raises,
	and it escaped issubclass(1, 2) as an AttributeError where CPython reports
	a TypeError.

	But it must not be ``on: Exception'' either.  The VM's AlmostOutOfStack is
	a NOTIFICATION under Exception, so a broad handler catches it mid-recursion
	and the ``ex return: nil'' then tries to unwind across a C primitive frame:
	UncontinuableError, ``return from on:do: block would cross frame of C
	primitive'', which killed the whole module (test_isinstance went to CRASH
	with t=0).  test_infinitely_many_bases reaches that depth on purpose -- its
	__getattr__ manufactures two fresh classes per level."
	bases := [anObject @env1:___pyAttrLoad___: #'__bases__']
		@env0:on: AttributeError do: [:ex | ex @env0:return: nil].
	^ (bases isKindOf: tuple) ifTrue: [bases] ifFalse: [nil]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___abstractClassCheck___: anObject argMessage: aMessage [
	"CPython's check_class: ``anObject'' must be a real type OR expose a tuple
	__bases__; otherwise raise the caller's TypeError.  Answers true when the
	object is a non-type that nonetheless qualifies through __bases__, so the
	caller knows to take the abstract path."

	(anObject isKindOf: Behavior) ifTrue: [^ false].
	(self ___abstractBases___: anObject) @env0:isNil ifTrue: [
		TypeError ___signal___: aMessage].
	^ true

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___abstractIsSubclass___: derived of: cls depth: aDepth [
	"CPython's abstract_issubclass: walk ``derived''s __bases__ graph looking
	for ``cls'', by IDENTITY.  Used for the old-style protocol where either
	argument is not a real type but exposes a tuple __bases__.

	CPython recurses in C and lets the interpreter's own stack guard turn a
	cyclic or unbounded __bases__ chain into RecursionError.  Grail has no
	such guard on this path -- an unbounded chain raised the UNCATCHABLE
	Smalltalk AlmostOutOfStack -- so the depth is carried explicitly and
	raises Python's RecursionError at the limit.  test_isinstance's
	test_infinite_cycle_in_bases, test_infinite_recursion_in_bases,
	test_infinite_recursion_via_bases_tuple and test_infinitely_many_bases
	each build one of those chains deliberately.

	The limit is DELIBERATELY LOW (20).  CPython's default recursion limit is
	1000, but its own tests for these shapes wrap them in
	``support.infinite_recursion(25)'' -- and Grail cannot afford even that
	many: test_infinitely_many_bases' __getattr__ manufactures two classes per
	level, so at a limit of 100 the Smalltalk stack overflowed BEFORE the
	counter fired, and the AlmostOutOfStack notification took the module down.
	Real old-style __bases__ graphs are shallow, so a low ceiling costs
	nothing in practice and is what keeps the failure a catchable Python
	RecursionError.

	The single-base case iterates rather than recursing, matching CPython's
	tail-call, so a long linear chain costs no depth."

	| node bases steps |
	node := derived.
	steps := aDepth.
	[true] @env0:whileTrue: [
		"The guard counts ITERATIONS of the single-base walk as well as
		recursive descents.  Counting only the descents was not enough: a
		self-referential single base (``__bases__'' answering ``(self,)'')
		never recurses at all, so the loop spun forever and took the whole
		module down -- test_isinstance went from 20 errors to a CRASH.
		CPython gets its RecursionError from the C stack the repeated
		property-getter calls consume; this loop consumes none, so the limit
		has to be explicit."
		steps @env0:> 20 ifTrue: [
			RecursionError ___signal___:
				'maximum recursion depth exceeded while calling a Python object'].
		steps := steps @env0:+ 1.
		(node @env0:== cls) ifTrue: [^ true].
		bases := self ___abstractBases___: node.
		bases @env0:isNil ifTrue: [^ false].
		(bases @env0:size @env0:= 0) ifTrue: [^ false].
		(bases @env0:size @env0:= 1)
			ifTrue: [node := bases @env0:at: 1]
			ifFalse: [
				bases @env0:do: [:each |
					(self ___abstractIsSubclass___: each of: cls depth: steps)
						ifTrue: [^ true]].
				^ false]]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___asExpressionTree___: aModuleTree source: aSource [
	"An ``Expression'' root around a module tree's single expression -- what
	``ast.parse(s, mode='eval')'' answers.

	Grail's parser always builds a module body, so the eval shape is made here
	rather than in the parser: it is the same tree with a different root, and
	the root is what compile() checks."

	| astMod cls out body |
	astMod := [self ___import__: { 'ast' } kw: nil]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	astMod @env0:isNil ifTrue: [^ aModuleTree].
	cls := [astMod @env1:___pyAttrLoad___: #'Expression']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	cls @env0:isNil ifTrue: [^ aModuleTree].
	body := [(aModuleTree @env1:___pyAttrLoad___: #'body') @env1:__getitem__: 0]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	body @env0:isNil ifTrue: [^ aModuleTree].
	"An Expression's body is the EXPRESSION, not the Expr statement wrapping it."
	body := [body @env1:___pyAttrLoad___: #'value']
		@env0:on: AbstractException do: [:ex | ex @env0:return: body].
	out := cls @env1:___pyCallValue___: #() kw: nil.
	out @env1:___pyAttrStore___: #'body' put: body.
	out @env1:___pyAttrStore___: #'___grailSource___' put: aSource.
	^ out

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___asInteractiveTree___: aModuleTree source: aSource [
	"An ``Interactive'' root around a module tree's statements -- what
	``ast.parse(s, mode='single')'' answers, and what compile() wants for
	``single''.

	Made here for the reason ___asExpressionTree___:source: is: Grail's parser
	always builds a module body, and the root is what tells the modes apart.
	Interactive has only ``body'' (no ``type_ignores''), so the statements are
	moved across rather than the Module re-classed."

	| astMod cls out body |
	astMod := [self ___import__: { 'ast' } kw: nil]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	astMod @env0:isNil ifTrue: [^ aModuleTree].
	cls := [astMod @env1:___pyAttrLoad___: #'Interactive']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	cls @env0:isNil ifTrue: [^ aModuleTree].
	body := [aModuleTree @env1:___pyAttrLoad___: #'body']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	body @env0:isNil ifTrue: [^ aModuleTree].
	out := cls @env1:___pyCallValue___: #() kw: nil.
	out @env1:___pyAttrStore___: #'body' put: body.
	out @env1:___pyAttrStore___: #'___grailSource___' put: aSource.
	^ out

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___asIterator___: anIterator [
	"Return anIterator itself when it is already an iterator (answers
	``__next__''), else its ``__iter__''.  Bridges Grail's eager
	generator-expression collections into the next()/StopIteration
	protocol."

	"A CLASS whose METACLASS supplies __next__ is already an iterator, and
	___respondsTo___ cannot see that -- the method is on the metaclass, not
	in the class's own hierarchy.  Without this test ``next(SomeClass)''
	diverted to __iter__ and died on the default with ``'type' object is not
	iterable'', naming the wrong protocol for a class that has the right
	one."
	"Not an iterator: an object with a REAL __iter__ is iterated (Grail's eager
	generator expressions are iterables); anything else is CPython's TypeError,
	which names the iterator protocol.  Object's __iter__ refusal used to answer
	instead, so ``next(object())'' said ``not iterable''."
	((anIterator ___respondsTo___: #'__next__') not
		and: [(anIterator ___grailMetaclassMethodFor___: #'__next__') @env0:isNil])
		ifTrue: [
			(anIterator ___hasProtocolForCall___: '__iter__') ifTrue: [^ anIterator __iter__].
			^ TypeError ___signal___: ('''' @env0:, anIterator ___pyTypeNameForError___
				@env0:, ''' object is not an iterator')].
	^ anIterator

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___associationsInBindingOrder___: aScope [
	"The associations of an exec's scope: first the names its source binds, in
	the order it binds them (ModuleAst >> ensureModuleScope:), then the others."

	| all order seen |
	order := aScope @env0:dynamicInstVarAt: #'___grailBindingOrder___'.
	all := OrderedCollection @env0:new.
	order @env0:== nil ifTrue: [
		aScope @env0:associationsDo: [:assoc | all @env0:add: assoc].
		^ all].
	seen := IdentitySet @env0:new.
	order @env0:do: [:key |
		(aScope @env0:associationAt: key otherwise: nil) @env0:ifNotNil: [:assoc |
			seen @env0:add: assoc.
			all @env0:add: assoc]].
	aScope @env0:associationsDo: [:assoc |
		(seen @env0:includes: assoc) ifFalse: [all @env0:add: assoc]].
	^ all

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___astCompileSourceOf___: anObject mode: aMode [
	"(text, lineMapOrNone) for compiling an ast tree, from the ast module's
	_grail_source_for -- or nil when anObject is not a tree."

	| astMod pair |
	anObject @env0:isNil ifTrue: [^ nil].
	(anObject @env0:isKindOf: CharacterCollection) ifTrue: [^ nil].
	astMod := [self ___import__: { 'ast' } kw: nil]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	astMod @env0:isNil ifTrue: [^ nil].
	pair := (astMod @env1:___pyAttrLoad___: #'_grail_source_for')
		@env1:___pyCallValue___: { anObject. aMode @env0:asString } kw: nil.
	^ pair @env0:== None ifTrue: [nil] ifFalse: [pair]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___astSourceOf___: anObject [
	"The source text an ast tree was parsed from, or nil.

	Set by ___astTreeFor___:optimized: on the Module it builds, so
	``compile(ast.parse(src), f, mode)'' can answer an executable code object
	-- Grail compiles from text and has no AST-to-code path.  Nil for anything
	that is not such a tree, which includes a tree the caller built by hand."

	anObject @env0:isNil ifTrue: [^ nil].
	(anObject @env0:isKindOf: CharacterCollection) ifTrue: [^ nil].
	^ [anObject @env1:___pyAttrLoad___: #'___grailSource___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___astTreeFor___: aSource mode: aMode optimized: wantOptimized level: aLevel [
	"The Python ``ast'' tree for a source, as PyCF_ONLY_AST asks for: the
	source parsed for a tree, then ___astTreeFrom___:source:mode:optimized:level:.
	compile() does not come here any more -- it parses once, under its own
	flags, and builds the tree from that parse.

	Grail's parser builds its own node hierarchy;
	AbstractNode >> ___asPythonAst___ maps it onto the classes the ast module
	declares.  Before this, compile() with that flag answered the source string
	and ast.parse() a placeholder, so anything that walked a parse got neither.

	The ``__debug__'' fold for PyCF_OPTIMIZED_AST is done by the ast module's
	own helper, beside the node classes it rewrites -- a tree walk belongs with
	the tree."

	| module |
	"THE TREE IS THE SOURCE'S, NOT THE REWRITE'S.  A generic def, class or
	type alias is rewritten in the token stream into the annotation scope
	CPython's compiler builds (PythonParser >> ___rewriteTypeParamStatement___),
	which is how Grail compiles it -- but ast.parse answers what CPython's
	PARSER answers, a FunctionDef / ClassDef / TypeAlias carrying its
	type_params.  The flag rides the session for the parse, as
	#GrailCompileFilename does for compile()."
	"...FOR THE PARSE ALONE.  The export imports the ast module and reads its
	node classes, and either can COMPILE Python: an ``ast'' whose deployed
	build is stale is rebuilt from source by the import that first reaches it.
	Compiled under the flag, its f-strings stayed JoinedStr nodes, which code
	generation cannot emit (``AbstractNode is abstract ... offender =
	JoinedStrAst''); the import failed, the export answered nil, and
	``compile(src, f, 'eval', PyCF_ONLY_AST)'' raised the TypeError below in
	any session that had not imported ast first.  So ast is imported before
	the flag is set -- a failure there is raised as itself -- and the tree is
	exported after it is cleared."
	self ___import__: { 'ast' } kw: nil.
	module := [
		SessionTemps @env0:current @env0:at: #'GrailParsingForAst' put: true.
		ModuleAst @env0:parseSourceForAst: aSource evalInput: false]
			@env0:ensure: [SessionTemps @env0:current @env0:removeKey: #'GrailParsingForAst' ifAbsent: [nil]].
	^ self ___astTreeFrom___: module source: aSource mode: aMode optimized: wantOptimized
		level: aLevel

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___astTreeFrom___: module source: aSource mode: aMode optimized: wantOptimized level: aLevel [
	"The Python ``ast'' tree for module, a parse of aSource made for a tree
	(#GrailParsingForAst), as PyCF_ONLY_AST asks for.  The ast module must
	be imported already: the export reads its node classes."

	| tree |
	"PARENTS BEFORE THE EXPORT: a node reaches its source text through them
	(AbstractLocationNode >> sourceString), and its columns come from that text.
	The compile path sets them in ensureModuleScope:, which this one never ran."
	module @env0:setParent: nil.
	tree := module @env0:___asPythonAst___.
	tree @env0:isNil ifTrue: [
		^ TypeError ___signal___: 'compile(): cannot build an AST for this source'].
	"THE TREE REMEMBERS ITS SOURCE.  ``compile(ast.parse(src), f, mode)'' has to
	answer something EXECUTABLE, and Grail compiles from text -- it has no
	AST-to-code path and no bytecode to build.  Carrying the source on the
	Module is what makes the round trip work at all, and it is exact rather than
	an approximation: it is the same text, not an unparse of the tree.

	A tree the caller BUILT rather than parsed has no source and still cannot
	be compiled; that is a narrower gap than the whole round trip being
	impossible, and it is what CPython users of ast.parse actually do."
	tree @env1:___pyAttrStore___: #'___grailSource___' put: aSource.
	"THE ROOT NODE FOLLOWS THE MODE.  CPython's ``exec'' parse is a Module and
	its ``eval'' parse an Expression, and compile() REFUSES the wrong one --
	``compile(ast.parse(s), f, 'eval')'' is a TypeError naming both.  Grail's
	parser always builds a module body, so the eval form is re-rooted here.

	As a STRING: compile() hands the mode over as a Symbol, and ``#eval =
	'eval''' is false, so compile(s, f, 'eval', PyCF_ONLY_AST) answered the
	Module; ast.parse, which passes a str, was the only caller re-rooted."
	"AND THE ``single'' FORM, an Interactive.  It answered the Module, so
	``ast.dump(ast.parse(s, mode='single'))'' printed the wrong root, and
	compile() had to let a Module through for ``single'' and an Interactive
	(had anything built one) through for ``exec''."
	aMode @env0:asString @env0:= 'eval' ifTrue: [
		tree := self ___asExpressionTree___: tree source: aSource].
	"A func_type parse is a FunctionType, which the parser hands over as the
	one statement of a module (PythonParser >> ___parseFuncTypeInput___).
	It is answered unfolded whatever the optimize level: CPython's AST
	optimizer folds a Module, an Interactive or an Expression and leaves a
	FunctionType alone (Python/ast_preprocess.c), so ``() -> __debug__''
	keeps its Name."
	aMode @env0:asString @env0:= 'func_type' ifTrue: [
		^ (tree @env1:___pyAttrLoad___: #'body') @env1:__getitem__: 0].
	aMode @env0:asString @env0:= 'single' ifTrue: [
		tree := self ___asInteractiveTree___: tree source: aSource].
	wantOptimized ifFalse: [^ tree].
	^ self ___foldAstDebug___: tree optimize: aLevel

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___attrLoad___: anObject named: aName [
	"The read behind getattr and hasattr.  A name that is a Symbol-able string
	is an ordinary attribute load.  A SURROGATE name cannot be (see
	___attrNameSymbol___:for:) -- except in a NAMESPACE: a module's or an
	instance's __dict__ keeps a key it cannot make a Symbol of in its overflow
	store, so ``globals()[name] = v'' can hold one, and ``getattr(module,
	name)'' must then find it, as CPython's does.  pickle resolves every global
	by exactly that read (test_pickle's test_nonencodable_global_name_error);
	missing it, pickle fell back to an identity search and saved the object
	under a different global's name."

	(aName @env0:isKindOf: PyStrSurrogate) ifTrue: [ | d |
		d := [anObject ___pyAttrLoad___: #'__dict__']
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		d @env0:notNil ifTrue: [
			^ [d __getitem__: aName]
				@env0:on: KeyError do: [:ex |
					ex @env0:return: (anObject ___pyAttrLoad___:
						(self ___attrNameSymbol___: aName for: anObject))]]].
	^ anObject ___pyAttrLoad___: (self ___attrNameSymbol___: aName for: anObject)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___attrNameSymbol___: aName for: anObject [
	"The Symbol an attribute LOOKUP should use for this name.

	A SURROGATE STRING HAS NONE, and that is the whole reason this method
	exists.  Grail keys attributes by Symbol, and a Symbol is made of
	Characters, which cannot hold a code point in D800..DFFF -- so
	PyStrSurrogate deliberately does not answer asSymbol (it refuses the
	whole coerce-to-a-Smalltalk-string surface rather than answer something
	plausible and wrong).  Sending asSymbol to one therefore raised an
	UNCATCHABLE MessageNotUnderstood out of getattr.

	AttributeError is not a consolation prize here, it is the right answer:
	no attribute can ever be stored under a name Grail cannot make a Symbol
	of, so the lookup genuinely misses -- and a miss is what CPython answers
	for ``getattr(1, chr(0xDAD1) + chr(0xD51E))'' as well.  Raising it HERE
	rather than at the call sites also puts it inside the 3-arg getattr's
	``on: AttributeError'' handler, so a default is still honoured."

	(aName @env0:isKindOf: PyStrSurrogate) ifTrue: [
		^ AttributeError ___signal___: (''''
			@env0:, (self ___pyArgTypeName___: anObject)
			@env0:, ''' object has no attribute '
			@env0:, aName @env0:___pyRepr___)].
	^ aName @env0:asSymbol

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___badFormatSpec___: spec typeName: typeName [
	"CPython 3.14 names the VALUE's type in this message -- ``Invalid format
	specifier '%M' for object of type 'complex''' -- and test_format matches it
	exactly (test_unicode_in_error_message, test_better_error_message_format).
	A missing type name still produces the shorter form rather than ''nil''."

	typeName == nil ifTrue: [
		^ ValueError ___signal___: ('Invalid format specifier '''
			@env0:, spec @env0:asString @env0:, '''')].
	^ ValueError ___signal___: ('Invalid format specifier '''
		@env0:, spec @env0:asString @env0:, ''' for object of type '''
		@env0:, typeName @env0:asString @env0:, '''')

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___build_class__: positional kw: kwargs [
	"Python builtin ``__build_class__(func, name, *bases, metaclass=None,
	**kwds)'' -- what CPython's class STATEMENT compiles to.

	GRAIL'S CLASS STATEMENT DOES NOT ROUTE THROUGH IT.  ClassDefAst emits
	importlib sends directly, so this exists for two reasons and neither is
	the class statement:

	  * it must BE in the builtins namespace.  ``__builtins__'' handed to
	    exec() is often a copy of the real builtins, and CPython's class
	    statement then finds __build_class__ in it -- so a copy that lacks the
	    name forbids class definitions that CPython allows.  Grail listed the
	    name in ___builtinNamespaceNames___ (the spec of dir(builtins)) but
	    implemented no method, and dir()/__dict__ enumerate METHODS, so every
	    copy of builtins came out without it.  test_exec_globals_frozen
	    copies builtins and then defines a class.
	  * Python code may call it directly.

	What it does is CPython's own sequence: make a namespace, run the body
	function against it, then call the metaclass with (name, bases, ns).  The
	body function is given the namespace as its argument, which is what a
	plain function written by hand receives; CPython instead binds it as the
	frame's locals, which needs a class-body code object Grail does not
	produce.  So a hand-written body that assigns into its argument works and
	one that relies on bare assignment does not -- the same limit every other
	part of Grail's class model has, and better than the NameError that was
	there before."

	| func name bases ns metacls rest |
	self ___requireArgs___: positional atLeast: 2
		message: '__build_class__: not enough arguments'.
	func := positional @env0:at: 1.
	name := (positional @env0:at: 2) @env0:asString.
	bases := positional @env0:copyFrom: 3 to: positional @env0:size.
	ns := dict ___new___.
	func ___pyCallValue___: { ns } kw: nil.
	metacls := nil.
	rest := nil.
	(kwargs @env0:notNil @env0:and: [kwargs @env0:includesKey: 'metaclass']) ifTrue: [
		metacls := kwargs @env0:at: 'metaclass'.
		rest := kwargs @env0:copy.
		rest @env0:removeKey: 'metaclass' ifAbsent: []].
	metacls @env0:isNil ifTrue: [
		^ self _type: { name. tuple @env0:withAll: bases. ns } kw: kwargs].
	^ metacls ___pyCallValue___: { name. tuple @env0:withAll: bases. ns } kw: rest

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___buildClassBodyLocals___: pairsArray forClass: aClass [
	"Backing for the CLASS-BODY locals()/vars() rewrite (CallAst >>
	printClassBodyLocalsOn:).  Same pairs as ___buildLocals___: -- the names the
	body has bound so far -- but the answer is a ClassBodyLocals, so a write
	through it binds a class attribute instead of vanishing.

	The entries go in BEFORE the class is bound, which is what keeps seeding
	from writing through: ClassBodyLocals >> __setitem__ is the inherited dict
	store until ___grailBindClass___ runs."

	| d |
	d := ClassBodyLocals ___new___.
	pairsArray @env0:do: [:pair |
		(pair @env0:at: 2) == nil ifFalse: [
			d __setitem__: ((pair @env0:at: 1) @env0:asUnicodeString) _: (pair @env0:at: 2)]].
	d ___grailBindClass___: aClass.
	^ d

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___buildLocals___: pairsArray [
	"Backing for the compile-time locals() rewrite (CallAst >>
	printLocalsCallOn:).  pairsArray holds {nameString. value} pairs
	for every name in the enclosing function scope; entries whose
	value is Smalltalk nil are locals that are unbound at the call
	moment and are omitted (nil ≡ absent — Python None is the None
	singleton, never nil).  Answers a fresh dict, like CPython's
	function-scope locals() snapshot."

	| d |
	d := dict ___new___.
	pairsArray @env0:do: [:pair |
		(pair @env0:at: 2) == nil ifFalse: [
			d __setitem__: ((pair @env0:at: 1) @env0:asUnicodeString) _: (pair @env0:at: 2)]].
	^ d

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___builtinsOverrideIn___: globalsDict [
	"The ``__builtins__'' entry of a globals mapping, or nil when it has none.

	CPython INSERTS a real ``__builtins__'' into any globals mapping that
	lacks one, so the absent case means ``use the real builtins'' rather than
	``use nothing''; only an entry the caller supplied restricts anything.

	NO TYPE CHECK HERE, deliberately.  It is tempting to refuse a non-mapping
	up front, and CPython does not: ``exec('x=1', {'__builtins__': 123})''
	runs to completion, because nothing in it ever asks builtins for a name.
	The error appears at the first LOOKUP, and is simply whatever subscripting
	that object raises -- ``'int' object is not subscriptable'' for 123, a
	different message for a str and another again for a list.  Checking
	eagerly would both raise where CPython does not and replace three accurate
	messages with one invented one.

	A MODULE'S ``__dict__'' is a PyModuleDict, not a KeyValueDictionary, and
	its entry is the module's own binding.  Without this branch a module that
	binds ``__builtins__'' ran ``exec(code, mod.__dict__)'' with the real
	builtins (#2766).  A doit scope is not a module and has no binding."

	| entry |
	globalsDict @env0:isNil ifTrue: [^ nil].
	(globalsDict @env0:isKindOf: (Python @env0:at: #'PyModuleDict'))
		ifTrue: [
			globalsDict @env0:___isDoitScope___ ifTrue: [^ nil].
			entry := globalsDict @env0:source @env0:dynamicInstVarAt: #'__builtins__']
		ifFalse: [
			(globalsDict @env0:isKindOf: KeyValueDictionary) ifFalse: [^ nil].
			entry := globalsDict @env0:at: '__builtins__' otherwise: nil].
	"THE REAL BUILTINS RESTRICT NOTHING.  exec() and eval() now insert
	builtins.__dict__ into a globals dict that lacks the name, as CPython does
	(___insertBuiltinsInto___:), and a module's own globals carry the same
	view; the builtins module itself is what __main__'s carry in CPython.
	Treating any of them as an override would send every builtin lookup in the
	code through the mapping for the same answers, so they are no override."
	(entry @env0:== self @env0:or: [entry @env0:== self ___realBuiltinsView___])
		ifTrue: [^ nil].
	^ entry

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___builtinTypeAnswers___ [
	"What isinstance() answers between built-in types, as this session finds out:
	a type -> { the class of an object -> true, false, or #unknown }.

	Only for the classes named here.  Nothing a program does changes an answer
	between two of them: they take no metaclass, no new bases and no __class__
	of their own.  An instance of a class written in Python is not among them,
	whatever it inherits, because all three can change for it."

	| temps answers |
	temps := SessionTemps @env0:current.
	^ (temps @env0:at: #'GrailBuiltinTypeAnswers' otherwise: nil) @env0:ifNil: [
		answers := IdentityKeyValueDictionary @env0:new.
		#( #str #int #float #bool #bytes #bytearray #list #tuple #dict #set #frozenset
			#complex #NoneType #range #slice ) @env0:do: [:name | | of |
				of := IdentityKeyValueDictionary @env0:new.
				{ Unicode7. Unicode16. Unicode32. SmallInteger. LargeInteger. SmallDouble.
					Float. Boolean. ByteArray. OrderedCollection. NoneType. Interval.
					(Python @env0:at: #bytearray). (Python @env0:at: #tuple).
					(Python @env0:at: #PyDict). (Python @env0:at: #set).
					(Python @env0:at: #frozenset). (Python @env0:at: #complex).
					(Python @env0:at: #slice) } @env0:do: [:each |
						of @env0:at: each put: #unknown].
				answers @env0:at: (Python @env0:at: name) put: of].
		temps @env0:at: #'GrailBuiltinTypeAnswers' put: answers.
		answers]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___callerFrameOutsideBuiltins___ [
	"The innermost live Python frame that is not this module's own, or nil: the
	frame whose names a builtin called with no namespace reads.

	By the method's class rather than the frame's name, since a program may
	well name a function of its own ``eval'' or ``exec''."

	| frame meth |
	frame := BaseException @env0:___liveFrameChain___.
	[(frame == nil or: [frame == None]) ifTrue: [^ nil].
	meth := frame @env0:dynamicInstVarAt: #'___liveMethod___'.
	meth @env0:notNil and: [meth @env0:inClass @env0:== self @env0:class]]
		@env0:whileTrue: [frame := frame @env0:dynamicInstVarAt: #'f_back'].
	^ frame

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___callSelector___: aSelector isOwnIn: aClass [
	"Does aClass answer aSelector with a call of its own?  Not when the method
	is PythonInstance's forwarder or object's raiser, which every object
	inherits, nor when it exists only to refuse the call: classmethod's
	(<grailProtocolRefusal>), which raises CPython's ``'classmethod' object is
	not callable'' -- CPython gave staticmethod a tp_call in 3.10 and left
	classmethod without one (Objects/funcobject.c:1699, cm_type's tp_call 0),
	so ``callable(classmethod(f))'' is False."

	| owner method |
	owner := aClass @env0:whichClassIncludesSelector: aSelector environmentId: 1.
	(owner == nil or: [owner == PythonInstance or: [owner == object]]) ifTrue: [^ false].
	method := owner @env0:compiledMethodAt: aSelector environmentId: 1 otherwise: nil.
	^ method @env0:isNil
		or: [(method @env0:pragmas @env0:anySatisfy: [:pragma |
			pragma @env0:keyword == #grailProtocolRefusal]) @env0:not]

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___checkDuplicateGrouping___: spec at: i first: firstChar [
	"A SECOND grouping char right after the first is its own diagnosis, not
	trailing junk, and CPython's two messages are exact.  The same char twice
	reads as ``grouping + presentation type'' -> ``Cannot specify ',' with ','.''
	(invalid_thousands_separator_type); a MIXED pair is caught by the
	underscore/comma parse itself -> ``Cannot specify both ',' and '_'.''  Grail
	let both fall through to the type check, whose generic ``Invalid format
	specifier'' matched neither.  Applies at BOTH grouping positions -- before
	the dot and after the precision -- so ``{:,_}'' and ``{:.,_f}'' agree."

	(i @env0:> spec @env0:size) ifTrue: [^ self].
	(#($, $_) @env0:includes: (spec @env0:at: i)) ifFalse: [^ self].
	(spec @env0:at: i) @env0:= firstChar
		ifTrue: [
			^ ValueError ___signal___: ('Cannot specify ''' @env0:,
				(String @env0:with: firstChar) @env0:, ''' with ''' @env0:,
				(String @env0:with: firstChar) @env0:, '''.')].
	^ ValueError ___signal___: 'Cannot specify both '','' and ''_''.'

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___checkGrouping___: aGroupingChar with: aType [
	"CPython's rule for a thousands separator (Python/formatter_unicode.c:
	330-357): ',' and '_' go with d e f g E G % F or no type, and '_' also with
	b o x X, where it groups every four digits.  Anything else is ``Cannot
	specify ',' with 'x'.''  aType is the presentation type the value's
	formatter would use, so a str passes 's' for an absent one.  Grail grouped
	``format(1234567890, ',x')'' into '4996,02d2' and ignored a separator on a
	str or an int's 'c'."

	aGroupingChar == nil ifTrue: [^ self].
	(aType == nil or: [#($d $e $f $g $E $G $% $F) @env0:includes: aType]) ifTrue: [^ self].
	(aGroupingChar @env0:= $_ and: [#($b $o $x $X) @env0:includes: aType]) ifTrue: [^ self].
	^ ValueError ___signal___: ('Cannot specify ''' @env0:,
		(String @env0:with: aGroupingChar) @env0:, ''' with ''' @env0:,
		(String @env0:with: aType) @env0:, '''.')

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___checkIntegerPresentation___: aParsedSpec [
	"What CPython's format_long_internal refuses before it formats an int
	(Python/formatter_unicode.c:982-1010): a precision, a ``z'', and for 'c' a
	sign -- an explicit '-' included -- or '#'.  Grail ignored all four:
	``format(3, '.2')'' was '3' and ``format(65, '+c')'' was 'A'."

	(aParsedSpec @env0:at: 7) == nil ifFalse: [
		^ ValueError ___signal___: 'Precision not allowed in integer format specifier'].
	(aParsedSpec @env0:at: 10) == true ifTrue: [
		^ ValueError ___signal___:
			'Negative zero coercion (z) not allowed in integer format specifier'].
	(aParsedSpec @env0:at: 8) @env0:= $c ifFalse: [^ self].
	(aParsedSpec @env0:at: 12) == true ifTrue: [
		^ ValueError ___signal___: 'Sign not allowed with integer format specifier ''c'''].
	(aParsedSpec @env0:at: 4) == true ifTrue: [
		^ ValueError ___signal___:
			'Alternate form (#) not allowed with integer format specifier ''c''']

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___checkMinMaxKeywords___: kwargs positional: positional lessThan: pickSmaller [
	"min/max take exactly two keywords, and CPython refuses the rest by
	name.  It also refuses ``default'' when the call passes SEVERAL
	positionals: ``max(1, 2, default=None)'' asks for a fallback for an
	empty sequence, and a call with two arguments has no empty sequence to
	fall back from -- so it is a mistake, not a no-op.  Grail read the
	keywords it knew and ignored anything else, so both spellings quietly
	answered 2 (test_builtin test_max / test_min)."

	| name |
	(kwargs @env0:isNil or: [kwargs @env0:isEmpty]) ifTrue: [^ self].
	name := pickSmaller @env0:ifTrue: ['min'] @env0:ifFalse: ['max'].
	kwargs @env0:keysDo: [:k |
		((k @env0:asString @env0:= 'key')
			or: [k @env0:asString @env0:= 'default']) ifFalse: [
				^ TypeError ___signal___: (name
					@env0:, '() got an unexpected keyword argument '''
					@env0:, k @env0:asString @env0:, '''')]].
	((kwargs @env0:includesKey: 'default')
		and: [positional @env0:size @env0:> 1]) ifTrue: [
			^ TypeError ___signal___: ('Cannot specify a default for '
				@env0:, name
				@env0:, '() with multiple positional arguments')].
	^ self

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___checkPresentationType___: aParsedSpec in: someCodes [
	"Refuse a presentation type the value's formatter does not have --
	someCodes are the ones it has -- as each of CPython's formatters does right
	after the parse (Objects/longobject.c, floatobject.c, unicodeobject.c,
	complexobject.c, through Python/formatter_unicode.c's
	unknown_presentation_type), naming the value's type: ``bool'', or a
	subclass's own name, where Grail named the formatter's."

	| type |
	type := aParsedSpec @env0:at: 8.
	(type == nil or: [someCodes @env0:includesValue: type]) ifTrue: [^ self].
	^ ValueError ___signal___: (self ___unknownFormatCode___: type typeName: (aParsedSpec @env0:at: 13))

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___checkStarImportName___: aName of: aModule fromAll: fromAll [
	"Raise CPython's TypeError when aName, which ``from X import *'' is about to
	bind, is not a str (#3509).  CPython's import-all checks every name: an
	item of X.__all__ (fromAll) is ``Item in X.__all__ must be str, not
	bytes'', a key of X's namespace ``Key in X.__dict__ must be str, not
	bytes''.  The names before it are already bound.  Grail turned such a name
	into its Smalltalk printString, so exec raised an AttributeError naming
	'aByteArray', and a module-level import skipped it silently.

	A str subclass is a str, as PyUnicode_Check says (___isPyStr___)."

	| modname |
	(aName @env0:___isPyStr___) ifTrue: [^ self].
	modname := aModule @env1:___pyAttrLoad___: #'__name__'.
	(modname @env0:___isPyStr___) ifFalse: [
		^ TypeError @env1:___signal___: 'module __name__ must be a string, not '
			@env0:, (self ___pyTypeNameOf___: modname) @env0:asString].
	^ TypeError @env1:___signal___: (fromAll ifTrue: ['Item in '] ifFalse: ['Key in '])
		@env0:, modname @env0:asString
		@env0:, (fromAll ifTrue: ['.__all__'] ifFalse: ['.__dict__'])
		@env0:, ' must be str, not '
		@env0:, (self ___pyTypeNameOf___: aName) @env0:asString

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___checkStringPresentation___: aParsedSpec [
	"What CPython's format_string_internal refuses, in its order
	(Python/formatter_unicode.c:874-901): a sign -- a space has its own
	message -- then a ``z'', then '#'.  The '=' alignment it refuses next is
	___formatStrValue___:parsed:'s, which has to tell a written '=' from the
	'0' flag's default.  Grail formatted ``format('abc', '+')'' as 'abc'."

	(aParsedSpec @env0:at: 12) == true ifTrue: [
		^ ValueError ___signal___: ((aParsedSpec @env0:at: 3) @env0:= (Character @env0:space)
			ifTrue: ['Space not allowed in string format specifier']
			ifFalse: ['Sign not allowed in string format specifier'])].
	(aParsedSpec @env0:at: 10) == true ifTrue: [
		^ ValueError ___signal___:
			'Negative zero coercion (z) not allowed in string format specifier'].
	(aParsedSpec @env0:at: 4) == true ifTrue: [
		^ ValueError ___signal___: 'Alternate form (#) not allowed in string format specifier']

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___classBodyLocals___: thunkPairs forClass: aClass [
	"Backing for the CLASS-BODY locals()/vars() rewrite (CallAst >>
	___emitClassBodyLocalsWith___:): the class namespace as it stands at the
	call, as a ClassBodyLocals, so a write through it binds a class attribute.

	CPython's answer is the namespace itself, so it lists every name the body
	has bound so far, in the order the body first bound it.  Two sources make
	that up here, because Grail's class body is not a namespace:

	  * the NAMES and their ORDER come from the class's binding record
	    (object >> ___classBodyBindingOrder___), which every class-body binding
	    adds to as it runs: a statement's store, a def, a nested class, a store
	    inside a ``try'', ``for'' or ``except'', a write through an earlier
	    locals(), and a ``del'' taking one out again;
	  * the VALUES come from thunkPairs -- {name. [read]} for each name a
	    statement before the call binds, the read codegen compiles for that
	    name, which knows what a def or a nested class reads as -- and, for a
	    name no statement before the call binds, from the class's own holder,
	    where every other class-body binding lands.

	A thunk runs only for a name the record lists, so a name the body has
	deleted is not read at all: the read would fall through to a module global
	of the same name, or answer nothing, an attribute's accessor being gone.

	A metaclass's __prepare__ namespace, when the class statement has one and
	it is a dict (enum.EnumDict is), already holds every binding in CPython's
	order, and CPython's locals() IS that namespace: so its keys are the names,
	including the ones __prepare__ seeded it with, which no class-body binding
	made, and their value is the namespace's own.

	With no record -- no class body of aClass is running -- the thunks are run
	in turn and every bound one kept, which is what ___buildClassBodyLocals___:
	forClass: answered.

	The entries go in BEFORE the class is bound, which is what keeps seeding
	from writing through: ClassBodyLocals >> __setitem__ is the inherited dict
	store until ___grailBindClass___ runs."

	| d order thunks ns nsKeys |
	d := ClassBodyLocals ___new___.
	order := aClass ___classBodyBindingOrder___.
	ns := aClass ___grailPendingNamespace___.
	(order ~~ nil and: [ns ~~ nil and: [ns @env0:isKindOf: PyDict]]) ifTrue: [
		nsKeys := IdentityKeyValueDictionary @env0:new.
		order := OrderedCollection @env0:new.
		ns @env0:keysDo: [:k |
			(k @env0:isKindOf: CharacterCollection) ifTrue: [
				order @env0:add: k @env0:asString @env0:asSymbol.
				nsKeys @env0:at: k @env0:asString @env0:asSymbol put: k]]].
	"A mapping that is NO dict -- a UserDict, any collections.abc.Mapping -- is
	CPython's locals() all the same, so its keys are the names too, the ones
	__prepare__ put there first (#2841).  Asked through keys(), as dict(ns)
	asks it; a mapping without one keeps the binding record's names."
	(order ~~ nil and: [ns ~~ nil and: [(ns @env0:isKindOf: PyDict) @env0:not]]) ifTrue: [
		| keys |
		keys := [list @env1:__new__: (ns @env1:keys)]
			@env0:on: AbstractException do: [:ex |
				(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
				ex @env0:return: nil].
		keys == nil ifFalse: [
			nsKeys := IdentityKeyValueDictionary @env0:new.
			order := OrderedCollection @env0:new.
			keys @env0:do: [:k |
				(k @env0:isKindOf: CharacterCollection) ifTrue: [
					order @env0:add: k @env0:asString @env0:asSymbol.
					nsKeys @env0:at: k @env0:asString @env0:asSymbol put: k]]]].
	order == nil
		ifTrue: [
			thunkPairs @env0:do: [:pair | | v |
				v := (pair @env0:at: 2) @env0:value.
				v == nil ifFalse: [
					d __setitem__: ((pair @env0:at: 1) @env0:asUnicodeString) _: v]]]
		ifFalse: [
			thunks := IdentityKeyValueDictionary @env0:new.
			thunkPairs @env0:do: [:pair |
				thunks @env0:at: (pair @env0:at: 1) @env0:asSymbol put: (pair @env0:at: 2)].
			order @env0:do: [:sym | | thunk v |
				thunk := thunks @env0:at: sym otherwise: nil.
				v := thunk == nil
					ifTrue: [aClass ___classBodyDynamicRead___: sym]
					ifFalse: [thunk @env0:value].
				(v == nil and: [nsKeys ~~ nil]) ifTrue: [
					(nsKeys @env0:at: sym otherwise: nil) ifNotNil: [:k |
						v := (ns @env0:isKindOf: PyDict)
							ifTrue: [ns @env0:at: k otherwise: nil]
							ifFalse: [[ns @env1:__getitem__: k]
								@env0:on: AbstractException do: [:ex |
									(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
									ex @env0:return: nil]]]].
				v == nil ifFalse: [
					d __setitem__: sym @env0:asUnicodeString _: v]]].
	d ___grailBindClass___: aClass.
	^ d

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___codePointsOf___: aString [
	"The code points of a Python str, whichever class is carrying it.

	Grail switches a string holding a lone surrogate to PyStrSurrogate, which
	deliberately answers almost nothing a CharacterCollection does -- not
	asString, not do:, not anySatisfy: -- so every scan of a str that might
	hold one has to come through here or it raises about the wrong thing."

	(aString @env0:isKindOf: PyStrSurrogate) ifTrue: [
		^ Array @env0:withAll: (aString @env0:___codePoints___)].
	^ (1 @env0:to: aString @env0:size) @env0:collect: [:i |
		(aString @env0:at: i) @env0:codePoint]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___compileSourceText___: source filename: aFilename [
	"compile()'s source as text (___sourceTextFor___:what:), with a decoding
	error -- an unknown or non-text encoding, bytes the declared encoding
	cannot read, a BOM beside another declaration, Non-UTF-8 code -- named
	for aFilename, as CPython names it (#2787).  The decoder locates its
	errors knowing only the bytes, so they said ``<string>'' whatever file
	compile() was given.

	The same rule as compile()'s parse errors and as an import's
	(importlib class >> ___compilingFile___:do:): only an error that has a
	line and names ``<string>'' is restamped -- the null-byte refusal has
	neither, in CPython too -- and only for a str name; CPython converts a
	bytes or path-like one, which this does not."

	(aFilename @env0:isKindOf: CharacterCollection) ifFalse: [
		^ self ___sourceTextFor___: source what: 'compile'].
	^ [self ___sourceTextFor___: source what: 'compile']
		@env0:on: SyntaxError
		do: [:ex |
			(importlib @env0:___namesNoFile___: ex) ifFalse: [ex @env0:pass].
			ex @env0:dynamicInstVarAt: #'filename' put: aFilename.
			ModuleAst @env0:___resignalSyntaxError___: ex]

]

{ #category : 'Grail-Console' }
builtins >> ___console___ [
	"The console output sink: the session-local override when one is
	installed (SessionTemps #GrailConsole), else the global Transcript.
	Every console write in this module -- print's default target, input's
	prompt echo, help -- goes through here, and warnings.gs makes the same
	lookup inline.

	The override exists for embedders that capture output per evaluation
	(GemDB's notebook and shell).  They used to REASSIGN the Transcript
	global instead, and that global is a committed SymbolAssociation: the
	reassignment marked the session as needing a commit on every
	evaluation, which gemdb's transaction() entry check then read as the
	user's own pending changes (docs/GemDB_Module.md, session hygiene).
	A SessionTemps write is transient -- capture leaves the session
	exactly as clean as it found it.

	The override is stored BOXED in an Array, for the reason measured at
	stdinProvider:: SessionTemps>>at:put: sends to the value it stores,
	and a streaming override is a ClientForwarder -- a ROOT class that
	forwards even those internal sends to the client, which is not ready
	to answer them (it surfaced as a nil answered into an ifTrue:).
	Array construction and at: are primitives, so the box crosses
	SessionTemps without a single send to its contents.

	A SECOND slot, when present, says what the sink takes: #'utf8' means
	bytes, and every write must encode.  Write through
	___consoleWrite___: rather than sending to this answer directly, or
	non-ASCII output is wrong for such a sink."

	| box |
	box := SessionTemps @env0:current @env0:at: #'GrailConsole' otherwise: nil.
	box == nil ifTrue: [^ Transcript].
	^ box @env0:at: 1

]

{ #category : 'Grail-Console' }
builtins >> ___consoleErrorWrite___: aString [
	"Write text to the console's ERROR channel -- where sys.stderr and
	sys.__stderr__ write (issue #1972).

	The error channel is a SECOND box, SessionTemps #GrailConsoleErr, with the
	#GrailConsole protocol: the sink in slot 1, #'utf8' in slot 2 when it takes
	bytes.  ./grail installs GsFile stderr there, so sys.stderr is fd 2 as in
	CPython; before it, sys.stderr wrote to the one console sink, which is
	fd 1, and warnings, logging and tracebacks all landed on stdout.

	An embedder that installs no error box keeps exactly what it had: the
	error channel falls back to the console, which is the single sink a
	capturing embedder (GemDB's notebook and shell) or a topaz-hosted run
	(run_tests.sh workers, the Transcript) already reads.  One box per channel
	rather than a third slot in the first, so an embedder that knows nothing of
	this is not affected by it."

	| box |
	box := SessionTemps @env0:current @env0:at: #'GrailConsoleErr' otherwise: nil.
	box == nil ifTrue: [^ self ___consoleWrite___: aString].
	^ self ___consoleWrite___: aString box: box

]

{ #category : 'Grail-Console' }
builtins >> ___consoleFlush___: descriptor [
	"Push what is waiting in the console's sink, for the one whose sink is the
	program's own descriptor 1 or 2 (os class >> ___isStandardDescriptor___:).
	No other sink is sent anything (___consoleWrite___:)."

	(os ___isStandardDescriptor___: descriptor) ifFalse: [^ self].
	((SessionTemps @env0:current
		@env0:at: (descriptor @env0:= 2 ifTrue: [#'GrailConsoleErr'] ifFalse: [#'GrailConsole']))
			@env0:at: 1) @env0:flush

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___consoleReadLine___ [
	"One line from the console -- the session's stdin provider when there is
	one, else the gem's own terminal -- or nil at end of file.  input()'s two
	console branches without the prompt, for sys.stdin's readline()
	(PyConsoleStream).  A provider's #interrupt is KeyboardInterrupt here too."

	| provider answer |
	provider := builtins @env0:stdinProvider.
	(provider @env0:== nil) ifFalse: [
		answer := provider @env0:nextLinePrompt: ''.
		answer @env0:== #'interrupt' ifTrue: [
			^ KeyboardInterrupt ___signal___: ''].
		^ answer].
	^ self ___decodeTerminalLine___: (GsFile @env0:stdin @env0:nextLine)

]

{ #category : 'Grail-Console' }
builtins >> ___consoleTextOfBytes___: aByteArray [
	"Bytes as text for a sink that takes characters: UTF-8 when they are, one
	character per byte when they are not.  A byte write to such a sink (a
	WriteStream, a ClientForwarder, the Transcript) has no way to hold a raw
	byte, and an undecodable one must not turn a write into a Smalltalk error
	with no Python meaning -- ___decodeTerminalLine___:'s reason."

	^ [aByteArray @env0:decodeFromUTF8]
		@env0:on: Error do: [:ex | ex @env0:return: (String @env0:withBytes: aByteArray)]

]

{ #category : 'Grail-Console' }
builtins >> ___consoleWrite___: aString [
	"Write text to the console, encoded the way the sink takes it.

	A GsFile takes BYTES.  nextPutAll: writes a Unicode16's code units
	straight through, so ``print(''caf\u00e9 \u2022'')'' to a GsFile
	console emitted UTF-16BE -- a NUL between every ASCII character, and
	U+2022 truncated to its low byte -- while the same print over a
	client stream was right.  It reached a user as a corrupted ASCII-art
	rabbit from GemDB's ``gemdb file.py''.  GsFile answers
	nextPutAsUtf8:, which encodes; a WriteStream and a ClientForwarder
	take characters and do not answer it.

	Which one it is CANNOT be discovered by asking the sink.  A
	streaming embedder installs a ClientForwarder, a ROOT class that
	forwards every send to the client -- ``class'', ``respondsTo:'' and
	``isNil'' included -- as GCI error 2336, which is not a Smalltalk
	exception and so is not catchable here (measured: an on:
	AbstractException around ``forwarder class'' does not run).  A probe
	would therefore turn every print in a streaming session into a
	spurious client stop.  So the EMBEDDER declares it, in the box's
	second slot, and this method never sends to the sink to find out."

	| box |
	box := SessionTemps @env0:current @env0:at: #'GrailConsole' otherwise: nil.
	box == nil ifTrue: [^ Transcript @env0:nextPutAll: aString].
	^ self ___consoleWrite___: aString box: box

]

{ #category : 'Grail-Console' }
builtins >> ___consoleWrite___: aString box: box [
	"Write text to the sink a console box names, encoded the way its second
	slot says the sink takes it -- see ___consoleWrite___: for why the box is
	told and the sink never asked."

	| sink |
	sink := box @env0:at: 1.
	(box @env0:size @env0:> 1 and: [(box @env0:at: 2) @env0:== #'utf8'])
		ifTrue: [^ sink @env0:nextPutAsUtf8: aString].
	^ sink @env0:nextPutAll: aString

]


{ #category : 'Grail-Console' }
builtins >> ___consoleWriteBytes___: aByteArray error: isError [
	"Write BYTES to the console: sys.stdout.buffer and sys.stderr.buffer
	(PyConsoleBufferedWriter, #2764).  The channel is the text write's -- the
	error box when isError and an embedder installed one, else the console box,
	else the Transcript (see ___consoleErrorWrite___:).

	A sink that takes bytes (#'utf8' in the box's second slot: GsFile stdout
	under ./grail) gets them UNCHANGED, so ``sys.stdout.buffer.write(b'\xff')''
	puts one 0xFF byte on fd 1, as CPython does.  A sink that takes characters
	gets them decoded (___consoleTextOfBytes___:).  Either way the write goes
	straight to the sink, as a text write does, so text and bytes reach it in
	the order they were written."

	| box |
	box := isError
		ifTrue: [SessionTemps @env0:current @env0:at: #'GrailConsoleErr' otherwise: nil]
		ifFalse: [nil].
	box == nil ifTrue: [
		box := SessionTemps @env0:current @env0:at: #'GrailConsole' otherwise: nil].
	box == nil ifTrue: [
		^ Transcript @env0:nextPutAll: (self ___consoleTextOfBytes___: aByteArray)].
	(box @env0:size @env0:> 1 and: [(box @env0:at: 2) @env0:== #'utf8'])
		ifTrue: [^ (box @env0:at: 1) @env0:nextPutAll: aByteArray].
	^ (box @env0:at: 1) @env0:nextPutAll: (self ___consoleTextOfBytes___: aByteArray)

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___decExp10Of___: absValue [
	"The EXACT decimal exponent of a non-negative Float: the integer e with
	10^e <= absValue < 10^(e+1) (0 for zero).  Derived from digit COUNTS of the
	exact rational value, so unlike a loop of float divisions it cannot drift."

	| fr num den k |
	absValue @env0:= 0 ifTrue: [^ 0].
	fr := absValue @env0:asFraction.
	num := fr @env0:numerator.
	den := fr @env0:denominator.
	"value >= 1: floor(value) has d digits exactly when 10^(d-1) <= value < 10^d."
	num @env0:>= den ifTrue: [
		^ (num @env0:// den) @env0:printString @env0:size @env0:- 1].
	"value < 1: floor(1/value) having k digits narrows the exponent to -k or
	1-k (10^-k < value <= 10^(1-k)); one exact comparison picks between them."
	k := (den @env0:// num) @env0:printString @env0:size.
	^ ((num @env0:* (10 @env0:raisedTo: k @env0:- 1)) @env0:>= den)
		ifTrue: [1 @env0:- k]
		ifFalse: [0 @env0:- k]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___decodeTerminalLine___: aLine [
	"Decode a line read from the gem's own terminal (the linked-topaz
	branch of input()).

	GsFile stdin answers BYTES.  A terminal sends UTF-8, and nextLine hands
	back a String holding one Character per BYTE, so ``w\u00f6rld'' arrived
	as ``w\u00c3\u00b6rld'' -- and printed straight back out as mojibake.
	Only this branch needs it: a stdin provider (an embedder's shell)
	answers a Unicode string already, and sys.stdin's readline() answers
	whatever the Python object chose to return.

	Undecodable bytes keep the raw line rather than raising.
	decodeFromUTF8 signals an ArgumentError (``carrysize > 0 at end of utf8
	decode'', measured) for anything that is not UTF-8, and a latin-1
	terminal, or one pasted stray byte, must not turn an ordinary input()
	into a Smalltalk error with no Python meaning."

	aLine @env0:== nil ifTrue: [^ nil].
	^ [aLine @env0:decodeFromUTF8]
		@env0:on: Error do: [:ex | ex @env0:return: aLine]

]

{ #category : 'Grail-Private' }
builtins >> ___definesOwnCallProtocol___: anObject [
	"True when anObject's class supplies one of Grail's call entry points
	ITSELF, rather than inheriting the base implementation.  Three are
	inherited by objects that are NOT callable and so can never count:
	PythonInstance's ``value:value:'' and its ``___pyCallValue___:kw:''
	both merely forward to __call__ (raising a TypeError-shaped DNU when
	the class declares none), and object's ``___pyCallValue___:kw:''
	exists only to raise ``not callable''."

	^ (self ___callSelector___: #'value:value:' isOwnIn: anObject @env0:class)
		or: [self ___callSelector___: #'___pyCallValue___:kw:' isOwnIn: anObject @env0:class]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___deleteReflected___: pyName from: target [
	"Take a name the exec'd source deleted out of the caller's mapping
	(Python/bytecodes.c:1536-1553, DELETE_NAME): through __delitem__ when the
	mapping is not a plain dict, as ___storeReflected___:at:into: stores, and
	quietly when it no longer holds the name -- a ``global'' delete took it
	out of the globals already (NameError class >>
	___deleteDoitGlobal___:scope:).

	Only a dict deletes directly: the env-0 removeKey:ifAbsent: is a
	KeyValueDictionary's, and the other mappings ___isPlainCopyableMapping___:
	accepts have none.  A module's globals() is a PyModuleDict, so
	``exec('del y', globals())'' raised MessageNotUnderstood there -- a
	Smalltalk error no ``except'' catches, which stopped the program (#2378) --
	and so did a view of a doit scope until #2962.  Their __delitem__ takes the
	name out, a slot as well as a dynamic one."

	((target @env0:class @env0:== dict)
		@env0:or: [(target @env0:isKindOf: PyExecGlobals)
		@env0:or: [target @env0:class @env0:== KeyValueDictionary]])
		ifTrue: [target @env0:removeKey: pyName ifAbsent: [nil]]
		ifFalse: [[target @env1:__delitem__: pyName]
			@env0:on: KeyError do: [:ex | ex @env0:return: nil]]

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___digitsAreAllZero___: digits [
	"True when a formatted numeric body carries no significant digit -- ``0'',
	``0.00'', ``0.0e+00'' -- which is how PEP 682's ``z'' decides that a negative
	value has ROUNDED to zero and should shed its sign.  Only the MANTISSA is
	examined: the exponent of ``0.0e+00'' is irrelevant, and ``-1.00e-03'' must
	keep its sign even though the exponent is negative."

	| mantissa ePos |
	digits @env0:isNil ifTrue: [^ false].
	ePos := 0.
	1 @env0:to: digits @env0:size do: [:k |
		(ePos @env0:= 0 and: [#($e $E) @env0:includes: (digits @env0:at: k)])
			ifTrue: [ePos := k]].
	mantissa := ePos @env0:= 0
		ifTrue: [digits]
		ifFalse: [digits @env0:copyFrom: 1 to: ePos @env0:- 1].
	mantissa @env0:do: [:c |
		(c @env0:isDigit and: [c @env0:~= $0]) ifTrue: [^ false]].
	^ true

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___dirOfNamespace___: aMapping [
	"The zero-argument ``dir()'': the names in the caller's scope, SORTED.

	CallAst rewrites the bare call and hands the same namespace locals() would
	answer -- a snapshot dict in a function, the live module view at module
	scope -- so this only has to order the keys.  Sorted because dir() is
	documented to be, and callers compare the result."

	"A LIVE LOCALS MAPPING IS ASKED FOR ITS keys().  ``list(m)'' iterates a
	mapping, and an arbitrary one need not be iterable at all -- CPython's
	dir() calls keys() explicitly, which is why test_general_eval's M can
	define keys() returning list('xyz') while its __getitem__ knows only 'a'
	and dir() answers xyz.  The two need not agree, and dir() reports the
	keys.

	keys() RETURNING A NON-SEQUENCE is CPython's TypeError, raised by trying
	to build the list from it rather than by a check here, so the message is
	the one the object's own shape produces."
	(self ___isPlainCopyableMapping___: aMapping) ifFalse: [
		(self ___respondsToPythonName___: aMapping named: #'keys') ifTrue: [
			^ self sorted: (list @env1:__new__: (aMapping @env1:keys))]].
	^ self sorted: (list @env1:__new__: aMapping)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___doitGlobalsCurrent___: aMapping [
	"aMapping -- the globals a function or class made by exec() reports as
	``__globals__'' (ExecBlock >> ___pyDoitGlobals___:, ___doitGlobalsMapping___:)
	-- brought up to date first.

	exec() into one plain dict runs in a scope linked from that dict
	(___execScopeFor___:), and what it binds reaches the dict only when it
	returns.  CPython's dict IS the namespace, so a function read during the
	exec sees everything bound so far: ``typing.get_type_hints(f)'' on the
	exec's next line resolves f's string annotations in it (test_future_stmt
	test_get_type_hints_on_func_with_variadic_arg).  So the scope's bindings are
	written into the dict here, as the exec's own reflect-back will write them.

	ONLY THE BINDINGS THAT CHANGED IN THE SCOPE.  The link's third element is
	what the scope held when it last matched the dict: after the exec seeded
	it, and again after the reflect-back (___noteExecScopeReflected___:for:).
	A binding still identical to that was not made since, and the dict's value
	wins, whatever it is now.  Comparing with the dict instead wrote the scope
	back over everything the caller did to the dict once the exec was over:
	after ``exec(src, ns); ns['x'] = 2'', merely reading
	``ns['f'].__globals__'' put the old x back, and a ``__builtins__'' the
	caller replaced came back as the real builtins, which is what
	inspect.getclosurevars then reported (test_inspect's
	test_builtins_as_dict and test_builtins_as_module, #3150).  What is written
	here is recorded the same way, so a ``global'' write that reached the dict
	through one read does not come back over a later store through the next.

	A name written here and deleted since leaves the dict here as well
	(___reflectDeletionsOf___:into:, #3516).

	Only that linked case.  The three-argument and live-mapping forms bind into
	their locals, and the globals mapping they were handed is the namespace
	already.

	The mapping may be a module's ``__dict__'', which is no dictionary, so it is
	read with at:ifAbsent:, which both answer.  at:otherwise: raised
	MessageNotUnderstood there, from ``f.__globals__'' or a ``globals()''
	inside f, for any function an ``exec(src, m.__dict__)'' made."

	| link scope snapshot |
	link := [aMapping @env0:dynamicInstVarAt: #'___grailExecScope___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	((link @env0:isKindOf: Array)
		@env0:and: [(link @env0:size @env0:>= 2) @env0:and: [(link @env0:at: 1) @env0:== aMapping]])
			ifFalse: [^ aMapping].
	scope := link @env0:at: 2.
	snapshot := (link @env0:size @env0:>= 3) ifTrue: [link @env0:at: 3] ifFalse: [nil].
	scope @env0:keysAndValuesDo: [:key :value |
		((value @env0:~~ nil)
			@env0:and: [(NameAst @env0:___isDoitHandle___: key) @env0:not])
				@env0:ifTrue: [
					((snapshot @env0:notNil) @env0:and: [(snapshot @env0:at: key otherwise: nil) @env0:== value])
						@env0:ifFalse: [ | pyName |
							pyName := NameAst @env0:doitScopeNameToPythonName: key.
							((aMapping @env0:at: pyName ifAbsent: [nil]) @env0:== value)
								@env0:ifFalse: [self ___storeReflected___: value at: pyName into: aMapping].
							snapshot @env0:ifNotNil: [:s | s @env0:at: key put: value]]]].
	self ___reflectDeletionsOf___: scope into: aMapping.
	^ aMapping

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___doitGlobalsMapping___: aScope [
	"The globals mapping a class made by a doit records, so that its methods'
	``__globals__'' answers it (UnboundMethod >> __globals__): the mapping
	exec() or eval() was handed, which they hang on the scope
	(___execScopeFor___:, ___freshExecScopeOver___:), and otherwise what
	globals() would answer (___doitGlobalsView___:).

	CPython's __globals__ is that very dict, ``C.m.__globals__ is ns''.  The
	view it used to record is the doit's SymbolDictionary, whose type showed
	in Python and which never saw a key the caller added to the dict after the
	exec (#2783).  A function the doit defines is stamped with the same mapping
	(ExecBlock >> ___pyDoitGlobals___:)."

	| globals |
	globals := [aScope @env0:dynamicInstVarAt: #'___grailExecGlobals___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	globals @env0:isNil ifFalse: [^ globals].
	^ self ___doitGlobalsView___: aScope

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___doitGlobalsModuleName___: aScope [
	"The ``__name__'' a DOIT's globals hold, or nil when they hold none --
	what CPython stamps as the ``__module__'' of a function defined there
	(Objects/funcobject.c:181-186), and what a class statement there reads
	before falling back to builtins (___doitModuleName___:).

	The GLOBALS, not the merged scope -- hence ___doitGlobalsView___:.  A
	globals mapping read LIVE (a dict subclass; see _exec:) is not seeded into
	the scope at all, so its storage is asked directly while it is parked.

	The view a three-argument exec or eval parks is the globals mapping itself
	(___doitGlobalsViewFor___:), whose keys are strs, so it is asked with one."

	| view live |
	"The parked view or the scope, as ___doitGlobalsView___: answered before it
	answered the exec's mapping: the scope already holds every binding, and
	bringing the mapping up to date for each def the doit runs would cost a
	pass over the scope apiece."
	view := aScope @env0:at: #'___pyGlobalsView___' otherwise: aScope.
	view @env0:~~ aScope ifTrue: [
		(view @env0:isKindOf: module) ifTrue: [view := PyModuleDict @env0:on: view].
		((view @env0:isKindOf: PyDict) @env0:or: [view @env0:isKindOf: PyInstanceDict])
			ifTrue: [^ view @env0:at: '__name__' ifAbsent: [nil]]].
	^ view @env0:at: #'__name__' ifAbsent: [
		live := self ___grailLiveGlobals___.
		live @env0:isNil
			ifTrue: [nil]
			ifFalse: [live @env0:at: '__name__' ifAbsent: [nil]]]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___doitGlobalsView___: aScope [
	"What ``globals()'' answers inside a doit: the globals-only view that
	_exec:/_eval: parked when they were handed a SEPARATE ``locals'' mapping,
	or the scope itself -- which is its own globals -- when they were not.

	Two questions shared one dictionary, and must not share it in this case.
	``___pyGlobals___'' is the STORAGE handle: codegen names a global-declared
	slot through it, for the read AND the write, because a bare identifier
	there can be captured by an enclosing block temp.  ``globals()'' is a
	VIEW.  Pointing the storage handle at a globals-only copy separated a
	``global x'' write from its read and the name ceased to exist
	(GlobalDeclarationScopeTestCase's three-argument exec), so the view gets a
	key of its own and the storage handle is left alone.

	Otherwise, ONCE THE EXEC HAS RETURNED, THE MAPPING EXEC() OR EVAL() WAS
	HANDED, brought up to date with what the scope has bound
	(___doitGlobalsCurrent___:).  That is what ``f.__globals__'' answers for
	a function the doit defines, and what a frame of it answers as f_globals
	(BaseException class >> ___doitNamespacesFor___:).  CPython's globals()
	there IS that dict, and ``g['f']() is g'' for an f that returns
	globals() (#3449).  It answered a view of the scope, which was neither: a
	dict with the same keys, whose stores reached the scope and never the
	dict.

	WHILE AN EXEC INTO THE SCOPE RUNS, the scope itself, as before
	(___execRunsIn___:).  The names its source binds are slots of the scope,
	and a store into the dict reaches a slot only at the next exec into it
	(#2622).  So ``globals()['__conditional_annotations__'] = 0'' in the body
	was not seen by the annotation on the next line
	(test_type_annotations test_conditional_annotations_rebound), and an
	``exec(src, globals())'' there no longer ran in the outer exec's scope
	(#2962): what it bound was written into the dict, and the outer source's
	``del'' of it never reached the dict.  The scope is where those stores
	have to land.

	Answering aScope when there is neither is what keeps every other doit --
	the REPL, an embedder's evaluateSource: -- on exactly the path it was on
	before."

	| given |
	(aScope @env0:at: #'___pyGlobalsView___' otherwise: nil)
		@env0:ifNotNil: [:parked | ^ parked].
	given := [aScope @env0:dynamicInstVarAt: #'___grailExecGlobals___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	"A dict exec() runs in is a live view of the scope, so it is the answer at
	any time, as in CPython (#2767)."
	(self ___isViewOf___: aScope mapping: given) ifTrue: [^ given].
	(self ___execRunsIn___: aScope) ifTrue: [^ aScope].
	given @env0:isNil ifTrue: [^ aScope].
	^ self ___doitGlobalsCurrent___: given

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___doitGlobalsViewFor___: aGlobals [
	"What _exec: and _eval: park for globals() when they are handed a separate
	``locals'' mapping (___doitGlobalsView___:).

	CPython's globals() there is the globals mapping itself: ``exec(src, g,
	l)'' sees g, and a write through globals() is in g at once.  So a dict, a
	module's ``__dict__'' or another instance dict is parked as itself, and
	PyModuleDict class >> on: answers it unwrapped; a module is parked as
	itself and viewed as its ``__dict__''.

	It used to be a copy of the globals, seeded when the call began and never
	written back, so everything bound through it was lost (#3007):
	``exec('inner = 1', globals())'' inside ``exec(src, g, l)'' bound
	``inner'' into the copy, and neither g nor the outer source saw it.  Now
	the inner exec binds into g, and a free name in the outer source that
	misses the scope is read from g (NameError class >>
	___resolveDoitGlobal___:scope:).

	Anything else, which nothing Python makes, still gets that copy."

	| copy |
	((aGlobals @env0:isKindOf: PyDict)
		@env0:or: [(aGlobals @env0:isKindOf: PyInstanceDict)
		@env0:or: [aGlobals @env0:isKindOf: module]]) ifTrue: [^ aGlobals].
	copy := SymbolDictionary @env0:new.
	self ___seedDoitScope___: copy from: aGlobals.
	^ copy

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___doitLocalsView___: aScope [
	"What ``locals()'' -- and the bare ``dir()'' built on it -- answers inside
	a doit.

	When exec()/eval() was handed a LIVE locals mapping, it answers THAT
	OBJECT, not a view of it.  CPython's contract is identity, not contents:
	``eval('locals()', g, m)'' IS m, and test_general_eval compares it with a
	mapping that defines no __eq__, so anything but the object itself fails
	however right its contents are.

	A SEPARATE LOCALS MAPPING exec()/eval() could copy is answered as itself
	too, brought up to date first (#2736).  The doit runs in one scope with the
	locals laid over the globals, which is the right LOOKUP order and the wrong
	answer here: ``exec(code, g, l)'' has ``locals()'', ``vars()'' and a bare
	``dir()'' list l alone, and ``locals() is l''.  So what the body has bound
	so far is written into l now, as the reflect-back at the end of the run
	would write it (___reflectDoitLocalsNow___:record:), and l is answered.
	_exec: and _eval: leave what that needs on the scope for the length of
	the call (___grailDoitLocals___).

	Otherwise what globals() answers (___doitGlobalsView___:): at module level
	``locals() is globals()'' -- the scope, wrapped as a live namespace view,
	while the exec runs, and the mapping exec() was handed once it has
	returned (#3449)."

	| live record |
	live := self ___grailLiveLocals___.
	live @env0:isNil ifFalse: [^ live].
	record := [aScope @env0:dynamicInstVarAt: #'___grailDoitLocals___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	record @env0:isNil ifFalse: [^ self ___reflectDoitLocalsNow___: aScope record: record].
	^ PyModuleDict @env0:on: (self ___doitGlobalsView___: aScope)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___doitModuleName___: aScope [
	"What a class statement in a DOIT stamps as ``__module__'': the value of
	``__name__'', looked up in the globals and then in builtins.

	CPython opens every class body with ``__module__ = __name__'', an ordinary
	name read, so ``exec('class C: pass', {'__name__': 'named'})'' makes a
	C.__module__ of 'named' -- and globals with no ``__name__'' fall through
	to builtins.__name__, which is 'builtins'.  A MODULE's class statement
	knows its name at compile time and keeps the literal; a doit's scope is
	only known when it runs (GemTalk/Grail#1170).

	The GLOBALS, not the merged scope: the class body's own namespace stands
	where a locals mapping would, so exec()'s third argument is never
	consulted -- see ___doitGlobalsModuleName___:."

	^ (self ___doitGlobalsModuleName___: aScope) ifNil: ['builtins']

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___doitNamespacesOfCaller___: aFrame [
	"{globals. locals} of a frame of source that exec() or eval() is running, or
	nil when aFrame -- { receiver. temporaries. method } -- is no such frame.

	Its globals() and, at the source's top level, its locals() are the doit's
	own.  A function the source defines has its temporaries for locals, as a
	module's has (___grailCallerExecNamespaces___)."

	| scope globalsView |
	scope := [ModuleAst @env0:___doitScopeFor: (aFrame @env0:at: 3)]
		@env0:on: Error do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: nil].
	scope @env0:isNil ifTrue: [^ nil].
	globalsView := self ___evalGlobalsFor___: (self ___doitGlobalsView___: scope).
	^ Array @env0:with: globalsView
		with: ((ModuleAst @env0:___isDoitMethod___: (aFrame @env0:at: 3))
			ifTrue: [self ___doitLocalsView___: scope]
			ifFalse: [self ___evalScopeFor___: nil locals: (aFrame @env0:at: 2)])

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___doitScopeOfTopLevelFrame___: aFrame [
	"The scope of the source exec() or eval() is running, when aFrame is its
	top level, a block of it included; nil for a function's frame, a class
	body's and a module's."

	(((sys @env0:___instance___) ___frameName___: aFrame) @env0:= '<module>')
		ifFalse: [^ nil].
	^ [ModuleAst @env0:___doitScopeFor: (aFrame @env0:dynamicInstVarAt: #'___liveMethod___')]
		@env0:on: Error do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: nil]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___doitScopeViewedBy___: aMapping [
	"The doit scope aMapping is a view of, or nil.

	Inside ``exec(outer, g)'', globals() answers a view of the scope the outer
	source runs in (PyModuleDict over its SymbolDictionary), not g: g sees what
	the source binds only when the exec returns, and globals() has to be live.
	In CPython that call answers g, so an ``exec(src, globals())'' there runs
	in the outer namespace.  Handed the view, Grail ran src in a scope of its
	own, seeded from the view, and its reflect-back wrote each binding as a
	dynamic instVar of the outer scope's SymbolDictionary rather than into its
	slot: neither the outer source nor g ever saw it (#2962).

	So such an exec runs in the viewed scope itself (___execScopeFor___:),
	where there is nothing to reflect (___reflectDoitScope___:...), and a
	binding reflected into a view of another doit scope goes through the
	view's own store (___storeReflected___:at:into:).

	A dict exec() has run in is a view of its scope as well, whoever has it
	(PyExecGlobals), and so is the ``__dict__'' of a module made by hand
	(PyExecModule)."

	(aMapping @env0:isKindOf: PyExecGlobals) ifTrue: [
		^ aMapping @env0:___namespace___ @env0:scope].
	(self ___execModuleOf___: aMapping) @env0:ifNotNil: [:m |
		^ m @env0:___execNamespace___ @env0:scope].
	(aMapping @env0:isKindOf: PyModuleDict) ifFalse: [^ nil].
	aMapping @env0:___isDoitScope___ ifFalse: [^ nil].
	^ aMapping @env0:source

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___doitStarImport___: aModule into: aScope [
	"``from X import *'' in a DOIT (exec/eval), with CPython's rule: exactly the
	names in X.__all__ when X defines one -- underscored names included, a
	missing one an AttributeError -- and otherwise every name in X's namespace
	that does not start with an underscore.

	Written into the doit's scope, under each name's doit-scope spelling, which
	is where an assignment in the exec'd body lands: _exec:'s reflect-back
	copies it to the caller's mapping from there.

	A module-level star import is expanded at PARSE time from a literal
	``__all__'' and topped up by module >> ___mergePublicAttrsFrom___:.  A doit
	had only the parse-time half, so a module whose __all__ is not a literal
	bound nothing at all: ``exec('from _collections_abc import *', ns)'' left
	ns empty, because Grail's _collections_abc takes its __all__ from
	collections.abc (test___all__)."

	| all iter done bind |
	"A PACKAGE's __all__ may name a SUBMODULE its __init__ never imported --
	CPython's import-all imports ``package.name'' for each such entry first
	(importlib._bootstrap._handle_fromlist) and only then reads the
	attribute, which is how ``from multiprocessing import *'' binds ``pool''.
	The attempt is made only for a missing attribute of a package; if the
	submodule does not exist either, the read below raises the AttributeError
	CPython raises."
	bind := [:nm | | sym value |
		sym := nm @env0:asString @env0:asSymbol.
		value := [aModule @env1:___pyAttrLoad___: sym]
			@env0:on: AttributeError do: [:ex |
				(all @env0:notNil and: [self ___isPackage___: aModule])
					ifFalse: [ex @env0:pass].
				[self ___import__: { (aModule @env1:___pyAttrLoad___: #'__name__') @env0:asString
						@env0:, '.' @env0:, sym @env0:asString. nil. nil. { '*' }. 0 } kw: nil]
					@env0:on: ImportError do: [:ie | ie @env0:return: nil].
				ex @env0:return: (aModule @env1:___pyAttrLoad___: sym)].
		aScope @env0:at: (NameAst @env0:doitScopeNameFor: sym) put: value].
	all := [aModule @env1:___pyAttrLoad___: #'__all__']
		@env0:on: AttributeError do: [:ex | ex @env0:return: nil].
	all @env0:isNil
		ifTrue: [iter := (aModule @env1:__dict__) __iter__]
		ifFalse: [iter := all __iter__].
	done := false.
	[done] @env0:whileFalse: [
		| nm |
		nm := [iter @env0:___nextOrDrained___] @env0:on: PythonLoopDrained do: [:ex | done := true. ex @env0:return: nil].
		done ifFalse: [
			"Before the underscore test, as in CPython: a non-str key raises
			whatever it spells (#3509)."
			self ___checkStarImportName___: nm of: aModule fromAll: all @env0:notNil.
			(all @env0:notNil
				or: [nm @env0:asString @env0:isEmpty @env0:not
					and: [(nm @env0:asString @env0:at: 1) @env0:~= $_]])
				ifTrue: [bind value: nm]]].
	^ nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___evalGlobalsFor___: moduleOrNil [
	"The globals of a bare eval() or exec() in a function (CallAst >>
	printBareEvalExecOn:): the enclosing module's live view, as globals()
	answers it.  A receiver that is no namespace -- code compiled with no
	module instance -- contributes an empty dict rather than failing.

	A module and a doit's scope are both SymbolDictionaries, and a doit handed
	a dict for its globals names that dict (___doitGlobalsView___:)."

	((moduleOrNil @env0:isKindOf: SymbolDictionary)
		or: [(moduleOrNil @env0:isKindOf: PyDict)
		or: [moduleOrNil @env0:isKindOf: PyInstanceDict]]) ifFalse: [^ dict ___new___].
	^ PyModuleDict @env0:on: moduleOrNil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___evalRunsInScopeOf___: aMapping [
	"Does an eval() with aMapping for both namespaces run in a scope that
	aMapping is a live view of (PyExecGlobals, PyExecModule), as an exec() does?"

	(aMapping @env0:isKindOf: PyExecGlobals) ifTrue: [^ true].
	(aMapping @env0:class @env0:== dict) ifTrue: [^ aMapping @env0:isCommitted @env0:not].
	^ (aMapping @env0:isKindOf: PyModuleDict)
		@env0:and: [PyExecModule @env0:___canAdopt___: aMapping @env0:source]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___evalScopeFor___: moduleOrNil locals: localsDict [
	"One namespace holding the module's globals with the locals laid OVER
	them: locals() in a comprehension at module scope, and what an eval()
	given no namespace runs in when its caller is not a function.  A bare
	eval() or exec() in a function gets the two separately
	(___evalGlobalsFor___:, #3584).

	Only the locals used to be passed, so an expression could read an
	enclosing local but not a module-level name -- eval('date(1, 2, 3)')
	answered `undefined symbol date' even though the module imported it
	(test_roundtrip).  CPython's bare eval() sees the caller's globals AND
	locals, so both belong here, locals last because they shadow.

	A COPY, not the live PyModuleDict view: _eval reflects any bindings the
	expression makes (walrus, etc.) back into whatever it was handed, and
	those must not become real module globals.  This is also why the module
	is read defensively -- the eval()/exec() harness compiles code with no
	real module instance, and a nil or non-module receiver simply
	contributes nothing rather than failing."

	| merged |
	merged := dict ___new___.
	"isKindOf: SymbolDictionary, not isKindOf: module, so a DOIT scope counts
	too: exec/eval compile with no module instance and their globals are the
	symbol-list SymbolDictionary that CallAst passes as ``___pyGlobals___''.
	``module'' is itself a SymbolDictionary subclass (module.gs), so the wider
	test covers both shapes, and PyModuleDict serves either -- see its
	___isDoitScope___.  Still guarded, and still nil-tolerant, for the reason
	above: a non-namespace receiver contributes nothing rather than failing."
	(moduleOrNil @env0:notNil
		@env0:and: [moduleOrNil @env0:isKindOf: SymbolDictionary]) ifTrue: [
		(PyModuleDict @env0:on: moduleOrNil) @env0:keysAndValuesDo: [:k :v |
			merged __setitem__: (k @env0:asString @env0:asUnicodeString) _: v]].
	localsDict @env0:isNil ifFalse: [
		localsDict @env0:keysAndValuesDo: [:k :v |
			merged __setitem__: (k @env0:asString @env0:asUnicodeString) _: v]].
	^ merged

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___execModuleOf___: aMapping [
	"The module aMapping is the ``__dict__'' of, when it is one made by hand that
	exec() has run in (PyExecModule), or nil."

	((aMapping @env0:isKindOf: PyModuleDict)
		@env0:and: [aMapping @env0:source @env0:isKindOf: PyExecModule]) ifFalse: [^ nil].
	aMapping @env0:source @env0:___execNamespace___ @env0:== nil ifTrue: [^ nil].
	^ aMapping @env0:source

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___execRunsIn___: aScope [
	"Whether an exec() or eval() into aScope is running in this session.

	While one runs, globals() and the frames of its code answer the scope
	itself, whose stores reach the names the source binds; once it has
	returned, the mapping exec() was handed (___doitGlobalsView___:,
	BaseException class >> ___doitNamespacesFor___:).

	Kept in SessionTemps rather than on the scope: running is this session's
	state, and the scope of a dict that was committed is shared."

	| running |
	running := SessionTemps @env0:current @env0:at: #'GrailRunningExecScopes' otherwise: nil.
	^ running @env0:notNil @env0:and: [running @env0:includes: aScope]
]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___execScopeEntered___: aScope [
	"aScope's exec() or eval() has started (___execRunsIn___:).  A bag, since
	an exec into one dict can run another into the same dict."

	| st running |
	st := SessionTemps @env0:current.
	running := st @env0:at: #'GrailRunningExecScopes' otherwise: nil.
	running @env0:isNil ifTrue: [
		running := IdentityBag @env0:new.
		st @env0:at: #'GrailRunningExecScopes' put: running].
	running @env0:add: aScope
]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___execScopeFor___: aDict [
	"The doit scope exec() runs in for globals aDict: the one an earlier exec()
	into the same dict left behind, or a new one.

	Kept on the dict itself, so it lives exactly as long as the namespace does
	and no registry has to be swept.  The link names the dict it was made for:
	a COPY of the dict carries the dynamic instVar along, and must not share
	the original's scope, so a link to some other dict is ignored.

	A reused scope is re-seeded by the caller.  Here it only forgets the
	bindings the dict no longer has -- the reflect-back would otherwise write a
	``del g['x']'' straight back -- keeping the handles and the unbound (nil)
	slots compiled code may still reference.  The dict is hung on the scope for
	NameError >> ___resolveDoitGlobal___:scope:, which reads it once the exec
	is over.

	A VIEW OF A DOIT SCOPE is that scope: ``exec(src, globals())'' inside an
	exec runs in the outer exec's namespace, as it does in CPython, where
	globals() there is the outer dict (#2962, ___doitScopeViewedBy___:).  The
	scope keeps the globals mapping the outer exec hung on it.

	A DICT BECOMES SUCH A VIEW, the first time source runs in it (PyExecGlobals),
	and so does the ``__dict__'' of a module made by hand (PyExecModule).  So
	what is below is for the other mappings, an imported module's ``__dict__''
	above all, and for a dict that may not be written or that a database holds
	with a scope from before there was a PyExecGlobals."

	| link scope stale |
	(aDict @env0:isKindOf: PyExecGlobals) ifTrue: [^ aDict @env0:___execScope___].
	((aDict @env0:isKindOf: PyModuleDict)
		@env0:and: [PyExecModule @env0:___adoptForExec___: aDict @env0:source])
			ifTrue: [^ aDict @env0:source @env0:___execScope___].
	(self ___doitScopeViewedBy___: aDict) @env0:ifNotNil: [:viewed | ^ viewed].
	link := [aDict @env0:dynamicInstVarAt: #'___grailExecScope___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(link @env0:isNil @env0:and: [PyExecGlobals @env0:___adopt___: aDict])
		ifTrue: [^ aDict @env0:___execScope___].
	((link @env0:isKindOf: Array)
		@env0:and: [(link @env0:size @env0:>= 2) @env0:and: [(link @env0:at: 1) @env0:== aDict]])
		ifTrue: [
			scope := link @env0:at: 2.
			"WRITES MADE SINCE THE LAST exec FIRST.  A ``global n'' assignment in a
			function this scope's code defined lands in the SCOPE, and reaches the
			dict only through an exec's reflect-back -- so a call made between two
			execs left it in the scope alone, where the re-seed below would
			overwrite it with the dict's older value.  Anything not identical to
			what the last reflect-back left is such a write, and goes to the dict."
			(link @env0:size @env0:>= 3) ifTrue: [ | snapshot |
				snapshot := link @env0:at: 3.
				scope @env0:keysAndValuesDo: [:key :value |
					((value @env0:~~ nil)
						@env0:and: [(snapshot @env0:at: key otherwise: nil) @env0:~~ value])
							@env0:ifTrue: [
								(NameAst @env0:___isDoitHandle___: key)
									@env0:ifFalse: [
										self ___storeReflected___: value
											at: (NameAst @env0:doitScopeNameToPythonName: key)
											into: aDict]]].
				"...and a name deleted since it reached the dict leaves it, or the
				re-seed below would bind it again (#3516)."
				self ___reflectDeletionsOf___: scope into: aDict].
			stale := OrderedCollection @env0:new.
			scope @env0:keysAndValuesDo: [:key :value |
				((value @env0:~~ nil)
					@env0:and: [(NameAst @env0:___isDoitHandle___: key) @env0:not])
						@env0:ifTrue: [
							([aDict @env1:__contains__: (NameAst @env0:doitScopeNameToPythonName: key) @env0:asString]
								@env0:on: AbstractException do: [:ex | ex @env0:return: true]) ___isTruthy___
									@env0:ifFalse: [stale @env0:add: key]]].
			stale @env0:do: [:key | scope @env0:removeKey: key].
			^ scope].
	scope := SymbolDictionary @env0:new.
	[scope @env0:dynamicInstVarAt: #'___grailExecGlobals___' put: aDict.
	 aDict @env0:dynamicInstVarAt: #'___grailExecScope___' put: (Array @env0:with: aDict with: scope)]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	^ scope

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___execScopeLeft___: aScope [
	"aScope's exec() or eval() is over, however it ended (___execRunsIn___:).
	Called from the call's ensure: block, which also runs when it never got
	as far as ___execScopeEntered___:, so a scope that is not there is fine."

	| running |
	running := SessionTemps @env0:current @env0:at: #'GrailRunningExecScopes' otherwise: nil.
	running @env0:isNil ifTrue: [^ self].
	running @env0:remove: aScope ifAbsent: []
]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___execWithClosure___: aCode globals: globalsDict closure: aClosure [
	"``exec(code, globals, closure=cells)'' -- run a def's body with the given
	free-variable cells.

	GRAIL CANNOT RE-ENTER A COMPILED CLOSURE WITH DIFFERENT CELLS: its free
	variables are Smalltalk temps captured when the def ran, so there is
	nothing to substitute into.  What it can do is run the body's SOURCE again
	against a namespace built from the cells, which is why a def with free
	variables carries its body text on its code object.  The observable
	behaviour is CPython's -- the body reads the supplied cells and writes back
	through them -- and the mechanism is different.

	The cells are copied in and written back out rather than read live.  A cell
	is a one-slot box, and the body cannot change WHICH box a name refers to,
	so a copy at entry and a store at exit are indistinguishable from reading
	through it -- and it keeps the namespace an ordinary dict, which is what
	the exec path is built for.

	Every refusal below is CPython's, and there are more refusals than there is
	execution: six of test_exec_closure's nine assertions are TypeErrors about
	a closure that does not match its code object."

	| freevars cells ns result |
	"A STRING SOURCE takes no closure at all, whatever its value."
	(aCode @env0:isKindOf: PyCode) ifFalse: [
		^ TypeError ___signal___:
			'closure can only be used when source is a code object'].
	freevars := [aCode @env1:___pyAttrLoad___: #'co_freevars']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	freevars := freevars @env0:isNil
		ifTrue: [Array @env0:new: 0]
		ifFalse: [Array @env0:withAll: freevars].
	(aClosure @env0:isNil @env0:or: [aClosure @env0:== None]) ifTrue: [
		freevars @env0:isEmpty ifTrue: [
			^ self _exec: { aCode. globalsDict } kw: nil].
		^ TypeError ___signal___: 'code object requires a closure of exactly length '
			@env0:, freevars @env0:size @env0:printString].
	freevars @env0:isEmpty ifTrue: [
		^ TypeError ___signal___: 'cannot use a closure with this code object'].
	"ONE MESSAGE FOR EVERY MALFORMED CLOSURE, and that is CPython's doing, not
	a simplification here.  A LIST of the right length, and a tuple of the
	right length holding a non-cell, both report ``requires a closure of
	exactly length N'' -- the length is what the message names whatever the
	fault was.  Three separate, more descriptive messages read better and are
	wrong.

	A tuple, not any sequence: accepting a list would make
	``closure=list(cells)'' work where CPython refuses it."
	((aClosure @env0:isKindOf: tuple)
		@env0:and: [(Array @env0:withAll: aClosure) @env0:size @env0:= freevars @env0:size])
		ifFalse: [^ self ___refuseClosureLength___: freevars].
	cells := Array @env0:withAll: aClosure.
	cells @env0:do: [:each |
		(self ___isCellObject___: each) ifFalse: [
			^ self ___refuseClosureLength___: freevars]].
	^ self ___runClosureBody___: aCode globals: globalsDict
		freevars: freevars cells: cells

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___fformat___: aValue _: aConversion _: aSpec [
	"One f-string replacement field, as CPython's CONVERT_VALUE then
	FORMAT_SIMPLE / FORMAT_WITH_SPEC run it: apply the conversion (''s'', ''r'',
	''a'', or '''' for none), then answer format(value, spec) -- with an empty
	spec when the field has none, so ``f'{x}''' is ``x.__format__('''')'' and
	not str(x).

	PythonParser >> ___wrapFStringExpr:... emits every field as a call to THIS
	name.  It is not a Python builtin: it exists so that a local or global
	called ``format'', ``str'' or ``repr'' cannot capture the field, as it could
	when the parser emitted calls to those names.

	An exact str with no spec is its own format, which is the common case and
	skips the __format__ dispatch."

	| v |
	v := aValue.
	(aConversion @env0:isEmpty) ifFalse: [
		v := aConversion @env0:= 'r'
			ifTrue: [self repr: v]
			ifFalse: [aConversion @env0:= 'a'
				ifTrue: [self ascii: v]
				ifFalse: [str @env1:__new__: v]]].
	((aSpec @env0:isEmpty) @env0:and: [v @env0:___isExactPyStr___]) ifTrue: [^ v].
	^ self format: v _: aSpec

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___firstInvalidUtf8Index___: bytes [
	"The 1-based index of the byte where bytes stop being valid UTF-8: a
	continuation byte with no lead, a lead not followed by its continuations, an
	overlong or surrogate encoding, or a byte UTF-8 never uses."

	| i n b need lo hi |
	i := 1.
	n := bytes @env0:size.
	[i @env0:<= n] @env0:whileTrue: [
		b := bytes @env0:at: i.
		b @env0:< 16r80
			ifTrue: [i := i @env0:+ 1]
			ifFalse: [
				lo := 16r80.
				hi := 16rBF.
				need := 0.
				(b @env0:between: 16rC2 and: 16rDF) ifTrue: [need := 1].
				(b @env0:between: 16rE0 and: 16rEF) ifTrue: [
					need := 2.
					b @env0:= 16rE0 ifTrue: [lo := 16rA0].
					b @env0:= 16rED ifTrue: [hi := 16r9F]].
				(b @env0:between: 16rF0 and: 16rF4) ifTrue: [
					need := 3.
					b @env0:= 16rF0 ifTrue: [lo := 16r90].
					b @env0:= 16rF4 ifTrue: [hi := 16r8F]].
				need @env0:= 0 ifTrue: [^ i].
				1 @env0:to: need do: [:k |
					| c |
					(i @env0:+ k) @env0:> n ifTrue: [^ i].
					c := bytes @env0:at: i @env0:+ k.
					k @env0:= 1
						ifTrue: [(c @env0:between: lo and: hi) ifFalse: [^ i]]
						ifFalse: [(c @env0:between: 16r80 and: 16rBF) ifFalse: [^ i]]].
				i := i @env0:+ need @env0:+ 1]].
	^ n @env0:max: 1

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___fixedDigits___: absValue precision: precision [
	"Fixed-point digit string for a non-negative Float: 'II.FFF' with
	exactly `precision` fraction digits ('II' when precision = 0).
	Uses EXACT Fraction arithmetic throughout -- ``(absValue * factor)
	rounded'' multiplies in FLOAT space and can itself introduce
	rounding error (the same class of bug float>>__round__:'s rewrite
	fixed), which made format()'s '.Nf' and round(x, N) occasionally
	disagree (test_matches_float_format).  Round-half-to-even, matching
	CPython's correctly-rounded dtoa (formatfloat_testcases.txt:
	'%.0f' of 2.5 -> '2', of 3.5 -> '4')."

	| factor fr num den scaledNum q r ip frac |
	factor := 10 @env0:raisedTo: precision.
	fr := absValue @env0:asFraction.
	num := fr @env0:numerator.
	den := fr @env0:denominator.
	scaledNum := num @env0:* factor.
	q := scaledNum @env0:// den.
	r := scaledNum @env0:- (q @env0:* den).
	((r @env0:* 2) @env0:> den) ifTrue: [q := q @env0:+ 1]
		ifFalse: [((r @env0:* 2) @env0:= den) ifTrue: [(q @env0:even) ifFalse: [q := q @env0:+ 1]]].
	ip := q @env0:// factor.
	frac := q @env0:\\ factor.
	precision @env0:= 0 ifTrue: [^ ip @env0:printString].
	frac := frac @env0:printString.
	[frac @env0:size @env0:< precision] @env0:whileTrue: [frac := '0' @env0:, frac].
	^ (ip @env0:printString) @env0:, '.' @env0:, frac

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___foldAstDebug___: aTree optimize: aLevel [
	"Apply the ast module's ``__debug__'' fold to a tree, and answer it.

	The value follows the optimize level, as CPython's does: True at -1 (the
	interpreter's own, which here is unoptimised) and 0, False from 1 up --
	where asserts go too, which is what __debug__ means.

	The walk lives in Python, beside the node classes it rewrites -- a tree
	walk belongs with the tree -- and this is the one call site outside it.
	A failure answers the tree unchanged rather than raising: compile() was
	asked for an optimised tree and an unoptimised one is a closer answer than
	an exception."

	| astMod |
	astMod := [self ___import__: { 'ast' } kw: nil]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	astMod @env0:isNil ifTrue: [^ aTree].
	^ [(astMod @env1:___pyAttrLoad___: #'__grail_fold_debug__')
		@env1:___pyCallValue___: { aTree. ((aLevel @env0:isKindOf: Integer) @env0:not) @env0:or: [aLevel @env0:< 1] } kw: nil]
		@env0:on: AbstractException do: [:ex | ex @env0:return: aTree]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___foldedAstCopy___: aTree optimize: aLevel [
	"compile(tree, f, mode, flags=PyCF_OPTIMIZED_AST) for a tree: the tree
	folded as ___foldAstDebug___:optimize: folds one, but a NEW tree, as
	CPython's is -- it converts the argument to its C form and back, so no
	node of the answer is the caller's.  Folding the caller's tree in place
	changed it under them, so a second compile of the same tree at another
	optimize level found it folded already, to the first level's value.

	A failure answers the tree unchanged, as ___foldAstDebug___:optimize:
	does."

	| astMod |
	astMod := [self ___import__: { 'ast' } kw: nil]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	astMod @env0:isNil ifTrue: [^ aTree].
	^ [(astMod @env1:___pyAttrLoad___: #'__grail_optimized_copy__')
		@env1:___pyCallValue___: { aTree. ((aLevel @env0:isKindOf: Integer) @env0:not) @env0:or: [aLevel @env0:< 1] } kw: nil]
		@env0:on: AbstractException do: [:ex | ex @env0:return: aTree]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___forgetAbcAnswers___: anAbc [
	"ABCMeta._abc_caches_clear: anAbc's answers have to be found again."

	(SessionTemps @env0:current @env0:at: #'GrailAbcAnswers' otherwise: nil)
		@env0:ifNotNil: [:reg | reg @env0:removeKey: anAbc ifAbsent: []]

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___formatComplexParts___: aComplex parsed: p [
	"``real'' + signed ``imag'' + 'j' for a complex whose spec names a
	presentation type, per CPython's format_complex_internal.  Each part is
	formatted with the TYPE / PRECISION / #-alt only: fill, align and width
	describe the whole result and are applied once by the caller, and applying
	them per part would pad each half separately.

	The imaginary part always shows its sign ('+' forced), which is why it is
	formatted with sign $+ regardless of what the spec asked for; the real part
	keeps the spec's own sign option."

	| rePart imPart reSpec imSpec |
	reSpec := { Character @env0:space. nil. (p @env0:at: 3). (p @env0:at: 4).
		0. (p @env0:at: 6). (p @env0:at: 7). (p @env0:at: 8). (p @env0:at: 9).
		(p @env0:size @env0:>= 10 ifTrue: [p @env0:at: 10] ifFalse: [false]) }.
	imSpec := { Character @env0:space. nil. $+. (p @env0:at: 4).
		0. (p @env0:at: 6). (p @env0:at: 7). (p @env0:at: 8). (p @env0:at: 9).
		(p @env0:size @env0:>= 10 ifTrue: [p @env0:at: 10] ifFalse: [false]) }.
	rePart := self ___formatFloatValue___: aComplex real @env0:asFloat parsed: reSpec.
	imPart := self ___formatFloatValue___: aComplex imag @env0:asFloat parsed: imSpec.
	^ rePart @env0:asString @env0:, imPart @env0:asString @env0:, 'j'

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___formatFloatValue___: value parsed: p [
	"Format a Float per a parsed spec (types f F e E g G % and the
	bare-precision form)."

	| fill align sign alt width grouping precision type neg a digits signStr body suffix exp10 sciParts fracGrouping |
	fill := p @env0:at: 1. align := p @env0:at: 2. sign := p @env0:at: 3.
	alt := p @env0:at: 4. width := p @env0:at: 5. grouping := p @env0:at: 6.
	precision := p @env0:at: 7. type := p @env0:at: 8. fracGrouping := p @env0:at: 9.
	"'n' (locale-aware number format) is valid for a float and behaves like
	'g' -- Grail does not insert locale grouping separators, but the general
	digit format is the same (test_enum _MinimalOutputTests.test_format_specs
	formats a float ReprEnum member with '{:n}')."
	self ___checkGrouping___: grouping with: type.
	self ___checkPresentationType___: p in: 'eEfFgGn%'.
	type @env0:= $n ifTrue: [type := $g].
	"Non-finite values format as their str with sign/width only."
	(value @env0:= value) ifFalse: [
		digits := 'nan'. neg := false]
	ifTrue: [
		"Use the sign bit (not < 0) so -0.0 is recognized as negative."
		neg := value @env0:signBit @env0:= 1.
		a := value @env0:abs.
		a @env0:> 1e300 ifTrue: [
			a @env0:* 0 @env0:= 0 ifFalse: [digits := 'inf']]].
	(digits @env0:notNil and: [#($F $E $G) @env0:includes: type]) ifTrue: [
		digits := digits @env0:asUppercase].
	"A float's digits are generated by exact integer scaling (value * 10^precision),
	and GemStone's LargeInteger tops out near 130144 bits -- about 39000 decimal
	digits -- so ``'%12.*f' % (123456, 1.0)'' blew up with an UNCATCHABLE
	NumericError (``an Integer would exceed 130144 bits'').  CPython does produce
	that 123456-digit string; Grail cannot, so raise the OverflowError CPython
	uses for over-long float conversions instead of dying.  The bound is far above
	any real format and far below the VM's ceiling, leaving room for the value's
	own magnitude (1e100 adds only ~100 digits).  test_format's test_common_format
	passes overflowok=True precisely to allow this."
	(precision @env0:notNil and: [precision @env0:> 30000]) ifTrue: [
		OverflowError ___signal___: 'formatted float is too long (precision too large)'].
	digits == nil ifTrue: [
		suffix := ''.
		type @env0:= $% ifTrue: [
			a := a @env0:* 100.
			suffix := '%'.
			type := $f].
		(type @env0:= $f or: [type @env0:= $F]) ifTrue: [
			digits := self ___fixedDigits___: a
				precision: (precision == nil ifTrue: [6] ifFalse: [precision])]
		ifFalse: [
		(type @env0:= $e or: [type @env0:= $E]) ifTrue: [
			digits := self ___sciDigits___: a
				precision: (precision == nil ifTrue: [6] ifFalse: [precision])
				upper: type @env0:= $E]
		ifFalse: [
			"g / G / bare precision / bare float.  A bare float is repr()'s text,
			as CPython's format_float_short in 'r' mode makes it: GemStone's
			printString writes the exponent without its sign or second digit, so
			``format(1.25e200, '+')'' was '+1.25e200' and ``format(1e16, '')''
			'1e16' (test_types test_float__format__)."
			(type == nil and: [precision == nil]) ifTrue: [
				digits := a __repr__ @env0:asString]
			ifFalse: [
				precision == nil ifTrue: [precision := 6].
				precision @env0:= 0 ifTrue: [precision := 1].
				"CPython's %g renders with '%.<p-1>e' FIRST and then picks
				notation from the exponent it got, so the decision must use the
				exponent AFTER rounding.  Deciding on the pre-rounding one made
				'%.3g' of 999.9 print '1000': the exponent 2 chose fixed
				notation, while rounding to three significant digits actually
				yields 1.00e+03 -- exponent 3 -- and CPython prints '1e+03'."
				sciParts := self ___sciParts___: a precision: precision @env0:- 1.
				exp10 := sciParts @env0:at: 2.
				((exp10 @env0:>= -4) @env0:and: [exp10 @env0:< (type == nil ifTrue: [precision @env0:- 1] ifFalse: [precision])])
					ifTrue: [
						digits := self ___fixedDigits___: a precision: (precision @env0:- 1 @env0:- exp10 @env0:max: 0).
						"'#' (alt form) keeps trailing fraction zeros that plain g/G
						would otherwise strip (test_format_testfile: '%#.4g' of 0.2
						-> '0.2000', not '0.2')."
						alt ifFalse: [digits := self ___stripTrailingZeros___: digits]]
					ifFalse: [
						digits := self ___sciDigitsFromParts___: sciParts upper: type @env0:= $G.
						alt ifFalse: [digits := self ___stripTrailingZeros___: digits]]]]].
		"'#' also forces a decimal point even with zero fraction digits
		('%#.0f' of 0 -> '0.', '%#.0e' of 1 -> '1.e+00', '%#.0g' of 2 ->
		'2.') -- insert it right before any exponent marker (or at the
		very end for f/F/plain g without one) when not already present.
		BEFORE the ``%'' suffix, which follows the point: ``'#.0%''' of 1.0
		is '100.%', not '100%.' (test_types test_float__format__)."
		(alt @env0:and: [(digits @env0:includes: $.) @env0:not]) ifTrue: [
			| ePos2 |
			ePos2 := 0.
			1 @env0:to: digits @env0:size do: [:k |
				((digits @env0:at: k) @env0:= $e or: [(digits @env0:at: k) @env0:= $E]) ifTrue: [ePos2 := k]].
			digits := ePos2 @env0:= 0
				ifTrue: [digits @env0:, '.']
				ifFalse: [(digits @env0:copyFrom: 1 to: ePos2 @env0:- 1) @env0:, '.'
					@env0:, (digits @env0:copyFrom: ePos2 to: digits @env0:size)]].
		digits := digits @env0:, suffix].
	"PEP 682: with ``z'', a value that ROUNDS to zero loses its minus sign, so
	``f'{-0.001:z.2f}''' is ``0.00'' while ``f'{-0.001:z.2e}''' keeps ``-1.00e-03''
	because that one does NOT round to zero.  Testing the produced DIGITS rather
	than the input is what gets both right -- the rounding has already happened
	by here."
	(neg and: [(p @env0:size @env0:>= 10) and: [(p @env0:at: 10) @env0:= true]])
		ifTrue: [
			(self ___digitsAreAllZero___: digits) ifTrue: [neg := false]].
	signStr := self ___signString___: neg sign: sign.
	(grouping @env0:notNil or: [fracGrouping @env0:notNil]) ifTrue: [
		| ePos dotPos mainPart expSuffix ip fp dotStr zeroFillWithGrouping |
		"Split '<int>[.<frac>][e[+-]<exp>]' into its three pieces so the
		integer part and fraction part can be grouped INDEPENDENTLY
		(different separators, and the fraction groups LEFT-to-right
		from the point while the integer part groups RIGHT-to-left from
		it -- test_format's '+.11_e' -> '+1.234_561_234_56e+05' groups
		only the mantissa's fraction digits, never the exponent)."
		ePos := 0.
		1 @env0:to: digits @env0:size do: [:k |
			((digits @env0:at: k) @env0:= $e or: [(digits @env0:at: k) @env0:= $E]) ifTrue: [ePos := k]].
		expSuffix := ePos @env0:= 0 ifTrue: [''] ifFalse: [digits @env0:copyFrom: ePos to: digits @env0:size].
		mainPart := ePos @env0:= 0 ifTrue: [digits] ifFalse: [digits @env0:copyFrom: 1 to: ePos @env0:- 1].
		dotPos := mainPart @env0:indexOf: $..
		ip := dotPos @env0:= 0 ifTrue: [mainPart] ifFalse: [mainPart @env0:copyFrom: 1 to: dotPos @env0:- 1].
		fp := dotPos @env0:= 0 ifTrue: [''] ifFalse: [mainPart @env0:copyFrom: dotPos @env0:+ 1 to: mainPart @env0:size].
		dotStr := dotPos @env0:= 0 ifTrue: [''] ifFalse: ['.'].
		(fracGrouping @env0:notNil and: [fp @env0:notEmpty]) ifTrue: [
			fp := self ___groupDigitsFromLeft___: fp separator: fracGrouping every: 3].
		zeroFillWithGrouping := (align @env0:= $=) and: [grouping @env0:notNil].
		zeroFillWithGrouping
			ifTrue: [
				"CPython merges the sign-aware zero-fill with grouping: the
				synthetic zeros used to reach `width` are grouped together
				WITH the original integer digits as one continuous run, not
				appended after an already-grouped '123_456' (test_format:
				format(x, '021_._f') -> '0_000_123_456.123_456', not
				'000000123_456.123_456').  Grow the un-grouped integer digit
				count k (from its natural size) until grouping it would meet
				or exceed the target width, then group once at that size --
				this mirrors ___formatPadBody___:'s zero-fill for the plain
				(no grouping) case, just solved in digit-count space instead
				of character space because separators add extra characters
				that themselves count toward width."
				| fixedLen target k zeros |
				fixedLen := signStr @env0:size @env0:+ dotStr @env0:size @env0:+ fp @env0:size @env0:+ expSuffix @env0:size.
				target := width @env0:- fixedLen.
				k := ip @env0:size.
				[(k @env0:+ ((k @env0:+ 2) @env0:// 3) @env0:- 1) @env0:< target] @env0:whileTrue: [k := k @env0:+ 1].
				(k @env0:> ip @env0:size) ifTrue: [
					zeros := String @env0:new: k @env0:- ip @env0:size.
					zeros @env0:atAllPut: $0.
					ip := zeros @env0:, ip].
				ip := self ___groupDigits___: ip separator: grouping every: 3]
			ifFalse: [
				grouping @env0:notNil ifTrue: [ip := self ___groupDigits___: ip separator: grouping every: 3]].
		digits := ip @env0:, dotStr @env0:, fp @env0:, expSuffix].
	body := signStr @env0:, digits.
	align == nil ifTrue: [align := $>].
	^ self ___formatPadBody___: body fill: fill align: align
		width: width signLength: signStr @env0:size

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___formatIntValue___: value parsed: p [
	"Format an Integer per a parsed spec.  Float-ish types delegate
	to the float formatter (CPython allows format(3, '.2f'))."

	| fill align sign alt width grouping type digits prefix signStr body groupSize |
	fill := p @env0:at: 1. align := p @env0:at: 2. sign := p @env0:at: 3.
	alt := p @env0:at: 4. width := p @env0:at: 5. grouping := p @env0:at: 6.
	type := p @env0:at: 8.
	self ___checkGrouping___: grouping with: type.
	self ___checkPresentationType___: p in: 'bcdoxXneEfFgG%'.
	(#($e $E $f $F $g $G $%) @env0:includes: type) ifTrue: [
		^ self ___formatFloatValue___: value @env0:asFloat parsed: p].
	self ___checkIntegerPresentation___: p.
	type @env0:= $c ifTrue: [
		body := String @env0:with: (Character @env0:codePoint: value).
		align == nil ifTrue: [align := $<].
		^ self ___formatPadBody___: body fill: fill align: align width: width signLength: 0].
	prefix := ''.
	(type == nil or: [type @env0:= $d or: [type @env0:= $n]]) ifTrue: [
		"A decimal rendering is an int -> str conversion and obeys
		sys.set_int_max_str_digits, as str() does: format(10 ** 4300, 'd')
		and format(10 ** 4300, ',') raise in CPython.  The other bases are
		power-of-two and exempt."
		value ___checkIntStrDigitLimit___.
		digits := value @env0:abs @env0:printString]
	ifFalse: [
		type @env0:= $b ifTrue: [
			digits := value @env0:abs @env0:printStringRadix: 2.
			alt ifTrue: [prefix := '0b']].
		type @env0:= $o ifTrue: [
			digits := value @env0:abs @env0:printStringRadix: 8.
			alt ifTrue: [prefix := '0o']].
		type @env0:= $x ifTrue: [
			digits := (value @env0:abs @env0:printStringRadix: 16) @env0:asLowercase.
			alt ifTrue: [prefix := '0x']].
		type @env0:= $X ifTrue: [
			digits := value @env0:abs @env0:printStringRadix: 16.
			alt ifTrue: [prefix := '0X']]].
	signStr := self ___signString___: value @env0:< 0 sign: sign.
	grouping == nil ifFalse: [
		groupSize := (type == nil or: [type @env0:= $d or: [type @env0:= $n]])
			ifTrue: [3] ifFalse: [4].
		"A SIGN-AWARE ZERO PAD groups its own fill.  Padding afterwards, in
		___formatPadBody___, prepends zeros the grouping never sees, which left
		a ragged leading group -- format(0x0102032a, '039_b') answered
		``000000001_0000_...'' (33 digits, 6 separators) where CPython answers
		``0000_0001_0000_...'' (32 digits, 7).  Both are 39 wide, so only the
		grouping tells them apart."
		(fill == $0 @env0:and: [align == $=]) ifTrue: [
			digits := self ___zeroPaddedForGrouping___: digits
				every: groupSize
				reaching: width @env0:- signStr @env0:size @env0:- prefix @env0:size].
		digits := self ___groupDigits___: digits separator: grouping every: groupSize].
	body := signStr @env0:, prefix @env0:, digits.
	align == nil ifTrue: [align := $>].
	^ self ___formatPadBody___: body fill: fill align: align
		width: width signLength: signStr @env0:size @env0:+ prefix @env0:size

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___formatPadBody___: body fill: fill align: align width: width signLength: signLength [
	"Pad body to width.  align $= keeps the first signLength chars
	(sign and/or 0x prefix) on the left and pads between them and the
	digits."

	| padCount pad left lp rp leftPad |
	width @env0:<= body @env0:size ifTrue: [^ body @env0:asString].
	CharacterCollection ___refuseUnbuildableLength___: width.
	padCount := width @env0:- body @env0:size.
	"atAllPut: answers its ARGUMENT, not the receiver — assign first."
	pad := String @env0:new: padCount.
	pad @env0:atAllPut: fill.
	align @env0:= $< ifTrue: [^ (body @env0:, pad) @env0:asString].
	align @env0:= $^ ifTrue: [
		leftPad := padCount @env0:// 2.
		lp := String @env0:new: leftPad.
		lp @env0:atAllPut: fill.
		rp := String @env0:new: padCount @env0:- leftPad.
		rp @env0:atAllPut: fill.
		^ (lp @env0:, body @env0:, rp) @env0:asString].
	align @env0:= $= ifTrue: [
		left := body @env0:copyFrom: 1 to: signLength.
		^ (left @env0:, pad @env0:, (body @env0:copyFrom: signLength @env0:+ 1 to: body @env0:size)) @env0:asString].
	^ (pad @env0:, body) @env0:asString

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___formatSpecArgument___: aSpec [
	"The spec a built-in __format__ was handed, as the str it must be: CPython
	refuses anything else with ``__format__() argument must be str, not X''.
	Unchecked, ``(3).__format__(None)'' sent #isEmpty to None -- an
	uncatchable Smalltalk error (test_types test_int__format__).  nil is
	Grail's own spelling of no spec, from callers that have none.

	A spec holding a lone surrogate is answered as itself: ___strValue___
	refuses one, and ___formatValue___:spec:typeName: formats through
	placeholders when it sees one (#2883)."

	aSpec == nil ifTrue: [^ ''].
	(aSpec @env0:isKindOf: CharacterCollection) ifTrue: [^ aSpec].
	(aSpec @env0:isKindOf: PyStrSurrogate) ifTrue: [^ aSpec].
	(aSpec @env0:isKindOf: AbstractPyStr) ifTrue: [^ aSpec @env0:___strValue___].
	^ TypeError ___signal___: '__format__() argument must be str, not '
		@env0:, (self ___pyArgTypeName___: aSpec)

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___formatStrValue___: value parsed: p [
	"Format a string per a parsed spec: optional .precision truncation,
	then fill/align/width.  Default alignment is left."

	| fill align width precision type body |
	fill := p @env0:at: 1. align := p @env0:at: 2. width := p @env0:at: 5.
	precision := p @env0:at: 7. type := p @env0:at: 8.
	self ___checkGrouping___: (p @env0:at: 6) with: (type @env0:ifNil: [$s]).
	self ___checkPresentationType___: p in: 's'.
	self ___checkStringPresentation___: p.
	body := value.
	((precision == nil) @env0:not and: [body @env0:size @env0:> precision]) ifTrue: [
		body := body @env0:copyFrom: 1 to: precision].
	align == nil ifTrue: [align := $<].
	"Since 3.10 a '0' before the width gives a str a '0' FILL and leaves its
	default alignment alone -- format('X', '03') is 'X00'.  Only an '=' the spec
	WROTE is refused.  The parser defaulted it to '=' as it does for a number,
	so format('X', '0') raised; slot 11 says which it was."
	(align @env0:= $= and: [(p @env0:size @env0:>= 11) and: [(p @env0:at: 11) == true]])
		ifTrue: [align := $<].
	align @env0:= $= ifTrue: [
		ValueError ___signal___: '''='' alignment not allowed in string format specifier'].
	^ self ___formatPadBody___: body fill: fill align: align width: width signLength: 0

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___formatThroughPlaceholders___: aValue spec: aSpec with: aBlock [
	"format() where the spec, or the str being formatted, holds a lone
	surrogate (#2883).  CPython takes any code point as the FILL, a surrogate
	included -- ``format(7, '\udc80>4')'' is ``'\udc80\udc80\udc807''' -- and
	pads or cuts a str holding them like any other.  The engine works in
	CharacterCollections, which cannot hold a surrogate, so it refused both
	with NotImplementedError.

	This is PyStrSurrogate's placeholder swap (___viaPlaceholders___:...): each
	distinct surrogate in the value and the spec becomes a plane-16 code point
	that neither holds, aBlock formats the copies, and the answer comes back
	with the surrogates restored.  A placeholder is one character, like the
	surrogate it stands for, so the parse, the widths and the precisions are
	the ones CPython computes.

	CPython quotes the spec in two of its refusals, and those are restored too:
	``Invalid format specifier 'x\udc80' ...'' holds the spec itself, and
	``Unknown format code '\xdc80' ...'' writes the code in hex, which the
	engine wrote for the placeholder.  Such a refusal is raised again with the
	restored message; one that quotes no placeholder passes unchanged.  The
	first holds a surrogate, so it is read from ``e.args[0]'': str() of it
	raises until #2976."

	| surrogate operands map inverse hex result message |
	surrogate := (aSpec @env0:isKindOf: PyStrSurrogate) ifTrue: [aSpec] ifFalse: [aValue].
	operands := OrderedCollection @env0:new.
	surrogate @env0:___addStrOperandsIn___: aValue to: operands.
	surrogate @env0:___addStrOperandsIn___: aSpec to: operands.
	map := surrogate @env0:___placeholderMapFor___: operands.
	inverse := Dictionary @env0:new.
	map @env0:keysAndValuesDo: [:k :v | inverse @env0:at: v put: k].
	"___unknownFormatCode___:typeName:'s spelling of a code outside printable ASCII."
	hex := [:cp | '\x' @env0:, (cp @env0:printStringRadix: 16) @env0:asLowercase].
	result := [aBlock @env0:value: (surrogate @env0:___carrierFor___: aValue map: map)
			value: (surrogate @env0:___carrierFor___: aSpec map: map)]
		@env0:on: ValueError
		do: [:ex | | args text |
			args := ex @env1:args.
			((args @env0:size @env0:= 1)
				and: [(args @env0:at: 1) @env0:isKindOf: CharacterCollection])
					ifFalse: [ex @env0:pass].
			text := args @env0:at: 1.
			inverse @env0:keysAndValuesDo: [:placeholder :cp |
				text := text @env0:copyReplaceAll: (hex @env0:value: placeholder)
					with: (hex @env0:value: cp)].
			text := surrogate @env0:___restore___: text inverse: inverse.
			(text @env0:= (args @env0:at: 1)) ifTrue: [ex @env0:pass].
			message := text.
			ex @env0:return: nil].
	message @env0:notNil ifTrue: [^ ValueError ___signal___: message].
	^ surrogate @env0:___restore___: result inverse: inverse

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___formatValue___: value spec: spec [
	"Shared entry point behind int/float/str __format__.  Empty spec
	is str(value); otherwise parse once and dispatch by type."

	^ self ___formatValue___: value spec: spec typeName: (self ___pyTypeNameOf___: value)

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___formatValue___: value spec: spec typeName: aTypeName [
	"___formatValue___:spec:, with the type its errors name given: a
	subclass's instance is formatted by its builtin VALUE, and named by its
	own class, as CPython's tp_name names it."

	| text p |
	text := self ___formatSpecArgument___: spec.
	text @env0:isEmpty ifTrue: [^ value __str__].
	((text @env0:isKindOf: PyStrSurrogate) or: [value @env0:isKindOf: PyStrSurrogate])
		ifTrue: [
			^ self ___formatThroughPlaceholders___: value spec: text
				with: [:v :s | self ___formatValue___: v spec: s typeName: aTypeName]].
	p := self ___parseFormatSpec___: text typeName: aTypeName.
	(value isKindOf: Float) ifTrue: [
		^ self ___formatFloatValue___: value parsed: p].
	(value isKindOf: Integer) ifTrue: [
		^ self ___formatIntValue___: value parsed: p].
	"bool formats as the int it is (bool inherits int.__format__), so
	``f'{True:>6}''' is '     1'; an empty spec is str() above, 'True'."
	(value isKindOf: Boolean) ifTrue: [
		^ self ___formatIntValue___: value __int__ parsed: p].
	(value isKindOf: CharacterCollection) ifTrue: [
		^ self ___formatStrValue___: value @env0:asString parsed: p].
	^ self ___formatStrValue___: (value __str__) parsed: p

]

{ #category : 'Grail-Dynamic Rebinding' }
builtins >> ___forwarderSourceFor___: aSelector name: aString [
	"The source of one forwarder method: same selector as the original,
	body a call of whatever the dynamic slot currently holds, through the
	reflective call protocol so any Python callable works.  The override is
	read at CALL time from ___grailFastOverride___, the fast-path holder's
	association (compiled in as a literal), which is what makes a second
	rebinding (the leaf-function test) visible without recompiling anything."

	| sel n header args slotRead |
	sel := aSelector @env0:asString.
	slotRead := '___grailFastOverride___'.
	(sel @env0:includes: $:) ifFalse: [
		^ sel @env0:, '
	^ ' @env0:, slotRead @env0:, ' @env1:___pyCallValue___: (Array @env0:new) kw: nil'].
	(sel @env0:= ('_' @env0:, aString @env0:, ':kw:')) ifTrue: [
		^ '_' @env0:, aString @env0:, ': ___p___ kw: ___k___
	^ ' @env0:, slotRead @env0:, ' @env1:___pyCallValue___: ___p___ kw: ___k___'].
	n := sel @env0:occurrencesOf: $:.
	header := aString @env0:, ': ___a1___'.
	args := '___a1___'.
	2 @env0:to: n do: [:i |
		header := header @env0:, ' _: ___a' @env0:, i @env0:printString @env0:, '___'.
		args := args @env0:, '. ___a' @env0:, i @env0:printString @env0:, '___'].
	^ header @env0:, '
	^ ' @env0:, slotRead @env0:, ' @env1:___pyCallValue___: { ' @env0:, args @env0:, ' } kw: nil'

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___freshExecScopeOver___: aGlobalsMapping [
	"A scope of its own for one exec() call -- the three-argument and
	live-mapping forms -- that still names the globals mapping, as the reused
	scope of a plain dict does (___execScopeFor___:).  A function or a lazy
	type alias value the exec defines runs after the exec is over, and reads
	its globals there (NameError class >> ___resolveDoitGlobal___:scope:): a
	globals dict whose __missing__ answers every name answered nothing once the
	exec had returned (test_type_aliases test_exec_with_unusual_globals)."

	| scope |
	scope := SymbolDictionary @env0:new.
	[scope @env0:dynamicInstVarAt: #'___grailExecGlobals___' put: aGlobalsMapping]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	^ scope

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___gatedImport___: positional kw: kwargs [
	"``__import__'' for code running under a ``__builtins__'' OVERRIDE.

	CPython's IMPORT_NAME looks __import__ up in the code's builtins, so an
	empty mapping forbids importing -- ``ImportError: __import__ not found'' --
	and a mapping supplying one has THAT called, with the five arguments
	CPython passes: (name, globals, locals, fromlist, level).

	A SEPARATE METHOD, not a check inside ___import__:kw:, and the difference
	is not cosmetic.  Putting the check there gates every import issued while
	an override is installed, including GRAIL'S OWN: raising a NameError
	inside the exec'd code makes the traceback machinery import ``re'', which
	then became ``ImportError: __import__ not found'' and replaced the
	exception the test was waiting for.  Three tests that had been closed
	regressed that way, all reporting a module the source never mentions.

	ImportAst and ImportFromAst emit this selector in place of the ordinary
	one when compiling a doit under an override, so it is reached only by an
	``import'' the exec'd SOURCE wrote."

	| fn |
	fn := self ___lookUpInBuiltinsOverride___: '__import__'
		ifAbsent: [^ ImportError ___signal___: '__import__ not found'].
	^ fn ___pyCallValue___: (self ___importArgsFor___: positional) kw: kwargs

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailBuiltinsOverride___ [
	"The mapping a running exec()/eval() was told to use AS BUILTINS, or nil.

	CPython takes the builtins namespace for a piece of code from its globals:
	``__builtins__'' in the globals mapping REPLACES the real builtins for
	that code, and an empty one leaves it with none at all.  That is the whole
	of the sandboxing story -- ``exec(src, {'__builtins__': {}})'' is how you
	run source that cannot reach print, open or __import__.

	Grail resolved builtins against the one real builtins singleton and never
	looked, so every such call ran with the FULL builtins available: the
	restriction was accepted and then silently ignored, which is worse than
	refusing it.

	Session-local and saved/restored around each evaluation rather than
	cleared, for the same reason ___grailDoitScope___ is: one exec can call
	another, and the inner one must not strip the outer one's builtins when
	it finishes."

	^ SessionTemps @env0:current @env0:at: #'GrailBuiltinsOverride' otherwise: nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailBuiltinsOverride___: aMappingOrNil [
	SessionTemps @env0:current @env0:at: #'GrailBuiltinsOverride' put: aMappingOrNil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailCallerExecNamespaces___ [
	"{globals. locals} of the Python frame that called exec() or eval() with no globals,
	or nil when there is no module to take them from.

	THE GLOBALS ARE THE LIVE MODULE VIEW, which is where this parts company
	with ___grailCallerNamespace___, the merged copy eval() falls back to when
	this answers nil.  ``exec('def f(): ...')'' at module scope is how a module
	defines f, and CPython's module-level locals() IS globals().
	So a MODULE-BODY frame answers the one live view as both namespaces, exactly
	the ``exec(src, globals())'' that already worked.

	ANY OTHER FRAME answers its locals as a separate COPY over the same globals,
	which is CPython's function-scope rule: the code reads the function's locals
	and its bindings land in a snapshot that the function never sees.  Reached
	only by the shapes CallAst's bare rewrite (printBareEvalExecOn:) leaves
	alone -- ``exec(src, None)'', a keyword ``globals=None'' -- because the bare
	one-argument form in a function arrives with its locals already supplied.

	SOURCE RUN BY exec() OR eval() has no module, but a scope of its own that
	answers for it (___doitNamespacesOfCaller___:, #3616).  A frame with neither
	-- a Smalltalk-side call -- answers nil and keeps the empty namespace it
	always had.

	THE LOCALS ARE THE WHOLE CALL'S (PyFrame class >> ___innermostPythonCall___,
	#3625), a loop's or a try's block being only part of it.  A generator
	expression or a class body is not found that way, nor is every module, and
	then the frame is sys._getframe()'s, as for globals() and locals() called
	through a variable.  That one is not asked first because it rebuilds the
	whole live stack, which costs a hundred times as much on a deep one."

	| call home given mod globalsView |
	call := [PyFrame @env0:___innermostPythonCall___]
		@env0:on: Error do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: nil].
	call @env0:isNil ifTrue: [^ self ___grailCallerFrameNamespaces___].
	home := call @env0:at: 3.
	((call @env0:at: 4) and: [ModuleAst @env0:___isDoitMethod___: home])
		ifTrue: [^ self ___doitNamespacesOfCaller___: call].
	given := BaseException @env0:___doitNamespacesFor___: home.
	given @env0:isNil
		ifTrue: [
			mod := self ___grailModuleForFrameReceiver___: (call @env0:at: 1) method: home.
			mod @env0:isNil ifTrue: [^ self ___grailCallerFrameNamespaces___].
			globalsView := PyModuleDict @env0:on: mod.
			((call @env0:at: 4) and: [self ___grailIsModuleBodyFrameMethod___: home])
				ifTrue: [^ Array @env0:with: globalsView with: globalsView]]
		ifFalse: [globalsView := given @env0:at: 1].
	^ Array @env0:with: globalsView
		with: ((call @env0:at: 2) @env0:ifNil: [dict ___new___])

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailCallerFrameNamespaces___ [
	"___grailCallerExecNamespaces___ from the frame sys._getframe() answers, or
	nil when it names no globals."

	| frame scope globalsView localsView |
	frame := self ___callerFrameOutsideBuiltins___.
	frame @env0:isNil ifTrue: [^ nil].
	globalsView := frame f_globals.
	(globalsView == nil or: [globalsView == None]) ifTrue: [^ nil].
	"A three-argument exec keeps its locals apart from its globals, and its top
	level's f_locals is the two merged."
	scope := self ___doitScopeOfTopLevelFrame___: frame.
	scope @env0:isNil ifFalse: [
		^ Array @env0:with: (self ___evalGlobalsFor___: (self ___doitGlobalsView___: scope))
			with: (self ___doitLocalsView___: scope)].
	localsView := frame f_locals.
	(localsView @env0:isKindOf: PyFrameLocals)
		ifTrue: [localsView := localsView ___snapshot___].
	^ Array @env0:with: globalsView with: localsView

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailCallerNamespace___ [
	"The namespace of the Python frame that called eval(), for the case where no
	globals were supplied and ___grailCallerExecNamespaces___ finds no module.

	PyFrame >> ___innermostPythonFrameLocals___ finds it BY MARKER: every method
	the AST codegen emits carries a ___curPos___ temp and no hand-written
	runtime method does, so the innermost frame carrying one is the Python
	caller -- this method and _eval: are hand-written and are skipped for free.
	That is why no frame counting is involved and why the answer does not move
	when the call path between here and the caller changes.

	Answers an empty dict when there is no Python frame to read: eval() called
	from the Smalltalk side, or from a doit, has no caller locals to inherit and
	must not fail on that account -- which is also the pre-existing behaviour
	for every such call.

	MODULE GLOBALS ARE MERGED IN TOO, with the locals laid over them, because
	CPython's caller namespace is both: ``eval('q', None, None)'' at module scope
	reads the module-level q, and a fallback of locals alone answered NameError
	for it.  The module comes from the frame's RECEIVER -- element 10 of the
	frame contents, which for module-level code and top-level defs IS the module
	instance -- so it costs nothing beyond the walk already being made.  A
	receiver that is not a module (an ordinary method's self) simply contributes
	nothing, which ___evalScopeFor___:locals: already handles."

	| pair |
	pair := [PyFrame @env0:___innermostPythonFrameReceiverAndTemps___]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	pair @env0:isNil ifTrue: [^ dict ___new___].
	^ self ___evalScopeFor___:
		(self ___grailModuleForFrameReceiver___: (pair @env0:at: 1)
			method: (pair @env0:at: 3))
		locals: (pair @env0:at: 2)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailCompiledFilenameRegistry___ [
	"Identity map from a compile() RESULT to the filename it was compiled
	under -- compile()'s second argument, which becomes co_filename for every
	frame the exec'd code produces.

	The twin of ___grailCompiledModeRegistry___, keyed the same way and for the
	same reasons; see _compile: for why a side table and why a fresh copy."

	^ SessionTemps @env0:current
		@env0:at: #'GrailCompiledSourceFilenames'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailCompiledModeRegistry___ [
	"Identity map from a compile() RESULT to the mode it was compiled in
	(#exec / #eval / #single), so eval() can tell a code object from a plain
	source string -- see _compile: for why this is a side table and why it is
	keyed by a fresh copy.

	Session-local (SessionTemps), like every other Grail handle cache: these
	are transient and the store must not be committed."

	^ SessionTemps @env0:current
		@env0:at: #'GrailCompiledSourceModes'
		ifAbsentPut: [IdentityKeyValueDictionary @env0:new]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailDoitScope___ [
	"The SymbolDictionary an exec()/eval() body is running in right now, or nil.

	Module-scope code has no Smalltalk temporaries -- its names live in the
	scope the doit was compiled against -- so the raise-time locals snapshot,
	which reads a live frame's temps, finds nothing for a ``<module>'' frame.
	For a real module the names are recoverable afterwards (PyFrame>>f_globals
	resolves them from co_filename); for a doit there is no module to find, so
	they have to be reachable WHILE it runs or not at all.

	Saved and restored around each exec/eval rather than simply cleared, since
	one can call another."

	^ SessionTemps @env0:current @env0:at: #'GrailDoitScope' otherwise: nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailDoitScope___: aScopeOrNil [
	SessionTemps @env0:current @env0:at: #'GrailDoitScope' put: aScopeOrNil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailExecGlobals___ [
	"The globals mapping the running exec()/eval() was GIVEN -- the caller's
	object, not the doit scope derived from it.

	Distinct from ___grailLiveGlobals___, which is parked only for a mapping
	Grail cannot copy and drives name RESOLUTION.  This one is parked always
	and is read by a single caller: a custom __import__ from a __builtins__
	override, which CPython hands the real mappings and which
	test_exec_builtins_mapping_import compares by identity."

	^ SessionTemps @env0:current @env0:at: #'GrailExecGlobals' otherwise: nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailExecGlobals___: aMappingOrNil [
	SessionTemps @env0:current @env0:at: #'GrailExecGlobals' put: aMappingOrNil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailExecLocals___ [
	"The locals mapping the running exec()/eval() was given -- see
	___grailExecGlobals___."

	^ SessionTemps @env0:current @env0:at: #'GrailExecLocals' otherwise: nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailExecLocals___: aMappingOrNil [
	SessionTemps @env0:current @env0:at: #'GrailExecLocals' put: aMappingOrNil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailIsModuleBodyFrameMethod___: aMethod [
	"Is aMethod -- a live frame's GsNMethod -- a module body, or a block inside
	one?  A module body compiles to ``initialize'' in category 'Grail-Module
	Body' (the test BaseException's frame naming makes to call a frame
	'<module>'), and a statement under ``try:''/``with'' at module level runs in
	a block of it, whose homeMethod is that initialize."

	| home cls |
	aMethod @env0:isNil ifTrue: [^ false].
	home := aMethod @env0:homeMethod.
	home @env0:isNil ifTrue: [^ false].
	"A module body's statement HELPER (ModuleBodySeam, P4.1) runs its
	statements, so a frame in one is at module scope too."
	(BaseException @env0:___isModuleStatementHelper___: home) ifTrue: [^ true].
	home @env0:selector ~~ #'initialize' ifTrue: [^ false].
	cls := home @env0:inClass.
	cls @env0:isNil ifTrue: [^ false].
	^ ([cls @env0:categoryOfSelector: #'initialize' environmentId: 1]
		@env0:on: Error do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: nil])
				== #'Grail-Module Body'

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailLiveGlobals___ [
	"The GLOBALS mapping a running exec()/eval() was handed, when that mapping
	is one Grail cannot simply copy -- or nil.

	The same story as ___grailLiveLocals___, one argument over.  CPython reads
	globals through __getitem__ as the code runs too, and a dict SUBCLASS that
	overrides __getitem__ is a legal globals argument: ``exec(code,
	setonlydict({'globalname': 1}))'' must raise that mapping's own error when
	the name is read, and a seeded copy never reads it at all."

	^ SessionTemps @env0:current @env0:at: #'GrailLiveGlobals' otherwise: nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailLiveGlobals___: aMappingOrNil [
	SessionTemps @env0:current @env0:at: #'GrailLiveGlobals' put: aMappingOrNil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailLiveLocals___ [
	"The LOCALS MAPPING a running exec()/eval() was handed, when that mapping
	is one Grail cannot simply copy -- or nil.

	CPython's locals argument may be ANY mapping, and the code reads it
	through __getitem__ as it runs: ``eval('a', g, m)'' calls ``m['a']''.
	Grail copies the caller's mapping into the SymbolDictionary the doit is
	compiled against, which is right for a plain dict -- a copy and a live
	read cannot be told apart -- and wrong for every mapping that COMPUTES
	something: a class with a __getitem__ and no storage behind it, a dict
	subclass that overrides __getitem__, a mapping whose keys() is not its
	contents.  Those were read once, at seeding, through an enumeration they
	may not even implement.

	Parked here for the doit's name resolution, locals() and dir() to find.
	Session-local, saved and restored around each evaluation: the canonical
	user is a nested one (test_general_eval's SpreadSheet evaluates a cell
	formula from inside its own __getitem__)."

	^ SessionTemps @env0:current @env0:at: #'GrailLiveLocals' otherwise: nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailLiveLocals___: aMappingOrNil [
	SessionTemps @env0:current @env0:at: #'GrailLiveLocals' put: aMappingOrNil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailModuleForFrameReceiver___: aReceiver method: aMethod [
	"The module whose globals a frame sees, or nil.

	CPython's rule is that a function's globals are its DEFINING module's -- not
	its caller's and not its receiver's -- so both routes below identify the same
	thing by different means, and neither consults the call chain.

	The receiver settles it for a top-level def, whose receiver IS the module
	instance.  A METHOD, a LAMBDA or a NESTED def has some other receiver, and
	using it alone made module globals visible from a top-level def and invisible
	from a method -- an arbitrary-looking split, since CPython shows them in both.

	So fall back to the method's own filename, via the live-frame helper that
	already handles BOTH def shapes (a module-level def, whose inClass names the
	module, and a class-body def, whose inClass is the Python class and whose
	filename comes from its class-side code table).  That filename identifies the
	module unambiguously -- one entry in sys.modules has it as __file__ -- which
	is the same derivation PyFrame >> f_globals makes, for the same reason."

	| file found cls modName |
	(aReceiver @env0:notNil @env0:and: [aReceiver @env0:isKindOf: module])
		ifTrue: [^ aReceiver].
	aMethod @env0:isNil ifTrue: [^ nil].
	"A CLASS-BODY method's innermost generated frame is a BLOCK frame, and a
	block's GsNMethod has NO SELECTOR -- so the filename helper below cannot run
	its class-body route (which is keyed by the method name) and falls through to
	its module route, which looks up the defining class's name in sys.modules and
	of course misses: ``K'' is a class, not a module.  That is why module globals
	were visible from a top-level def, a lambda and a nested def but not from a
	method.

	The class itself knows the answer.  ``__module__'' is exactly the name of the
	module a class was defined in -- CPython sets it from the defining frame --
	so one sys.modules lookup finishes it, with no dependence on a selector the
	frame does not have."
	cls := [aMethod @env0:inClass] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(cls @env0:notNil @env0:and: [cls @env0:isBehavior]) ifTrue: [
		modName := [(cls @env1:___pyAttrLoad___: #'__module__') @env0:asString]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		modName @env0:isNil ifFalse: [
			found := [(importlib @env1:modules) @env0:at: modName @env0:asSymbol otherwise: nil]
				@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
			(found @env0:notNil @env0:and: [found @env0:isKindOf: module])
				ifTrue: [^ found]]].
	file := [BaseException @env0:___liveFrameFilenameFor___: aMethod]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	((file @env0:isKindOf: CharacterCollection)
		@env0:and: [(file @env0:asString @env0:= '<grail>') @env0:not])
			@env0:ifFalse: [^ nil].
	found := nil.
	[(importlib @env1:modules) @env0:do: [:mod |
		(found @env0:isNil @env0:and: [(mod @env0:isKindOf: module)
			@env0:and: [((importlib @env0:___codeFilenameOf___: (mod @env0:dynamicInstVarAt: #'__file__'))
				@env0:= file @env0:asString) @env0:== true]])
					ifTrue: [found := mod]]]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	^ found

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailNamespaceArgOrNil___: aValue [
	"nil when this eval()/exec() namespace argument was NOT SUPPLIED -- which
	includes an explicit Python ``None'', because CPython treats the two
	identically: ``If the globals dictionary is None, it defaults to the current
	globals.''

	Python's None is an OBJECT, not Smalltalk nil, so the plain ``isNil'' test
	this replaces saw an explicit None as a namespace that had been supplied,
	and then seeded nothing from it -- silently giving the expression an empty
	scope instead of the caller's.  ``eval(expr, None, None)'' and
	``eval(expr, g, l)'' where g and l hold None are the same call by the time
	they arrive here, and both were broken by that one test."

	aValue @env0:isNil ifTrue: [^ nil].
	(aValue @env0:== None) ifTrue: [^ nil].
	^ aValue

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailOptimizeLevel___ [
	"The ``optimize'' level the compile now running was given: 0, 1 or 2, or
	-1 for ``whatever the interpreter is''.

	Session-local because codegen has no other way to see it -- the level is
	chosen by compile() and read by the emitters, and everything between is
	ordinary parse and emit with no argument to thread it through.  Saved and
	restored around each evaluation, like the doit scope beside it."

	^ SessionTemps @env0:current @env0:at: #'GrailOptimizeLevel' otherwise: -1

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___grailOptimizeLevel___: aLevel [
	SessionTemps @env0:current @env0:at: #'GrailOptimizeLevel'
		put: (aLevel @env0:isNil ifTrue: [-1] ifFalse: [aLevel])

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___groupDigits___: digits separator: sep every: groupSize [
	"Insert sep into a digit string every groupSize digits from the
	right: '1234567' -> '1,234,567'."

	| out count i |
	digits @env0:size @env0:<= groupSize ifTrue: [^ digits].
	out := ''.
	count := 0.
	i := digits @env0:size.
	[i @env0:>= 1] @env0:whileTrue: [
		out := (String @env0:with: (digits @env0:at: i)) @env0:, out.
		count := count @env0:+ 1.
		(count @env0:\\ groupSize @env0:= 0 and: [i @env0:> 1]) ifTrue: [
			out := (String @env0:with: sep) @env0:, out].
		i := i @env0:- 1].
	^ out

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___groupDigitsFromLeft___: digits separator: sep every: groupSize [
	"Insert sep into a digit string every groupSize digits from the
	LEFT: '1234560000' -> '123_456_000_0'.  Used for the fractional
	part of a float format (grouping counts out from the decimal
	point, unlike the integer part's from-the-right thousands
	grouping in ___groupDigits___:)."

	| out i n |
	n := digits @env0:size.
	n @env0:<= groupSize ifTrue: [^ digits].
	out := ''.
	i := 1.
	[i @env0:<= n] @env0:whileTrue: [
		out := out @env0:, (String @env0:with: (digits @env0:at: i)).
		(i @env0:\\ groupSize @env0:= 0 and: [i @env0:< n]) ifTrue: [
			out := out @env0:, (String @env0:with: sep)].
		i := i @env0:+ 1].
	^ out

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___hasProtocol___: anObject _: aName [
	"Grail-internal builtin bridging collections.abc's structural checks to
	object >> ___hasProtocol___: (method OWNERSHIP below the
	PythonInstance/Object fallback level).  A separate builtin because the
	Python attribute-call path on a CLASS receiver doesn't reach Object's
	env-1 instance methods -- a direct Smalltalk env-1 send does, for
	instance and class receivers alike."

	^ anObject ___hasProtocol___: aName

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___hasProtocolForCall___: anObject _: aName [
	"Grail-internal builtin bridging itertools._iter's eager iterator
	validation to object >> ___hasProtocolForCall___: (see that method's
	comment) -- same Python-attribute-call-path reason as
	___hasProtocol___:_: above."

	^ anObject ___hasProtocolForCall___: aName

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___import__: positional kw: kwargs [
	"Python builtin __import__(name, globals, locals, fromlist, level)
	— varargs fast path. Delegates to importlib's ___import__:kw:
	method directly.

	Selector encoding: the Python name is `__import__` (two leading and
	two trailing underscores). The varargs rule prepends one underscore
	to the name and appends `:kw:`, giving `___import__:kw:` — three
	leading underscores, two trailing before `:kw:`."

	| args nm level |
	"A module this session has loaded already, which is what nearly every
	import inside a function asks for, needs none of what follows (#3378)."
	kwargs == nil ifTrue: [
		| loaded |
		loaded := importlib ___loadedModuleFor___: positional.
		loaded == nil ifFalse: [^ loaded]].
	"``name'' IS NAMEABLE.  CPython's __import__ takes name / globals / locals
	/ fromlist / level as ordinary parameters, so ``__import__(name='sys')''
	is legal; Grail read only positionals and reported the argument MISSING
	when it had been supplied.  Merged into the positional list so the rest of
	this method, and importlib below, see one shape."
	args := positional.
	(kwargs @env0:notNil @env0:and: [kwargs @env0:includesKey: 'name']) ifTrue: [
		positional @env0:isEmpty
			ifTrue: [args := { kwargs @env0:at: 'name' }]
			ifFalse: [
				^ TypeError ___signal___: 'argument for __import__() given by name '
					@env0:, '(''name'') and position (1)']].
	self ___requireArgs___: args atLeast: 1
		message: '__import__() missing required argument ''name'' (pos 1)'.
	"THE NAME MUST BE A STRING, and that is not decoration: a non-string fell
	through to importlib's own scan and died with ``a SmallInteger does not
	understand #indexOf:startingAt:'' -- an UNCATCHABLE Smalltalk error out of
	a builtin, where CPython raises a TypeError the caller can handle.
	test_builtin test_import passes 1 deliberately."
	nm := args @env0:at: 1.
	((nm @env0:isKindOf: CharacterCollection)
		@env0:or: [nm @env0:isKindOf: PyStrSurrogate]) ifFalse: [
			^ TypeError ___signal___: 'module name must be a string'].
	"An EMPTY name is a ValueError rather than a failed import -- there is no
	module it could name -- but ONLY for an ABSOLUTE import.
	``__import__('', globals, locals, ('foo',), 1)'' is the spelling of
	``from . import foo'': at level 1 an empty name means the package itself,
	which is legal and must fail (if it fails) as an ImportError about the
	missing parent.  test_import makes exactly that call and expects
	ImportError, so a ValueError here would turn a handled case into an
	unhandled one."
	"A NEGATIVE LEVEL is a ValueError, checked before the empty name as
	CPython's PyImport_ImportModuleLevelObject checks it.  Grail ignored it,
	so ``__import__('os', globals(), level=-1)'' answered os."
	level := self ___importLevelOf___: args kw: kwargs.
	((level @env0:isKindOf: Integer) @env0:and: [level @env0:< 0])
		ifTrue: [^ ValueError ___signal___: 'level must be >= 0'].
	"A PyStrSurrogate is never empty (it holds a surrogate by construction),
	and answers no env-0 isEmpty: asking it ended the session."
	((nm @env0:isKindOf: CharacterCollection)
		@env0:and: [nm @env0:isEmpty
		@env0:and: [level @env0:= 0]])
		ifTrue: [^ ValueError ___signal___: 'Empty module name'].
	^ (importlib instance) ___import__: args kw: kwargs

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___importArgsFor___: positional [
	"The five arguments CPython's IMPORT_NAME passes to __import__:
	(name, globals, locals, fromlist, level).

	Codegen emits only what it needs -- often just the name -- so the rest are
	filled in here from what the running exec() was handed.  A CUSTOM
	__import__ is the only caller that can observe them, and it observes them
	by identity: test_exec_builtins_mapping_import asserts the tuple is
	``('foo.bar', ns, ns, None, 0)'' with ns the very dict passed to exec()."

	| args g l |
	g := self ___grailExecGlobals___.
	l := self ___grailExecLocals___ @env0:ifNil: [g].
	args := Array @env0:new: 5.
	args @env0:at: 1 put: (positional @env0:at: 1).
	args @env0:at: 2 put: (g @env0:ifNil: [None]).
	args @env0:at: 3 put: (l @env0:ifNil: [None]).
	args @env0:at: 4 put: ((positional @env0:size @env0:>= 4)
		ifTrue: [positional @env0:at: 4] ifFalse: [None]).
	args @env0:at: 5 put: ((positional @env0:size @env0:>= 5)
		ifTrue: [positional @env0:at: 5] ifFalse: [0]).
	^ args

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___importLevelOf___: positional kw: kwargs [
	"__import__'s ``level'' argument, by position (5th) or by name, 0 when
	absent.  Read here rather than left to importlib because the empty-name
	check above has to know it: an empty name is a bad argument at level 0 and
	an ordinary relative import above it."

	positional @env0:size @env0:>= 5 ifTrue: [^ positional @env0:at: 5].
	(kwargs @env0:notNil @env0:and: [kwargs @env0:includesKey: 'level'])
		ifTrue: [^ kwargs @env0:at: 'level'].
	^ 0

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___inputLine___: lineOrNil [
	"Common tail for input(): nil means end-of-file, which CPython raises
	as EOFError, and ONE trailing newline is stripped from a real line —
	GsFile nextLine and readline() both deliver it; a provider may."

	| line size |
	lineOrNil @env0:isNil ifTrue: [
		^ EOFError ___signal___: 'EOF when reading a line'].
	line := lineOrNil.
	size := line @env0:size.
	(size @env0:> 0 and: [(line @env0:at: size) @env0:== (Character @env0:lf)])
		ifTrue: [line := line @env0:copyFrom: 1 to: size @env0:- 1].
	^ line

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___insertBuiltinsInto___: globalsDict [
	"CPython's exec() and eval() insert ``__builtins__'', a reference to the
	builtins module's dict, into the globals dict they are given when it has no
	such key -- so after ``ns = {}; exec(src, ns)'' the key is there, and
	``del ns['__builtins__']'', a common way to keep only what the source
	defined, works (#1507).  Grail left the dict untouched, so that del raised
	KeyError.

	Only a dict the CALLER supplied: with no globals argument the code runs in
	the caller's own namespace, which already has its builtins.  A key that is
	present is left alone whatever it holds -- ``{'__builtins__': {}}'' is how
	source is run with no builtins.  Stored with the env-0 mutator, as
	CPython's PyDict_SetItem bypasses a dict subclass's __setitem__.

	A MODULE'S ``__dict__'' IS NOT A KeyValueDictionary: it is a PyModuleDict,
	a live view of the module, so the test below skipped it and ``exec(code,
	mod.__dict__)'' -- how runpy runs every module and script, in a temporary
	module -- left no ``__builtins__'' (#2766).  The view's module is stamped
	the way the import machinery stamps every module it makes, which keeps a
	binding the module already has.  A doit scope (globals() inside exec) is
	not a module and is left as it was."

	(globalsDict @env0:isKindOf: (Python @env0:at: #'PyModuleDict')) ifTrue: [
		globalsDict @env0:___isDoitScope___ ifFalse: [
			importlib @env0:___stampBuiltinsOn___: globalsDict @env0:source].
		^ self].
	(globalsDict @env0:isKindOf: KeyValueDictionary) ifFalse: [^ self].
	(globalsDict @env0:includesKey: '__builtins__') ifTrue: [^ self].
	globalsDict @env0:at: '__builtins__' put: self ___realBuiltinsView___

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___isAbsentMapping___: anObject [
	"True when anObject is not a mapping the caller supplied: Smalltalk nil,
	or Python's None.

	Both spellings occur.  ``exec(src)'' leaves the argument off and _exec:
	sees nil; ``exec(src, None)'' passes the None SINGLETON, which is an
	ordinary object and is nil to nothing.  Every check that asks whether a
	mapping was given has to accept both, and the second is the one that gets
	forgotten -- it reads as absent in Python and as present in Smalltalk."

	anObject @env0:isNil ifTrue: [^ true].
	^ anObject @env0:== None

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___isAsciiIdentifier___: aString [
	"GemStone's rule for a class name, which is ASCII-only: a letter or
	underscore, then letters, digits or underscores.  Deliberately stricter
	than ___isPythonIdentifier___ beside it -- Python accepts '\xc4' as an
	identifier character and GemStone does not."

	| c |
	aString @env0:isEmpty ifTrue: [^ false].
	c := (aString @env0:at: 1) @env0:codePoint.
	((c @env0:>= 65 @env0:and: [c @env0:<= 90])
		@env0:or: [(c @env0:>= 97 @env0:and: [c @env0:<= 122])
		@env0:or: [c @env0:= 95]]) ifFalse: [^ false].
	2 @env0:to: aString @env0:size do: [:i |
		| k |
		k := (aString @env0:at: i) @env0:codePoint.
		((k @env0:>= 65 @env0:and: [k @env0:<= 90])
			@env0:or: [(k @env0:>= 97 @env0:and: [k @env0:<= 122])
			@env0:or: [(k @env0:>= 48 @env0:and: [k @env0:<= 57])
			@env0:or: [k @env0:= 95]]]) ifFalse: [^ false]].
	^ true

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___isCallForClassUnderConstruction___: aName [
	"Is a three-argument type() named aName made while a class statement of that
	name is running a ``metaclass='' that is no class -- so that it is the
	callable building the class the statement is defining?"

	| pending |
	pending := type ___classUnderConstruction___.
	pending == nil ifTrue: [^ false].
	pending ___grailMetaclassCallable___ == nil ifTrue: [^ false].
	^ [pending ___pyNameOrEmpty___ @env0:asString @env0:= aName @env0:asString]
		@env0:on: AbstractException do: [:ex | ex @env0:return: false]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___isCellObject___: anObject [
	"Whether anObject is a cell -- what a closure tuple must hold.

	Asked by CLASS NAME rather than by a Smalltalk kind test, because a cell is
	a Python-visible type and the check has to agree with ``isinstance(x,
	CellType)'' as the caller sees it."

	^ [((anObject @env1:__class__) @env1:__name__) @env0:asString @env0:= 'cell']
		@env0:on: AbstractException do: [:ex | ex @env0:return: false]

]

{ #category : 'Python-Built-in Functions' }
builtins >> ___isInstance___: anObject of: aClassOrTuple depth: aDepth [
	"isinstance's recursive core.  ``aDepth'' bounds the NESTED-TUPLE recursion:
	a classinfo tuple may contain tuples, and CPython's own recursion limit is
	what turns an absurdly nested one into RecursionError
	(test_isinstance's blowstack nests 100 deeper on every pass until it gets
	one).  Grail recursed in Smalltalk with no guard, so it died on the
	UNCATCHABLE AlmostOutOfStack instead.  The cap is far above any real
	classinfo -- nesting beyond one level is already pathological -- and well
	under the Smalltalk stack, which is what keeps the failure a catchable
	Python RecursionError.

	Between two built-in types the answer is remembered (#3823).  Working out a
	False asks a dozen questions, and code that tells types apart with a chain of
	isinstance calls gets one at nearly every step."

	| cls known |
	(anObject @env0:class == aClassOrTuple) ifTrue: [^ true].
	known := (self ___builtinTypeAnswers___ @env0:at: aClassOrTuple otherwise: nil)
		@env0:ifNotNil: [:answers | answers @env0:at: anObject @env0:class otherwise: nil].
	(known == true or: [known == false]) ifTrue: [^ known].
	aDepth @env0:> 50 ifTrue: [
		RecursionError ___signal___:
			'maximum recursion depth exceeded in __instancecheck__'].
	cls := self ___resolveClassRef___: aClassOrTuple.
	"Tuple-of-classes form: recurse, OR together."
	(cls isKindOf: tuple) ifTrue: [
		cls @env0:do: [:eachCls |
			(self ___isInstance___: anObject of: eachCls depth: aDepth @env0:+ 1)
				ifTrue: [^ true]].
		^ false
	].
	"PEP 604 union (``int | str''): CPython's isinstance accepts types.UnionType
	and tests each member, so it behaves exactly like the tuple form.  A member
	is normalised first because ``int | None'' keeps the None SINGLETON in its
	__args__ while CPython stores NoneType there -- unnormalised,
	isinstance(None, int | None) raised instead of answering True."
	(cls isKindOf: PyUnionType) ifTrue: [
		(cls @env0:dynamicInstVarAt: #'__args__') @env0:do: [:eachCls |
			(self ___isInstance___: anObject
				of: (self ___normalizeUnionMember___: eachCls)
				depth: aDepth @env0:+ 1)
					ifTrue: [^ true]].
		^ false
	].
	cls := (self ___isInstanceSingle___: anObject of: cls)
		or: [self ___isInstanceViaDunderClass___: anObject of: cls].
	known == nil ifFalse: [
		(self ___builtinTypeAnswers___ @env0:at: aClassOrTuple)
			@env0:at: anObject @env0:class put: cls].
	^ cls

]

{ #category : 'Python-Built-in Functions' }
builtins >> ___isInstanceSingle___: anObject of: aClass [
	"isinstance with a single class argument (post-tuple-expansion)."

	| result baCls egCls hook |
	"``isinstance(x, type)'' asks whether x IS A CLASS -- not whether x's
	class inherits from type.  The two readings diverge now that ``type'' is
	a real class: ``issubclass(c, type)'' does mean inheritance (only a
	metaclass qualifies, which is why Meta roots at type), while isinstance
	is satisfied by any class at all, type included.  ___resolveClassRef___
	used to collapse both onto Behavior because ``type'' was a BoundMethod and
	inheritance was not askable; it no longer can, so the isinstance reading
	lives here and the issubclass one falls out of the ordinary walk.

	numpy._utils.set_module does ``isinstance(func, type)'' to tell a decorated
	class from a function, and test_subclassinit asserts it for a class built
	by ``type(name, bases, ns)''."
	"A TYPE A C EXTENSION DEFINED is a class too, though it reaches Grail as a
	proxy: Cython registers its cdef classes with ABCs at import
	(``ISeedSequence.register(SeedSequence)'' in numpy.random), and
	ABCMeta.register refused one with ``Can only register classes''.  The
	proxy answers issubclass of itself in C, nil when it is not a type."
	(aClass == type) @env0:ifTrue: [
		(anObject @env0:isKindOf: Behavior) ifTrue: [^ true].
		^ (anObject ___respondsTo___: #'___grailForeignTypeCheck___:subclass:')
			and: [(anObject ___grailForeignTypeCheck___: anObject subclass: true) @env0:notNil]].
	"CPython PyObject_IsInstance: after the exact-type fast path it looks up
	__instancecheck__ on TYPE(cls) and, when the metaclass supplies one,
	DELEGATES to it entirely.  That is the whole ABC mechanism -- what makes
	isinstance(x, MyABC) consult register()ed classes and __subclasshook__ --
	and Grail never looked, so a metaclass defining it was simply ignored
	(test_typechecks).

	The exact-type match short-circuits first, as CPython's does: it is the
	common case and must not pay a lookup or a Python call.  The hook itself is
	nil unless the class recorded a ``metaclass='' that defines the method, so
	ordinary isinstance pays one SessionTemps read."
	(aClass isKindOf: Behavior) ifTrue: [
		(anObject @env0:class == aClass) ifTrue: [^ true].
		result := self ___abcAnswer___: aClass for: anObject @env0:class.
		result == nil ifFalse: [^ result].
		hook := aClass ___metaclassCheckHook___: #'__instancecheck__'.
		hook @env0:notNil ifTrue: [
			"PyObject_IsTrue on the result, so any truthy answer counts."
			result := (hook ___pyCallValue___: { aClass. anObject } kw: nil) ___isTruthy___.
			(self ___typeFixesTheAbcAnswer___: anObject)
				ifTrue: [self ___abcNote___: result abc: aClass for: anObject @env0:class].
			^ result]].
	"Non-class classinfo (isinstance(x, functools.cached_property)
	where the attr resolved to a BoundMethod): raise CPython's
	catchable TypeError -- isKindOf: on a non-Behavior dies with an
	UNCATCHABLE ArgumentTypeError (killed test_functools)."
	"A TYPE DEFINED IN A C EXTENSION -- a PyO3 class such as pydantic_core's
	PydanticUndefinedType -- reaches Grail as a proxy, not a Behavior, and is
	answered in C (ShimForeignObject >> ___grailForeignTypeCheck___:subclass:).
	fastapi's jsonable_encoder asks ``isinstance(obj, PydanticUndefinedType)''
	of every value it encodes.  Probed by selector: ShimForeignObject is filed
	after this file.  nil means the proxy is not a type, which falls through to
	the TypeError below as before."
	((aClass isKindOf: Behavior) not
		and: [aClass ___respondsTo___: #'___grailForeignTypeCheck___:subclass:']) ifTrue: [
			(aClass ___grailForeignTypeCheck___: anObject subclass: false)
				@env0:ifNotNil: [:r | ^ r]].
	(aClass isKindOf: Behavior) ifFalse: [
		"A non-class classinfo may still supply __instancecheck__ on its own
		type -- CPython looks the hook up on TYPE(cls) without first requiring
		cls to be a type, and ``isinstance([], typing.List)'' is exactly that
		shape (typing.List is a _SpecialGenericAlias INSTANCE).  Asked BEFORE
		the __bases__ protocol and the TypeError, both of which are the
		fallbacks for a classinfo that supplies no hook."
		hook := aClass ___nonClassCheckHook___: #'__instancecheck__'.
		hook @env0:notNil ifTrue: [
			^ (hook ___pyCallValue___: { aClass. anObject } kw: nil) ___isTruthy___]].
	(aClass isKindOf: Behavior) ifFalse: [
		"OLD-STYLE PROTOCOL (CPython recursive_isinstance): a non-type
		classinfo that exposes a tuple __bases__ is not an error -- compare
		the INSTANCE's __class__ against it through the __bases__ graph.
		___abstractClassCheck___ raises the TypeError when it does not
		qualify, so reaching the next line means it does."
		self ___abstractClassCheck___: aClass
			argMessage: 'isinstance() arg 2 must be a type, a tuple of types, or a union'.
		^ self ___abstractIsSubclass___:
				(anObject @env1:___pyAttrLoad___: #'__class__')
			of: aClass depth: 0].
	result := anObject isKindOf: aClass.
	"A str subclass's instance holding a lone surrogate is a PyStrSurrogate of
	the subclass's twin, which no Smalltalk inheritance links to the subclass
	(PyStrSurrogate class >> ___twinFor___:).  Judged by the class it stands for."
	(result not and: [anObject isKindOf: PyStrSurrogate]) ifTrue: [
		(anObject @env0:class @env0:___twinOf___) @env0:ifNotNil: [:owner |
			^ self ___isSubclass___: owner of: aClass depth: 1]].
	"A C EXTENSION'S OBJECT is an instance of what its C type's MRO names, as
	PyObject_TypeCheck reads it: numpy.float64 subclasses float, and
	isinstance(np.float64(1), float) was False."
	(result not and: [anObject ___respondsTo___: #'___grailForeignTypeCheck___:subclass:']) ifTrue: [
		| t |
		t := [anObject ___pyAttrLoad___: #'__class__']
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		(t @env0:notNil and: [t ~~ anObject])
			ifTrue: [result := self ___isSubclass___: t of: aClass depth: 1]].
	"CPython's object_isinstance: when the real type check FAILS it still reads
	``inst.__class__'' and re-tests, so an object that declares its own
	__class__ is judged by what it CLAIMS to be.  Two consequences the tests
	pin: a lying __class__ makes isinstance answer True, and a __class__ getter
	that raises propagates instead of being masked (test_isinstance's
	test_isinstance_dont_mask_non_attribute_error -- ``isinstance(c, bool)''
	with a RuntimeError-raising getter, which never touched __class__ here
	because bool is a real type and the fast path had already decided).
	Gated on the class body actually DECLARING __class__, so the ordinary case
	pays one metaclass-chain probe and no attribute read."
	(result not and: [anObject ___declaresOwnClassAttr___: #'__class__']) ifTrue: [
		| claimed |
		claimed := anObject @env1:___pyAttrLoad___: #'__class__'.
		(claimed @env0:notNil and: [claimed @env0:isKindOf: Behavior])
			ifTrue: [result := claimed @env0:inheritsFrom: aClass.
				result @env0:ifFalse: [result := claimed @env0:== aClass]]].
	(result not and: [aClass == Integer]) ifTrue: [
		"CPython's bool IS an int subclass, so isinstance(True, int) is
		True (PEP 285; test_bool.py test_isinstance).  Grail maps bool to
		the kernel Boolean, which is NOT under Integer on the Smalltalk
		chain, so widen here -- the same shape as the AbstractPyInt
		widening in ___isSubclassSingle___:of:.  Only the int direction
		widens: isinstance(1, bool) stays False, since Integer is not
		under Boolean either."
		result := anObject isKindOf: Boolean].
	(result not and: [aClass == (Python @env0:at: #Exception otherwise: nil)]) ifTrue: [
		| egCls |
		"PEP 654: ExceptionGroup derives from BOTH BaseExceptionGroup and
		Exception, but Grail's single-inheritance chain can only put it under
		BaseExceptionGroup, leaving Python's Exception and BaseExceptionGroup
		SIBLINGS.  ___issubclass___ and Exception class>>handles: already widen
		(so issubclass says yes and ``except Exception:'' catches); isinstance
		has to agree or the same object is an Exception by type and not by
		instance.  Only ExceptionGroup widens, never a bare BaseExceptionGroup
		-- CPython excludes that one from Exception too."
		egCls := Python @env0:at: #ExceptionGroup otherwise: nil.
		result := egCls @env0:notNil and: [anObject isKindOf: egCls]].
	(result not and: [aClass == Unicode7]) ifTrue: [
		"str maps to Unicode7 for construction, but CPython counts EVERY
		text string as str: Grail literals may come back Unicode16 /
		QuadByteString (wide content) and GemStone APIs hand back String /
		DoubleByteString.  Without this, isinstance(cyrillic, str) was
		False and re.compile rejected wide-string patterns
		(test_word_boundaries).  bytes stays distinct: ByteArray is not a
		CharacterCollection."
		result := anObject @env0:___isPyStr___].
	(result not and: [aClass == (Python @env0:at: #'PyDict' otherwise: nil)]) ifTrue: [
		"dict maps to PyDict (the insertion-ordered subclass) for
		construction, but CPython counts EVERY dict as a dict: internal
		plain KeyValueDictionaries surfaced to Python (module namespaces,
		some builtins) must still read as dict.  PyDict is-a KVD, so this
		only widens the check to the superclass (docs/Ordered_Dict.md).
		PyDict resolved late -- builtins.gs compiles before PyDict.gs.
		The live dict VIEWS (PyInstanceDict for obj.__dict__, PyModuleDict
		for globals()) also count: CPython's globals() IS a dict, and
		mapping-duck-typed code checks isinstance(g, dict).
		A MODULE object is not one.  In Smalltalk it is a SymbolDictionary,
		so the widening caught every module, and json's encoder took the
		mapping path for one (#3066); its __dict__ is a separate dict."
		result := ((anObject isKindOf: KeyValueDictionary)
				and: [(anObject isKindOf: module) == false])
			or: [anObject isKindOf: PyInstanceDict]].
	(result not and: [aClass == (Python @env0:at: #Enum otherwise: nil)]) ifTrue: [
		"Enum-family widening (mirror of ___isSubclassSingle___of:): an
		IntEnum/IntFlag/StrEnum member is stored on the int/str root, so
		isKindOf: does not reach Enum, but CPython counts it an Enum instance."
		| ie se |
		ie := Python @env0:at: #IntEnum otherwise: nil.
		se := Python @env0:at: #StrEnum otherwise: nil.
		result := (ie @env0:notNil and: [anObject isKindOf: ie])
			or: [se @env0:notNil and: [anObject isKindOf: se]]].
	(result not and: [aClass == (Python @env0:at: #Flag otherwise: nil)]) ifTrue: [
		"IntFlag member is int-rooted; CPython counts it a Flag instance."
		| iff |
		iff := Python @env0:at: #IntFlag otherwise: nil.
		result := iff @env0:notNil and: [anObject isKindOf: iff]].
	result ifFalse: [
		"Secondary (multiple-inheritance) bases are not on the Smalltalk
		chain isKindOf: walks -- consult the instance class's registered
		C3 MRO."
		| il |
		il := Python @env0:at: #importlib otherwise: nil.
		(il ~~ nil and: [il @env0:___mroLeavesTheChainOf___: anObject @env0:class]) ifTrue: [
			result := (il @env0:___mroOf___: anObject @env0:class) @env0:includes: aClass]].
	"The built-ins a C type inherits, for an instance of a Python class built on
	one: ``class F(numpy.float64)'' is a float."
	(result not and: [anObject isKindOf: ShimForeignSubclass]) ifTrue: [
		result := (ShimForeignSubclass @env0:___foreignMroOf: anObject @env0:class)
			@env0:includesIdentical: aClass].
	result ifFalse: [
		"A CLASS receiver is judged by its METACLASS: CPython's isinstance(C, M)
		is issubclass(type(C), M), and for a class ``type(C)'' is the metaclass,
		not ``C class''.  isKindOf: cannot answer it -- A's Smalltalk chain never
		passes Meta, because a Python metaclass is an ordinary Grail class and
		not A's Smalltalk metaclass (see object >> ___pyMetaclass___).

		Only reachable now that ___pyMetaclass___ reports a recorded
		``metaclass='': the question was previously ``issubclass(type, M)'',
		which is False for every M, so this branch would have changed nothing.
		The isinstance(x, type) reading is settled far above and never gets
		here.

		The metaclass's MRO, not just its superclass chain, as CPython's
		PyType_IsSubtype reads tp_mro: a class whose metaclass is
		``Meta3(Meta1, Meta2)'' is an instance of Meta2, which the merge copies
		onto Meta3 and puts on no chain (#3139)."
		(anObject isKindOf: Behavior) ifTrue: [
			| mc il |
			mc := anObject ___pyMetaclass___.
			(mc @env0:notNil and: [mc isKindOf: Behavior]) ifTrue: [
				result := (mc == aClass) or: [mc @env0:inheritsFrom: aClass].
				result ifFalse: [
					il := Python @env0:at: #importlib otherwise: nil.
					il == nil ifFalse: [
						result := (il @env0:___mroOf___: mc) @env0:includes: aClass]]]]].
	result ifFalse: [
		"Walk the metaclass chain (not just the own method dict) for
		``__instancecheck__:'' — ABCs define it once on a base
		(``numbers.Number'', ``collections.abc._ABCStub'') and the
		concrete ABC names inherit it.  An own-dict-only check
		(``includesSelector:'') misses ``isinstance(x, numbers.Integral)''
		and every ``isinstance(x, collections.abc.Mapping/Sequence/...)''
		because those classes carry the method only by inheritance.
		Matches CPython, where the hook lives on the (shared) metaclass
		``type(cls).__instancecheck__''.  ``aClass ___respondsTo___: s''
		probes aClass's metaclass chain (class-side responds-to)."
		(aClass ___respondsTo___: #'__instancecheck__:') ifTrue: [
			result := aClass __instancecheck__: anObject
		]
	].
	"CPython: a bytearray is NOT a bytes -- they are distinct types.  Grail
	stores bytearray as a ByteArray(=bytes) subclass for storage/method reuse,
	so the isKindOf: chain above counts a bytearray as bytes; narrow it back
	here as a FINAL override (after every widening path).  A plain bytes
	subclass (class X(bytes)) is NOT under bytearray, so it stays bytes."
	(aClass == ByteArray) ifTrue: [
		baCls := Python @env0:at: #bytearray otherwise: nil.
		(baCls @env0:notNil and: [anObject isKindOf: baCls]) ifTrue: [result := false]].
	^ result

]

{ #category : 'Python-Built-in Functions' }
builtins >> ___isInstanceViaDunderClass___: anObject of: cls [
	"CPython's isinstance second chance: when type(obj) is not a subclass, it
	asks ``obj.__class__'', and a class that overrides __class__ -- asyncpg's
	pgproto.UUID answers uuid.UUID -- passes through it (FastAPI's
	test_inherited_custom_class).  Only for an instance whose own Python class
	overrides __class__, so an ordinary failed isinstance pays one method
	lookup and nothing else.

	A PYTHON __getattribute__ overrides it too: CPython reads __class__ through
	the instance's attribute lookup, so a proxy that forwards every read to the
	object it wraps claims that object's class -- test_descr's
	test_isinst_isclass, and the shape of every transparent proxy."

	| real owner dc |
	(anObject @env0:isKindOf: Behavior) ifTrue: [^ false].
	(cls @env0:isKindOf: Behavior) ifFalse: [^ false].
	real := anObject @env0:class.
	owner := real @env0:whichClassIncludesSelector: #'__class__' environmentId: 1.
	(owner ~~ nil and: [owner ___grailIsPythonClass___]) ifFalse: [
		owner := real @env0:whichClassIncludesSelector: #'__getattribute__:' environmentId: 1.
		(owner ~~ nil and: [owner ___grailIsPythonClass___]) ifFalse: [^ false]].
	real ___grailIsPythonClass___ ifFalse: [^ false].
	dc := [anObject ___pyAttrLoad___: #'__class__']
		@env0:on: AbstractException do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: nil].
	(dc == nil or: [dc == real or: [(dc @env0:isKindOf: Behavior) @env0:not]]) ifTrue: [^ false].
	^ [(self issubclass: dc _: cls) ___isTruthy___]
		@env0:on: AbstractException do: [:ex |
			(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
			ex @env0:return: false]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___isPackage___: aModule [
	"Does aModule have a ``__path__'' -- is it a package, whose missing
	attributes may be submodules?"

	^ ([aModule @env1:___pyAttrLoad___: #'__path__']
		@env0:on: AttributeError do: [:ex | ex @env0:return: nil]) @env0:notNil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___isPlainCopyableMapping___: anObject [
	"True when seeding from anObject reproduces it exactly, so the copy Grail
	has always made is indistinguishable from reading it live.

	A plain dict and a module qualify: enumerating them IS their contents.
	A dict SUBCLASS does not, however ordinary it looks -- it may override
	__getitem__ or keys(), and the whole point of the tests here is that it
	does.  Answering false costs a slower path and nothing else; answering
	true wrongly silently reads the wrong values."

	(self ___isAbsentMapping___: anObject) ifTrue: [^ true].
	(anObject @env0:isKindOf: module) ifTrue: [^ true].
	(anObject @env0:isKindOf: PyInstanceDict) ifTrue: [^ true].
	(anObject @env0:isKindOf: PyModuleDict) ifTrue: [^ true].
	"EXACTLY ``dict'' -- the class a Python ``{}'' has, which is PyDict, NOT
	the KeyValueDictionary it inherits from and which nothing Python creates.
	Testing for the superclass's identity classified every dict as exotic,
	which is not a subtle mistake: it put the whole corpus on the slow live
	path, and since an unseeded scope holds nothing, globals() answered
	empty.  An exact-class test has to name the class Python instantiates."
	^ (anObject @env0:class @env0:== dict)
		@env0:or: [(anObject @env0:isKindOf: PyExecGlobals)
		@env0:or: [anObject @env0:class @env0:== KeyValueDictionary]]

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___isPrintfConversion___: conv [
	"Is ``conv'' a conversion character printf-style %-formatting accepts?
	``%'' is not listed: the caller consumes a literal ``%%'' before asking."

	^ #($s $r $a $c $d $i $u $o $x $X $e $E $f $F $g $G) @env0:includes: conv

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___isPythonIdentifier___: aString [
	"``str.isidentifier()'' without going through the Python layer -- this runs
	inside type()'s argument checking, where a raise from the check itself
	would be reported as the caller's error."

	| c |
	aString @env0:isEmpty ifTrue: [^ false].
	c := aString @env0:at: 1.
	((c @env0:isLetter) @env0:or: [c @env0:== $_]) ifFalse: [^ false].
	2 @env0:to: aString @env0:size do: [:i |
		| ch |
		ch := aString @env0:at: i.
		((ch @env0:isLetter) @env0:or: [(ch @env0:isDigit) @env0:or: [ch @env0:== $_]])
			ifFalse: [^ false]].
	^ true

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___isSubclass___: aClass of: aClassOrTuple depth: aDepth [
	"issubclass's recursive core.  ``aDepth'' bounds the nested-tuple recursion
	for the same reason isinstance's does -- see ___isInstance___:of:depth:."

	| sub target |
	aDepth @env0:> 50 ifTrue: [
		RecursionError ___signal___:
			'maximum recursion depth exceeded in __subclasscheck__'].
	sub := self ___resolveClassRef___: aClass.
	target := self ___resolveClassRef___: aClassOrTuple.
	"RECURSE per element rather than calling ___isSubclassSingle___ directly,
	mirroring isinstance:_:.  Two things the direct call got wrong: a builtin
	class name inside the tuple is still a BoundMethod (___resolveClassRef___
	was applied to the TUPLE, not its elements), so ``issubclass(B, (str, A))''
	died on ``str'' before ever reaching A; and CPython allows NESTED tuples,
	``issubclass(Super, (Child, (Super,)))'' (test_isinstance
	test_subclass_tuple), which only recursion handles."
	(target isKindOf: tuple) ifTrue: [
		target @env0:do: [:eachCls |
			(self ___isSubclass___: sub of: eachCls depth: aDepth @env0:+ 1)
				ifTrue: [^ true]
		].
		^ false
	].
	"PEP 604 union: same treatment as a tuple, per CPython's issubclass, with the
	same None -> NoneType normalisation."
	(target isKindOf: PyUnionType) ifTrue: [
		(target @env0:dynamicInstVarAt: #'__args__') @env0:do: [:eachCls |
			(self ___isSubclass___: sub
				of: (self ___normalizeUnionMember___: eachCls)
				depth: aDepth @env0:+ 1)
					ifTrue: [^ true]
		].
		^ false
	].
	"__subclasscheck__ on the metaclass wins over the built-in walk, exactly as
	__instancecheck__ does for isinstance -- see ___isInstanceSingle___:of:."
	(target isKindOf: Behavior) ifTrue: [ | hook answer |
		answer := self ___abcAnswer___: target for: sub.
		answer == nil ifFalse: [^ answer].
		hook := target ___metaclassCheckHook___: #'__subclasscheck__'.
		hook @env0:notNil ifTrue: [
			answer := (hook ___pyCallValue___: { target. sub } kw: nil) ___isTruthy___.
			(sub @env0:isKindOf: Behavior)
				ifTrue: [self ___abcNote___: answer abc: target for: sub].
			^ answer]].
	"A NON-CLASS target may supply the hook on its own type -- CPython looks
	__subclasscheck__ up on TYPE(cls) whatever cls is, and never validates the
	FIRST argument before asking, which is what lets
	``issubclass(typing.List, typing.List | typing.Tuple)'' work with a
	non-class on both sides.  See ___nonClassCheckHook___."
	"A C-extension TYPE as the target -- see ___isInstanceSingle___:of:."
	((target isKindOf: Behavior) not
		and: [target ___respondsTo___: #'___grailForeignTypeCheck___:subclass:']) ifTrue: [
			(target ___grailForeignTypeCheck___: sub subclass: true)
				@env0:ifNotNil: [:r | ^ r]].
	(target isKindOf: Behavior) ifFalse: [ | hook |
		hook := target ___nonClassCheckHook___: #'__subclasscheck__'.
		hook @env0:notNil ifTrue: [
			^ (hook ___pyCallValue___: { target. sub } kw: nil) ___isTruthy___]].
	^ self ___isSubclassSingle___: sub of: target

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___isSubclassSingle___: sub of: target [
	"issubclass with a single class argument.  The Smalltalk chain
	covers single inheritance; a multiple-inheritance class's secondary
	bases are visible only through its registered C3 MRO."

	| il baCls |
	"``issubclass(c, type)'' -- is c a METACLASS.  Two ways to be one here, and
	both must count:

	  * a PYTHON metaclass, ``class Meta(type)'', which roots at type.  This
	    is the new one, and the whole point of type existing.
	  * a SMALLTALK-written one -- EnumType above all -- which is a Behavior
	    and was never rooted at type.  While ``type'' was a BoundMethod,
	    ___resolveClassRef___ mapped it to Behavior and this case was the ONLY
	    one; dropping it regressed test_enum by ten tests and test_dict by one,
	    because copy() decides a class is atomic with ``issubclass(type(x),
	    type)'' and an enum class stopped qualifying (``type object 'MainEnum'
	    has no method '__reduce_ex__''').

	So the test is a disjunction, not a replacement.  It is stated here rather
	than by resolving ``type'' to Behavior as before, because isinstance needs
	the OTHER reading of the same name (``is x a class'') and the two can no
	longer share one substitution -- see ___isInstanceSingle___."
	(target == type) @env0:ifTrue: [
		"Argument 1 is validated first here too: ``issubclass(list[int], type)''
		is CPython's ``arg 1 must be a class'', not False."
		(sub @env0:isKindOf: Behavior) ifFalse: [
			self ___abstractClassCheck___: sub
				argMessage: 'issubclass() arg 1 must be a class'.
			"A C extension's METACLASS reaches type through its __bases__
			(numpy's _DTypeMeta); it answered False."
			^ self ___abstractIsSubclass___: sub of: type depth: 0].
		^ (sub == type)
			or: [(sub @env0:isKindOf: Behavior)
				and: [(sub @env0:inheritsFrom: type)
					or: [sub @env0:inheritsFrom: Behavior]]]].
	"OLD-STYLE PROTOCOL.  When either argument is not a real type, CPython
	does not reject: recursive_issubclass falls back to abstract_issubclass,
	which walks ``sub''s __bases__ graph looking for ``target''.  An object
	exposing a tuple __bases__ -- typically ``__bases__ = property(getbases)''
	-- therefore participates in subclass checks without being a type at all.
	Grail raised a flat ``issubclass() arg must be a type'', which was 11 of
	test_isinstance's 20 failures.  Argument 1 is checked before argument 2,
	matching CPython, so the message names the same argument it does."
	((sub isKindOf: Behavior) and: [target isKindOf: Behavior]) ifFalse: [
		self ___abstractClassCheck___: sub
			argMessage: 'issubclass() arg 1 must be a class'.
		self ___abstractClassCheck___: target
			argMessage: 'issubclass() arg 2 must be a class, a tuple of classes, or a union'.
		"An ABC's own hook first, as for a class below: a C extension's type
		is no Behavior, and numpy registers np.number with numbers.Number --
		``issubclass(np.number, numbers.Number)'' answered False while
		numbers.Number.__subclasscheck__(np.number) answered True."
		((target isKindOf: Behavior)
			and: [target ___respondsTo___: #'__subclasscheck__:']) ifTrue: [
				(target __subclasscheck__: sub) == true ifTrue: [^ true]].
		^ self ___abstractIsSubclass___: sub of: target depth: 0].
	(sub == target) ifTrue: [^ true].
	"CPython: bytearray is NOT a subclass of bytes (distinct types), though
	Grail stores bytearray as a ByteArray(=bytes) subclass.  Exclude the
	bytearray subtree from issubclass(..., bytes) before the inheritsFrom check."
	baCls := Python @env0:at: #bytearray otherwise: nil.
	(target == ByteArray and: [baCls @env0:notNil
		and: [(sub == baCls) or: [sub @env0:inheritsFrom: baCls]]]) ifTrue: [^ false].
	(sub @env0:inheritsFrom: target) ifTrue: [^ true].
	"Mirror isinstance's str widening: every text string class is a
	subclass of str (see ___isInstanceSingle___:of:)."
	(target == Unicode7 and: [(sub == CharacterCollection)
		or: [(sub @env0:inheritsFrom: CharacterCollection)
		or: [(sub == AbstractPyStr) or: [sub @env0:inheritsFrom: AbstractPyStr]]]]) ifTrue: [^ true].
	"int-subclass widening: a class routed onto AbstractPyInt by
	___subclass___'s sealed-Integer substitution IS a subclass of int.
	bool is one too -- CPython's bool subclasses int (PEP 285;
	test_bool.py test_issubclass), but Grail's Boolean sits outside the
	Integer chain.  Only this direction widens: issubclass(int, bool)
	stays False."
	(target == Integer and: [(sub == Boolean)
		or: [(sub == AbstractPyInt)
		or: [sub @env0:inheritsFrom: AbstractPyInt]]]) ifTrue: [^ true].
	"float-subclass widening -- same substitution story."
	(target == Float and: [(sub == AbstractPyFloat)
		or: [sub @env0:inheritsFrom: AbstractPyFloat]]) ifTrue: [^ true].
	"Enum-family widening: IntEnum/IntFlag/StrEnum store members on the
	int/str storage root, so their Smalltalk chain is IntFlag<IntEnum<
	AbstractPyInt (StrEnum<AbstractPyStr) and bypasses Enum -- and IntFlag
	bypasses Flag -- even though CPython makes them Enum (and IntFlag a Flag)
	subclasses.  Widen issubclass to report the CPython hierarchy the same way
	the int/str/float widenings above do, WITHOUT registering an MI MRO (which
	would reorder the super/method-resolution chain).  Classes resolved late
	(builtins.gs compiles before PyEnumTypes.gs)."
	(sub isKindOf: Behavior) ifTrue: [ | enumCls flagCls |
		enumCls := Python @env0:at: #Enum otherwise: nil.
		(enumCls @env0:notNil and: [target == enumCls]) ifTrue: [ | ie se |
			ie := Python @env0:at: #IntEnum otherwise: nil.
			se := Python @env0:at: #StrEnum otherwise: nil.
			((ie @env0:notNil and: [(sub == ie) or: [sub @env0:inheritsFrom: ie]])
				or: [se @env0:notNil and: [(sub == se) or: [sub @env0:inheritsFrom: se]]])
				ifTrue: [^ true]].
		flagCls := Python @env0:at: #Flag otherwise: nil.
		(flagCls @env0:notNil and: [target == flagCls]) ifTrue: [ | iff |
			iff := Python @env0:at: #IntFlag otherwise: nil.
			(iff @env0:notNil and: [(sub == iff) or: [sub @env0:inheritsFrom: iff]])
				ifTrue: [^ true]]].
	"ExceptionGroup widening: CPython's ExceptionGroup derives from BOTH
	BaseExceptionGroup and Exception (PEP 654), but Grail's single-inheritance
	Smalltalk chain puts it under BaseExceptionGroup only.  Report the CPython
	relationship so issubclass(ExceptionGroup, Exception) holds -- the documented
	hierarchy test_baseexception test_inheritance checks against."
	(target == (Python @env0:at: #Exception otherwise: nil)) ifTrue: [ | egCls |
		egCls := Python @env0:at: #ExceptionGroup otherwise: nil.
		(egCls @env0:notNil and: [(sub == egCls) or: [sub @env0:inheritsFrom: egCls]])
			ifTrue: [^ true]].
	il := Python @env0:at: #importlib otherwise: nil.
	il == nil ifFalse: [
		((il @env0:___mroOf___: sub) @env0:includes: target) ifTrue: [^ true]].
	"The built-ins a C type inherits -- see ___isInstanceSingle___:of:."
	((sub @env0:inheritsFrom: ShimForeignSubclass)
		and: [(ShimForeignSubclass @env0:___foreignMroOf: sub) @env0:includesIdentical: target])
			ifTrue: [^ true].
	"``__subclasscheck__:'' hook -- the issubclass analog of isinstance's
	``__instancecheck__:'' probe above.  ABCs (collections.abc, numbers)
	define it once on a shared base and every concrete ABC inherits it, so
	walk the METACLASS chain, mirroring CPython's
	``type(cls).__subclasscheck__''.  Reached only after the real chain,
	the widenings, and the C3 MRO all missed."
	(target ___respondsTo___: #'__subclasscheck__:') ifTrue: [
		^ (target __subclasscheck__: sub) == true].
	^ false

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___isViewOf___: aScope mapping: aMapping [
	"Is aMapping a dict that shows what aScope holds, and the other way round
	(PyExecGlobals), or the ``__dict__'' of a module that does (PyExecModule)?"

	(aMapping @env0:isKindOf: PyExecGlobals)
		ifTrue: [^ aMapping @env0:___namespace___ @env0:scope @env0:== aScope].
	(self ___execModuleOf___: aMapping) @env0:ifNotNil: [:m |
		^ m @env0:___execNamespace___ @env0:scope @env0:== aScope].
	^ false

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___lendModuleDict___: aMapping to: aScope [
	"Point a module's ``__dict__'' at the scope an exec() or eval() into it
	runs in, for the length of the run, and answer the module it was viewing,
	which the caller gives back with _setSource:.  nil when aMapping is not
	a module's ``__dict__'' that can be lent.

	CPython's ``globals()'' inside ``exec(src, m.__dict__)'' IS m.__dict__
	(#2767), and runpy's examples test exactly that: ``globals() is
	sys.modules[__name__].__dict__''.  Grail runs the source in a doit scope
	seeded from the module and reflected back into it when the run is over,
	and globals() answered a view of that scope: live, but another object.
	Lent, the module's own view reads and writes the scope, so answering it
	(PyModuleDict class >> on:) is both the same object and live.  Anything
	else holding m.__dict__ meanwhile sees what the run has bound so far, as
	in CPython, where the dict IS the namespace.

	GIVE IT BACK BEFORE ANY REFLECT-BACK.  Reflected into while lent, the
	scope is written into itself and the module never sees the run's
	bindings.

	Not lent:
	  * the dict of a module made by hand, which is a live view of the scope
	    already (PyExecModule);
	  * a view of a doit scope -- ``exec(src, globals())'' inside an exec, or
	    a nested exec into a dict that is lent already, which runs in that
	    same scope;
	  * a COMMITTED view (a native module's, NativeModule class >>
	    ___installCommittedInstance___).  It is every session's object, and
	    lending it would write it, and could commit the scope."

	| viewed |
	(aMapping @env0:isKindOf: PyModuleDict) ifFalse: [^ nil].
	aMapping @env0:___isDoitScope___ ifTrue: [^ nil].
	(self ___isViewOf___: aScope mapping: aMapping) ifTrue: [^ nil].
	aMapping @env0:isCommitted ifTrue: [^ nil].
	viewed := aMapping @env0:source.
	aMapping @env0:_setSource: aScope.
	^ viewed

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___lengthFrom___: result [
	"What a __len__ answered, as a length: CPython's slot_sq_length, which
	len(x) and bool(x) both go through for an object whose class defines
	__len__ (Boolean class >> ___checkedLen___:), so the two cannot disagree.

	The answer is read as an index (Object >> ___asIndex___): a bool or an
	object with __index__ counts, and a str, a float or None is the TypeError
	``'str' object cannot be interpreted as an integer''.  Then a negative
	one is CPython's ValueError, and one past an index (sys.maxsize) the
	OverflowError.  ORDER MATTERS: a hugely NEGATIVE length stays the
	ValueError, which is what ``-sys.maxsize-10'' asserts.  Only a
	LargeInteger can be too big: sys.maxsize is past the largest
	SmallInteger, and reading it is an attribute load inside a handler,
	which was most of the cost of every len() (#1214)."

	| n |
	n := result ___asIndex___.
	n @env0:< 0 ifTrue: [
		^ ValueError ___signal___: '__len__() should return >= 0'].
	(n @env0:class @env0:== SmallInteger) ifTrue: [^ n].
	n @env0:> (self ___maxIndexSize___) ifTrue: [
		^ OverflowError ___signal___:
			'cannot fit ''int'' into an index-sized integer'].
	^ n

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___lookUpInBuiltinsOverride___: aName ifAbsent: aBlock [
	"Resolve aName through the ACTIVE ``__builtins__'' override, or evaluate
	aBlock when it has no such name.

	Through __getitem__, not through a class-specific read, because the point
	of the override is that the caller chose the mapping: a MappingProxyType,
	a dict subclass, a mapping whose __getitem__ RAISES.  The last is a real
	test (test_exec_globals_error_on_get) and it is why only KeyError is
	absorbed here -- any other exception is the caller's mapping saying
	something, and swallowing it would turn a deliberate error into a
	NameError about the wrong thing."

	| override |
	override := self ___grailBuiltinsOverride___.
	override @env0:isNil ifTrue: [^ aBlock @env0:value].
	"A MODULE is a legal __builtins__ -- CPython's own is the builtins module
	at module scope and a dict inside exec, and test_exec_globals_frozen
	branches on exactly that."
	(override @env0:isKindOf: module) ifTrue: [
		^ override @env1:___globalAt___: aName @env0:asSymbol otherwise: aBlock].
	"Anything else is SUBSCRIPTED, and whatever that raises is the answer.
	That is what CPython does: a non-mapping __builtins__ surfaces as its own
	subscript error at the first lookup, not as a check at exec() time.  Only
	KeyError is absorbed, because only KeyError means ``no such name''; the
	rest -- a TypeError from an int, a caller's own exception from a mapping
	whose __getitem__ raises -- is the mapping saying something, and
	swallowing it would report a NameError about the wrong thing."
	^ [override @env1:__getitem__: aName @env0:asString]
		@env0:on: KeyError do: [:ex | ex @env0:return: aBlock @env0:value]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___lookUpInLiveGlobals___: aName ifAbsent: aBlock [
	"Read aName from the parked live globals mapping, or evaluate aBlock.
	Only KeyError is absorbed -- see ___lookUpInLiveLocals___:ifAbsent:."

	| live |
	live := self ___grailLiveGlobals___.
	live @env0:isNil ifTrue: [^ aBlock @env0:value].
	^ [live @env1:__getitem__: aName @env0:asString]
		@env0:on: KeyError do: [:ex | ex @env0:return: aBlock @env0:value]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___lookUpInLiveLocals___: aName ifAbsent: aBlock [
	"Read aName from the parked live locals mapping, or evaluate aBlock.

	Only KeyError is absorbed, for the reason it is everywhere else here: it
	is the one exception that means ``no such name''.  A mapping that raises
	something else is saying something, and turning that into a NameError
	would report the wrong thing (test_exec_globals_error_on_get)."

	| live |
	live := self ___grailLiveLocals___.
	live @env0:isNil ifTrue: [^ aBlock @env0:value].
	^ [live @env1:__getitem__: (self ___sourceNameFor___: aName @env0:asString)]
		@env0:on: KeyError do: [:ex | ex @env0:return: aBlock @env0:value]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___maxIndexSize___ [
	"The largest value that fits an index: CPython's PY_SSIZE_T_MAX, which
	is exactly ``sys.maxsize''.  Read rather than hardcoded, so the bound
	and the number a caller compares against cannot drift apart -- see
	struct >> _maxStructSize, which reads it for the same reason."

	| sysMod |
	sysMod := Python @env0:at: #'sys' otherwise: nil.
	sysMod @env0:isNil ifTrue: [^ 16r7FFFFFFFFFFFFFFF].
	^ [sysMod @env0:___instance___ @env1:___pyAttrLoad___: #'maxsize']
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: 16r7FFFFFFFFFFFFFFF]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___mergeCompileKeywords___: positional kw: kwargs [
	"compile()'s six parameters as one positional array, whichever way the
	caller spelled them: (source, filename, mode, flags, dont_inherit,
	optimize).

	Every one has been keyword-able for a long time, and Grail read only
	positionals -- so ``compile(source='pass', filename='?', mode='exec')''
	raised ``missing required argument 'source''' about an argument that was
	right there.

	Supplying one BOTH ways is CPython's TypeError, not a silent preference;
	test_compile writes that out in full."

	| names args n |
	kwargs @env0:isNil ifTrue: [^ positional].
	names := #('source' 'filename' 'mode' 'flags' 'dont_inherit' 'optimize').
	"``_feature_version'' is CPython's too, and read by _compile:kw: itself."
	TypeError @env0:___refuseKeywordsIn___: kwargs
		otherThan: (names @env0:copyWith: '_feature_version')
		for: 'compile'.
	n := positional @env0:size.
	1 @env0:to: names @env0:size do: [:i |
		(kwargs @env0:includesKey: (names @env0:at: i)) ifTrue: [
			i @env0:<= positional @env0:size ifTrue: [
				"CPython's own wording for compile(), which is NOT the generic
				``got multiple values'' text -- it names the position too."
				^ TypeError ___signal___:
					'argument for compile() given by name (''' @env0:,
					(names @env0:at: i) @env0:, ''') and position (' @env0:,
					i @env0:printString @env0:, ')'].
			n := n @env0:max: i]].
	args := Array @env0:new: n.
	1 @env0:to: n do: [:i |
		args @env0:at: i put: (i @env0:<= positional @env0:size
			ifTrue: [positional @env0:at: i]
			ifFalse: [kwargs @env0:at: (names @env0:at: i) otherwise: nil])].
	^ args

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___metaclassDir___: aClass [
	"The __dir__ a PYTHON metaclass of aClass defines, as the function the
	metaclass's attribute answers, or nil.  nil when aClass's metaclass is
	type itself, and when no Python-written class of the metaclass's chain
	defines __dir__: type's own listing is then what dir() wants, and that is
	the one aClass answers itself."

	| meta definer |
	meta := aClass ___pyMetaclass___.
	(meta @env0:isKindOf: Behavior) ifFalse: [^ nil].
	meta == type ifTrue: [^ nil].
	definer := meta @env0:whichClassIncludesSelector: #'__dir__' environmentId: 1.
	definer == nil ifTrue: [^ nil].
	(definer @env0:includesSelector: #'___pyDefinedClass___' environmentId: 1) ifFalse: [^ nil].
	^ meta ___pyAttrLoad___: #'__dir__'

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___minOrMax___: positional kw: kwargs lessThan: pickSmaller [
	"Shared helper for the varargs forms of min and max."

	| iterable keyFn default iter best done bestKey hasDefault gotAny |
	"Zero positionals is a TypeError in CPython, not the empty-sequence
	ValueError: ``min()'' is a call that never had an argument to reduce,
	which is a different mistake from ``min([])''."
	self ___requireArgs___: positional atLeast: 1
		message: (pickSmaller @env0:ifTrue: ['min'] @env0:ifFalse: ['max'])
			@env0:, ' expected at least 1 argument, got '
			@env0:, positional @env0:size @env0:printString.
	self ___checkMinMaxKeywords___: kwargs
		positional: positional
		lessThan: pickSmaller.
	keyFn := (kwargs @env0:notNil and: [kwargs @env0:includesKey: 'key'])
		@env0:ifTrue: [kwargs @env0:at: 'key']
		@env0:ifFalse: [nil].
	"Explicit key=None means no key (CPython)."
	keyFn == None ifTrue: [keyFn := nil].
	hasDefault := kwargs @env0:notNil and: [kwargs @env0:includesKey: 'default'].
	default := hasDefault @env0:ifTrue: [kwargs @env0:at: 'default'] @env0:ifFalse: [nil].
	iterable := (positional @env0:size) @env0:= 1
		@env0:ifTrue: [positional @env0:at: 1]
		@env0:ifFalse: [positional].
	iter := iterable __iter__.
	gotAny := false.
	done := false.
	best := nil.
	bestKey := nil.
	[done] @env0:whileFalse: [
		[
			| item itemKey isBetter |
			item := iter @env0:___nextOrDrained___.
			itemKey := keyFn @env0:isNil @env0:ifTrue: [item] @env0:ifFalse: [
				keyFn ___pyCallValue___: { item } kw: nil].
			gotAny @env0:ifFalse: [
				best := item.
				bestKey := itemKey.
				gotAny := true
			] @env0:ifTrue: [
				isBetter := pickSmaller
					@env0:ifTrue: [(itemKey ___cmpLt___: bestKey) ___isTruthy___]
					@env0:ifFalse: [(itemKey ___cmpGt___: bestKey) ___isTruthy___].
				isBetter @env0:ifTrue: [best := item. bestKey := itemKey]
			]
		] @env0:on: PythonLoopDrained do: [:ex | done := true]
	].
	gotAny @env0:ifFalse: [
		hasDefault @env0:ifTrue: [^ default].
		ValueError ___signal___: (pickSmaller @env0:ifTrue: ['min'] @env0:ifFalse: ['max'])
			@env0:, '() iterable argument is empty'].
	^ best

]

{ #category : 'Grail-Numeric Helpers' }
builtins >> ___modInverse___: a mod: m [
	"Modular inverse of integer `a` modulo integer `m` via the extended
	Euclidean algorithm.  Returns an integer in the sign range of `m`
	(GemStone `\\` follows the divisor's sign, matching Python `%`).
	Raises ValueError when gcd(a, m) ~= 1, mirroring CPython's
	pow(a, -1, m)."

	| oldR r oldS s q tmp |
	oldR := a.  r := m @env0:abs.
	oldS := 1.  s := 0.
	[r @env0:~= 0] @env0:whileTrue: [
		q := oldR @env0:// r.
		tmp := oldR @env0:- (q @env0:* r).  oldR := r.  r := tmp.
		tmp := oldS @env0:- (q @env0:* s).  oldS := s.  s := tmp].
	(oldR @env0:abs @env0:~= 1) ifTrue: [
		ValueError ___signal___: 'base is not invertible for the given modulus'].
	"oldR is +/-1 = gcd; normalise the coefficient's sign accordingly."
	^ (oldS @env0:* oldR) @env0:\\ m

]

{ #category : 'Grail-Numeric Helpers' }
builtins >> ___modPow___: base exp: e mod: m [
	"base ** e modulo m for e >= 0 via square-and-multiply, keeping every
	intermediate reduced mod m so huge exponents stay cheap.  Result sign
	follows m (Python `%` semantics via GemStone `\\`)."

	| result b ee |
	result := 1.
	b := base @env0:\\ m.
	ee := e.
	[ee @env0:> 0] @env0:whileTrue: [
		((ee @env0:bitAnd: 1) @env0:= 1) ifTrue: [
			result := (result @env0:* b) @env0:\\ m].
		ee := ee @env0:bitShift: -1.
		b := (b @env0:* b) @env0:\\ m].
	^ result @env0:\\ m

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___normalizeUnionMember___: aMember [
	"``X | None'' is spelled with the None SINGLETON but means NoneType, which is
	what CPython puts in __args__ -- so isinstance(None, int | None) is True.
	Grail's union keeps the singleton, so translate it at the point of use.
	Everything else passes through untouched."

	aMember == None ifTrue: [^ NoneType].
	^ aMember

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___noteExecScopeReflected___: aScope for: aDict [
	"Record what an exec()'s reflect-back left in its reused scope, so the next
	exec into aDict can tell a write made since -- by a ``global'' assignment in
	one of the scope's functions -- from a value the dict already has.  See
	___execScopeFor___:.  A scope that is not aDict's reused one is left alone.

	Also called right after exec() seeds the scope, when it matches the dict
	just as well, and kept up to date by ___doitGlobalsCurrent___:, so it is
	always what the scope held when it last agreed with the dict."

	| link snapshot |
	link := [aDict @env0:dynamicInstVarAt: #'___grailExecScope___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	((link @env0:isKindOf: Array)
		@env0:and: [(link @env0:size @env0:>= 2) @env0:and: [(link @env0:at: 2) @env0:== aScope]])
			ifFalse: [^ self].
	snapshot := IdentityKeyValueDictionary @env0:new.
	aScope @env0:keysAndValuesDo: [:key :value | snapshot @env0:at: key put: value].
	[aDict @env0:dynamicInstVarAt: #'___grailExecScope___'
		put: (Array @env0:with: aDict with: aScope with: snapshot)]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___notReversible___: aSequence [
	"CPython's reversed_new error for a type that cannot be reversed."

	^ TypeError ___signal___: ('''' @env0:, (aSequence ___pyTypeNameForError___)
		@env0:, ''' object is not reversible')

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___parseFormatSpec___: spec typeName: typeName [
	"Parse Python's format-spec mini-language
	    [[fill]align][sign][#][0][width][,|_][.precision[,|_]][type]
	into an Array: {fill. align. sign. alt. width. grouping.
	precision. type. fracGrouping. noNegZero. zeroAlign. signGiven}.  align/grouping/precision/type/
	fracGrouping are nil when absent.  fracGrouping is a SEPARATE,
	optional grouping char for the digits after the decimal point
	(only meaningful for f/F/e/E; test_format's '.10_f' ->
	'123456.123_456_000_0') -- it sits right after the precision
	digits (if any), so it's parsed at the tail of the precision
	clause, not alongside the integer-part `grouping` before it.
	Raises ValueError on trailing junk, empty precision (a dot with
	neither digits nor a grouping char after it), or 'n' combined
	with either grouping (CPython: ``Cannot specify ',' with 'n'.'')."

	| fill align sign alt width grouping precision type i n c fracGrouping noNegZero zeroAlign signGiven |
	fill := $ . align := nil. sign := $-. alt := false. zeroAlign := false. signGiven := false.
	width := 0. grouping := nil. precision := nil. type := nil.
	fracGrouping := nil. noNegZero := false.
	i := 1. n := spec @env0:size.
	(n @env0:>= 2 and: [#($< $> $^ $=) @env0:includes: (spec @env0:at: 2)])
		ifTrue: [
			fill := spec @env0:at: 1.
			align := spec @env0:at: 2.
			i := 3]
		ifFalse: [
			(n @env0:>= 1 and: [#($< $> $^ $=) @env0:includes: (spec @env0:at: 1)])
				ifTrue: [
					align := spec @env0:at: 1.
					i := 2]].
	(i @env0:<= n and: [#($+ $- $ ) @env0:includes: (spec @env0:at: i)]) ifTrue: [
		sign := spec @env0:at: i. signGiven := true. i := i @env0:+ 1].
	"PEP 682's ``z'' -- negative-zero coercion -- sits between the sign and the
	``#'' flag.  ONLY there: ``z+f'' and ``fz'' are invalid specs, and they stay
	invalid because a ``z'' anywhere else is simply not consumed and falls through
	to the type check (test_format test_specifier_z_error)."
	(i @env0:<= n and: [(spec @env0:at: i) @env0:= $z]) ifTrue: [
		noNegZero := true. i := i @env0:+ 1].
	(i @env0:<= n and: [(spec @env0:at: i) @env0:= $#]) ifTrue: [
		alt := true. i := i @env0:+ 1].
	(i @env0:<= n and: [(spec @env0:at: i) @env0:= $0]) ifTrue: [
		"The '0' flag always sets the fill char, even when align was
		already given explicitly -- it only DEFAULTS align to '=' (the
		sign-aware zero-pad) when align is otherwise unset (test_format:
		format(x, '>021_._f') keeps align '>' but still zero-fills)."
		align == nil ifTrue: [align := $=. zeroAlign := true].
		fill := $0.
		i := i @env0:+ 1].
	[i @env0:<= n and: [(spec @env0:at: i) @env0:isDigit]] @env0:whileTrue: [
		width := self ___specInteger___: (width @env0:* 10) @env0:+ (spec @env0:at: i) @env0:digitValue.
		i := i @env0:+ 1].
	(i @env0:<= n and: [#($, $_) @env0:includes: (spec @env0:at: i)]) ifTrue: [
		grouping := spec @env0:at: i. i := i @env0:+ 1.
		self ___checkDuplicateGrouping___: spec at: i first: grouping].
	(i @env0:<= n and: [(spec @env0:at: i) @env0:= $.]) ifTrue: [
		i := i @env0:+ 1.
		"A dot needs SOMETHING after it -- either precision digits or
		(new in 3.14) a fraction grouping char directly; a dot at the
		very end, or followed by neither, is 'missing precision'."
		((i @env0:> n) or: [(spec @env0:at: i) @env0:isDigit @env0:not
			and: [(#($, $_) @env0:includes: (spec @env0:at: i)) @env0:not]])
			ifTrue: [ValueError ___signal___: 'Format specifier missing precision'].
		((i @env0:<= n) and: [(spec @env0:at: i) @env0:isDigit]) ifTrue: [
			precision := 0.
			[i @env0:<= n and: [(spec @env0:at: i) @env0:isDigit]] @env0:whileTrue: [
				precision := self ___specInteger___: (precision @env0:* 10) @env0:+ (spec @env0:at: i) @env0:digitValue.
				i := i @env0:+ 1].
			"CPython stores the precision in a C int and rejects anything wider;
			Grail's is an arbitrary-precision Integer, so ``format(1.2, '.%df' %
			(sys.maxsize + 1))'' went on to ask for that many fraction digits and
			died on an UNCATCHABLE NumericError (``an Integer would exceed 130144
			bits'').  Cap it here so the failure is the ValueError CPython raises
			(test_format test_precision)."
			precision @env0:> 2147483647 ifTrue: [
				ValueError ___signal___: 'precision too big']].
		"Optional fraction-part grouping char, right after the precision
		digits (if any) -- e.g. '.10_f' or the digit-less '._f'.  A
		SECOND such char (or leftover digits after it) isn't consumed
		here and falls through to the type check below, which rejects
		it as an invalid format specifier (test_format: '.6_,f' etc.)."
		(i @env0:<= n and: [#($, $_) @env0:includes: (spec @env0:at: i)]) ifTrue: [
			fracGrouping := spec @env0:at: i. i := i @env0:+ 1.
			"The fraction-grouping position needs the SAME diagnosis as the
			integer one: ``{:.,_f}'' is a mixed pair, not trailing junk."
			self ___checkDuplicateGrouping___: spec at: i first: fracGrouping]].
	"CPython's last step (Python/formatter_unicode.c:303-325): more than one
	character left is an invalid specifier, and exactly one is the
	presentation type, whatever it is.  Each type's formatter refuses a code it
	does not have (___checkPresentationType___:in:), so ``format(3, 'q')'' is
	``Unknown format code 'q' ...''; Grail called it an invalid specifier."
	(n @env0:- i) @env0:>= 1 ifTrue: [
		^ self ___badFormatSpec___: spec typeName: typeName].
	i @env0:= n ifTrue: [type := spec @env0:at: i].
	(type @env0:= $n and: [grouping @env0:notNil or: [fracGrouping @env0:notNil]]) ifTrue: [
		ValueError ___signal___: ('Cannot specify ''' @env0:,
			(String @env0:with: (grouping @env0:ifNil: [fracGrouping])) @env0:, ''' with ''n''.')].
	"Slot 11: the '=' in slot 2 was DEFAULTED by the '0' flag, not written.
	A str needs the difference -- see ___formatStrValue___:parsed:.  Slot 12:
	the sign in slot 3 was WRITTEN, not the '-' default; CPython refuses an
	explicit one, '-' included, for a str and for an int's 'c'.  A ``z'' is
	refused by the int and str formatters, where CPython refuses it, by
	presentation type including the absent one: ``format(3, 'z')'' raises.
	Slot 13: the value's type name, for the formatters' own messages."
	^ { fill. align. sign. alt. width. grouping. precision. type. fracGrouping.
		noNegZero. zeroAlign. signGiven. typeName }

]

{ #category : 'Grail-Numeric Helpers' }
builtins >> ___pow3Dunder___: recv args: argArray base: baseName [
	"Call recv's THREE-ARG power dunder if it has one, else answer
	NotImplemented so the caller can try the next candidate.

	baseName is '__pow__' or '__rpow__'; the selector probed is the varargs
	form ``___pow__:kw:'' / ``___rpow__:kw:'', derived the same way
	___grailBinOpDNU___ derives it.  A dunder that declines by RETURNING
	NotImplemented is indistinguishable here from one that does not exist,
	which is what the caller wants in both cases."

	| sel ni |
	ni := Python @env0:at: #NotImplemented otherwise: nil.
	"An INT's varargs form is int's own slot wrapper (Integer >>
	___pow__:kw:), not a class's three-argument dunder: it computes where the
	slot would decline, so asking it first would answer pow(2, I(3), 5)
	before I's __rpow__ and pow(10, Decimal(2), 7) before Decimal's.  An int
	is left to the fast path above and to the operand's dunder.  A kernel
	Integer has no Python subclass, so the class test names exactly that."
	(recv @env0:isKindOf: Integer) ifTrue: [^ ni].
	sel := ('_' @env0:, baseName @env0:, ':kw:') @env0:asSymbol.
	(recv @env1:___respondsTo___: sel) ifFalse: [^ ni].
	^ recv @env0:perform: sel env: 1 withArguments: { argArray. nil }

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___printfAsFloat___: value [
	"``%e/%E/%f/%F/%g/%G'' operand for str %-formatting.  A bare
	``value asFloat'' silently accepted a STRING, because GemStone's
	String>>asFloat PARSES one -- so ``'%g' % '1''' produced ``1'' where
	CPython raises TypeError (test_format test_str_format)."

	(value isKindOf: Float) ifTrue: [^ value].
	(value isKindOf: Integer) ifTrue: [^ value @env0:asFloat].
	(value isKindOf: Boolean) ifTrue: [^ value ifTrue: [1.0] ifFalse: [0.0]].
	(value ___respondsTo___: #'__float__') ifTrue: [^ (value __float__) @env0:asFloat].
	(value ___hasIndexDunder___) ifTrue: [^ (value __index__) @env0:asFloat].
	TypeError ___signal___: ('must be real number, not '
		@env0:, (self ___pyTypeNameOf___: value))

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___printfAsInteger___: value conv: conv [
	"``%d/%i/%u/%o/%x/%X'' operand for str %-formatting.  As with
	___printfAsFloat___, the bare ``value asInteger'' it replaces PARSED a
	string, so ``'%d' % '1''' answered ``1''.  d/i/u take any real number
	(``'%d' % 3.7'' truncates, as in CPython); o/x/X require an integer."

	(value isKindOf: Integer) ifTrue: [^ value].
	(value isKindOf: Boolean) ifTrue: [^ value ifTrue: [1] ifFalse: [0]].
	"d/i/u convert as int() does, __int__ before __index__ (PyNumber_Long,
	Objects/unicodeobject.c:14909-14914); o/x/X by __index__ alone."
	((conv @env0:= $d) @env0:or: [(conv @env0:= $i) @env0:or: [conv @env0:= $u]]) ifTrue: [
		(value isKindOf: Float) ifTrue: [^ value @env0:truncated].
		(value ___respondsTo___: #'__int__') ifTrue: [^ value __int__].
		(value ___hasIndexDunder___) ifTrue: [^ value __index__].
		TypeError ___signal___: ('%' @env0:, (String @env0:with: conv)
			@env0:, ' format: a real number is required, not '
			@env0:, (self ___pyTypeNameOf___: value))].
	(value ___hasIndexDunder___) ifTrue: [^ value __index__].
	TypeError ___signal___: ('%' @env0:, (String @env0:with: conv)
		@env0:, ' format: an integer is required, not '
		@env0:, (self ___pyTypeNameOf___: value))

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___printfCharBody___: value [
	"``%c'' operand for str %-formatting: an int code point, or a ONE-character
	string.  The range check is not cosmetic -- an out-of-range code point used
	to reach Character class>>codePoint:, whose OutOfRange is a SMALLTALK error
	that Python ``except'' cannot catch, so ``'%c' % -1'' aborted the whole
	module instead of raising OverflowError (test_format test_str_format).
	The other shapes fell through to ``value asString'', which turned
	``'%c' % 3.14'' into ``3.14'' -- four characters from a %c.

	Both shapes come down to a code point, as in CPython's formatchar
	(Objects/unicodeobject.c:14991-15026), and chr() builds the character, so
	a lone surrogate is a %c like any other: chr() answers it as a
	PyStrSurrogate.  Building it here as a Character was an UNCATCHABLE
	OutOfRange for ``'%c' % 0xd800'', and a one-character str holding a
	surrogate, which is not a CharacterCollection, was refused as not a str."

	| iv codePoints |
	value @env0:___isPyStr___ ifTrue: [
		codePoints := value @env0:___pyCodePoints___.
		codePoints @env0:size @env0:= 1 ifTrue: [^ self chr: codePoints @env0:first].
		TypeError ___signal___:
			('%c requires an int or a unicode character, not a string of length '
				@env0:, codePoints @env0:size @env0:printString)].
	iv := nil.
	(value isKindOf: Integer) ifTrue: [iv := value]
	ifFalse: [
		(value isKindOf: Boolean) ifTrue: [iv := value ifTrue: [1] ifFalse: [0]]
		ifFalse: [
			"An int SUBCLASS (or any __index__ provider) is accepted, as in
			CPython; a float is not, since it has no __index__."
			(value ___hasIndexDunder___) ifTrue: [iv := value __index__]]].
	"Named with %T, as CPython names it (Objects/unicodeobject.c:15008-15011)."
	iv @env0:isNil ifTrue: [
		TypeError ___signal___: ('%c requires an int or a unicode character, not '
			@env0:, (bytes ___pyQualifiedTypeNameOf___: value))].
	((iv @env0:>= 0) @env0:and: [iv @env0:<= 16r10FFFF]) ifFalse: [
		OverflowError ___signal___: '%c arg not in range(0x110000)'].
	^ self chr: iv

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___printfConvert___: value conv: conv flags: flags width: width precision: precision [
	"Render one printf %-field for str.__mod__: apply flags (- + space # 0),
	width and precision per the conversion char, reusing the str.format()
	value formatters for padding/sign/precision.  Conversions: s r a c
	(string-like) · d i u o x X (integer) · e E f F g G (float)."

	| leftAlign zeroPad plusSign spaceSign altForm body align fill iv neg absval digits prefix signStr signLen p |
	leftAlign := flags @env0:includes: $-.
	zeroPad := (flags @env0:includes: $0) @env0:and: [leftAlign @env0:not].
	plusSign := flags @env0:includes: $+.
	spaceSign := flags @env0:includes: (Character @env0:space).
	altForm := flags @env0:includes: $#.

	"--- string-like conversions: s r a c ---"
	(conv @env0:= $s @env0:or: [conv @env0:= $r @env0:or: [
		conv @env0:= $a @env0:or: [conv @env0:= $c]]]) ifTrue: [
		"%s IS str(value) and %r IS repr(value), so both delegate to the
		builtins that already implement them.  They used to fall back to
		Smalltalk asString / printString for anything outside a hand-kept
		list of types (ByteArray, CharacterCollection, Float), which leaked
		Smalltalk spellings into Python output for everything else:

		    '%s' % True        -> 'true'                  not 'True'
		    '%s' % None        -> 'aNoneType'             not 'None'
		    '%s' % [1, 2]      -> 'anOrderedCollection'   not '[1, 2]'
		    '%r' % [1, 2]      -> 'anOrderedCollection( 1, 2)'
		    '%r' % {'k': 1}    -> 'aPyDict( ''k''->1)'
		    '%r' % a_function  -> 'aBoundMethod'
		    '%r' % obj         -> 'aFoo', IGNORING a user __repr__

		The list grew one type at a time as individual tests demanded it,
		which is why str/bytes/float looked right while everything else did
		not.  Delegating instead fixes the whole matrix at once, and keeps
		the reasons those three were special-cased: bytes repr is ``b'...'''
		rather than 'aByteArray( 32, ...)'; str repr escapes control
		characters, so an embedded tab becomes '\t' and a NUL the four chars
		'\x00' (test_int / test_float test_error_message); and Float repr
		uses CPython's exponent-sign and inf/nan/-0.0 spellings rather than
		GemStone's ('%r' % 1e16 -> '1e+16').  All three now arrive via their
		own __repr__ through repr(), which is where that behaviour lives.

		No DNU risk: object carries env-1 __repr__ and __str__ defaults, so
		every value -- including nil, booleans and kernel numbers -- answers
		both.  And a value whose __repr__ RAISES still propagates rather than
		being masked, as before and as in CPython, because nothing here
		catches: builtins>>repr: is a bare ``anObject __repr__''.

		``str __new__:'' rather than ``value __str__'' so a str SUBCLASS coerces
		down to a plain str exactly as str() does -- it IS what str() does now
		that the builtins>>str: fast path is gone.

		The str itself, not its asString: a str holding a lone surrogate has no
		Smalltalk string (PyStrSurrogate >> asString refuses), and every other
		one is made a Smalltalk string by ___formatPadBody___ below."
		conv @env0:= $s ifTrue: [body := str __new__: value].
		conv @env0:= $r ifTrue: [body := (self repr: value) @env0:asString].
		conv @env0:= $a ifTrue: [body := (self ascii: value) @env0:asString].
		conv @env0:= $c ifTrue: [body := self ___printfCharBody___: value].
		"precision truncates s/r/a (not c)."
		(conv @env0:~= $c @env0:and: [
			precision ~~ nil @env0:and: [body @env0:size @env0:> precision]]) ifTrue: [
			body := body @env0:copyFrom: 1 to: precision].
		"Precision and width count code points, as for any str
		(unicode_format_arg_output, Objects/unicodeobject.c:15326-15475), so a
		body holding a lone surrogate is sliced and padded by its own class."
		body @env0:___pyPlainStr___ ifNil: [
			^ body @env0:___paddedTo: width leftAligned: leftAlign].
		align := leftAlign ifTrue: [$<] ifFalse: [$>].
		^ self ___formatPadBody___: body fill: (Character @env0:space)
			align: align width: width signLength: 0].

	"--- float conversions: e E f F g G ---"
	(#($e $E $f $F $g $G) @env0:includes: conv) ifTrue: [
		fill := zeroPad ifTrue: [$0] ifFalse: [Character @env0:space].
		align := leftAlign ifTrue: [$<] ifFalse: [zeroPad ifTrue: [$=] ifFalse: [$>]].
		p := {
			fill.
			align.
			(plusSign ifTrue: [$+] ifFalse: [
				spaceSign ifTrue: [Character @env0:space] ifFalse: [$-]]).
			altForm.
			width.
			nil.
			precision.
			conv.
			nil "fracGrouping: printf-style '%' formatting has no grouping syntax" }.
		^ self ___formatFloatValue___: (self ___printfAsFloat___: value) parsed: p].

	"--- integer conversions: d i u o x X ---"
	iv := self ___printfAsInteger___: value conv: conv.
	neg := iv @env0:< 0.
	absval := iv @env0:abs.
	prefix := ''.
	(conv @env0:= $d @env0:or: [conv @env0:= $i @env0:or: [conv @env0:= $u]]) ifTrue: [
		"Decimal, so sys.set_int_max_str_digits applies: '%d' % (10 ** 4300)
		raises in CPython, as str() does.  o/x/X are power-of-two, exempt."
		absval ___checkIntStrDigitLimit___.
		digits := absval @env0:printString].
	conv @env0:= $o ifTrue: [
		digits := absval @env0:printStringRadix: 8.
		altForm ifTrue: [prefix := '0o']].
	conv @env0:= $x ifTrue: [
		digits := (absval @env0:printStringRadix: 16) @env0:asLowercase.
		altForm ifTrue: [prefix := '0x']].
	conv @env0:= $X ifTrue: [
		digits := (absval @env0:printStringRadix: 16) @env0:asUppercase.
		altForm ifTrue: [prefix := '0X']].
	digits == nil ifTrue: [
		"Name the offending character, as CPython does -- ``unsupported format
		character 'z''' -- so a caller can tell WHICH conversion it got wrong.
		test_format's test_specifier_z_error checks exactly this for ``%z.1f'',
		since ``z'' is a format-SPEC option and has no %-conversion meaning."
		ValueError ___signal___: ('unsupported format character '''
			@env0:, (String @env0:with: conv) @env0:, '''')].
	"integer precision = minimum digit count; the 0 flag is ignored when given."
	precision ~~ nil ifTrue: [
		((precision @env0:= 0) @env0:and: [absval @env0:= 0])
			ifTrue: [digits := '']
			ifFalse: [[digits @env0:size @env0:< precision]
				@env0:whileTrue: [digits := '0' @env0:, digits]]].
	signStr := neg ifTrue: ['-'] ifFalse: [
		plusSign ifTrue: ['+'] ifFalse: [spaceSign ifTrue: [' '] ifFalse: ['']]].
	body := signStr @env0:, prefix @env0:, digits.
	signLen := signStr @env0:size @env0:+ prefix @env0:size.
	(zeroPad @env0:and: [precision == nil])
		ifTrue: [fill := $0. align := $=]
		ifFalse: [fill := Character @env0:space.
			align := leftAlign ifTrue: [$<] ifFalse: [$>]].
	^ self ___formatPadBody___: body fill: fill align: align width: width signLength: signLen

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___printKwarg___: kwargs named: aName default: aDefault [
	"One of print's string-valued keywords.  An explicit None means ``use the
	default'', which is CPython's rule for sep and end -- ``print(x, sep=None)''
	is the same as omitting it, not an empty separator."

	| v |
	kwargs @env0:isNil ifTrue: [^ aDefault].
	v := kwargs @env0:at: aName otherwise: nil.
	(v @env0:isNil or: [v @env0:== None]) ifTrue: [^ aDefault].
	"A non-string is a TypeError, naming the keyword and the type it got --
	CPython's exact wording, since test_print matches the message."
	((v isKindOf: CharacterCollection) or: [v isKindOf: PyStrSurrogate]) ifFalse: [
		^ TypeError ___signal___: aName @env0:, ' must be None or a string, not '
			@env0:, (bytes ___pyTypeNameOf___: v)].
	^ v

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___printTarget___: kwargs [
	"Where print writes: the ``file'' argument, else sys.stdout, else nil
	meaning the console.

	sys.stdout is read at CALL TIME rather than captured, so reassigning it
	redirects subsequent prints -- the whole point of
	test.support.captured_stdout().

	Grail's own sys.stdout USED to be None, and ``nil'' here meant exactly
	that.  It is now a PyConsoleStream, so that vendored CPython source which
	writes through the stream object rather than with print (argparse's
	_print_message, traceback.print_exc) has something to write to.  A print
	must not change route because of it, so the console stream is RECOGNISED
	and answered as nil -- the console -- which puts print back on
	byte-identically the path it was on.  Only a target that is NOT the console
	stream is a redirect: ``sys.stdout = io.StringIO()'' is written through
	exactly as before, and so is an explicit ``file='' argument.  A None
	sys.stdout still means the console too, so ``sys.stdout = None'' (how a
	fixture restores it) keeps working."

	| f sysMod out |
	kwargs @env0:isNil ifFalse: [
		f := kwargs @env0:at: 'file' otherwise: nil.
		(f @env0:notNil and: [f @env0:~~ None]) ifTrue: [
			"``print(x, file=sys.stdout)'' -- the same console, spelled
			explicitly.  Answering nil for it keeps that spelling on the console
			path rather than sending it through write:, which would reach the
			same sink by a longer route.  Not for ``file=sys.stderr'': that
			stream's write goes to the console's ERROR channel (#1972)."
			((f @env0:isKindOf: PyConsoleStream) and: [f ___isError___ not])
				ifTrue: [^ nil].
			^ f]].
	sysMod := Python @env0:at: #'sys' otherwise: nil.
	sysMod @env0:isNil ifTrue: [^ nil].
	"___pyAttrLoad___ rather than the ``stdout'' accessor send.  An assignment
	``sys.stdout = buf'' lands in the module instance's DYNAMIC store, while
	the compiled accessor keeps answering the None it was initialised with and
	shadows it -- so the accessor reports no redirection ever happened.  This
	is the path a Python-level ``sys.stdout'' read already takes."
	out := [sysMod @env0:___instance___ @env1:___pyAttrLoad___: #'stdout']
		@env0:on: AbstractException do: [:ex |
			BaseException @env0:___passStackOverflow___: ex.
			ex @env0:return: nil].
	(out @env0:isNil or: [out @env0:== None]) ifTrue: [^ nil].
	"The console's ERROR stream rebound as sys.stdout is a redirect like any
	other: written through, to the error channel (#1972)."
	((out @env0:isKindOf: PyConsoleStream) and: [out ___isError___ not])
		ifTrue: [^ nil].
	^ out

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___printText___: pieces [
	"The text print() writes in one write: its str pieces, the separators and
	``end'' joined.  None of them holds a lone surrogate -- print writes those
	piece by piece -- so this is an ordinary string."

	| text |
	text := WriteStream @env0:on: Unicode7 @env0:new.
	pieces @env0:do: [:p | text @env0:nextPutAll: p @env0:asString].
	^ text @env0:contents

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___printWrite___: text to: target [
	"One write of print()'s text: to the console when target is nil, else
	through the target's write."

	target @env0:isNil ifTrue: [
		"The console is sys.stdout, whose write: decides a str holding a lone
		surrogate (#2976): strict UTF-8 refuses it, as CPython's stdout does
		under a UTF-8 locale."
		(text @env0:isKindOf: PyStrSurrogate) ifTrue: [
			^ (PyConsoleStream @env0:___named___: '<stdout>') write: text].
		^ self ___consoleWrite___: text].
	"``file'' only has to provide write(); anything else is an AttributeError
	naming it, which is what CPython raises for ``print('', file='')'' -- and
	what a bare send produced instead was an uncatchable MessageNotUnderstood.
	Both spellings are probed: a Python ``def write(self, s)'' compiles to the
	fixed-arity selector, and one with defaults or *args to the varargs form."
	((target ___respondsTo___: #'write:')
		or: [target ___respondsTo___: #'_write:kw:'])
			ifTrue: [^ target @env1:write: text].
	^ self ___writeThroughAttribute___: target text: text

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___probingAttr___: anObject named: aName [
	"___attrLoad___:named: for a caller that will CATCH the miss -- getattr with a
	default, hasattr.  Publishes the (object, name) pair for the duration, so the
	AttributeError for exactly that miss skips the raise-time frame snapshot,
	which nothing will ever render (BaseException>>___captureFrameLocalsIfSuggestible___).
	The previous pair is restored on the way out, so a probe nested inside a
	property getter or a __getattr__ hook leaves the outer one intact."

	| temps prev |
	temps := SessionTemps @env0:current.
	prev := temps @env0:at: #'GrailAttrProbe' otherwise: nil.
	temps @env0:at: #'GrailAttrProbe' put: { anObject. aName }.
	^ [self ___attrLoad___: anObject named: aName]
		@env0:ensure: [temps @env0:at: #'GrailAttrProbe' put: prev]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___pyArgTypeName___: anObject [
	"The type name CPython uses when it refuses an ARGUMENT: the class
	name, except that None is named ``None'' rather than ``NoneType''.
	``format() argument 2 must be str, not None'' is the exact wording,
	and the same convention runs through the argument-clinic messages."

	anObject == None ifTrue: [^ 'None'].
	^ bytes ___pyTypeNameOf___: anObject

]

{ #category : 'Grail-Dynamic Rebinding' }
builtins >> ___pyAttrDelete___: aName [
	"``del builtins.x'' -- same sync as the store: with the slot gone the
	name is back to original, so any forwarders are unwound."

	| r |
	r := super ___pyAttrDelete___: aName.
	self ___syncBuiltinOverride___: aName.
	^ r

]

{ #category : 'Grail-Dynamic Rebinding' }
builtins >> ___pyAttrStore___: aName put: aValue [
	"A store on the BUILTINS module (``builtins.len = fake'',
	setattr(builtins, ...)) must reach the direct call sites CallAst
	compiled -- ``len(x)'' is a Smalltalk send of ``len:'' to this
	singleton, which no dynamic-instVar write can redirect.  The store
	itself proceeds as for any module (super); the sync then keeps the
	COMPILED side honest: the first override of a name captures the
	original method sources and compiles forwarders for every selector
	shape the name has, each calling whatever the slot currently holds;
	storing the original back (how test.support.swap_attr restores --
	the value it re-stores is the BoundMethod the read cached, so it is
	recognisable) recompiles the originals.  The cost lands entirely on
	the rare rebinder; ordinary calls stay direct sends
	(test_dynamic's RebindBuiltinsTests -- the modify_builtins family)."

	| r |
	r := super ___pyAttrStore___: aName put: aValue.
	self ___syncBuiltinOverride___: aName.
	^ r

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___pyIter___: anIterable [
	"Smalltalk-level mirror of itertools._iter's eager validation (see that
	function's docstring for the full rationale).  Real CPython's iter() /
	PyObject_GetIter does not just call __iter__ and trust the result -- it
	raises TypeError immediately for an object missing both __iter__ and
	__getitem__, and ALSO raises immediately when __iter__() returns an
	object that itself lacks __next__ (an ``iter() returned non-iterator of
	type ...'' TypeError).  Grail's PythonInstance fallback compiles catchable
	__iter__/__next__/__getitem__ stubs onto every instance, so a plain
	getattr-style probe can't tell a genuine iterable from one that merely
	inherited the fallback -- ___hasProtocolForCall___ tests method
	OWNERSHIP below that fallback level (and, unlike ___hasProtocol___,
	answers for a CLASS receiver whether calling aName on that class
	itself works, via its METACLASS -- needed for e.g. Enum classes,
	which are iterable through their metaclass's __iter__: iter(MainEnum)
	must not raise, see test_enum).  Used by map:_:/filter:_:/zip so those
	builtins reject non-iterables as eagerly as CPython does (see
	test_itertools.TestVariousIteratorArgs)."

	| result |
	(anIterable ___hasProtocolForCall___: '__getitem__') ifTrue: [^ anIterable __iter__].
	(anIterable ___hasProtocolForCall___: '__iter__') ifTrue: [
		result := anIterable __iter__.
		(result ___hasProtocolForCall___: '__next__') ifFalse: [
			TypeError ___signal___: ('iter() returned non-iterator of type '''
				@env0:, (result ___pyTypeNameForError___)) @env0:, ''''].
		^ result].
	"The PYTHON type name -- ``'int' object is not iterable'' -- not the
	GemStone class behind the value, which read 'SmallInteger' from enumerate,
	zip and map (test_pickle's test_bad_object_list_items)."
	TypeError ___signal___: (('''' @env0:, (anIterable ___pyTypeNameForError___))
		@env0:, ''' object is not iterable')

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___pyTypeNameOf___: value [
	"The PYTHON type name for an error message -- ``str'', not ``Unicode7''.
	Falls back to the Smalltalk class name if the Python route fails, so a
	diagnostic can never itself raise."

	^ [(value @env1:__class__) ___pyTpName___]
		@env0:on: AbstractException
		do: [:ex |
			BaseException @env0:___passStackOverflow___: ex.
			ex @env0:return: value @env0:class @env0:name @env0:asString]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___radixInteger___: aNumber [
	"The kernel Integer bin/hex/oct render.  CPython's bin/hex/oct coerce the
	argument with operator.index() -- i.e. x.__index__() -- so any object with
	__index__ works.  A kernel Integer is the fast path (used as-is); anything
	else (notably a mixed-in-int enum member -- class E(HexInt, Enum) -- which
	is AbstractPyInt-rooted and does NOT understand the kernel
	#printStringRadix:, yet answers __index__ with its int value) is routed
	through __index__.

	An object with NO __index__ used to be handed to #printStringRadix:
	anyway -- an env-0 MessageNotUnderstood, which Python cannot catch, so
	``bin(())'' did not raise TypeError, it took down the whole module run.
	``___asIndex___'' is the shared PEP 357 coercion and already raises
	CPython's ``'tuple' object cannot be interpreted as an integer''."

	(aNumber @env0:isKindOf: Integer) ifTrue: [^ aNumber].
	^ aNumber ___asIndex___

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___radixString___: aNumber prefix: aPrefix radix: aRadix [
	"Shared render for bin/oct/hex.

	The SIGN goes in front of the base prefix, not inside it: CPython's
	bin(-1) is '-0b1', and Grail answered '0b-1' because the kernel's
	#printStringRadix: emits its own leading minus and the prefix was
	simply concatenated ahead of it.  Wrong for every negative input to
	all three builtins, and silently so -- a plausible-looking string
	that no Python parser accepts."

	| v |
	v := self ___radixInteger___: aNumber.
	v @env0:< 0 ifTrue: [
		^ '-' @env0:, aPrefix @env0:, (v @env0:negated @env0:printStringRadix: aRadix)].
	^ aPrefix @env0:, (v @env0:printStringRadix: aRadix)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___realBuiltinsView___ [
	"builtins.__dict__: the one memoised view, the object every module's
	``__builtins__'' is (importlib class >> ___stampBuiltinsOn___:)."

	^ (Python @env0:at: #'PyModuleDict') @env0:___forModuleNamed___: 'builtins'

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___reflectDeletionsOf___: aScope into: aMapping [
	"Take out of aMapping each name its exec scope has deleted since the name
	reached aMapping during an exec -- CPython's DELETE_NAME, which pops the
	dict.

	exec() into a plain dict runs in a scope linked from the dict
	(___execScopeFor___:), and a module-level ``del x'' there only empties x's
	slot.  The reflect-back at the end of the exec deletes a SEEDED name whose
	slot is empty, but not one the exec bound itself: an empty slot that was
	not seeded is also what a name the source never bound leaves (a star
	import declares every name the module might export).  That is right only
	while the name has not reached the dict, and three things put it there
	while the exec runs: a ``__globals__'' read of a function the exec made
	(___doitGlobalsCurrent___:), and the start and the end of another exec
	into the same dict.  Each records what it wrote in the link's snapshot,
	which is how a deletion is told from a name never bound: the slot is empty
	now and the snapshot holds a value.  Without this, after ``def f(): pass;
	f.__globals__; del f'' the dict kept f, and an exec into it later bound
	f again (#3516).

	ONLY WHILE aMapping STILL HOLDS THE SNAPSHOT'S VALUE.  Something that
	stored into the dict directly after the ``del'' made a new binding, which
	CPython would keep as well.  The snapshot then says the name is gone, so a
	later sync does not delete it again, and a rebinding to the same object
	counts as a change.

	A mapping with no snapshot for aScope -- a three-argument exec's locals,
	a fresh scope -- has nothing to reflect."

	| link snapshot |
	link := [aMapping @env0:dynamicInstVarAt: #'___grailExecScope___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	((link @env0:isKindOf: Array)
		@env0:and: [(link @env0:size @env0:>= 3)
		@env0:and: [((link @env0:at: 1) @env0:== aMapping)
		@env0:and: [(link @env0:at: 2) @env0:== aScope]]])
			ifFalse: [^ self].
	snapshot := link @env0:at: 3.
	aScope @env0:keysAndValuesDo: [:key :value | | was |
		value @env0:== nil ifTrue: [
			was := snapshot @env0:at: key otherwise: nil.
			was @env0:== nil ifFalse: [ | pyName |
				pyName := NameAst @env0:doitScopeNameToPythonName: key.
				((aMapping @env0:at: pyName ifAbsent: [nil]) @env0:== was)
					ifTrue: [self ___deleteReflected___: pyName from: aMapping].
				snapshot @env0:at: key put: nil]]]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___reflectDoitLocalsNow___: aScope record: aRecord [
	"Write what a doit has bound so far into exec()'s or eval()'s separate
	locals mapping and answer that mapping -- ``locals()'' in the middle of
	the run (___doitLocalsView___:).

	aRecord is { locals. seeded. globalNames. globals }, as _exec: or _eval:
	left it on the scope.  The write is the reflect-back the end of the run
	makes, so a ``global'' name still goes to the globals and a deleted one
	leaves the mapping.  Afterwards the seeded record says what the mapping now
	holds, so the end-of-run reflect writes only what changes after this
	point: a name bound here and deleted later still leaves the mapping, and
	one deleted here is not deleted a second time."

	| seeded |
	seeded := aRecord @env0:at: 2.
	self ___reflectDoitScope___: aScope seeded: seeded into: (aRecord @env0:at: 1)
		globalNames: (aRecord @env0:at: 3) globals: (aRecord @env0:at: 4).
	aScope @env0:keysAndValuesDo: [:key :value |
		(NameAst @env0:___isDoitHandle___: key) @env0:ifFalse: [
				value @env0:== nil
					ifTrue: [seeded @env0:removeKey: key ifAbsent: [nil]]
					ifFalse: [seeded @env0:at: key put: value]]].
	^ aRecord @env0:at: 1

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___reflectDoitScope___: aScope seeded: seeded into: targetDict [
	"Reflect back with no ``global'' overrides -- eval()'s case, since a
	``global'' statement cannot appear inside an expression."

	^ self ___reflectDoitScope___: aScope seeded: seeded into: targetDict
		globalNames: nil globals: nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___reflectDoitScope___: aScope seeded: seeded into: targetDict globalNames: globalNames globals: globalsDict [
	"Write the bindings an exec/eval doit produced back into targetDict, with
	string keys (Python convention) and the pseudo-variable mangling undone.

	Only the bindings the SOURCE produced: an entry still holding the exact
	object it was seeded with is the caller's own and is skipped, so
	``exec(src, globals_dict, l)'' leaves l holding what src bound rather than
	a copy of globals_dict.  The comparison is by IDENTITY, so rebinding a
	name to an equal-but-distinct object still counts.  It does mean a
	rebinding to the identical object it already held (``exec('x = 1', {'x':
	1}, l)'', where GemStone interns the SmallInteger) is indistinguishable
	from no binding at all and does not land in l -- the one case this loses,
	and only when globals and locals are separate mappings.

	A name the source declared ``global'' goes to globalsDict instead.  Grail
	runs the body in one flat scope, so that declaration is the only evidence
	left at this point that the binding was meant for globals rather than
	locals -- and it is exactly the evidence CPython acts on.

	Nothing to write when targetDict is a view of aScope itself: the source
	ran in the namespace it would be written to (#2962,
	___doitScopeViewedBy___:).  Written anyway, a binding became a dynamic
	instVar of the SymbolDictionary and a deletion raised
	MessageNotUnderstood.  Only the two-argument exec gets here, so the
	globals are that same view."

	(self ___doitScopeViewedBy___: targetDict) @env0:== aScope ifTrue: [^ self].
	"A name that reached targetDict DURING the exec and was deleted since is a
	``del'' too, though it was not seeded: ___reflectDeletionsOf___:into:."
	self ___reflectDeletionsOf___: aScope into: targetDict.
	(self ___associationsInBindingOrder___: aScope) @env0:do: [:assoc | | key value |
		key := assoc @env0:key.
		value := assoc @env0:value.
		"ensureModuleScope: parks a handle on the scope inside itself, so that
		codegen can name a global-declared slot explicitly where a bare
		identifier would be captured by an enclosing block temp.  It is
		machinery, not a binding the source produced, and must not surface in
		the caller's namespace."
		(NameAst @env0:___isDoitHandle___: key) @env0:ifFalse: [
		"A slot the source never BOUND is not a binding either: nil, and not
		in the caller's mapping to begin with.  A doit's star import declares
		every name the module might export, so that a later read in the same
		body compiles, and then binds only the ones CPython's rule selects
		(builtins >> ___doitStarImport___:into:); the rest stay nil and must
		not surface as keys (test___all__, ``from django.db.models import *'')."
		(((value @env0:== nil) @env0:and: [(seeded @env0:includesKey: key) @env0:not])
			@env0:or: [(seeded @env0:includesKey: key)
				@env0:and: [(seeded @env0:at: key) @env0:== value]])
			@env0:ifFalse: [ | pyName target |
				pyName := NameAst @env0:doitScopeNameToPythonName: key.
				target := ((globalNames @env0:notNil)
					@env0:and: [globalNames @env0:includes: pyName @env0:asString @env0:asSymbol])
					ifTrue: [globalsDict]
					ifFalse: [targetDict].
				"A SEEDED slot the source emptied is a ``del'': CPython's
				DELETE_NAME deletes from the mapping, so the name leaves it
				rather than coming back holding nil."
				value @env0:== nil
					ifTrue: [self ___deleteReflected___: pyName from: target]
					ifFalse: [self ___storeReflected___: value at: pyName into: target]]]]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___refuseClosureLength___: freevars [
	"CPython's one refusal for a closure that is not a tuple of exactly the
	right number of cells."

	^ TypeError ___signal___: 'code object requires a closure of exactly length '
		@env0:, freevars @env0:size @env0:printString

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___refuseSumStart___: start [
	"CPython refuses a str, bytes or bytearray START, and names the
	replacement rather than merely objecting: repeated concatenation is
	quadratic, and join() is what the caller wanted.

	The check is on the START, not on the items, which is CPython's rule
	too -- ``sum(['a', 'b'])'' has an int start and fails later with the
	ordinary ``unsupported operand type(s) for +'' instead."

	(start @env0:isKindOf: CharacterCollection) ifTrue: [
		^ TypeError ___signal___:
			'sum() can''t sum strings [use ''''.join(seq) instead]'].
	(start @env0:isKindOf: PyStrSurrogate) ifTrue: [
		^ TypeError ___signal___:
			'sum() can''t sum strings [use ''''.join(seq) instead]'].
	(start @env0:isKindOf: bytearray) ifTrue: [
		^ TypeError ___signal___:
			'sum() can''t sum bytearray [use b''''.join(seq) instead]'].
	(start @env0:isKindOf: bytes) ifTrue: [
		^ TypeError ___signal___:
			'sum() can''t sum bytes [use b''''.join(seq) instead]'].
	^ self

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___rejectNulBytesIn___: aString [
	"CPython: ``ValueError''? No -- SyntaxError, and with this exact text.
	``compile(chr(0), 'f', 'exec')'' is one line of test_compile."

	(aString @env0:includesValue: (Character @env0:codePoint: 0)) ifTrue: [
		^ SyntaxError ___signal___: 'source code string cannot contain null bytes'].
	^ aString

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___reload__: positional kw: kwargs [
	"Helper builtin behind ``importlib.reload(module)``.  Delegates to the
	Smalltalk importlib loader's ``reload:'', which re-reads the module's
	source (``__file__'') and re-compiles it in place.  Named ``__reload__''
	(two leading + two trailing underscores) so the Python facade's
	``importlib.reload'' can call it the way ``import_module'' calls
	``__import__''."

	self ___requireArgs___: positional atLeast: 1
		message: 'reload() missing required argument ''module'' (pos 1)'.
	^ (importlib instance) reload: (positional @env0:at: 1)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___requireArgs___: positional atLeast: aCount message: aMessage [
	"Missing-required-argument guard for the varargs builtins.

	``positional at: 1'' on an EMPTY Array is a kernel OffsetError (error
	2003, objErrBadOffsetIncomplete) -- an env-0 error, so Python cannot
	catch it, and it ended the WHOLE module run rather than the one call.
	``exec()'', ``eval()'', ``compile()'', ``sorted()'', ``sum()'',
	``getattr()'', ``__import__()'' and ``round()'' all presented that way.
	CPython raises a plain TypeError for every one of them, which is what
	the suite's ``assertRaises(TypeError, f)'' expects.

	The message is supplied by the caller because CPython's wording is
	per-builtin and assertRaisesRegex matches it."

	positional @env0:size @env0:< aCount ifTrue: [
		TypeError ___signal___: aMessage]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___requireAstRoot___: aTree forMode: aMode [
	"CPython refuses a tree whose ROOT does not match the mode:
	``compile(ast.parse(s), f, 'eval')'' is ``expected Expression node, got
	Module''.  The check is worth having because the two trees are otherwise
	interchangeable -- accepting the wrong one runs a module body as an
	expression and answers something, which is a wrong answer rather than an
	error."

	| wanted got |
	wanted := aMode @env0:= 'eval'
		ifTrue: ['Expression']
		ifFalse: [aMode @env0:= 'single'
			ifTrue: ['Interactive']
			ifFalse: [aMode @env0:= 'func_type' ifTrue: ['FunctionType'] ifFalse: ['Module']]].
	got := [(aTree @env1:__class__) @env1:__name__]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	got @env0:isNil ifTrue: [^ self].
	got @env0:asString @env0:= wanted ifTrue: [^ self].
	"``single'' is checked too, now that a single-mode parse answers an
	Interactive (___asInteractiveTree___:source:).  Before, it answered a
	Module, so this check had to let a Module through for ``single''."
	^ TypeError ___signal___: 'expected ' @env0:, wanted @env0:,
		' node, got ' @env0:, got @env0:asString

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___requireAttrName___: aName [
	"getattr / setattr / hasattr / delattr all take a STRING name, and
	CPython refuses anything else with one message.  A Symbol counts: Grail
	passes attribute names around as Symbols internally, and every one of
	these is reachable from Smalltalk as well as from Python.

	SO DOES A PyStrSurrogate, which is what a str holding an unpaired
	surrogate is in Grail -- ``getattr(1, '\\uDAD1\\uD51E')''.  It is a str
	in Python, so CPython gets past this check and answers the ordinary
	AttributeError; without the third arm this guard called it a non-string
	and raised TypeError, turning a MISS into a WRONG KIND OF ERROR
	(test_builtin test_getattr asserts the AttributeError)."

	((aName @env0:isKindOf: CharacterCollection)
		or: [(aName @env0:isKindOf: Symbol)
			or: [aName @env0:isKindOf: PyStrSurrogate]]) ifTrue: [^ self].
	^ TypeError ___signal___: ('attribute name must be string, not '''
		@env0:, (self ___pyArgTypeName___: aName) @env0:, '''')

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___requireDictGlobals___: anObject [
	"CPython refuses a globals argument that is not a real dict -- a mapping
	is allowed for LOCALS and not for globals, and the message says so:
	``globals must be a real dict; try eval(expr, {}, mapping)''.

	A dict SUBCLASS is a real dict and is accepted; test_exec_globals_frozen
	passes a frozendict as globals and expects the write to raise from its
	__setitem__, which can only happen if it got that far."

	"NIL OR THE ``None'' SINGLETON.  ``exec(src, None)'' reaches here holding
	Python's None, not Smalltalk nil -- _exec: tests only for nil, so None
	arrives as an ordinary argument value.  It means the same thing as a
	missing argument and must not be refused."
	(self ___isAbsentMapping___: anObject) ifTrue: [^ anObject].
	(anObject @env0:isKindOf: KeyValueDictionary) ifTrue: [^ anObject].
	(anObject @env0:isKindOf: module) ifTrue: [^ anObject].
	(anObject @env0:isKindOf: PyModuleDict) ifTrue: [^ anObject].
	(anObject @env0:isKindOf: PyInstanceDict) ifTrue: [^ anObject].
	^ TypeError ___signal___:
		'globals must be a real dict; try eval(expr, {}, mapping)'

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___requireEncodable___: aValue what: aLabel [
	"CPython stores a class's name and docstring as UTF-8, so a lone surrogate
	in either is a UnicodeEncodeError at CLASS-CREATION time rather than later
	at the point something tries to print it.  test_type_name and test_type_doc
	both assert that, and Grail raised nothing: the surrogate travelled into
	the class and surfaced, much later, wherever the name was next encoded.

	Only strings are checked -- __doc__ takes any object in CPython (``type('A',
	(), {'__doc__': 42})'' is legal and answers 42), so a non-string is not an
	error here."

	((aValue @env0:isKindOf: CharacterCollection)
		@env0:or: [aValue @env0:isKindOf: PyStrSurrogate]) ifFalse: [^ self].
	(self ___codePointsOf___: aValue) @env0:do: [:cp |
		(cp @env0:>= 16rD800 @env0:and: [cp @env0:<= 16rDFFF]) ifTrue: [
			^ UnicodeEncodeError ___signal___:
				'''utf-8'' codec can''t encode character in ' @env0:, aLabel
					@env0:, ': surrogates not allowed']].
	^ self

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___requireHashInteger___: aHash [
	"hash() promises an integer, so a __hash__ that answers something else
	is refused here rather than passed on to whatever was going to bucket
	with it.

	CPython's test is PyLong_Check, which admits SUBCLASSES, so the two
	kinds of Python int that are not a Smalltalk Integer both have an arm
	here -- and both were found by the check refusing something CPython
	allows, not by reading the source:

	  * a BOOLEAN, because in Python bool IS an int and ``def
	    __hash__(self): return True'' is a legal hash of 1.  Grail's true
	    and false are Smalltalk Booleans, outside Integer entirely.
	  * an INT SUBCLASS -- ``class Z(int): def __hash__(self): return
	    self'' -- which in Grail is an AbstractPyInt and likewise not an
	    Integer.  test_builtin's test_hash asserts ``hash(Z(42)) ==
	    hash(42)'', so the VALUE is what must come back, which is what
	    __index__ answers.  (A float does not answer __index__, in Grail as
	    in CPython, so this arm does not quietly readmit the case the
	    method exists to refuse.)"

	aHash == true ifTrue: [^ 1].
	aHash == false ifTrue: [^ 0].
	(aHash @env0:isKindOf: Integer) ifTrue: [^ aHash].
	(aHash @env0:isKindOf: AbstractPyInt) ifTrue: [^ aHash __index__].
	^ TypeError ___signal___: '__hash__ method should return an integer'

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___requireMappingLocals___: anObject [
	"CPython refuses a locals argument that is not a mapping -- ``eval('a', g,
	A())'' where A is an ordinary class raises TypeError before a name is
	looked up.

	__getitem__, NOT keys.  keys is the obvious spelling and it is the wrong
	one: test_general_eval's SpreadSheet has a __getitem__ and a __setitem__
	and no keys at all, and CPython evaluates cell formulas against it
	happily.  keys is required only by dir(), which is a different question
	asked later.

	ASKED OF THE TYPE, not of the instance.  Grail answers ``obj.__getitem__''
	with a BoundMethod for ANY object -- there is an inherited implementation
	behind it -- so an instance probe says yes to everything and this refusal
	never fires at all.  ``hasattr(type(obj), '__getitem__')'' is the question
	CPython is really asking, and it is what separates the two classes
	test_general_eval means to separate."

	(self ___respondsToPythonName___: (anObject @env1:__class__) named: #'__getitem__')
		ifFalse: [^ TypeError ___signal___: 'locals must be a mapping'].
	^ anObject

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___requireSysStream___: aName forPrompt: hasPrompt [
	"CPython's ``RuntimeError: lost sys.stdout'' / ``lost sys.stdin'': input()
	refuses to run when the stream it needs is GONE from the sys module.

	KEYED ON DELETED, NOT ON None, and that is the whole difficulty.  CPython
	treats a missing attribute and a None one alike, and Grail cannot: it
	INITIALISES sys.stdin and sys.stdout to None and reads the console through
	its own provider when they are, so ``None means lost'' would refuse every
	ordinary interactive input().  A deleted attribute is unambiguous, and it
	is the case test_input exercises -- ``del sys.stdout; input('prompt')''.

	stdout is required only when there IS a prompt, because that is the only
	thing input() writes."

	(aName @env0:= 'stdout' @env0:and: [hasPrompt @env0:not]) ifTrue: [^ self].
	(self ___sysHasAttribute___: aName) ifTrue: [^ self].
	^ RuntimeError ___signal___: 'lost sys.' @env0:, aName

]

{ #category : 'Python-Built-in Functions' }
builtins >> ___resolveClassRef___: aRef [
	"Helper for isinstance/issubclass: unwrap a BoundMethod wrapping a
	builtin class name (e.g. BoundMethod(builtins, #str)) to the
	underlying Smalltalk class.  Other inputs pass through unchanged.

	``type'' is special: referenced as a value it is the builtins ``type''
	callable (a BoundMethod selector #type), not a Smalltalk class, and
	there is no ``type'' class in the Python dict.  Per Python,
	``isinstance(x, type)'' / ``issubclass(c, type)'' ask whether x / c is
	a class — which in GemStone is ``isKindOf: Behavior'' /
	``inheritsFrom: Behavior''.  Mapping the type callable to Behavior lets
	both checks run through the normal isKindOf:/inheritsFrom: path instead
	of raising an uncatchable ArgumentTypeError from isKindOf: on a
	non-class second argument.  (numpy._utils.set_module does
	``isinstance(func, type)'' to tell a decorated class from a function.)"

	(aRef isKindOf: BoundMethod) ifTrue: [
		(aRef @env0:selector == #'type') ifTrue: [^ Behavior].
		^ Python @env0:at: aRef @env0:selector ifAbsent: [aRef]
	].
	^ aRef

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___respondsToPythonName___: anObject named: aSymbol [
	"Whether anObject has aSymbol as a Python attribute, answered as a
	BOOLEAN rather than by raising.

	___pyAttrLoad___: raises AttributeError for a miss, which is the right
	thing for an attribute READ and the wrong thing for a predicate: the
	caller here is deciding which TypeError to raise, and letting the probe's
	own AttributeError escape reports ``'A' object has no attribute 'keys'''
	where CPython says ``locals must be a mapping''."

	^ [(anObject @env1:___pyAttrLoad___: aSymbol) @env0:notNil]
		@env0:on: Exception do: [:ex | ex @env0:return: false]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___reversedBlocked___: anObject [
	"True when anObject's class body bound __reversed__ to None.

	ClassDefAst compiles a class-body ``name = value'' to an accessor pair in
	category ``Grail-Class Attrs'' on the metaclass, so that is where the None
	is found -- ___respondsTo___ would not see it, and a plain getattr would
	answer the None without saying it came from a class-body binding rather
	than from an absent name."

	| owner |
	owner := anObject @env0:class @env0:class
		@env0:whichClassIncludesSelector: #'__reversed__' environmentId: 1.
	owner @env0:isNil ifTrue: [^ false].
	((owner @env0:categoryOfSelector: #'__reversed__' environmentId: 1)
		@env0:asString @env0:= 'Grail-Class Attrs') ifFalse: [^ false].
	^ (anObject @env0:class @env0:perform: #'__reversed__' env: 1)
		@env0:== (Python @env0:at: #None otherwise: nil)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___runClosureBody___: aCode globals: globalsDict freevars: freevars cells: cells [
	"Run the def body aCode carries, with freevars bound to the cells'
	contents, then write the results back into the cells.

	A code object with no body text -- one from compile() rather than a def, or
	a def compiled before this was recorded -- is refused rather than run
	empty: answering None for an exec that did nothing is the kind of quiet
	wrong answer this whole file is about."

	| src ns |
	src := aCode @env0:___grailBodySource___.
	src @env0:isNil ifTrue: [
		^ TypeError ___signal___:
			'exec() cannot run this code object with a closure'].
	ns := dict ___new___.
	1 @env0:to: freevars @env0:size do: [:i |
		ns @env1:__setitem__: (freevars @env0:at: i) @env0:asString
			_: ((cells @env0:at: i) @env1:___pyAttrLoad___: #'cell_contents')].
	"The text is a FUNCTION body: its return'' and yield'' are legal,
	which ModuleAst class >> ___validateContext___: is told here."
	[SessionTemps @env0:current @env0:at: #'GrailParsingFunctionBody' put: true.
	 self _exec: { src. globalsDict. ns } kw: nil]
		@env0:ensure: [SessionTemps @env0:current
			@env0:removeKey: #'GrailParsingFunctionBody' ifAbsent: []].
	"WRITE BACK.  A cell is a one-slot box and the body cannot change which box
	a name refers to, so storing the final value is exactly what reading
	through the cell would have produced."
	1 @env0:to: freevars @env0:size do: [:i |
		| v |
		v := [ns @env1:__getitem__: (freevars @env0:at: i) @env0:asString]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		v @env0:isNil ifFalse: [
			"__setattr__, not ___pyAttrStore___.  ``cell.cell_contents = v'' is
			what makes a cell write reach the variable it boxes -- the store
			goes through the cell's own setter -- and a dynamic-instVar store
			writes past it, leaving the enclosing scope untouched.  The exec
			above produced the right value and nothing could see it."
			(cells @env0:at: i) @env1:__setattr__: 'cell_contents' _: v]].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___runTopLevelAwaitCode___: aCode globals: aNamespaceOrNil [
	"eval() of a code object compiled with PyCF_ALLOW_TOP_LEVEL_AWAIT: answer
	the COROUTINE the caller will drive, rather than running the body.

	CPython's module body IS the coroutine; Grail's stand-in is the async def
	compile() wrapped the source in, so this execs that wrapper in the
	supplied namespace and calls it with the namespace as its argument -- which
	is how the body's assignments get back out (see
	___topLevelAwaitWrapperFor___).

	The wrapper's own name is removed again, because eval() must not leave a
	name behind in the caller's globals that the source never bound."

	| ns fn |
	ns := aNamespaceOrNil @env0:isNil
		ifTrue: [dict @env0:new]
		ifFalse: [aNamespaceOrNil].
	self _exec: { aCode @env0:___grailBodySource___. ns } kw: nil.
	fn := ns @env0:at: '__grail_tla__' otherwise: nil.
	fn @env0:isNil ifTrue: [
		^ SystemError ___signal___: 'top-level await wrapper did not compile'].
	ns @env0:removeKey: '__grail_tla__' ifAbsent: [nil].
	^ fn @env1:___pyCallValue___: { ns } kw: nil

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___sciDigits___: absValue precision: precision upper: upper [
	"Scientific-notation digit string for a non-negative Float:
	'M.MMMe+EE'."

	^ self ___sciDigitsFromParts___: (self ___sciParts___: absValue precision: precision)
		upper: upper

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___sciDigitsFromParts___: parts upper: upper [
	"Assemble 'M.MMMe+EE' from a ___sciParts___ pair.  The exponent always
	carries a sign and at least two digits, as in CPython."

	| mstr exp estr |
	mstr := parts @env0:at: 1.
	exp := parts @env0:at: 2.
	estr := exp @env0:abs @env0:printString.
	estr @env0:size @env0:< 2 ifTrue: [estr := '0' @env0:, estr].
	estr := (exp @env0:< 0 ifTrue: ['-'] ifFalse: ['+']) @env0:, estr.
	^ mstr @env0:, (upper ifTrue: ['E'] ifFalse: ['e']) @env0:, estr

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___sciParts___: absValue precision: precision [
	"Round a non-negative Float to `precision` + 1 significant decimal digits
	EXACTLY, answering { mantissaString. exponent } -- 'M.MMM' (bare 'M' when
	precision is 0) and the power of ten it multiplies.  Round-half-to-even on
	the exact binary value, matching CPython's correctly-rounded dtoa.

	Also used by %g/%G, which must decide fixed-vs-scientific on the exponent
	AFTER rounding.

	This replaces normalising the mantissa into [1, 10) by repeated float
	division/multiplication, which was lossy in BOTH directions and corrupted
	the digits before rounding ever ran:
	  * 1505.0 / 10 / 10 / 10 lands just ABOVE the exact 1.505, so '%.2e'
	    rounded up to '1.51e+03' where CPython -- rounding an exact tie to
	    even -- gives '1.50e+03'.
	  * 0.1 * 10 is exactly 1.0, so '%.17e' of 0.1 printed
	    '1.00000000000000000e-01' instead of '1.00000000000000006e-01'.  Every
	    digit of information was gone before rounding began."

	| exp fr num den shift sn sd q r qs mstr |
	exp := self ___decExp10Of___: absValue.
	fr := absValue @env0:asFraction.
	num := fr @env0:numerator.
	den := fr @env0:denominator.
	"Scale so the digits to keep become an integer: value * 10^(precision - exp)."
	shift := precision @env0:- exp.
	shift @env0:>= 0
		ifTrue: [sn := num @env0:* (10 @env0:raisedTo: shift). sd := den]
		ifFalse: [sn := num. sd := den @env0:* (10 @env0:raisedTo: 0 @env0:- shift)].
	q := sn @env0:// sd.
	r := sn @env0:- (q @env0:* sd).
	((r @env0:* 2) @env0:> sd) ifTrue: [q := q @env0:+ 1]
		ifFalse: [((r @env0:* 2) @env0:= sd) ifTrue: [(q @env0:even) ifFalse: [q := q @env0:+ 1]]].
	qs := q @env0:printString.
	"Rounding can carry into an extra digit (9.99 -> 10.0); renormalize.  The
	carried value is exactly 10^(precision+1), so truncating is exact."
	qs @env0:size @env0:> (precision @env0:+ 1) ifTrue: [
		exp := exp @env0:+ 1.
		qs := qs @env0:copyFrom: 1 to: precision @env0:+ 1].
	"Only a zero value can come out SHORT (every other q spans exactly
	precision+1 digits by construction)."
	[qs @env0:size @env0:< (precision @env0:+ 1)] @env0:whileTrue: [qs := '0' @env0:, qs].
	mstr := precision @env0:= 0
		ifTrue: [qs]
		ifFalse: [(qs @env0:copyFrom: 1 to: 1) @env0:, '.'
			@env0:, (qs @env0:copyFrom: 2 to: qs @env0:size)].
	^ { mstr. exp }

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___seedDoitScope___: aScope from: aDict [
	"Copy aDict's entries into the SymbolDictionary an exec/eval doit runs in
	-- module scope must use Symbol keys.  The live dict views (PyModuleDict
	from globals(), PyInstanceDict from obj.__dict__) speak keysAndValuesDo:
	too; exec(src, globals()) is the canonical caller.

	Answers a dictionary of what was seeded, which
	___reflectDoitScope___:seeded:into: uses to tell the caller's own entries
	apart from the bindings the source produced."

	| seeded sym |
	seeded := KeyValueDictionary @env0:new.
	((aDict isKindOf: KeyValueDictionary)
		or: [aDict isKindOf: PyInstanceDict]) ifTrue: [
		aDict @env0:keysAndValuesDo: [:key :value |
			"doitScopeNameFor: mangles the six names that collide with a
			Smalltalk pseudo-variable, so ``self'' in the exec'd source finds
			the caller's receiver instead of the doit's nil one."
			sym := NameAst @env0:doitScopeNameFor:
				(key @env0:isSymbol ifTrue: [key] ifFalse: [key @env0:asString @env0:asSymbol]).
			aScope @env0:at: sym put: value.
			seeded @env0:at: sym put: value]].
	^ seeded

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___signalNonUtf8Source___: bytes [
	"CPython's decoding error for source, which names the first byte that is
	not valid UTF-8 and points at PEP 263 -- the encoding-declaration PEP,
	because declaring one is the fix.

	The FIRST INVALID SEQUENCE, not the first non-ASCII byte: a valid a-umlaut
	followed by a stray 0xff is blamed on the 0xff, which Grail reported as the
	umlaut's lead byte.  And located as 3.14.8 locates it (gh-157378): the line
	holding that byte, and the column in CHARACTERS of the valid text before it
	on that line, so a multi-byte character counts once.

	WITH THAT LINE AS ITS TEXT, as CPython gives it: decoded with
	errors='replace' and without its line end, so ``#second\xa4'' reads
	'#second\ufffd'.  Grail gave None, which test_source_encoding's
	check_script_error compares against the line.  Lines are counted with
	universal newlines, because CPython translates them before it decodes: a
	lone CR ends a line too, and a CRLF once."

	| bad lineNo lineStart lineEnd i offset hex text |
	bad := self ___firstInvalidUtf8Index___: bytes.
	lineNo := 1.
	lineStart := 1.
	i := 1.
	[i @env0:< bad] whileTrue: [
		| b |
		b := bytes @env0:at: i.
		((b @env0:= 10) @env0:or: [b @env0:= 13]) ifTrue: [
			((b @env0:= 13) @env0:and: [((i @env0:+ 1) @env0:< bad)
				@env0:and: [(bytes @env0:at: i @env0:+ 1) @env0:= 10]])
					ifTrue: [i := i @env0:+ 1].
			lineNo := lineNo @env0:+ 1.
			lineStart := i @env0:+ 1].
		i := i @env0:+ 1].
	lineEnd := bad.
	[(lineEnd @env0:<= bytes @env0:size) @env0:and: [
		(((bytes @env0:at: lineEnd) @env0:= 10)
			@env0:or: [(bytes @env0:at: lineEnd) @env0:= 13]) @env0:not]]
				whileTrue: [lineEnd := lineEnd @env0:+ 1].
	text := (bytes @env0:copyFrom: lineStart to: lineEnd @env0:- 1)
		@env1:decode: 'utf-8' _: 'replace'.
	offset := bad @env0:> lineStart
		ifTrue: [(((bytes @env0:copyFrom: lineStart to: bad @env0:- 1) @env1:decode)
			@env0:size) @env0:+ 1]
		ifFalse: [1].
	hex := ((bytes @env0:at: bad) @env0:printStringRadix: 16) @env0:asLowercase.
	hex @env0:size @env0:< 2 ifTrue: [hex := '0' @env0:, hex].
	"WITH A LOCATION, because str(e) prints it: CPython's text ends
	``(<string>, line 1)'', which comes from the exception's filename and
	lineno rather than from the message."
	^ SyntaxError @env1:___signalNew___: (Array
		@env0:with: ('Non-UTF-8 code starting with ''\x' @env0:, hex @env0:,
			''' on line ' @env0:, lineNo @env0:printString @env0:,
			', but no encoding declared; ' @env0:,
			'see https://peps.python.org/pep-0263/ for details')
		@env0:with: (tuple @env0:withAll: { '<string>'. lineNo. offset. text. lineNo. offset }))
		kw: nil

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___signString___: negative sign: sign [
	negative ifTrue: [^ '-'].
	sign @env0:= $+ ifTrue: [^ '+'].
	sign @env0:= $  ifTrue: [^ ' '].
	^ ''

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___smalltalkClassNameFor___: aPythonName [
	"A symbol GemStone will accept as a class name, for a Python class name
	that may be anything at all.

	The usual transform is kept whenever its result is a legal identifier, so
	nothing about the common case changes -- the Smalltalk class is still
	called what the Python class is called, which is what makes a Smalltalk
	stack trace readable.  Only a name GemStone would refuse is replaced, and
	then ___name___ carries the real one."

	| mangled ok |
	mangled := [(Python @env0:at: #importlib)
		@env0:___asSmalltalkClassName___: aPythonName @env0:asString]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	ok := false.
	mangled @env0:notNil ifTrue: [
		ok := self ___isAsciiIdentifier___: mangled @env0:asString].
	ok ifTrue: [^ mangled @env0:asSymbol].
	"Unique per class, because two classes named '42' in one session must not
	collide in the Smalltalk namespace the way their Python names may."
	^ ('GrailAnonClass_' @env0:, (System @env0:_zeroArgPrim: 50) @env0:printString
		@env0:, '_' @env0:, (Object @env0:new @env0:asOop) @env0:printString) @env0:asSymbol

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___sourceNameFor___: aString [
	"The name a tree held, for a name compile() had to spell differently.

	A tree can hold names no source can spell -- pytest's -k makes ``$pass''
	-- and compile() unparses a tree, so it writes those as ``__grail_''
	followed by the name with ``_'' doubled and any other character as
	``_x<hex>_'' (the ast module's _grail_identifier).  A mapping that was
	handed to eval() is asked by name, and must be asked for the name the
	tree held.  Anything else is answered unchanged, for the price of one
	prefix test."

	| out i n c j |
	((aString @env0:size @env0:> 8)
		@env0:and: [(aString @env0:copyFrom: 1 to: 8) @env0:= '__grail_'])
			ifFalse: [^ aString].
	out := WriteStream @env0:on: String @env0:new.
	i := 9.
	n := aString @env0:size.
	[i @env0:<= n] @env0:whileTrue: [
		c := aString @env0:at: i.
		c @env0:= $_
			ifFalse: [out @env0:nextPut: c. i := i @env0:+ 1]
			ifTrue: [
				(i @env0:< n and: [(aString @env0:at: i @env0:+ 1) @env0:= $_])
					ifTrue: [out @env0:nextPut: $_. i := i @env0:+ 2]
					ifFalse: [
						j := aString @env0:indexOf: $_ startingAt: i @env0:+ 1.
						(j @env0:= 0 or: [(aString @env0:at: i @env0:+ 1) @env0:~= $x])
							ifTrue: [^ aString].
						out @env0:nextPut: (Character @env0:codePoint:
							(Integer @env0:fromHexString: (aString @env0:copyFrom: i @env0:+ 2
								to: j @env0:- 1))).
						i := j @env0:+ 1]]].
	^ out @env0:contents

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___sourceTextFor___: source what: aName [
	"The SOURCE TEXT of a compile()/exec()/eval() argument, or a TypeError.

	CPython accepts str, bytes, bytearray and anything with the buffer
	protocol -- ``compile(memoryview(b'text'), ...)'' is in test_compile and
	``eval(b'a', g, l)'' in test_eval.  Grail accepted a str and nothing else,
	so every bytes source came back as the ``a code object is metadata only''
	TypeError: a message about the wrong thing entirely, since a bytes source
	is not a code object and CPython compiles it.

	THREE THINGS A BYTES SOURCE NEEDS, and each is a separate CPython error:

	  * it is DECODED as Python source is (builtins >> ___decodedSource___:):
	    a UTF-8 BOM is stripped, and a PEP 263 declaration names the
	    encoding, UTF-8 when there is none;
	  * bytes that are not UTF-8, where UTF-8 applies, are a SyntaxError about
	    the ENCODING, quoting the first offending byte -- ``b'\xef\xbb' +
	    b'a''', a truncated BOM, is the case test_eval pins;
	  * a NUL anywhere is a SyntaxError, in a str source as much as a bytes
	    one.  Grail let it through to the tokenizer, which reported an
	    ``Unexpected token'' about a character the message could not print."

	| bytes str |
	(source @env0:isKindOf: CharacterCollection) ifTrue: [
		^ self ___rejectNulBytesIn___: source].
	"A CODE OBJECT compile() PRODUCED carries its source, and running it is
	running that text -- which is what exec()/eval() on the string already did,
	back when compile() answered the string itself.  A PyCode that is a def's
	METADATA carries none, and still fails: Grail keeps no bytecode to re-enter,
	so ``exec(f.__code__)'' is the catchable TypeError CPython raises for a code
	object with free variables (test_scope testEvalExecFreeVars)."
	(source @env0:isKindOf: PyCode) ifTrue: [
		| text |
		text := source @env0:___grailCompiledSource___.
		text @env0:isNil ifFalse: [^ text].
		^ TypeError ___signal___:
			aName @env0:, '() arg 1 must be a string; a code object is metadata only in Grail'].
	bytes := nil.
	(source @env0:isKindOf: ByteArray) ifTrue: [bytes := source].
	bytes @env0:isNil ifTrue: [
		"AbstractException, not Python's Exception: an object with no
		``tobytes'' at all fails with a Smalltalk MessageNotUnderstood, which
		is not a Python exception and which ``on: Exception'' does not see --
		so ``eval(())'' died uncatchably instead of raising TypeError."
		bytes := [source @env1:tobytes]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	(bytes @env0:isKindOf: ByteArray) ifFalse: [
		^ TypeError ___signal___:
			aName @env0:, '() arg 1 must be a string, bytes or code object'].
	"Looked for in the bytes, ahead of any decoding error: CPython refuses a
	NUL before it reads the source at all (Python/pythonrun.c:1644).  indexOf:
	refuses an empty collection."
	(bytes @env0:isEmpty @env0:not @env0:and: [(bytes @env0:indexOf: 0) @env0:> 0]) ifTrue: [
		^ SyntaxError ___signal___: 'source code string cannot contain null bytes'].
	str := self @env0:___decodedSource___: bytes.
	^ self ___rejectNulBytesIn___: str @env0:asString

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___specInteger___: anInteger [
	"A format spec's width or precision so far, refused as CPython's
	get_integer refuses it (Python/formatter_unicode.c:61) once it passes a C
	Py_ssize_t.  Grail's is an arbitrary-precision Integer: unchecked, a width
	of ten thousand digits went on to pad by a LargeInteger and died in
	Smalltalk with an uncatchable OutOfRange (test_types
	test_format_spec_errors)."

	anInteger @env0:> 9223372036854775807 ifTrue: [
		^ ValueError ___signal___: 'Too many decimal digits in format string'].
	^ anInteger

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___storeReflected___: value at: pyName into: target [
	"Write one binding the exec'd source produced back into the caller's
	mapping.

	THROUGH __setitem__ when the mapping is not a plain dict, because that is
	the only way a mapping's own store can refuse.  CPython's
	``exec('x=1', frozendict({}))'' raises the frozendict's error; a direct
	env-0 at:put: writes past the override and the exec succeeds silently,
	which is a wrong answer rather than a missing feature.

	A plain dict keeps the direct store: it has no __setitem__ of its own to
	honour, and this runs once per binding for every exec in the corpus.

	A VIEW OF A DOIT SCOPE takes __setitem__ too.  It is what globals() answers
	inside an exec, so ``eval('(w := 3)', globals())'' there reflects into it,
	and its env-0 at:put: is PyInstanceDict's, which made w a dynamic instVar
	of the scope's SymbolDictionary instead of binding its slot (#2962).  Its
	__setitem__ binds the slot (PyModuleDict >> ___rawAt___:put:)."

	((self ___isPlainCopyableMapping___: target)
		@env0:and: [(self ___doitScopeViewedBy___: target) @env0:isNil])
		ifTrue: [target @env0:at: pyName put: value]
		ifFalse: [target @env1:__setitem__: pyName _: value]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___strictKeyword___: kwargs for: aName [
	"The ``strict='' keyword shared by zip() and map(), and the rejection
	of every other keyword.  CPython names the offending keyword rather
	than saying the function takes none, which is what
	``map(f, xs, badkw=1)'' reports."

	| v |
	(kwargs @env0:== nil or: [kwargs @env0:size @env0:= 0]) ifTrue: [^ false].
	v := false.
	kwargs @env0:keysAndValuesDo: [:k :each | | key |
		key := k @env0:asString.
		key @env0:= 'strict'
			ifTrue: [v := each]
			ifFalse: [
				TypeError ___signal___: (aName @env0:, '() got an unexpected keyword argument '''
					@env0:, key @env0:, '''')]].
	^ v ___isTruthy___

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___stripTrailingZeros___: digitString [
	"For %g/g: drop trailing fraction zeros (and a bare trailing dot)
	from the MANTISSA.  An exponent suffix ('e+03') must survive
	verbatim, so locate it first rather than stripping from the raw
	string's end -- which silently no-ops whenever an exponent is
	present ('1.0e+03' has a trailing '3', not '0'), leaving bogus
	un-stripped zeros in the mantissa (test_format_testfile: '%.2g' of
	1000 must be '1e+03', not '1.0e+03')."

	| ePos mant suffix |
	(digitString @env0:includes: $.) ifFalse: [^ digitString].
	ePos := 0.
	1 @env0:to: digitString @env0:size do: [:k |
		((digitString @env0:at: k) @env0:= $e or: [(digitString @env0:at: k) @env0:= $E]) ifTrue: [ePos := k]].
	mant := ePos @env0:= 0 ifTrue: [digitString] ifFalse: [digitString @env0:copyFrom: 1 to: ePos @env0:- 1].
	suffix := ePos @env0:= 0 ifTrue: [''] ifFalse: [digitString @env0:copyFrom: ePos to: digitString @env0:size].
	[mant @env0:size @env0:> 0 and: [(mant @env0:at: mant @env0:size) @env0:= $0]]
		@env0:whileTrue: [mant := mant @env0:copyFrom: 1 to: mant @env0:size @env0:- 1].
	(mant @env0:size @env0:> 0 and: [(mant @env0:at: mant @env0:size) @env0:= $.]) ifTrue: [
		mant := mant @env0:copyFrom: 1 to: mant @env0:size @env0:- 1].
	^ mant @env0:, suffix

]

{ #category : 'Grail-Dynamic Rebinding' }
builtins >> ___syncBuiltinOverride___: aName [
	"Align the compiled selector surface of one builtins name with its
	dynamic-instVar slot.  See ___pyAttrStore___:put: for the design.

	``Original'' is: slot empty, or slot holding a BoundMethod on this
	very singleton whose selector base-name is the name -- which is
	exactly what a plain READ caches in the slot, so a read never
	triggers an override and swap_attr's restore is recognised without
	any bookkeeping at read time."

	| s sym cls present value isOriginal originals pinned holder |
	((aName @env0:isKindOf: String) or: [aName @env0:isSymbol]) ifFalse: [^ self].
	s := aName @env0:asString.
	sym := s @env0:asSymbol.
	cls := self @env0:class.
	present := OrderedCollection @env0:new.
	((cls @env0:compiledMethodAt: sym environmentId: 1 otherwise: nil) == nil)
		ifFalse: [present @env0:add: sym].
	(self ___selectorFamilyFor___: sym string: s) @env0:do: [:sel |
		((cls @env0:compiledMethodAt: sel environmentId: 1 otherwise: nil) == nil)
			ifFalse: [present @env0:add: sel]].
	present @env0:isEmpty ifTrue: [^ self].
	value := self @env0:dynamicInstVarAt: sym.
	isOriginal := value == nil.
	((value @env0:isKindOf: BoundMethod)
		and: [(value @env0:receiver) == self]) ifTrue: [ | base idx |
			base := value @env0:selector @env0:asString.
			idx := base @env0:indexOf: $:.
			idx @env0:> 0 ifTrue: [base := base @env0:copyFrom: 1 to: idx @env0:- 1].
			((base @env0:= s) or: [base @env0:= ('_' @env0:, s)])
				ifTrue: [isOriginal := true]].
	originals := SessionTemps @env0:current @env0:at: #GrailBuiltinOverrideOriginals otherwise: nil.
	pinned := SessionTemps @env0:current @env0:at: #GrailBuiltinPinnedSelectors otherwise: nil.
	isOriginal ifTrue: [
		originals == nil ifTrue: [^ self].
		present @env0:do: [:sel | | rec |
			rec := originals @env0:at: sel otherwise: nil.
			rec == nil ifFalse: [
				"The original METHOD goes back in as the session entry: lookup
				reaches exactly the compiled method it always did, and nothing
				is recompiled or written."
				cls ___installSessionMethod: (rec @env0:at: 1) as: sel.
				originals @env0:removeKey: sel.
				pinned == nil ifFalse: [pinned @env0:removeIfPresent: sel]]].
		^ self].
	originals == nil ifTrue: [
		originals := IdentityKeyValueDictionary @env0:new.
		SessionTemps @env0:current @env0:at: #GrailBuiltinOverrideOriginals put: originals].
	pinned == nil ifTrue: [
		pinned := IdentitySet @env0:new.
		SessionTemps @env0:current @env0:at: #GrailBuiltinPinnedSelectors put: pinned].
	"SESSION methods throughout (Behavior >> ___compileSessionMethod:category:):
	an override of a builtin is this program's, as it is in CPython, so its
	shadow and forwarders are too.  They were compiled persistently, which
	wrote builtins' method and category dictionaries on every patch --
	mock.patch('builtins.open') included -- so a session that committed kept
	the forwarders for every later session, and two patching sessions
	conflicted.  The forwarders read the override from the fast-path holder
	(object class >> ___grailFastOverrideHolderFor___:), a literal association
	NativeModule keeps current, rather than a slot lookup per call."
	holder := cls @env0:___grailFastOverrideHolderFor___: sym.
	present @env0:do: [:sel |
		(originals @env0:at: sel otherwise: nil) == nil ifTrue: [ | src |
			src := cls @env0:sourceCodeAt: sel environmentId: 1.
			originals @env0:at: sel put: {
				(cls @env0:persistentMethodDictForEnv: 1) @env0:at: sel.
				(cls @env0:categoryOfSelector: sel environmentId: 1) @env0:asString }.
			"The pristine method survives the override under a mangled
			selector -- source PREPENDED, which renames exactly the first
			keyword part -- so a BoundMethod handed out before the override
			still reaches it (see BoundMethod >> ___pinnedSelectorFor___:
			receiver:)."
			cls ___compileSessionMethod: ('___grailOrig_' @env0:, src)
				category: 'Grail-Dynamic Rebinding Originals'.
			pinned @env0:add: sel.
			cls ___compileSessionMethod: (self ___forwarderSourceFor___: sel name: s)
				category: 'Grail-Dynamic Rebinding Forwarders'
				scope: holder]].
	^ self

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___sysHasAttribute___: aName [
	"Whether the sys module still HAS aName -- false once ``del sys.x'' has
	tombstoned it.  Distinct from its VALUE being None, which is Grail's
	ordinary un-redirected state."

	| sysMod |
	sysMod := Python @env0:at: #'sys' otherwise: nil.
	sysMod @env0:isNil ifTrue: [^ false].
	^ [(sysMod @env0:___instance___ @env1:___pyAttrLoad___: aName @env0:asSymbol)
		@env0:notNil @env0:or: [true]]
		@env0:on: AbstractException do: [:ex | ex @env0:return: false]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___sysStdin___ [
	"sys.stdin when something has been assigned over it, else nil meaning
	``not redirected''.  Same dynamic-store read as ___printTarget___, and
	for the same reason: the compiled ``stdin'' accessor answers the None
	the module was initialised with and shadows any assignment."

	| sysMod in |
	sysMod := Python @env0:at: #'sys' otherwise: nil.
	sysMod @env0:isNil ifTrue: [^ nil].
	in := [sysMod @env0:___instance___ @env1:___pyAttrLoad___: #'stdin']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(in @env0:isNil or: [in @env0:== None]) ifTrue: [^ nil].
	"The CONSOLE's own stdin is not a redirect: it reads the very provider or
	terminal the nil answer sends input() to, so answering nil keeps input()
	on exactly the path it was on -- prompt handling included -- the way
	___printTarget___ recognises the console stdout."
	(in @env0:isKindOf: PyConsoleStream) ifTrue: [^ nil].
	^ in

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___takeDoitLocals___: localsDict into: aScope [
	"An exec() or eval() has finished with localsDict.  When aScope is the scope
	of source that is itself running with localsDict for its separate locals,
	bring the scope up to date with what the inner source bound and deleted
	there: ``exec('exec(''c = 1'')\nd = c', {}, {})'' reads c (#3616).

	The outer source runs over a COPY of that mapping (_exec:), so a store into
	the mapping is not one into the scope.  The record of what the two last
	agreed on moves with it, as ___reflectDoitLocalsNow___:record: moves it the
	other way, and only what differs from it is taken: anything else in the
	mapping may be older than what the outer source has bound since."

	| record seeded globalsDict |
	aScope @env0:isNil ifTrue: [^ self].
	record := [aScope @env0:dynamicInstVarAt: #'___grailDoitLocals___']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(record @env0:isNil or: [(record @env0:at: 1) @env0:~~ localsDict]) ifTrue: [^ self].
	(localsDict @env0:isKindOf: KeyValueDictionary) ifFalse: [^ self].
	seeded := record @env0:at: 2.
	localsDict @env0:keysAndValuesDo: [:key :value | | sym |
		sym := NameAst @env0:doitScopeNameFor: key @env0:asString @env0:asSymbol.
		(seeded @env0:at: sym otherwise: nil) @env0:== value ifFalse: [
			aScope @env0:at: sym put: value.
			seeded @env0:at: sym put: value]].
	"_eval: records no globals: what is missing from the locals may be one of
	them, so nothing can be called deleted."
	globalsDict := record @env0:at: 4.
	globalsDict @env0:isNil ifTrue: [^ self].
	seeded @env0:keys @env0:do: [:sym | | name |
		name := (NameAst @env0:doitScopeNameToPythonName: sym) @env0:asString @env0:asUnicodeString.
		((localsDict __contains__: name) or: [globalsDict __contains__: name]) ifFalse: [
			aScope @env0:at: sym put: nil.
			seeded @env0:removeKey: sym ifAbsent: [nil]]]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___topLevelAwaitFlagsFor___: aSource [
	"``co_flags'' for a source compiled with PyCF_ALLOW_TOP_LEVEL_AWAIT:
	CO_COROUTINE (128) when the body awaits at MODULE scope, 0 otherwise.

	The bit is how a caller knows to run the result with ``await'' rather than
	exec(), so setting it where CPython would not is a wrong instruction, not
	a cosmetic difference.  The AST walk is what tells the two apart -- an
	``async def'' whose awaits are all inside it is an ordinary module.

	A source that will not parse answers 0 rather than raising: compile()
	raises the SyntaxError itself, above, and this runs after that."

	^ [(ModuleAst @env0:parseSource: aSource allowTopLevelAwait: true)
		@env0:___hasModuleScopeAwait___ ifTrue: [128] ifFalse: [0]]
		@env0:on: AbstractException do: [:ex | ex @env0:return: 0]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___topLevelAwaitWrapperFor___: aSource [
	"aSource as the body of an ``async def'', with a trailing line that copies
	what it bound into the mapping the caller supplies.

	CPython makes the module body itself a coroutine, so its assignments land
	in the globals it was given.  Grail has no coroutine module body; wrapping
	the source in an async def gives the awaits the scope they need, and turns
	those assignments into the WRAPPER's locals -- so the copy at the end is
	what puts them where the caller looks.  Reads are unaffected: the wrapper
	is exec'd with that same mapping as its globals, so a free name resolves
	to it as before.

	The parameter is named with the Grail prefix so the body cannot shadow it,
	and it is excluded from the copy for the same reason."

	| lf out |
	lf := Character @env0:lf @env0:asString.
	out := WriteStream @env0:on: String @env0:new.
	out @env0:nextPutAll: 'async def __grail_tla__(__grail_ns__):'; @env0:nextPutAll: lf.
	(aSource @env0:asString @env0:subStrings: lf) @env0:do: [:line |
		out @env0:nextPutAll: '    '; @env0:nextPutAll: line; @env0:nextPutAll: lf].
	out @env0:nextPutAll: '    __grail_ns__.update({__grail_k__: __grail_v__'; @env0:nextPutAll: lf.
	out @env0:nextPutAll: '        for __grail_k__, __grail_v__ in locals().items()'; @env0:nextPutAll: lf.
	out @env0:nextPutAll: '        if __grail_k__ != ''__grail_ns__''})'; @env0:nextPutAll: lf.
	^ out @env0:contents

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___typeFixesTheAbcAnswer___: anObject [
	"Do all the instances of anObject's Smalltalk class get the same answer from
	ABCMeta.__instancecheck__?  It asks both ``type(x)'' and ``x.__class__''.
	So not for a C extension's object, whose one proxy class stands for every C
	type, nor for a class that computes __class__ or intercepts reads."

	| cls type |
	cls := anObject @env0:class.
	type := self type: anObject.
	type == cls ifFalse: [
		"The implementation classes of int, float and str."
		^ ((anObject @env0:isKindOf: Number) and: [cls @env0:inheritsFrom: type])
			or: [cls == Unicode16 or: [cls == Unicode32]]].
	cls ___grailIsPythonClass___ ifFalse: [^ true].
	(anObject ___declaresOwnClassAttr___: #'__class__') ifTrue: [^ false].
	#( #'__class__' #'__getattribute__:' ) @env0:do: [:sel | | owner |
		owner := cls @env0:whichClassIncludesSelector: sel environmentId: 1.
		(owner ~~ nil and: [owner ___grailIsPythonClass___]) ifTrue: [^ false]].
	^ true

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___typeNamespaceStore___: aValue named: aKey in: aClass [
	"Store one entry of the namespace type(name, bases, ns) was handed, as the
	class attribute it names.

	A '__dict__' entry is not refused.  The attribute store refuses that name,
	rightly, because ``Cls.__dict__ = d'' must raise (#1699) -- but a
	namespace is not an assignment to the class's __dict__, and CPython keeps
	the entry like any other.  A namespace copied from another class,
	``dict(A.__dict__)'', always holds one, and type() raised for it (#3045):
	test_unittest's test_result builds OldResult that way at module level, so
	it and test_program, which imports it, could not be imported.

	Such a copy holds A's __dict__ GETSET, and that one is left out: the new
	class keeps its own, as every Python class has one.  CPython stores A's,
	and ``B().__dict__'' then raises TypeError (descriptor '__dict__' for 'A'
	objects doesn't apply to a 'B' object).  Grail would answer the descriptor
	itself -- an entry in the class holder becomes what an instance's __dict__
	reads, applied as no descriptor -- so copy.copy(B()) failed, saying the
	getset_descriptor has no attribute 'update'.  Keeping B's own gives its
	instances their dict, where CPython gives an error.  Any other value goes
	to the holder, so ``type('C', (), {'__dict__': 5})'' answers 5 for
	``C.__dict__['__dict__']'' and for ``C().__dict__'', as CPython does.

	``__name__'' and ``__qualname__'' are taken as a class body's are (object
	>> ___classBodyTypeNameStore___:put:, #2838): a namespace's ``__name__''
	is an ordinary entry, which leaves the class named for type()'s first
	argument, and its ``__qualname__'' must be a str and becomes the class's
	qualified name.  The attribute store renamed the class instead, and
	refused ``type('T', (), {'__name__': 42})'' outright."

	((aKey @env0:asString @env0:= '__name__') or: [aKey @env0:asString @env0:= '__qualname__'])
		ifTrue: [^ aClass ___classBodyTypeNameStore___: aKey put: aValue].
	(aKey @env0:asString @env0:= '__dict__') ifTrue: [
		(aValue @env0:isKindOf: (importlib @env1:___typesAttribute___: #'GetSetDescriptorType'))
			ifTrue: [^ aValue].
		^ aClass ___classHolderAttrStore___: #'__dict__' put: aValue].
	"As type.__new__ copies it into the type's dict: no metaclass __setattr__
	or property setter runs, even one the class inherits from a base (#3180)."
	^ aClass ___grailApplyingTypeNamespaceDo___: [
		aClass ___pyAttrStore___: aKey @env0:asSymbol put: aValue]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___typeNamespaceValue___: aValue named: aKey [
	"What type() stores on the class for one namespace entry.

	CPython's type_new wraps two names in ``classmethod'' when the namespace
	holds a plain function for them -- __init_subclass__ (PEP 487) and
	__class_getitem__ (PEP 560) -- so ``type('X', (), {'__init_subclass__':
	f})'' behaves as the class statement would.  Stored raw, the hook read as
	an ASSIGNED one and ran with no class argument."

	| k |
	k := aKey @env0:asString.
	((k @env0:= '__init_subclass__') or: [k @env0:= '__class_getitem__'])
		ifTrue: [^ object ___grailImplicitClassmethod___: aValue].
	^ aValue

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___unknownFormatCode___: aType typeName: aTypeName [
	"CPython's message for a presentation type the value does not have,
	naming the code (Python/formatter_unicode.c:13-29,
	unknown_presentation_type): ``Unknown format code 'x' for object of type
	'float'''.  A code outside the printable ASCII range is written in hex,
	``'\x20ac'''.  Grail's left the code out."

	| code |
	code := (aType @env0:codePoint @env0:> 32 and: [aType @env0:codePoint @env0:< 128])
		ifTrue: [String @env0:with: aType]
		ifFalse: ['\x' @env0:, (aType @env0:codePoint @env0:printStringRadix: 16) @env0:asLowercase].
	^ 'Unknown format code ''' @env0:, code
		@env0:, ''' for object of type ''' @env0:, aTypeName @env0:, ''''

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___validateSlots___: namespace bases: bases [
	"CPython's __slots__ checking, none of which Grail did.

	Every refusal here is one that otherwise produces a class with a slot
	nobody can use -- a slot named '42' is unreachable from Python source, and
	a slot that collides with a class variable silently loses one of the two.

	Answers the slot names, or nil when namespace has no __slots__."

	| slots names |
	namespace @env0:isNil ifTrue: [^ nil].
	(namespace @env1:__contains__: '__slots__') ifFalse: [^ nil].
	slots := namespace @env1:__getitem__: '__slots__'.
	"A bare STRING is ONE slot name rather than a sequence of one-character
	ones, so it is taken first and never iterated.

	Everything else is iterated, and bytes needs no special case: b'x'
	iterates to INTEGERS, which the per-item string check below refuses with
	the message CPython uses for exactly that input -- ``__slots__ items must
	be strings, not 'int'''.  An earlier draft named the bytes class
	explicitly and was both redundant and wrong about the class's name.

	The iteration is PYTHON's, through list(): a dict __slots__ (statistics'
	NormalDist, typing's tests) names its KEYS -- the values are docstrings --
	where Smalltalk's withAll: of a dict answers its values.  It also raises
	CPython's own complaint for something not iterable at all, ``'int' object
	is not iterable'', since the fault is the object's rather than
	__slots__'s."
	names := (slots @env0:isKindOf: CharacterCollection)
		ifTrue: [{ slots }]
		ifFalse: [Array @env0:withAll: (list @env1:__new__: slots)].
	"A SLOT ON A VARIABLE-SIZED BASE has nowhere to live: CPython refuses
	nonempty __slots__ over a type whose instances carry their items inline --
	int, bytes, tuple and type, and anything derived from them.

	Nothing else is refused.  type() used to refuse a slot over ANY base with
	built-in storage (list, dict, str, float, ...), because a class it built
	there had nowhere to keep one; a declared slot without a position is now
	kept per object (object >> ___pyAttrStore___:put:), so both a class
	statement and type() accept exactly what CPython accepts (#1693)."
	(Array @env0:withAll: bases) @env0:do: [:b |
		((b @env0:isKindOf: Behavior)
			@env0:and: [(names @env0:isEmpty @env0:not)
			@env0:and: [{ int. bytes. tuple. type } @env0:anySatisfy: [:v |
					(self issubclass: b _: v) == true]]]) ifTrue: [
				^ TypeError ___signal___: 'nonempty __slots__ not supported for subtype of '''
					@env0:, (b @env1:__name__) @env0:asString @env0:, '''']].
	names @env0:do: [:each |
		(each @env0:isKindOf: CharacterCollection) ifFalse: [
			^ TypeError ___signal___: '__slots__ items must be strings, not '''
				@env0:, (each ___pyTypeNameForError___) @env0:asString @env0:, ''''].
		(self ___isPythonIdentifier___: each @env0:asString) ifFalse: [
			^ TypeError ___signal___: '__slots__ must be identifiers'].
		"A NAME THAT IS ALSO A CLASS VARIABLE is a ValueError, not a TypeError:
		both halves are well-formed, and it is the COMBINATION that cannot
		work -- the slot descriptor and the class variable would occupy the
		same name."
		"Except __qualname__ and __classcell__, as CPython excepts them: the
		namespace holds them on the way to type.__new__, which takes both out
		before they could be class variables, so a slot of either name has the
		name to itself (test_descr test_slots_special2)."
		((namespace @env1:__contains__: each @env0:asString)
			and: [(#('__qualname__' '__classcell__') @env0:includes: each @env0:asString) @env0:not])
				ifTrue: [
					^ ValueError ___signal___: '''' @env0:, each @env0:asString @env0:,
						''' in __slots__ conflicts with class variable']].
	"__dict__ AND __weakref__ are slots a class gets at most once.  Listing
	either twice, or listing one a base already supplies, is CPython's
	``...slot disallowed: we already got one''.

	WHETHER A BASE SUPPLIES IT is ___grailProvidesInstanceSlot___:'s answer,
	the one C.__dict__ and x.__weakref__ already read: a dict-ful Python class
	or one whose __slots__ names it does, object and a class with empty
	__slots__ do not.  This refused every base without built-in storage,
	object included, so ``type(name, (object,), {'__slots__':
	('__weakref__',)})'' raised -- which is how attrs builds every
	``slots=True'' class, and protobuf every message class (#1428)."
	#('__dict__' '__weakref__') @env0:do: [:special |
		| count |
		count := 0.
		names @env0:do: [:each |
			((each @env0:isKindOf: CharacterCollection)
				@env0:and: [each @env0:asString @env0:= special]) ifTrue: [count := count @env0:+ 1]].
		count @env0:> 0 ifTrue: [
			count @env0:> 1 ifTrue: [
				^ TypeError ___signal___: special @env0:,
					' slot disallowed: we already got one'].
			(Array @env0:withAll: bases) @env0:do: [:b |
				((b @env0:isKindOf: Behavior)
					@env0:and: [(b @env1:___grailProvidesInstanceSlot___: special) == true]) ifTrue: [
						^ TypeError ___signal___: special @env0:,
							' slot disallowed: we already got one']]]].
	^ names

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___validateTypeArgs___: className bases: bases namespace: namespace [
	"CPython's type.__new__ argument checking, which Grail did not do at all.

	Each refusal below is one CPython raises and Grail did not; the message is
	CPython's, because a caller that greps for it (or an assertRaisesRegex)
	should not have to know which implementation raised.  Ordered as CPython
	orders them, so a call that is wrong in two ways reports the same one."

	"NAME.  ``type(b'A', (), {})'' built a class called 'aByteArray' -- the
	printString of the bytes object -- which is the shape of bug that looks
	like it worked."
	"PyStrSurrogate IS a str -- it is the class Grail switches to the moment a
	string holds a lone surrogate -- but it does not answer to
	``isKindOf: CharacterCollection''.  Testing only that rejected
	``type('A\udcdcB', (), {})'' as ``argument 1 must be str, not str'',
	which is both wrong and unreadable; the right answer is the
	UnicodeEncodeError raised just below."
	((className @env0:isKindOf: CharacterCollection)
		@env0:or: [className @env0:isKindOf: PyStrSurrogate]) ifFalse: [
		^ TypeError ___signal___: 'type.__new__() argument 1 must be str, not '
			@env0:, (className ___pyTypeNameForError___) @env0:asString].
	"A NUL in a class name is a ValueError, not a TypeError -- CPython
	separates ``wrong kind of thing'' from ``right kind, impossible value'',
	and test_type_name asserts the distinction.  Grail reported neither: the
	name reached the Smalltalk class builder and failed there with ``Grail
	cannot subclass sealed kernel class 'PythonInstance''', which names
	nothing the caller did."
	"Asked through ___codePointsOf___ rather than asString: PyStrSurrogate
	refuses asString on purpose, and does not answer the Collection protocol
	either, so either route would turn a surrogate name into a refusal about
	the wrong thing instead of into the UnicodeEncodeError below."
	((self ___codePointsOf___: className) @env0:includes: 0) ifTrue: [
		^ ValueError ___signal___: 'type name must not contain null characters'].
	self ___requireEncodable___: className what: 'the type name'.
	(namespace @env0:notNil @env0:and: [namespace @env1:__contains__: '__doc__']) ifTrue: [
		self ___requireEncodable___: (namespace @env1:__getitem__: '__doc__')
			what: 'the docstring'].
	"BASES must be a TUPLE, not merely iterable.  Grail said ``Array withAll:
	bases'', which accepts a list, a set or a string -- and a string would have
	been taken apart into one base per character."
	(bases @env0:isKindOf: tuple) ifFalse: [
		^ TypeError ___signal___: 'type.__new__() argument 2 must be tuple, not '
			@env0:, (bases ___pyTypeNameForError___) @env0:asString].
	"NAMESPACE must be a dict.  A mappingproxy is the case that matters and
	the one CPython's own test names: it is a READ-ONLY view, so accepting it
	silently promises a class whose namespace cannot be written back."
	((namespace @env0:isKindOf: mappingproxy) @env0:not
		@env0:and: [(namespace @env0:isKindOf: AbstractDictionary)
			@env0:or: [namespace @env0:isKindOf: KeyValueDictionary]]) ifFalse: [
		^ TypeError ___signal___: 'type.__new__() argument 3 must be dict, not '
			@env0:, (namespace ___pyTypeNameForError___) @env0:asString].
	"Two bases with unrelated built-in storage: importlib class >>
	___refuseLayoutConflict___:, which a class statement asks too."
	(Python @env0:at: #importlib) @env0:___refuseLayoutConflict___: (Array @env0:withAll: bases).
	^ self ___validateSlots___: namespace bases: bases

]

{ #category : 'Grail-Private' }
builtins >> ___wrapsANumber___: anObject [
	"Is anObject an instance of an int or float subclass, which holds its number
	instead of being one?"

	^ (anObject @env0:isKindOf: AbstractPyFloat) or: [anObject @env0:isKindOf: AbstractPyInt]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___writePrompt___: promptText [
	"input()'s prompt, written where print() would write: to the sys.stdout
	redirection when one is installed, else to the Transcript.  An empty
	prompt writes nothing."

	| target |
	promptText @env0:isEmpty ifTrue: [^ self].
	target := self ___printTarget___: nil.
	target @env0:isNil ifTrue: [
		self ___consoleWrite___: promptText.
		^ self].
	((target ___respondsTo___: #'write:')
		or: [target ___respondsTo___: #'_write:kw:']) ifFalse: [
			^ self ___writeThroughAttribute___: target text: promptText].
	target @env1:write: promptText

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ___writeThroughAttribute___: target text: aString [
	"``file.write(text)'' for a file with no write METHOD: CPython's print reads
	the ATTRIBUTE, so a write a __getattr__ supplies is called, and whatever
	that lookup raises is what print raises -- test_descr's test_file_fault
	installs a sys.stdout whose __getattr__ raises RuntimeError.  The ordinary
	miss is the AttributeError the read itself raises, naming the type, which is
	the message ``print(, file=)'' has always given."

	^ (target @env1:___pyAttrLoad___: #'write')
		@env1:___pyCallValue___: { aString } kw: nil

]

{ #category : 'Grail-Format Spec Engine' }
builtins >> ___zeroPaddedForGrouping___: digits every: groupSize reaching: aWidth [
	"``digits'' zero-extended so that GROUPING the result fills aWidth.

	A sign-aware zero pad groups its own fill, so the separators cannot be
	counted until the digit count is known -- which is why the pad has to happen
	here rather than in ___formatPadBody___, whose fill the grouping never sees.

	It routinely OVERSHOOTS the width, and that is CPython's answer, not a
	rounding-up of mine: format(1234, '012,d') asks for 12 and answers
	``0,000,001,234'', 13 wide, because 9 digits group to 11 and 10 group to 13,
	and the first count that REACHES 12 is taken rather than the last that fits.
	Measured across 29 spec/value pairs against CPython 3.14."

	| count padded |

	count := digits @env0:size.
	[count @env0:+ ((count @env0:- 1) @env0:// groupSize) @env0:< aWidth]
		@env0:whileTrue: [count := count @env0:+ 1].
	padded := digits.
	[padded @env0:size @env0:< count] @env0:whileTrue: [padded := '0' @env0:, padded].
	^ padded

]

{ #category : 'Grail-Attribute Access' }
builtins >> __dir__ [
	"dir(builtins) must list every builtin FUNCTION under its Python name.  The
	generic module>>__dir__ enumerates this class's env-1 selectors, but the
	VARARGS builtins are filed as ``_name:kw:`` (a leading-underscore dispatch
	convention -- see the class comment), so super answers the mangled ``_print``
	/ ``_zip`` forms and drops ``___import__:kw:`` entirely (its ``___`` prefix is
	filtered as internal).  Rewrite them: ``_name:kw: -> name`` and, as a special
	case, ``___import__:kw: -> __import__`` (the one dunder builtin among these);
	other ``___…:kw:`` selectors (e.g. ___reload__) are genuine internals and stay
	out.  Fixed-arity builtins (``abs:`` / ``len:``) already arrive correctly
	through super, as do the eagerly-populated types / exceptions / constants
	(dynamic-instVars)."

	| names |
	names := super __dir__ @env0:asSet.
	((self @env0:class) @env0:selectorsForEnvironment: 1) @env0:do: [:sel | | s base |
		s := sel @env0:asString.
		(s @env0:endsWith: ':kw:') @env0:ifTrue: [
			base := s @env0:copyFrom: 1 to: (s @env0:size @env0:- 4).
			(base @env0:= '___import__')
				@env0:ifTrue: [names @env0:add: '__import__']
				@env0:ifFalse: [
					(((base @env0:at: 1) @env0:= $_)
						@env0:and: [(base @env0:at: 2) @env0:~= $_])
						@env0:ifTrue: [
							names @env0:remove: base @env0:ifAbsent: [nil].
							names @env0:add: (base @env0:copyFrom: 2 to: (base @env0:size))]]]].
	"This method is not a builtin: CPython's builtins has no ``__dir__''.
	super lists it because it is one of the class's env-1 selectors.  The
	same leak in module >> ___globalNames___ put it in builtins.__dict__,
	where test_pickle's test_builtin_functions -- whose BuiltinFunctionType
	filter matched nothing before #1436 -- found it as a builtin to pickle by
	name, and loading ``builtins.__dir__'' PERFORMS it, answering this list."
	names @env0:remove: '__dir__' @env0:ifAbsent: [nil].
	^ OrderedCollection @env0:withAll: (names @env0:asSortedCollection: [:a :b | a @env0:<= b])

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _breakpoint: positional kw: kwargs [
	"Python builtin breakpoint(*args, **kws) -- PEP 553.

	It does one thing: forward to whatever sys.breakpointhook currently is.
	That indirection IS the feature -- it lets a program, a test, or
	$PYTHONBREAKPOINT redirect every breakpoint() in a codebase without
	touching a call site -- so the hook is READ on each call rather than
	captured once.

	The default hook is sys._breakpointhook:kw:; see there for what
	$PYTHONBREAKPOINT does to it."

	| sysInst hook |
	sysInst := (Python @env0:at: #sys) @env0:___instance___.
	"``del sys.breakpointhook'' is legal, and CPython answers the next
	breakpoint() with RuntimeError rather than the AttributeError the missing
	read would otherwise produce -- so the read is guarded, not just its
	result."
	"ASKED OF THE BINDING, not of the attribute.  A module's attribute read
	lazy-wraps a class method when no binding is found, and sys still HAS a
	``_breakpointhook:kw:'' method -- it is the default hook's implementation
	-- so after ``del sys.breakpointhook'' the read happily wrapped it again
	and breakpoint() ran the default instead of raising.  The attribute was
	deleted and the attribute lookup still answered something.

	A binding lives in one of the module's two stores: a dynamic instVar (what
	``sys.breakpointhook = f'' creates) or a dictionary entry (what sys's own
	initialize puts there).  Both are checked, because either can be the one
	that was removed.

	NOT ___globalNames___, which is the list vars(sys) and dir(sys) report and
	looks like the tidier question.  It is a different question: that list
	includes every name the module's own METHODS could be lazily wrapped
	under, and sys keeps a ``_breakpointhook:kw:'' method -- the default hook's
	own implementation -- so ``breakpointhook'' is in it whether or not a
	binding exists.  A guard written that way can never fire, and the
	consequence is not a failed test: breakpoint() runs the default hook,
	reaches pdb.set_trace(), and HALTS into the GemStone debugger, which takes
	the whole module down.  test.test_builtin went to CRASH."
	(((sysInst @env0:dynamicInstVarAt: #'breakpointhook') @env0:notNil)
		@env0:or: [sysInst @env0:includesKey: #'breakpointhook']) ifFalse: [
			^ RuntimeError ___signal___: 'lost sys.breakpointhook'].
	hook := [sysInst @env1:___pyAttrLoad___: #'breakpointhook']
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(hook == nil or: [hook @env0:== None]) ifTrue: [
		^ RuntimeError ___signal___: 'lost sys.breakpointhook'].
	^ hook @env1:value: positional value: kwargs

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _compile: positional kw: kwargs [
	"Python builtin compile(source, filename, mode, ...).  Grail has
	no real bytecode compiler, so the compiled result is the source
	string unchanged — exec()/eval() on a string already run through
	the Python AST loader.  Jinja2's Environment._compile is the
	load-bearing caller: it compiles the generated template-render
	source to a code object and exec's it into a fresh namespace;
	returning the source string lets that succeed.

	CPython's compile() nonetheless PARSES the source and raises
	SyntaxError on invalid syntax, so parse here (discarding the AST)
	to surface it — e.g. ``compile('x, b += 3', ...)'' must raise
	(test_augassign.test_with_unpacking).  Only strings are parsed; a
	non-string source (already an AST/code object) is returned as-is."

	| source args mode parsed onlyAst featureVersion forgetParseState |
	"COMPILE() TAKES ITS ARGUMENTS BY KEYWORD TOO, and all six of them:
	``compile(source='pass', filename='?', mode='exec')'' and
	``compile(dont_inherit=False, filename='tmp', source='0', mode='eval')''
	are both in test_compile.  Only positionals were read, so either form
	raised ``missing required argument 'source''' about an argument that was
	right there.  Folded into one positional array here, so everything below
	sees the same shape whichever way it was written."
	args := self ___mergeCompileKeywords___: positional kw: kwargs.
	"``_feature_version'' is the minor version ast.parse's feature_version
	names, -1 when not given: an int, as CPython's argument clinic takes it."
	featureVersion := (kwargs @env0:notNil
		@env0:and: [kwargs @env0:includesKey: '_feature_version'])
			ifTrue: [(kwargs @env0:at: '_feature_version') ___asIndex___]
			ifFalse: [-1].
	self ___requireArgs___: args atLeast: 1
		message: 'compile() missing required argument ''source'' (pos 1)'.
	"THE FLAGS ARE A C int, CHECKED BEFORE ANYTHING ELSE LOOKS AT THEM, as
	CPython's argument clinic and builtin_compile_impl check them
	(Python/bltinmodule.c): a non-integer is the TypeError ``'float' object
	cannot be interpreted as an integer'', an integer outside a C int is the
	OverflowError, and only then is the mask checked -- before the mode, so
	``compile('', f, 'nomode', 1)'' is about the flags.  Grail ignored a
	non-integer altogether, so ``flags=1.5'' compiled, and True (1) was not an
	Integer and was let through too.

	The mask is CPython's: the __future__ feature bits (PyCF_MASK), the
	obsolete CO_NESTED 0x10 (PyCF_MASK_OBSOLETE, which __future__.nested_scopes
	still names, so ``compile(src, f, 'exec', nested_scopes.compiler_flag)''
	works), and the PyCF_ compile bits.  An unknown bit is refused rather than
	ignored -- ignoring it means the caller asked for a compilation mode and
	silently did not get it.  Grail took every bit from 0x400 up and refused
	every one below, CO_NESTED among them (test_future_flags).

	Less one bit: PyCF_DONT_IMPLY_DEDENT 0x200, which makes a block still
	open at the end of single input invalid, is refused as before, because
	Grail does not do that.  PyCF_ALLOW_INCOMPLETE_INPUT 0x4000, codeop's other
	flag, is still accepted without being honoured."
	((args @env0:size @env0:>= 4) @env0:and: [(args @env0:at: 4) @env0:isNil @env0:not])
		ifTrue: [
			| f |
			f := (args @env0:at: 4) ___asIndex___.
			((f @env0:< -2147483648) @env0:or: [f @env0:> 2147483647]) ifTrue: [
				^ OverflowError ___signal___: 'Python int too large to convert to C int'].
			(f @env0:bitAnd: 16r1FEF410) @env0:= f ifFalse: [
				^ ValueError ___signal___: 'compile(): unrecognised flags'].
			args := args @env0:copy.
			args @env0:at: 4 put: f].
	source := args @env0:at: 1.
	"Bytes, bytearray and buffers are legal sources, and so is a str with no
	NUL in it -- ___sourceTextFor___:what: is the one place that decides.  A
	non-string that is none of those falls through untouched, which is what
	keeps an AST argument working."
	((source @env0:isKindOf: CharacterCollection)
		@env0:or: [(source @env0:isKindOf: ByteArray)
			@env0:or: [source @env0:isKindOf: memoryview]]) ifTrue: [
		source := self ___compileSourceText___: source
			filename: ((args @env0:size @env0:>= 2)
				ifTrue: [args @env0:at: 2]
				ifFalse: [nil]).
		args := args @env0:copy.
		args @env0:at: 1 put: source].
	"THE MODE IS VALIDATED, and it was not: ``compile(src, '<string>',
	'badmode')'' answered the source unchanged, so the ValueError CPython
	raises before doing any work never came and whatever ran next ran under a
	mode nothing had agreed to."
	mode := (args @env0:size @env0:>= 3)
		ifTrue: [(args @env0:at: 3) @env0:asString]
		ifFalse: ['exec'].
	(#('exec' 'eval' 'single' 'func_type') @env0:includes: mode) ifFalse: [
		"CPython names func_type only to a caller asking for a tree, the one
		kind of compile that takes it (Python/bltinmodule.c)."
		^ ValueError ___signal___: (((args @env0:size @env0:>= 4)
				@env0:and: [((args @env0:at: 4) @env0:isKindOf: Integer)
					@env0:and: [((args @env0:at: 4) @env0:bitAnd: 16r400) @env0:~= 0]])
			ifTrue: ['compile() mode must be ''exec'', ''eval'', ''single'' or ''func_type''']
			ifFalse: ['compile() mode must be ''exec'', ''eval'' or ''single'''])].
	onlyAst := (args @env0:size @env0:>= 4)
		@env0:and: [((args @env0:at: 4) @env0:isKindOf: Integer)
			@env0:and: [((args @env0:at: 4) @env0:bitAnd: 16r400) @env0:~= 0]].
	"A FUNCTION'S TYPE COMMENT PARSES TO A TREE AND NOTHING ELSE: there is no
	code for ``(int, str) -> bool'', so CPython refuses func_type without
	PyCF_ONLY_AST rather than compile something it cannot run."
	((mode @env0:= 'func_type') @env0:and: [onlyAst @env0:not]) ifTrue: [
		^ ValueError ___signal___: 'compile() mode ''func_type'' requires flag PyCF_ONLY_AST'].
	(source isKindOf: CharacterCollection)
		ifTrue: [
			"PyCF_ONLY_AST PARSES ONCE, FOR THE TREE, under the flags below: the tree
			is built from this parse (___astTreeFrom___:source:mode:optimized:level:).
			It used to be built from a second parse, outside them, so every
			tokenizer warning came twice and the tree knew nothing of the flags.
			The ast module is imported first, outside them, because the tree is
			made of its classes and importing it can compile Python, which must
			not be parsed under a caller's flags."
			onlyAst ifTrue: [self ___import__: { 'ast' } kw: nil].
			"PyCF_ALLOW_TOP_LEVEL_AWAIT RELAXES THIS PARSE, and it has to be
			this one: a module-level await is a SyntaxError to the ordinary
			parser, so without the relaxation compile() refuses the source here
			and never reaches the branch that would wrap it."
			"WHAT RIDES THE SESSION FOR THE PARSE IS FORGOTTEN BEFORE ITS ERROR IS
			RAISED, not only when the parse unwinds.  A handler runs on top of the
			signal: a Python ``with'' around this compile runs its __exit__ while
			the parse, and the ensure below, are still on the stack.  unittest's
			assertRaises imports ``re'' there, and the module that compiled then
			was parsed as a tree (#GrailParsingForAst) -- f-strings in the shape
			its code generator cannot print -- at the caller's feature version
			(#GrailFeatureVersion), and with its type comments (#GrailTypeComments),
			which an import never asks for."
			forgetParseState := [
				SessionTemps @env0:current @env0:removeKey: #'GrailCompileFilename' ifAbsent: [nil].
				SessionTemps @env0:current @env0:removeKey: #'GrailTypeComments' ifAbsent: [nil].
				SessionTemps @env0:current @env0:removeKey: #'GrailParsingForAst' ifAbsent: [nil].
				SessionTemps @env0:current @env0:removeKey: #'GrailFeatureVersion' ifAbsent: [nil].
				SessionTemps @env0:current @env0:removeKey: #'GrailSingleInput' ifAbsent: [nil]].
			"THE TOKENIZER'S WARNINGS NAME THIS FILE, as CPython's name
			tok->filename: an invalid escape, ``1if x else y''.  It cannot be
			handed down through the parse, so it rides the session for its
			duration (PythonTokenizer >> ___compileFilename___)."
			SessionTemps @env0:current @env0:at: #'GrailCompileFilename'
				put: ((args @env0:size @env0:>= 2)
					ifTrue: [args @env0:at: 2]
					ifFalse: ['<string>']).
			"PyCF_TYPE_COMMENTS rides the session the same way: the tokenizer then
			reads ``# type:'' comments, and the parser gives each to the node it
			types or refuses it (PythonTypeComment)."
			SessionTemps @env0:current @env0:at: #'GrailTypeComments'
				put: ((args @env0:size @env0:>= 4)
					@env0:and: [((args @env0:at: 4) @env0:isKindOf: Integer)
						@env0:and: [((args @env0:at: 4) @env0:bitAnd: 16r1000) @env0:~= 0]]).
			"So does the feature version, and only for a parse that builds a tree,
			as CPython honours it only with PyCF_ONLY_AST: a negative one is the
			current version (PythonParser >> ___requireVersion___:for:)."
			((featureVersion @env0:>= 0)
				@env0:and: [(args @env0:size @env0:>= 4)
					@env0:and: [((args @env0:at: 4) @env0:isKindOf: Integer)
						@env0:and: [((args @env0:at: 4) @env0:bitAnd: 16r400) @env0:~= 0]]])
				ifTrue: [SessionTemps @env0:current @env0:at: #'GrailFeatureVersion' put: featureVersion].
			"And single mode, which parses as a module does but without the
			newline CPython ends exec input in (PythonParser class >>
			___execInputText___:evalInput:)."
			SessionTemps @env0:current @env0:at: #'GrailSingleInput'
				put: mode @env0:= 'single'.
			"Eval mode parses by CPython's eval rule, one expression list and
			nothing else, so ``compile('x = 1', f, 'eval')'' is ``invalid syntax''
			at the ``='' rather than the module parse's own error, or one with no
			location found after it (ModuleAst class >> parseEvalSource:)."
			parsed := [[| allowAwait |
				allowAwait := (args @env0:size @env0:>= 4)
					@env0:and: [((args @env0:at: 4) @env0:isKindOf: Integer)
						@env0:and: [((args @env0:at: 4) @env0:bitAnd: 16r2000) @env0:~= 0]].
				onlyAst
					ifTrue: ["A tree is wanted, not code, so only the parse can fail.
						It is the tree's own parse: CPython's parser answers a
						generic def, class or alias as written, not as Grail
						rewrites it to compile it (#GrailParsingForAst)."
						SessionTemps @env0:current @env0:at: #'GrailParsingForAst' put: true.
						mode @env0:= 'func_type'
							ifTrue: [ModuleAst @env0:parseFuncTypeForAst: source]
							ifFalse: [ModuleAst @env0:parseSourceForAst: source evalInput: mode @env0:= 'eval']]
					ifFalse: [mode @env0:= 'eval'
						ifTrue: [ModuleAst @env0:parseEvalSource: source allowTopLevelAwait: allowAwait]
						ifFalse: [ModuleAst @env0:parseSource: source allowTopLevelAwait: allowAwait]]]
					@env0:ensure: forgetParseState]
				@env0:on: SyntaxError
				do: [:ex |
					forgetParseState @env0:value.
					"Re-raise so the Python ``str(e)'' carries the parser's message.
					The env-0 parser can set only GemStone's messageText, but the
					constructor form below populates the ``args'' tuple
					BaseException>>__str__ reads -- test_dictcomps
					test_illegal_assignment asserts the message via assertRaisesRegex.

					AND IT CARRIES THE LOCATION ACROSS.  The re-raise used to build a
					bare ___signal___: with the message alone, which threw away
					filename / lineno / offset / text -- so however precisely the
					parser located the error, compile() and exec() answered a
					SyntaxError with no location and traceback.py had no source line
					to draw a caret under.  That is why test_caret saw one output line
					where CPython has four.  Passing the location tuple in the
					constructor form keeps both halves.

					AND IT NAMES THIS FILE.  The parser locates an error knowing
					only the source, so its location says ``<string>'' -- right
					for exec() and eval(), wrong for compile(src, 'mod.py', ...),
					whose SyntaxError CPython reports in mod.py.  A str name only:
					CPython converts a bytes or path-like one, which this does not."
					((args @env0:size @env0:>= 2)
						@env0:and: [(args @env0:at: 2) @env0:isKindOf: CharacterCollection]) ifTrue: [
						[(ex @env0:dynamicInstVarAt: #'lineno') @env0:isNil ifFalse: [
							ex @env0:dynamicInstVarAt: #'filename' put: (args @env0:at: 2)]]
								@env0:on: AbstractException do: [:e2 | e2 @env0:return: nil]].
					ModuleAst @env0:___resignalSyntaxError___: ex].
			"EVAL MODE TAKES EXACTLY ONE EXPRESSION.  The parse above is a module
			 parse whatever the mode, and a module may be empty or hold
			 statements, so ``compile('', '<string>', 'eval')'' and
			 ``compile('x = 1', ..., 'eval')'' both succeeded where CPython raises
			 SyntaxError('invalid syntax').  annotationlib's
			 ForwardRef('').__forward_code__ relies on that to reject an empty
			 forward reference (test_syntax_error_empty_string)."
			((mode @env0:= 'eval') @env0:and: [parsed @env0:notNil
				@env0:and: [parsed @env0:isSingleExpressionBody @env0:not]]) ifTrue: [
					^ SyntaxError ___signal___: 'invalid syntax'].
			"THE CODE GENERATOR'S WARNINGS, which CPython emits while compiling and
			a filter may make errors: ``assert (x, 'msg')'', ``x is 1'', a literal
			called or subscripted where a comma was meant (Python/codegen.c).
			test_grammar checks each through warnings_helper.check_syntax_warning.
			A parse for a tree compiles nothing, so it has none of them: CPython's
			ast.parse is silent about ``x is 1''."
			(parsed @env0:notNil and: [onlyAst not]) ifTrue: [
				parsed @env0:___emitCompileWarningsIn___: source
					filename: ((args @env0:size @env0:>= 2)
						ifTrue: [args @env0:at: 2]
						ifFalse: ['<string>'])]].
	"RECORD THE MODE, and answer a FRESH string to key it by.

	CPython's compile() answers a code object, and eval() treats a code object
	quite differently from a string: a string must be a single expression,
	while a code object runs whatever it holds -- so
	``eval(compile(src, f, 'exec'))'' executes STATEMENTS and answers None.
	Grail has no bytecode and answers the source text, which threw that
	distinction away: eval() could not tell a compile()-produced object from a
	string a caller wrote, and applied the single-expression rule to both.
	test_decorators test_errors is the case -- it compiles a three-statement
	source in ``exec'' mode and eval()s it, expecting the DECORATOR's error.

	THE RESULT IS A CODE OBJECT, not the source string.  Answering the string
	worked -- exec()/eval() on a string already run through the AST loader --
	and it meant a compile() result had no co_filename, no co_name and no
	co_flags: anything that introspected it saw a str, and jinja2 still
	carries a ``hasattr(code, 'co_filename')'' fallback written for that.  The
	PyCode carries the source, so exec()/eval() read it back out and run the
	text exactly as before.

	co_flags carries CO_COROUTINE (128) when the caller passed
	PyCF_ALLOW_TOP_LEVEL_AWAIT and the body actually awaits at module level.
	That bit is how a caller knows to run the result with ``await'' instead of
	exec(), and CPython is careful that it is NOT set otherwise -- not for an
	``async def'' whose awaits are all inside it, and not for a comprehension.
	test_compile_top_level_await_no_coro is that claim.

	The mode/filename side tables are still filled, keyed by the source copy
	the code object holds, because eval() of a STRING (the common case, and
	every eval() written by hand) still reads them."
	(source isKindOf: CharacterCollection) ifTrue: [
		| copy mode fname flags |
		mode := (args @env0:size @env0:>= 3)
			ifTrue: [(args @env0:at: 3) @env0:asString @env0:asSymbol]
			ifFalse: [#'exec'].
		copy := source @env0:copy.
		self ___grailCompiledModeRegistry___ @env0:at: copy put: mode.
		"THE FILENAME is compile()'s second argument and the only thing that can
		name exec'd code: the frames it produces have no file behind them, so
		without it every one reported '<grail>' where CPython reports whatever
		the caller passed -- test_traceback's
		test_exception_angle_bracketed_filename compiles under
		'<does not exist>' and asserts it comes back."
		fname := '<string>'.
		(args @env0:size @env0:>= 2) ifTrue: [
			| fn |
			fn := args @env0:at: 2.
			(fn @env0:isKindOf: CharacterCollection) ifTrue: [
				fname := fn @env0:asString.
				self ___grailCompiledFilenameRegistry___ @env0:at: copy put: fname]].
		"PyCF_ONLY_AST / PyCF_OPTIMIZED_AST ANSWER THE TREE, not a code object.
		That is what the flags mean: stop after parsing and hand back the AST.
		``ast.parse'' is defined as this call, so one place builds the tree and
		the two cannot drift.

		OPTIMIZED additionally folds ``__debug__'' to a Constant -- CPython
		resolves it at compile time, since it cannot change while a program
		runs, and PyCF_OPTIMIZED_AST is how a caller asks to see the tree after
		that.  The fold is written in Python, beside the node classes it
		rewrites."
		onlyAst
			ifTrue: [^ self ___astTreeFrom___: parsed source: copy mode: mode optimized:
				(((args @env0:at: 4) @env0:bitAnd: 16r8000) @env0:~= 0)
				level: ((args @env0:size @env0:>= 6) ifTrue: [args @env0:at: 6] ifFalse: [-1])].
		flags := ((args @env0:size @env0:>= 4)
			@env0:and: [((args @env0:at: 4) @env0:isKindOf: Integer)
				@env0:and: [((args @env0:at: 4) @env0:bitAnd: 16r2000) @env0:~= 0]])
			ifTrue: [self ___topLevelAwaitFlagsFor___: copy]
			ifFalse: [0].
		"A MODULE THAT AWAITS IS COMPILED AS A COROUTINE.  CPython makes the
		module body itself one; Grail wraps the source in an ``async def'' and
		carries that wrapper on the code object, because an await has to be
		inside an async scope for the ordinary compile to accept it at all.
		eval() and FunctionType then run the wrapper and answer the coroutine
		it makes -- see ___topLevelAwaitWrapperFor___."
		(flags @env0:bitAnd: 128) @env0:~= 0 ifTrue: [
			^ (PyCode @env0:___forCompiledSource___: copy filename: fname
				mode: mode flags: flags)
					@env0:___setOptimize___: ((args @env0:size @env0:>= 6)
						ifTrue: [args @env0:at: 6] ifFalse: [-1]);
					@env0:___setBodySource___: (self ___topLevelAwaitWrapperFor___: copy);
					@env0:yourself].
		^ (PyCode @env0:___forCompiledSource___: copy filename: fname
			mode: mode flags: flags)
				@env0:___setOptimize___: ((args @env0:size @env0:>= 6)
					ifTrue: [args @env0:at: 6] ifFalse: [-1])].
	"A FunctionType TREE IS HANDED BACK AS IT IS, its root checked first:
	func_type compiles to nothing but a tree, and CPython's optimizer does
	not fold one (___astTreeFrom___:source:mode:optimized:level:).  The flag
	it needs was checked above."
	mode @env0:= 'func_type' ifTrue: [
		self ___requireAstRoot___: source forMode: mode.
		^ source].
	"AN AST ARGUMENT WITH PyCF_OPTIMIZED_AST IS FOLDED AND HANDED BACK.
	``compile(ast.parse(src), f, mode, flags=PyCF_OPTIMIZED_AST)'' is how a
	caller asks to see an already-parsed tree AFTER the optimiser, and
	test_compile_ast checks it against the tree compiled from source directly
	-- the two must agree.  Without this the tree came back untouched and its
	``__debug__'' was still a Name where the other was a Constant.

	The root is checked first, as for an AST compiled to code: the answer
	is ``expected Expression node, got Module'' for a module tree in eval
	mode, which Grail folded and answered.  And the answer is a NEW tree
	(___foldedAstCopy___:optimize:)."
	((args @env0:size @env0:>= 4)
		@env0:and: [((args @env0:at: 4) @env0:isKindOf: Integer)
			@env0:and: [((args @env0:at: 4) @env0:bitAnd: 16r8000) @env0:~= 0]])
		ifTrue: [
			self ___requireAstRoot___: source forMode: mode.
			^ self ___foldedAstCopy___: source
				optimize: ((args @env0:size @env0:>= 6) ifTrue: [args @env0:at: 6] ifFalse: [-1])].
	"AN AST WITHOUT THAT FLAG IS COMPILED, not handed back, and Grail compiles
	from text: the ast module answers the text for the tree.  A tree parsed
	and left alone is the very source it came from.  One that was BUILT, or
	changed after the parse -- pytest's assertion rewriting, -k's expression --
	is unparsed, with a map from each line of the unparse to the line its
	statement came from; the code object carries the map, and exec() remaps
	the parse with it, so tracebacks name the tree's own lines.  Before, a
	built tree had no source and compile() answered the tree itself, and a
	changed one compiled the text it was parsed from, unchanged."
	(self ___astCompileSourceOf___: source mode: mode) @env0:ifNotNil: [:pair |
		| rest code map |
		self ___requireAstRoot___: source forMode: mode.
		rest := args @env0:copy.
		rest @env0:at: 1 put: (pair @env1:__getitem__: 0).
		code := self _compile: rest kw: nil.
		map := pair @env1:__getitem__: 1.
		((map @env0:~~ None) @env0:and: [code @env0:isKindOf: PyCode]) ifTrue: [
			code @env0:dynamicInstVarAt: #'___grailLineMap___'
				put: (Array @env0:withAll: map)].
		^ code].
	^ source

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _dir: positional kw: kwargs [
	"Varargs entry, which exists only to REFUSE.  dir() takes at most one
	argument and takes no keywords; without this the extra argument fell
	through to the generic arity dispatcher, whose ``dir() takes wrong
	number of arguments (2 positional, 0 keyword) - no matching method'' is
	Grail's own wording for a missing method rather than CPython's for a
	bad call."

	TypeError @env0:___refuseKeywordsIn___: kwargs for: 'dir'.
	(positional @env0:size @env0:> 1) ifTrue: [
		^ TypeError ___signal___: ('dir expected at most 1 argument, got '
			@env0:, positional @env0:size @env0:printString)].
	positional @env0:isEmpty ifTrue: [^ self dir].
	^ self dir: (positional @env0:at: 1)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _eval: positional kw: kwargs [
	"Python builtin eval(expression, globals=None, locals=None) —
	parse ``expression'' as a SINGLE Python expression, evaluate it
	in the supplied ``globals'' scope, return the value.  Raises
	SyntaxError if the source is anything other than a bare
	expression (assignments / multiple statements belong to exec()).

	``locals'' is honoured on the same terms as _exec:'s -- seeded over
	globals for lookups, and the target the reflect-back writes to -- so
	walrus bindings (``(x := 5) + 1'') and any other side-effect binding
	inside the expression land where CPython puts them."

	| source globalsDict localsDict scope seeded result savedScope filename savedBuiltins
	  live savedLive liveGlobals savedLiveGlobals savedExecGlobals savedExecLocals
	  optLevel savedOpt suppliedGlobals lentFrom completed |
	self ___requireArgs___: positional atLeast: 1
		message: 'eval() takes at least 1 positional argument (0 given)'.
	TypeError @env0:___refuseKeywordsIn___: kwargs otherThan: #('globals' 'locals') for: 'eval'.
	source := positional @env0:at: 1.
	"A CODE OBJECT COMPILED WITH TOP-LEVEL AWAIT IS AWAITED, NOT RUN.  CPython
	makes such a module body a coroutine, so eval() of it answers the coroutine
	and the caller drives it -- ``await eval(co, g)'' is the documented idiom,
	and test_compile_top_level_await runs it through send().  Running the body
	here instead would both return the wrong thing and perform the awaits on a
	stack that has no business awaiting."
	((source @env0:isKindOf: PyCode)
		@env0:and: [source @env0:___grailBodySource___ @env0:notNil]) ifTrue: [
			^ self ___runTopLevelAwaitCode___: source globals:
				((positional @env0:size @env0:>= 2)
					ifTrue: [positional @env0:at: 2]
					ifFalse: [((kwargs @env0:notNil)
						@env0:and: [kwargs @env0:includesKey: 'globals'])
							ifTrue: [kwargs @env0:at: 'globals']
							ifFalse: [nil]])].
	"Source TEXT, in any spelling CPython accepts -- see the matching call in
	_exec: for what ___sourceTextFor___:what: does with the byte forms, and
	for why a PyCode still fails."
	"See _exec: -- the level rides on the code object."
	optLevel := (source @env0:isKindOf: PyCode)
		ifTrue: [source @env0:___grailOptimizeLevel___]
		ifFalse: [-1].
	savedOpt := self ___grailOptimizeLevel___.
	source := self ___sourceTextFor___: source what: 'eval'.
	"LEADING WHITESPACE IS STRIPPED, which is eval()'s own rule and not the
	parser's: ``compile(' 1+1', '<s>', 'eval')'' raises IndentationError, and
	so does ``exec(' x = 1')''.  The documentation says the source ``will be
	parsed as if it were an expression, with leading whitespace stripped'',
	and it is what makes the TRIPLE-QUOTED idiom work -- a source written
	between triple quotes with a space either side of the expression, which
	is how CPython's own suite writes its literal tests.  Six of
	test_string_literals' failures were this one space, plus test_builtin's
	test_eval.

	Spaces and TABS only.  A leading newline is not stripped, so
	``eval('\n 1+1')'' still raises, and about line 2 -- which is right,
	because that IS an indented line."
	"A code object compiled in ``exec'' (or ``single'') mode holds STATEMENTS,
	and CPython's eval() runs them and answers None -- the single-expression
	rule applies to a STRING argument only.  Grail's compile() answers source
	text, so the two are told apart by the mode registry _compile: fills in.

	Delegated to _exec: rather than reimplemented: it already seeds the scope
	from globals/locals, runs the source as a module body, reflects the
	bindings back and answers None.  Sharing it also means the errors match --
	a decorator that raises inside exec'd source already propagates as the
	Python exception (test_errors wants the decorator's NameError / TypeError /
	AttributeError / NotImplementedError, not a SyntaxError about the source
	shape)."
	((self ___grailCompiledModeRegistry___ @env0:at: source otherwise: nil)
		@env0:== #'eval') @env0:ifFalse: [
			((self ___grailCompiledModeRegistry___ @env0:at: source otherwise: nil)
				@env0:notNil) ifTrue: [^ self _exec: positional kw: kwargs]].
	"UNDER THE FILENAME compile() was given, exactly as _exec:kw: does with the
	same registry -- and read HERE, beside the mode probe, for the same reason
	that one is here: both registries are keyed by the source OBJECT, and the
	whitespace strip below makes a copy that neither would find.

	exec() has honoured compile()'s second argument since the registry existed;
	eval() never did, so ``eval(compile(src, 'sums.py', 'eval'))'' reported its
	frames as '<grail>' where the same source through exec() reported 'sums.py'.
	A bare string, the common case, is '<string>' as in CPython (#3163); it
	kept the '<grail>' placeholder, which Grail reads as no file at all."
	filename := (self ___grailCompiledFilenameRegistry___ @env0:at: source
		otherwise: nil) @env0:ifNil: ['<string>'].
	"...and only NOW is the leading whitespace stripped.  The registry above
	is keyed by the source OBJECT, so stripping first handed it a copy, the
	probe missed, and a code object compiled in ``exec'' mode was run as a
	single expression instead of as statements -- which took
	test_decorators' test_errors, whose whole point is that the decorator's
	own exception propagates."
	source := source @env0:asString.
	[source @env0:isEmpty @env0:not
		and: [((source @env0:at: 1) @env0:= $ )
			or: [(source @env0:at: 1) @env0:= (Character @env0:tab)]]]
		@env0:whileTrue: [source := source @env0:copyFrom: 2 to: source @env0:size].
	globalsDict := self ___grailNamespaceArgOrNil___: ((positional @env0:size @env0:>= 2)
		ifTrue: [positional @env0:at: 2]
		ifFalse: [
			"By KEYWORD as well, as 3.13 allows -- see _exec:kw:, which ignored
			kwargs the same way and ran against a throwaway namespace."
			(kwargs @env0:notNil @env0:and: [kwargs @env0:includesKey: 'globals'])
				ifTrue: [kwargs @env0:at: 'globals']
				ifFalse: [nil]]).
	localsDict := self ___grailNamespaceArgOrNil___: ((positional @env0:size @env0:>= 3)
		ifTrue: [positional @env0:at: 3]
		ifFalse: [
			(kwargs @env0:notNil @env0:and: [kwargs @env0:includesKey: 'locals'])
				ifTrue: [kwargs @env0:at: 'locals']
				ifFalse: [nil]]).
	"NO GLOBALS MEANS THE CALLER'S NAMESPACE, which is what CPython documents:
	``If the globals dictionary is omitted it defaults to the globals of the
	calling frame.''  An EMPTY dictionary is a different thing entirely -- it
	says the expression may see nothing -- and that is what Grail substituted,
	so ``eval(expr, globals, locals)'' with those names holding None evaluated
	against nothing and raised NameError for every name the caller could see.
	test_decorators' dbcheck is that shape: its decorator compiles
	``args[1] is not None'' and evals it inside a wrapper whose ``args'' is a
	local.

	Its globals and its locals are two namespaces, as for exec()
	(___grailCallerExecNamespaces___, #3584).

	CallAst rewrites the BARE one-argument ``eval(expr)'' at compile time and
	hands both namespaces in, so that path never reaches this fallback.  The rewrite
	cannot help here: it is gated on the argument SHAPE, and ``eval(e, g, l)''
	says nothing at compile time about what g and l will hold."
	suppliedGlobals := globalsDict.
	globalsDict @env0:isNil ifTrue: [
		| callerNs |
		callerNs := self ___grailCallerExecNamespaces___.
		callerNs @env0:isNil
			ifTrue: [globalsDict := self ___grailCallerNamespace___]
			ifFalse: [
				globalsDict := callerNs @env0:at: 1.
				localsDict @env0:isNil ifTrue: [localsDict := callerNs @env0:at: 2]]].
	(localsDict @env0:isNil) ifTrue: [localsDict := globalsDict].
	"A LOCALS MAPPING GRAIL CANNOT COPY is not seeded -- it is read LIVE.
	CPython reads the locals argument through __getitem__ as the code runs, so
	``eval('a', g, m)'' calls ``m['a']''.  Grail copies the caller's mapping
	into the doit's scope, which is indistinguishable from a live read for a
	plain dict and wrong for every mapping that COMPUTES something: a class
	with a __getitem__ and no storage behind it, a dict subclass overriding
	it, one whose keys() is not its contents.  Those were read once, at
	seeding, through an enumeration they may not even implement.

	Leaving such a mapping UNSEEDED is what makes the live read happen: every
	name then misses the doit scope, and a miss is what reaches the resolver."
	self ___requireDictGlobals___: globalsDict.
	suppliedGlobals @env0:notNil ifTrue: [self ___insertBuiltinsInto___: suppliedGlobals].
	live := (self ___isPlainCopyableMapping___: localsDict)
		ifTrue: [nil]
		ifFalse: [self ___requireMappingLocals___: localsDict].
	"THE GLOBALS ARGUMENT GETS THE SAME TREATMENT.  A dict subclass is a legal
	globals mapping and may override __getitem__ -- seeding reads the storage
	behind it and never calls the override, so the mapping's own error never
	fires (test_exec_globals_error_on_get)."
	liveGlobals := (self ___isPlainCopyableMapping___: globalsDict)
		ifTrue: [nil]
		ifFalse: [globalsDict].
	"A dict exec() or eval() has run in is a view of a scope of its own, which
	this runs in too.  Any other dict of this session becomes one, so that
	globals() is that dict and a walrus binds in it at once.  A committed one is
	left as it is: evaluating an expression over stored data should not write
	the data."
	scope := ((liveGlobals @env0:isNil) @env0:and: [(localsDict @env0:== globalsDict)
			@env0:and: [self ___evalRunsInScopeOf___: globalsDict]])
		ifTrue: [self ___execScopeFor___: globalsDict]
		ifFalse: [SymbolDictionary @env0:new].
	"A lambda the expression makes reads its free names through the globals
	dict once eval() is over (NameError >> ___resolveDoitGlobal___:scope:), so
	``f = eval('lambda: w', g); g['w'] = 9; f()'' is 9 as in CPython.  No
	scope reuse here: an expression binds nothing a later eval could share."
	((liveGlobals @env0:isNil) @env0:and: [localsDict @env0:== globalsDict]) ifTrue: [
		[scope @env0:dynamicInstVarAt: #'___grailExecGlobals___' put: globalsDict]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	"With a live locals mapping, a lambda's free names still come from the
	globals (NameError class >> ___resolveDoitGlobalPastLocals___:scope:)."
	live @env0:notNil ifTrue: [
		scope @env0:dynamicInstVarAt: #'___grailGlobalsBesideLiveLocals___' put: globalsDict].
	seeded := (liveGlobals @env0:isNil
			@env0:and: [(self ___isViewOf___: scope mapping: globalsDict) @env0:not])
		ifTrue: [self ___seedDoitScope___: scope from: globalsDict]
		ifFalse: [KeyValueDictionary @env0:new].
	((localsDict @env0:== globalsDict) @env0:or: [live @env0:notNil]) @env0:ifFalse: [
		self ___seedDoitScope___: scope from: localsDict.
		"globals() MUST NOT SEE THE LOCALS.  The scope above is the lookup
		order -- locals laid over globals -- and it is the right thing for
		resolving a NAME.  It is the wrong thing for globals(), which is
		defined to answer the globals mapping alone:

		    eval(expr, globals=data)   sees data through globals()
		    eval(expr, locals=data)    does NOT

		globals() used to read the lookup scope itself, so seeding one
		dictionary from both made a name supplied as a LOCAL visible through
		globals().  Parking the globals under their OWN key -- not
		___pyGlobals___, which is the storage handle a ``global x'' both reads
		and writes through -- gives globals() the globals alone while the name
		lookup keeps the merged scope (___doitGlobalsViewFor___:).  Reached
		only when the two mappings differ, so the common case is untouched."
		scope @env0:at: #'___pyGlobalsView___'
			put: (self ___doitGlobalsViewFor___: globalsDict)].
	"WHAT ``locals()'' NEEDS when the locals are a separate mapping that was
	copied in: the scope holds the globals too, so ___doitLocalsView___:
	answers the mapping itself, brought up to date from this record (#2736).
	Cleared when the call ends."
	((localsDict @env0:== globalsDict) @env0:or: [live @env0:notNil]) @env0:ifFalse: [
		[scope @env0:dynamicInstVarAt: #'___grailDoitLocals___'
			put: { localsDict. seeded. nil. nil }]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	"INSTALL THE ``__builtins__'' OVERRIDE, if the globals mapping carries one.
	CPython takes a piece of code's builtins namespace from its globals, so
	``{'__builtins__': {}}'' is how source is run with no builtins at all.
	Saved and restored rather than cleared: one exec can call another, and the
	inner one must not strip the outer one's builtins when it finishes."
	savedScope := self ___grailDoitScope___.
	savedBuiltins := self ___grailBuiltinsOverride___.
	savedLive := self ___grailLiveLocals___.
	savedLiveGlobals := self ___grailLiveGlobals___.
	savedExecGlobals := self ___grailExecGlobals___.
	savedExecLocals := self ___grailExecLocals___.
	result := [ | value |
		self ___execScopeEntered___: scope.
		self ___grailDoitScope___: scope.
		self ___grailBuiltinsOverride___: (self ___builtinsOverrideIn___: globalsDict).
		self ___grailLiveLocals___: live.
		self ___grailLiveGlobals___: liveGlobals.
		self ___grailExecGlobals___: globalsDict.
		self ___grailExecLocals___: localsDict.
		self ___grailOptimizeLevel___: optLevel.
		"A module's ``__dict__'' is lent to the scope, as _exec: lends it, so
		that ``eval('globals()', m.__dict__) is m.__dict__'' (#2767)."
		((localsDict @env0:== globalsDict) @env0:and: [liveGlobals @env0:isNil]) ifTrue: [
			lentFrom := self ___lendModuleDict___: globalsDict to: scope].
		value := ModuleAst @env0:evaluateExpressionSource: source usingModuleScope: scope
			filename: filename.
		completed := true.
		value
	] @env0:ensure: [
		"Given back before the reflect-back below.  An eval that did not
		complete reflects here instead: a caller's except clause ran while the
		dict was lent, and what it wrote through the dict is in the scope."
		lentFrom @env0:ifNotNil: [:m |
			globalsDict @env0:_setSource: m.
			completed @env0:== true ifFalse: [
				[self ___reflectDoitScope___: scope seeded: seeded into: localsDict]
					@env0:on: AbstractException do: [:ex | ex @env0:return: nil]]].
		self ___execScopeLeft___: scope.
		self ___grailDoitScope___: savedScope.
		self ___grailBuiltinsOverride___: savedBuiltins.
		self ___grailLiveLocals___: savedLive.
		self ___grailLiveGlobals___: savedLiveGlobals.
		self ___grailExecGlobals___: savedExecGlobals.
		self ___grailExecLocals___: savedExecLocals.
		[scope @env0:dynamicInstVarAt: #'___grailDoitLocals___' put: nil]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		self ___grailOptimizeLevel___: savedOpt].
	self ___reflectDoitScope___: scope seeded: seeded into: localsDict.
	self ___takeDoitLocals___: localsDict into: savedScope.
	^ result

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _exec: positional kw: kwargs [
	"Python builtin exec(source_or_code, globals=None, locals=None).
	Grail implementation: parse ``source`` as a module body, evaluate it in a
	fresh module scope pre-populated with ``globals`` (then ``locals`` on top,
	so a locals entry shadows a globals one exactly as a name lookup would),
	then reflect the bindings the body produced back into the ``locals``
	mapping -- which is ``globals`` when locals was not supplied, since that
	is what CPython defaults it to.

	``locals'' used to be IGNORED outright, with every binding reflected into
	globals.  That is not an approximation of the 3-argument form, it is a
	silent no-op for it: ``l = {}; exec('def f(): ...', {}, l)'' left l EMPTY,
	so nothing exec'd into a separate namespace could be read back at all --
	defs, classes, assignments and imports alike (test_call's
	test_function_with_many_args, which reads l['f'], is one line of that).

	The load-bearing caller is jinja2's ``Template.from_code(env, code, ...)''
	which compiles the generated template-render source and exec's it into a
	fresh dict so the dict ends up populated with ``root'', ``blocks'',
	``name'', ``debug_info'' etc.  That is the 2-argument form and is
	unaffected: globals and locals are then the same object.

	Without exec, jinja2 template rendering can't progress past the from_code
	step regardless of how much of the compiler runs."

	| source globalsDict localsDict scope seeded globalNames savedPath savedScope savedBuiltins
	  live savedLive liveGlobals savedLiveGlobals savedExecGlobals savedExecLocals
	  optLevel savedOpt suppliedGlobals lineMap lentFrom completed |
	self ___requireArgs___: positional atLeast: 1
		message: 'exec() takes at least 1 positional argument (0 given)'.
	TypeError @env0:___refuseKeywordsIn___: kwargs otherThan: #('globals' 'locals' 'closure') for: 'exec'.
	source := positional @env0:at: 1.
	"exec() takes source TEXT, in any of the spellings CPython accepts: str,
	bytes, bytearray or a buffer.  ___sourceTextFor___:what: decodes the
	byte forms, strips a UTF-8 BOM and raises CPython's own errors for a
	non-UTF-8 source and for an embedded NUL.

	A PyCode -- what ``f.__code__'' answers -- is metadata (name, filename,
	line, arg counts), not executable code: Grail compiles Python to Smalltalk
	methods and keeps no bytecode to re-enter, so it still fails, as the
	catchable TypeError CPython raises for the case that actually reaches here
	(a code object carrying free variables -- test_scope
	testEvalExecFreeVars)."
	"THE OPTIMIZE LEVEL RIDES ON THE CODE OBJECT.  compile() chose it and
	codegen has to see it, and everything between is ordinary parse and emit
	with no argument to carry it -- so it is read here, off the object, and
	installed around the evaluation."
	optLevel := (source @env0:isKindOf: PyCode)
		ifTrue: [source @env0:___grailOptimizeLevel___]
		ifFalse: [-1].
	savedOpt := self ___grailOptimizeLevel___.
	"``closure='' RUNS A def's BODY WITH SUPPLIED CELLS.  Handled before the
	source normalisation, because it is the one exec() shape whose arg 1 is a
	def's code object rather than text -- ___sourceTextFor___ would refuse it."
	(kwargs @env0:notNil @env0:and: [kwargs @env0:includesKey: 'closure']) ifTrue: [
		^ self ___execWithClosure___: source
			globals: ((positional @env0:size @env0:>= 2)
				ifTrue: [positional @env0:at: 2] ifFalse: [nil])
			closure: (kwargs @env0:at: 'closure')].
	"A tree compile() UNPARSED carries the map from the unparse's lines back
	to the tree's own; the parse below applies it.  Read here, while source is
	still the code object."
	lineMap := (source @env0:isKindOf: PyCode)
		ifTrue: [[source @env0:dynamicInstVarAt: #'___grailLineMap___']
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]]
		ifFalse: [nil].
	source := self ___sourceTextFor___: source what: 'exec'.
	globalsDict := (positional @env0:size @env0:>= 2)
		ifTrue: [positional @env0:at: 2]
		ifFalse: [nil].
	"``globals'' and ``locals'' MAY BE PASSED BY KEYWORD (3.13 made them
	keyword-able), and kwargs was ignored outright -- so
	``exec(src, globals=g)'' ran against a throwaway namespace and left g
	empty, with nothing raised to say so (test_builtin test_exec_kwargs).
	Passing one both ways is CPython's TypeError, not a silent preference."
	(kwargs @env0:notNil @env0:and: [kwargs @env0:includesKey: 'globals']) ifTrue: [
		globalsDict @env0:isNil ifFalse: [
			^ TypeError ___signal___:
				'exec() got multiple values for argument ''globals'''].
		globalsDict := kwargs @env0:at: 'globals'].
	globalsDict := self ___grailNamespaceArgOrNil___: globalsDict.
	localsDict := (positional @env0:size @env0:>= 3)
		ifTrue: [positional @env0:at: 3]
		ifFalse: [nil].
	(kwargs @env0:notNil @env0:and: [kwargs @env0:includesKey: 'locals']) ifTrue: [
		localsDict @env0:isNil ifFalse: [
			^ TypeError ___signal___:
				'exec() got multiple values for argument ''locals'''].
		localsDict := kwargs @env0:at: 'locals'].
	localsDict := self ___grailNamespaceArgOrNil___: localsDict.
	"NO GLOBALS MEANS THE CALLER'S, as for eval() -- ``If only globals is
	provided ... If globals and locals are omitted, the code is executed in the
	current scope.''  Grail substituted an EMPTY dict, so a module-level
	``exec(src)'' could not read the module's own names and every binding it
	made vanished with the throwaway: test.picklecommon's
	``exec('class use_metaclass(object, metaclass=metaclass): ...')'' raised
	NameError for ``metaclass'' and took all of test_pickle with it.

	Unlike eval()'s fallback this must be the LIVE module view, not a merged
	copy: a module-level exec binds into the module, and the reflect-back below
	writes into whatever it is handed.  See ___grailCallerExecNamespaces___,
	which also supplies a function frame's locals for the shapes CallAst's bare
	rewrite does not reach."
	suppliedGlobals := globalsDict.
	globalsDict @env0:isNil ifTrue: [
		| callerNs |
		callerNs := self ___grailCallerExecNamespaces___.
		callerNs @env0:isNil
			ifTrue: [globalsDict := KeyValueDictionary @env0:new]
			ifFalse: [
				globalsDict := callerNs @env0:at: 1.
				localsDict @env0:isNil ifTrue: [localsDict := callerNs @env0:at: 2]]].
	"CPython: locals defaults to globals, so the 2-argument form keeps
	reflecting into globals exactly as before."
	(localsDict @env0:isNil) ifTrue: [localsDict := globalsDict].
	"A LOCALS MAPPING GRAIL CANNOT COPY is not seeded -- it is read LIVE.
	CPython reads the locals argument through __getitem__ as the code runs, so
	``eval('a', g, m)'' calls ``m['a']''.  Grail copies the caller's mapping
	into the doit's scope, which is indistinguishable from a live read for a
	plain dict and wrong for every mapping that COMPUTES something: a class
	with a __getitem__ and no storage behind it, a dict subclass overriding
	it, one whose keys() is not its contents.  Those were read once, at
	seeding, through an enumeration they may not even implement.

	Leaving such a mapping UNSEEDED is what makes the live read happen: every
	name then misses the doit scope, and a miss is what reaches the resolver.

	A CLASS BODY'S NAMESPACE IS SEEDED (#2367).  ClassBodyLocals -- what a
	class body's locals() answers, and what a bare exec() there runs against
	-- is a dict subclass, but only its WRITES are its own: they bind the class
	attribute.  It reads from its storage as a dict does, so a copy reads
	exactly what a live read would.  Read live, it was never seeded, so a
	``del a'' in the exec'd source found the doit's slot for ``a'' empty and
	raised NameError, where CPython deletes the class attribute.  Seeded, the
	delete empties a slot that held a value, and the reflect-back below takes
	the name out through __delitem__, which unbinds the attribute."
	self ___requireDictGlobals___: globalsDict.
	suppliedGlobals @env0:notNil ifTrue: [self ___insertBuiltinsInto___: suppliedGlobals].
	live := ((self ___isPlainCopyableMapping___: localsDict)
			@env0:or: [localsDict @env0:class @env0:== ClassBodyLocals])
		ifTrue: [nil]
		ifFalse: [self ___requireMappingLocals___: localsDict].
	"THE GLOBALS ARGUMENT GETS THE SAME TREATMENT.  A dict subclass is a legal
	globals mapping and may override __getitem__ -- seeding reads the storage
	behind it and never calls the override, so the mapping's own error never
	fires (test_exec_globals_error_on_get)."
	liveGlobals := (self ___isPlainCopyableMapping___: globalsDict)
		ifTrue: [nil]
		ifFalse: [globalsDict].
	"ONE SCOPE PER GLOBALS DICT, reused by every exec() into it.  A function an
	exec defines reads the scope it was compiled against, for as long as it
	lives -- so with a fresh scope per call, ``m235 = LazyList(m235())'' in one
	exec rebound a COPY the generator defined by the previous exec never saw,
	and it went on calling the function (test_generators' doctests; every
	doctest example is its own exec).  Reused, each exec binds into the scope
	the earlier code reads.  Only for a plain dict that is both namespaces:
	the three-argument and live-mapping forms keep a fresh scope each call."
	scope := ((liveGlobals @env0:isNil) @env0:and: [localsDict @env0:== globalsDict])
		ifTrue: [self ___execScopeFor___: globalsDict]
		ifFalse: [self ___freshExecScopeOver___: globalsDict].
	"A dict that is a view of its scope has nothing to be copied in, however
	large it is (PyExecGlobals)."
	seeded := (liveGlobals @env0:isNil
			@env0:and: [(self ___isViewOf___: scope mapping: globalsDict) @env0:not])
		ifTrue: [self ___seedDoitScope___: scope from: globalsDict]
		ifFalse: [KeyValueDictionary @env0:new].
	"THE SEEDED SCOPE MATCHES THE DICT, and is recorded as doing so, as the
	reflect-back's result is at the end.  A ``__globals__'' read while the
	source runs then writes into the dict only what the source has bound since
	(___doitGlobalsCurrent___:).  Without this record it compared with the
	previous exec's, so rebinding a name to the value that exec left -- after
	the caller had changed it in between -- looked like no change at all.
	Only the dict's reused scope is recorded; a fresh one is left alone."
	self ___noteExecScopeReflected___: scope for: globalsDict.
	"Locals on top: a name bound in both resolves to the locals value."
	((localsDict @env0:== globalsDict) @env0:or: [live @env0:notNil]) @env0:ifFalse: [
		"What the locals seed is recorded with what the globals seeded, on top
		of it as in the scope, so the reflect-back can tell a locals entry the
		source deleted from one it never bound: a ``del a'' empties a's slot,
		and a slot that was never seeded and is empty is no binding at all.
		Unrecorded, ``exec('del a', g, {'a': 1})'' left 'a' in the locals
		(#2367)."
		(self ___seedDoitScope___: scope from: localsDict)
			@env0:keysAndValuesDo: [:key :value | seeded @env0:at: key put: value].
		"...but globals() must NOT see them.  The merged scope is the lookup
		ORDER; globals() is defined to answer the globals mapping ALONE.

		A SEPARATE KEY, not ___pyGlobals___.  That one is the storage handle
		for a global-declared slot -- codegen both READS and WRITES a
		``global x'' through it -- so pointing it at the globals splits a
		name's write from its read and the name stops existing
		(GlobalDeclarationScopeTestCase's three-argument exec).  The view is
		read by globals() and for the globals' ``__name__''
		(___doitGlobalsModuleName___:); ___doitGlobalsView___: falls back to
		the scope when it is absent, which is every other doit.

		What is parked is the globals mapping itself, not a copy of it
		(___doitGlobalsViewFor___:, #3007).

		Same reasoning as _eval:'s, and reached only when the mappings
		differ."
		scope @env0:at: #'___pyGlobalsView___'
			put: (self ___doitGlobalsViewFor___: globalsDict)].
	"Run the source as a module body in the seeded scope.  Tag the
	debug capture as #exec so the .tpz / .ir files under $TMP/codegen/
	carry the ___exec_N___ prefix.  globalNamesInto: collects the names the
	source declares ``global'', which is the one thing that overrides the
	locals routing below -- see ___reflectDoitScope___:."
	globalNames := IdentitySet @env0:new.
	"WHAT ``locals()'' NEEDS when the locals are a separate mapping that was
	copied in: the scope holds the globals too, so ___doitLocalsView___:
	answers the mapping itself, brought up to date from this record (#2736).
	Cleared when the call ends."
	((localsDict @env0:== globalsDict) @env0:or: [live @env0:notNil]) @env0:ifFalse: [
		[scope @env0:dynamicInstVarAt: #'___grailDoitLocals___'
			put: { localsDict. seeded. globalNames. globalsDict }]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	"UNDER THE FILENAME compile() was given, if it was given one.  CallAst
	sourcePath is what every PyCode emitter reads for co_filename, and it is nil
	on this path -- exec'd code has no file -- so the frames came out named
	'<grail>'.  Restored afterwards rather than cleared, since exec() can be
	called from inside a module compilation.

	A STRING compile() never saw is '<string>', CPython's name for it (#3163).
	It used to leave sourcePath alone, so the code was named '<grail>', the
	marker Grail's frame walk reads as no file at all, or, for an exec run
	inside a module compilation, whatever path that compilation had set."
	"INSTALL THE ``__builtins__'' OVERRIDE, if the globals mapping carries one.
	CPython takes a piece of code's builtins namespace from its globals, so
	``{'__builtins__': {}}'' is how source is run with no builtins at all.
	Saved and restored rather than cleared: one exec can call another, and the
	inner one must not strip the outer one's builtins when it finishes."
	savedPath := CallAst @env0:sourcePath.
	savedScope := self ___grailDoitScope___.
	savedBuiltins := self ___grailBuiltinsOverride___.
	savedLive := self ___grailLiveLocals___.
	savedLiveGlobals := self ___grailLiveGlobals___.
	savedExecGlobals := self ___grailExecGlobals___.
	savedExecLocals := self ___grailExecLocals___.
	[
		self ___execScopeEntered___: scope.
		self ___grailBuiltinsOverride___: (self ___builtinsOverrideIn___: globalsDict).
		self ___grailLiveLocals___: live.
		self ___grailLiveGlobals___: liveGlobals.
		self ___grailExecGlobals___: globalsDict.
		self ___grailExecLocals___: localsDict.
		self ___grailOptimizeLevel___: optLevel.
		CallAst @env0:sourcePath:
			((self ___grailCompiledFilenameRegistry___ @env0:at: source otherwise: nil)
				@env0:ifNil: ['<string>']).
		self ___grailDoitScope___: scope.
		lineMap @env0:ifNotNil: [:m |
			SessionTemps @env0:current @env0:at: #'GrailPendingLineMap' put: m].
		"A MODULE'S ``__dict__'' IS LENT TO THE SCOPE while the source runs, so
		that globals() there is that very dict (#2767,
		___lendModuleDict___:to:).  Only when it is both namespaces: with a
		separate locals mapping, globals() answers a globals-only copy."
		((localsDict @env0:== globalsDict) @env0:and: [liveGlobals @env0:isNil]) ifTrue: [
			lentFrom := self ___lendModuleDict___: globalsDict to: scope].
		"A code object compiled in ``single'' mode shows the value of each
		expression statement through sys.displayhook, as the REPL does and
		doctest relies on; everything else runs as plain exec."
		"AN EXCEPTION LEAVING THE BODY still delivers what the body bound before
		it: CPython's exec writes into the dict as it goes, so after ``exec('x
		= 1\nraise ValueError', g)'' the caller's except clause sees g['x'].
		Grail reflects the scope into the dict when the exec returns, which a
		raise never does (#1695).  So the reflect runs here, in the handler --
		BEFORE the stack unwinds, because a Smalltalk handler runs on top of the
		signal, and the caller's except body would otherwise already be running
		when an ensure: block got its turn.  The exception is passed on
		untouched.  A resumable signal that comes back simply reflects again
		at the end; the yellow-zone warning gets no extra work.
		A LENT module dict stays lent here, because a resumed signal carries
		on with the body, so the reflect goes to the module through a view of
		its own."
		[ModuleAst @env0:evaluateSource: source usingModuleScope: scope
			as: (((self ___grailCompiledModeRegistry___ @env0:at: source otherwise: nil)
					@env0:= #'single') ifTrue: [#single] ifFalse: [#exec])
			globalNamesInto: globalNames]
			@env0:on: AbstractException do: [:ex |
				(ex @env0:isKindOf: AlmostOutOfStackError) ifFalse: [ | target |
					target := lentFrom @env0:isNil
						ifTrue: [localsDict]
						ifFalse: [(PyModuleDict @env0:new) @env0:_setSource: lentFrom].
					self ___reflectDoitScope___: scope seeded: seeded into: target
						globalNames: globalNames globals: (lentFrom @env0:isNil ifTrue: [globalsDict] ifFalse: [target]).
					self ___noteExecScopeReflected___: scope for: globalsDict].
				ex @env0:pass].
		completed := true
	] @env0:ensure: [
		"Given back first.  An exec that did not complete reflects once more
		afterwards: the caller's except clause ran while the dict was still
		lent, so what it wrote through the dict is in the scope."
		lentFrom @env0:ifNotNil: [:m |
			globalsDict @env0:_setSource: m.
			completed @env0:== true ifFalse: [
				[self ___reflectDoitScope___: scope seeded: seeded into: localsDict
					globalNames: globalNames globals: globalsDict.
				 self ___noteExecScopeReflected___: scope for: globalsDict]
					@env0:on: AbstractException do: [:ex | ex @env0:return: nil]]].
		self ___execScopeLeft___: scope.
		SessionTemps @env0:current @env0:removeKey: #'GrailPendingLineMap' ifAbsent: [].
		CallAst @env0:sourcePath: savedPath.
		self ___grailDoitScope___: savedScope.
		self ___grailBuiltinsOverride___: savedBuiltins.
		self ___grailLiveLocals___: savedLive.
		self ___grailLiveGlobals___: savedLiveGlobals.
		self ___grailExecGlobals___: savedExecGlobals.
		self ___grailExecLocals___: savedExecLocals.
		[scope @env0:dynamicInstVarAt: #'___grailDoitLocals___' put: nil]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		self ___grailOptimizeLevel___: savedOpt].
	self ___reflectDoitScope___: scope seeded: seeded into: localsDict
		globalNames: globalNames globals: globalsDict.
	self ___noteExecScopeReflected___: scope for: globalsDict.
	self ___takeDoitLocals___: localsDict into: savedScope.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _exit: positional kw: kwargs [
	"Python builtin exit() — varargs fast path. Alias for quit(); in
	CPython both are added by site.py as instances of `_sitebuiltins.Quitter`
	and are interchangeable. Ignores any positional/keyword args."

	^ ExitClientError @env0:signal: 'exit()' status: 0

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _filter: positional kw: kwargs [
	"Varargs form of filter() for BoundMethod indirect calls -- reached
	whenever the call's arg count isn't exactly 2 (including 0 or 1,
	which filter:_:'s fixed arity can't match at all).  Unconditionally
	indexing positional at 1/2 without a size check crashed with a raw
	VM-level OffsetError for filter() / filter(f) rather than a Python
	TypeError (test_itertools.TestBasicOps.test_filter's
	``self.assertRaises(TypeError, filter)'')."

	^ filter_iterator ___construct___: positional kw: kwargs

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _getattr: positional kw: kwargs [
	"Python builtin getattr(obj, name, default=MISSING) — varargs
	entry covering the 3-arg form (default), invoked when a Smalltalk
	call site sees ``getattr(obj, name, default)`` from Python.
	Returns ``default`` instead of raising AttributeError on miss.

	THE NAME IS CHECKED BEFORE THE DEFAULT IS REACHED.  A default does not
	excuse a non-string name in CPython -- ``getattr(sys, 1, 'spam')'' is
	the same TypeError as ``getattr(sys, 1)'' -- but here the check lived
	only on the 2-arg method, so passing a default made the wrong-typed
	name SILENT: getattr answered 'spam'.  That is the worse half of the
	pair, because the caller gets a plausible value back instead of a
	complaint (test_builtin test_getattr asserts both spellings)."

	| anObject aName |
	"NOT EVEN ``default'': it is positional-only in CPython, and
	``getattr(obj, 'x', default=0)'' answered the attribute or raised as if no
	default had been given."
	TypeError @env0:___refuseKeywordsIn___: kwargs for: 'getattr'.
	self ___requireArgs___: positional atLeast: 2
		message: 'getattr expected at least 2 arguments, got '
			@env0:, positional @env0:size @env0:printString.
	anObject := positional @env0:at: 1.
	aName := positional @env0:at: 2.
	self ___requireAttrName___: aName.
	(positional @env0:size) @env0:>= 3 ifTrue: [
		| default |
		default := positional @env0:at: 3.
		^ [(self ___probingAttr___: anObject named: aName)]
			@env0:on: AttributeError do: [:ex | ex @env0:return: default]
	].
	^ (self ___attrLoad___: anObject named: aName)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _help: positional kw: kwargs [
	positional @env0:isEmpty ifTrue: [^ self help].
	^ self help: (positional @env0:at: 1)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _input: positional kw: kwargs [
	"Python builtin input([prompt]) — varargs fast path.

	The line comes from the FIRST of these that is present:

	1. sys.stdin, when something has been assigned over it — read through
	   ___pyAttrLoad___ for the same dynamic-store reason as
	   ___printTarget___.  The prompt is written to sys.stdout (or the
	   Transcript when that is None), and the line is read with readline():
	   an empty answer is end-of-file and raises EOFError.  This is
	   CPython's contract, and what makes ``sys.stdin = io.StringIO(...)''
	   drive input() in a test.

	2. The session's stdin provider (``builtins class >> stdinProvider:'')
	   — an object, typically a GCI client forwarder, answering
	   ``nextLinePrompt:'' with the line, or nil for end-of-file.  The
	   PROMPT IS PASSED TO THE PROVIDER rather than printed: over an RPC
	   session the Transcript is typically captured per evaluation and
	   delivered only when the evaluation finishes, so a prompt written
	   there would arrive AFTER the read it announces.  The provider shows
	   it wherever the user actually is.

	3. The gem's own terminal, GsFile stdin — the linked-topaz case.  The
	   prompt goes where print() goes, and nil (end of input) raises
	   EOFError.

	The previous version sent ``System stdout''/``System stdin'', neither
	of which exists: every call was a MessageNotUnderstood, measured on
	3.7.5."

	| promptText stdinObj provider line |
	"NO KEYWORD, not even ``prompt'': CPython's is positional-only, and
	``input(prompt='> ')'' went ahead and READ A LINE without the prompt."
	TypeError @env0:___refuseKeywordsIn___: kwargs for: 'input'.
	"AT MOST ONE positional.  A second was ignored, so ``input('a', 'b')''
	went ahead and READ A LINE where CPython refuses the call -- the kind
	of leniency that turns a typo into a hang."
	(positional @env0:size @env0:> 1) ifTrue: [
		^ TypeError ___signal___: ('input expected at most 1 argument, got '
			@env0:, positional @env0:size @env0:printString)].
	promptText := ''.
	(positional @env0:size @env0:>= 1) ifTrue: [
		| obj |
		obj := positional @env0:at: 1.
		"str(obj), with __repr__ as the fallback -- print's own two-step."
		[promptText := obj __str__]
			@env0:on: MessageNotUnderstood do: [:ex | promptText := obj __repr__].
		promptText := promptText @env0:___strResult___.
		promptText := promptText @env0:asString].

	"REFUSE BEFORE READING when a stream input() needs has been deleted."
	self ___requireSysStream___: 'stdout' forPrompt: (positional @env0:size @env0:>= 1).
	self ___requireSysStream___: 'stdin' forPrompt: true.
	stdinObj := self ___sysStdin___.
	stdinObj @env0:notNil ifTrue: [
		((stdinObj ___respondsTo___: #'readline')
			or: [stdinObj ___respondsTo___: #'_readline:kw:']) ifFalse: [
				^ AttributeError ___signal___: '''' @env0:,
					(bytes ___pyTypeNameOf___: stdinObj) @env0:,
					''' object has no attribute ''readline'''].
		self ___writePrompt___: promptText.
		line := stdinObj @env1:readline.
		(line @env0:size @env0:= 0) ifTrue: [line := nil].
		^ self ___inputLine___: line].

	provider := builtins @env0:stdinProvider.
	"Identity test, deliberately: ClientForwarder is a ROOT class (no
	superclass), so even isNil/notNil would go through doesNotUnderstand:
	and forward to the client before the real protocol begins.  == compiles
	to a special bytecode and sends nothing."
	(provider @env0:== nil) ifFalse: [
		| answer |
		answer := provider @env0:nextLinePrompt: promptText.
		"The Symbol #interrupt is the provider's third answer, beside a line
		and nil: the user cancelled the read (Ctrl+C at the prompt), and
		CPython's contract is KeyboardInterrupt raised AT the input() call --
		catchable by the user's own try/except, and running their finally
		blocks.  A Symbol can never be a real line (lines are Strings), so
		the control value cannot collide with input.  Raising it HERE is the
		only place with the right semantics: continuing the forwarder send
		with a GCI error restarts the signalling frame, which does not search
		for handlers -- measured; the error escapes every gem-side handler."
		answer @env0:== #'interrupt' ifTrue: [
			^ KeyboardInterrupt ___signal___: ''].
		^ self ___inputLine___: answer].

	self ___writePrompt___: promptText.
	^ self ___inputLine___:
		(self ___decodeTerminalLine___: (GsFile @env0:stdin @env0:nextLine))

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _map: positional kw: kwargs [
	"Python builtin map(func, *iterables, strict=False) — varargs fast path
	for 2+ positional args (func plus one or more iterables); a bare
	``map(f, xs)'' with no keyword goes through the fixed-arity map:_:
	instead.  3.14 gave map() zip()'s ``strict'' keyword; before that it
	took none, and this method still rejects every OTHER keyword."

	^ map_iterator ___construct___: positional kw: kwargs

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _max: positional kw: kwargs [
	"Python ``max(iterable, *, key=None, default=...)'' varargs form."

	^ self ___minOrMax___: positional kw: kwargs lessThan: false

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _min: positional kw: kwargs [
	"Python ``min(iterable, *, key=None, default=...)'' varargs form.
	Single positional → reduce iterable; multiple positionals →
	pick smallest by ``key'' (if given) or natural comparison.
	``default'' only consulted when iterable is empty."

	^ self ___minOrMax___: positional kw: kwargs lessThan: true

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _open: positional kw: kwargs [
	"Python builtin open(file, mode='r', buffering=-1, encoding=None,
	errors=None, newline=None, closefd=True, opener=None) — varargs fast
	path for kwarg call shapes like open(p, encoding='utf-8').
	buffering chooses the class of a binary file and line buffering for text,
	errors and newline the text implementation (see FileIO class >>
	___open___:mode:buffering:encoding:errors:newline:closefd:opener:),
	closefd matters for a descriptor, and an opener makes the descriptor in
	place of the open itself."

	| nargs file mode encoding arg |
	TypeError @env0:___refuseKeywordsIn___: kwargs
		otherThan: #('file' 'mode' 'buffering' 'encoding' 'errors' 'newline' 'closefd' 'opener')
		for: 'open'.
	nargs := positional @env0:size.
	file := (nargs @env0:>= 1)
		ifTrue: [positional @env0:at: 1]
		ifFalse: [
			(kwargs == nil) ifTrue: [
				TypeError ___signal___: 'open() missing required argument: ''file'''].
			kwargs @env0:at: 'file' ifAbsent: [
				TypeError ___signal___: 'open() missing required argument: ''file''']].
	mode := (nargs @env0:>= 2)
		ifTrue: [positional @env0:at: 2]
		ifFalse: [
			(kwargs == nil)
				ifTrue: [nil]
				ifFalse: [kwargs @env0:at: 'mode' ifAbsent: [nil]]].
	arg := [:index :key :default |
		(nargs @env0:>= index)
			ifTrue: [positional @env0:at: index]
			ifFalse: [
				(kwargs == nil)
					ifTrue: [default]
					ifFalse: [kwargs @env0:at: key ifAbsent: [default]]]].
	encoding := arg value: 4 value: 'encoding' value: nil.
	^ FileIO ___open___: file mode: mode
		buffering: (arg value: 3 value: 'buffering' value: nil)
		encoding: encoding
		errors: (arg value: 5 value: 'errors' value: nil)
		newline: (arg value: 6 value: 'newline' value: nil)
		closefd: (arg value: 7 value: 'closefd' value: true)
		opener: (arg value: 8 value: 'opener' value: nil)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _pow: positional kw: kwargs [
	"Python builtin pow(x, y[, z]) — varargs fast path. 2-arg case
	computes x**y; 3-arg case computes (x**y) % z. The 2-arg form also
	has a fixed-arity fast path at `pow:_:` (used for direct call sites
	with two arguments); this method is the fallback for 3-arg and
	BoundMethod indirect calls."

	| nargs x y z args |
	"BASE, EXP AND MOD ARE ALL NAMEABLE.  CPython gave pow()'s parameters
	names in 3.8 precisely so it composes with functools.partial, and
	test_pow exercises that -- ``partial(pow, base=2)(exp=5)'' and
	``partial(pow, mod=10)(exp=6, base=2)''.  Grail read none of them, so
	every keyword spelling reported ``pow expected 2 or 3 arguments''.

	Merged into the POSITIONAL list rather than handled separately, so the
	arity checks below see one uniform shape and a call that mixes the two
	(``mod10(2, 6)'') works without a second set of rules.  A keyword that
	duplicates a positional is left to the arity check, which then reports
	too many arguments -- CPython says ``got multiple values'', a wording
	difference in an error either way."
	"``args'' rather than ``positional'': GemStone does not allow assignment to
	a method ARGUMENT, which is the same constraint float>>__round__: records
	for its own coerced ndigits."
	args := positional.
	TypeError @env0:___refuseKeywordsIn___: kwargs otherThan: #('base' 'exp' 'mod') for: 'pow'.
	(kwargs @env0:notNil @env0:and: [kwargs @env0:isEmpty @env0:not]) ifTrue: [
		| slots names filled |
		"THREE SLOTS, filled by POSITION first and then by NAME -- which is
		what lets the two spellings mix in one call, as partial() makes them:
		``partial(pow, mod=10)(2, 6)'' supplies slots 1 and 2 positionally and
		slot 3 by name."
		names := #('base' 'exp' 'mod').
		slots := Array @env0:new: 3.
		1 @env0:to: (positional @env0:size @env0:min: 3) do: [:i |
			slots @env0:at: i put: (positional @env0:at: i)].
		1 @env0:to: 3 do: [:i |
			((slots @env0:at: i) @env0:isNil
				@env0:and: [kwargs @env0:includesKey: (names @env0:at: i)]) ifTrue: [
					slots @env0:at: i put: (kwargs @env0:at: (names @env0:at: i))]].
		"Count the run of filled slots FROM THE LEFT.  A gap means an argument
		was skipped (``pow(mod=3)''), which is not a 1-argument call -- leaving
		it short lets the arity check below report it instead of computing
		something from a hole."
		filled := 0.
		[filled @env0:< 3 @env0:and: [(slots @env0:at: filled @env0:+ 1) @env0:notNil]]
			@env0:whileTrue: [filled := filled @env0:+ 1].
		args := slots @env0:copyFrom: 1 to: filled].
	nargs := args @env0:size.
	(nargs == 2) ifTrue: [
		x := args @env0:at: 1.
		y := args @env0:at: 2.
		^ x ___binOpPow___: y
	].
	(nargs == 3) ifTrue: [
		| tn ni r unwrap modulus |
		x := args @env0:at: 1.
		y := args @env0:at: 2.
		z := args @env0:at: 3.
		"A None modulus is the 2-argument form, for a class's __pow__
		(Objects/typeobject.c:10134-10135) as for int's (Objects/longobject.c:4906)."
		z == None ifTrue: [^ x ___binOpPow___: y].
		"A bool or an int subclass's instance is an int: ``pow(2, True, 5)'' is
		2 and ``pow(2, IntEnum.X, 5)'' uses X's value.  Both reached the
		TypeError below, because the fast path takes Integers only.  An operand
		whose class defines its own 3-argument __pow__/__rpow__ (the varargs
		form the dispatch below probes) stays wrapped, so that override runs."
		unwrap := [:v |
			((v @env0:isKindOf: Integer) @env0:not
				@env0:and: [(self ___isPyIntOperand___: v)
				@env0:and: [(v @env0:class @env0:whichClassIncludesSelector: #'___pow__:kw:'
						environmentId: 1) @env0:isNil
				@env0:and: [(v @env0:class @env0:whichClassIncludesSelector: #'___rpow__:kw:'
						environmentId: 1) @env0:isNil]]])
				ifTrue: [v __index__] ifFalse: [v]].
		x := unwrap @env0:value: x.
		y := unwrap @env0:value: y.
		z := unwrap @env0:value: z.
		"The MODULUS of int's own pow may be an int subclass's instance whatever
		that class overrides (Objects/longobject.c:4903-4904): no __pow__ of the
		modulus's is asked, so ``pow(2, 3, I(5))'' is 3 for ``class I(int)''
		with a __pow__ of its own."
		modulus := ((z @env0:isKindOf: Integer) @env0:not
			@env0:and: [self ___isPyIntOperand___: z])
				ifTrue: [z __index__] ifFalse: [z].
		"3-arg pow is modular exponentiation, defined only for integers.  Any
		non-int operand raises CPython's TypeError naming all three types
		(test_fractions test_three_argument_pow), rather than silently doing
		(x**y) % z."
		((x @env0:isKindOf: Integer) and: [(y @env0:isKindOf: Integer)
			and: [modulus @env0:isKindOf: Integer]]) ifTrue: [
			(modulus @env0:= 0) ifTrue: [
				ValueError ___signal___: 'pow() 3rd argument cannot be 0'].
			"Negative exponent: CPython (3.8+) defines pow(x, -k, z) as the
			modular inverse of x**k modulo z — an integer — rather than the
			float x**-k.  Raises ValueError when x is not invertible mod z."
			(y @env0:< 0) ifTrue: [
				| inv |
				inv := self ___modInverse___: x mod: modulus.
				^ self ___modPow___: inv exp: (y @env0:negated) mod: modulus].
			"Positive exponent: modular exponentiation (square-and-multiply)
			so a huge exponent never materializes x**y -- test_pow
			test_big_exp does pow(a, b, prime) with b up to 2**50000."
			^ self ___modPow___: x exp: y mod: modulus].
		"A COMPLEX operand is a ValueError, not the TypeError below: CPython
		reaches complex's power slot, which rejects a modulus outright --
		``pow(1+1j, 1+1j, 1+1j)'' is ValueError('complex modulo') (test_pow).
		WHICH of the two you get follows CPython's slot order, so the first
		complex-or-float operand IN ORDER decides: float's slot runs first in
		``pow(1.0, 1+1j, 2)'' and raises the TypeError, while int's declines in
		``pow(2, 1+1j, 3)'' and complex's raises."
		(({x. y. z} @env0:detect: [:v |
			(v @env0:isKindOf: complex) or: [v @env0:isKindOf: Float]]
			ifNone: [nil]) @env0:isKindOf: complex) ifTrue: [
				ValueError ___signal___: 'complex modulo'].
		"3-ARG POW IS A DUNDER DISPATCH, not an int-only operation.  CPython
		asks type(x).__pow__(x, y, z) and then type(y).__rpow__(y, x, z), and
		decimal depends on it: pow(Decimal(10), 2, 7) and pow(10, Decimal(2), 7)
		are both 2 (test_decimal's test_implicit_context).  Grail reached the
		TypeError below for either, because the int fast path above is the only
		3-arg route there was.

		ONLY the varargs spelling is probed.  A Python dunder with a defaulted
		third parameter (``def __pow__(self, other, modulo=None, context=None)''
		in _pydecimal) compiles varargs-only, to ``___pow__:kw:'' -- the same
		form ___grailBinOpDNU___ probes for fractions' ``__pow__(a, b,
		modulo=None)''.  The FIXED ``__pow__:_:'' spelling is deliberately NOT
		probed: Int and Float have one, but it computes ``(self raisedTo: other)
		\\ mod'' unconditionally instead of declining a non-int modulus the way
		CPython's slot does, so probing it would answer pow(10, 2, Decimal(7))
		instead of raising -- and that TypeError is pinned by the same test
		(``there is no special method to dispatch on the third arg'').

		The MODULUS is never dispatched on, which is exactly why that case
		still falls through to the TypeError."
		ni := Python @env0:at: #NotImplemented otherwise: nil.
		r := self ___pow3Dunder___: x args: { y. z } base: '__pow__'.
		(r @env0:~~ ni) ifTrue: [^ r].
		r := self ___pow3Dunder___: y args: { x. z } base: '__rpow__'.
		(r @env0:~~ ni) ifTrue: [^ r].
		"TWO MESSAGES, and which one CPython uses depends on the offending
		type.  A FLOAT operand is refused by pow()'s own check -- ``pow() 3rd
		argument not allowed unless all arguments are integers'' -- while
		anything else falls through to the operator protocol and gets the
		generic ``unsupported operand type(s)''.  Grail gave the generic one
		to both, which is right for a Fraction (test_fractions
		test_three_argument_pow asserts exactly that wording) and wrong for
		the far more common float."
		((x @env0:isKindOf: Float) @env0:or: [(y @env0:isKindOf: Float)
			@env0:or: [z @env0:isKindOf: Float]]) ifTrue: [
			^ TypeError ___signal___:
				'pow() 3rd argument not allowed unless all arguments are integers'].
		"Through ___pyTypeNameForError___ rather than a local Integer table:
		that table mapped the integer classes to ``int'' and left every other
		Smalltalk name to leak, so a float read 'SmallDouble' -- which is also
		why the float case above was hard to recognise as a wrong message
		rather than a wrong type name."
		tn := [:v | (v ___pyTypeNameForError___) @env0:asString].
		TypeError ___signal___: ('unsupported operand type(s) for ** or pow(): '''
			@env0:, (tn @env0:value: x) @env0:, ''', ''' @env0:, (tn @env0:value: y)
			@env0:, ''', ''' @env0:, (tn @env0:value: z) @env0:, '''')
	].
	"CPython names the MISSING PARAMETER rather than the arity, which is the
	more useful report once the parameters have names a caller can use -- and
	the reason it matters here is partial(): ``partial(pow, mod=10)()'' is a
	call that supplies an argument and is still short two, and ``expected 2 or
	3 arguments'' does not say which."
	args @env0:size @env0:= 0 ifTrue: [
		^ TypeError ___signal___: 'pow() missing required argument ''base'' (pos 1)'].
	args @env0:size @env0:= 1 ifTrue: [
		^ TypeError ___signal___: 'pow() missing required argument ''exp'' (pos 2)'].
	TypeError ___signal___: 'pow expected 2 or 3 arguments'

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _print: positional kw: kwargs [
	"Python builtin print(*objects, sep=' ', end='\n', file=sys.stdout,
	flush=False).

	Every keyword used to be IGNORED, and the separator was wrong with them:
	a space was written AFTER each object rather than BETWEEN them, so
	``print('a', 'b')'' produced ``a b '' with a trailing space, and there was
	no way to suppress the newline.

	WHERE IT WRITES is the part with reach.  The target is the ``file''
	argument, or ``sys.stdout'' when there is none -- looked up at CALL TIME,
	which is what makes redirection work:

	    sys.stdout = io.StringIO()      -- test.support.captured_stdout()
	    print('123')                    -- lands in the StringIO

	Grail leaves sys.stdout as None, meaning the console, so an ordinary print
	still goes to the Transcript exactly as before.  Anything else is written
	through its ``write'' method, which is all a file-like object has to
	provide -- io.StringIO, a real file, or a user class."

	| sep end target pieces flush |
	TypeError @env0:___refuseKeywordsIn___: kwargs otherThan: #('sep' 'end' 'file' 'flush') for: 'print'.
	sep := self ___printKwarg___: kwargs named: 'sep' default: ' '.
	end := self ___printKwarg___: kwargs named: 'end'
		default: (String @env0:with: Character @env0:lf).
	target := self ___printTarget___: kwargs.
	pieces := OrderedCollection @env0:new.
	1 @env0:to: positional @env0:size do: [:i |
		| obj strRep |
		obj := positional @env0:at: i.
		"``str(obj)'', with __repr__ as the fallback for an object whose class
		defines neither -- the same two-step the original did."
		[strRep := obj __str__]
			@env0:on: MessageNotUnderstood do: [:ex | strRep := obj __repr__].
		pieces @env0:add: strRep @env0:___strResult___.
		"BETWEEN, not after: no separator follows the last object."
		i @env0:< positional @env0:size ifTrue: [pieces @env0:add: sep]].
	pieces @env0:add: end.
	(pieces @env0:anySatisfy: [:p | p @env0:isKindOf: PyStrSurrogate])
		ifTrue: [
			"A piece holds a lone surrogate, which no GemStone string can
			(#2976).  Each piece then goes by its own write, as CPython's print
			writes them, so the target's error handler decides each: stderr's
			escapes it, and strict stdout's raises UnicodeEncodeError for that
			piece once the ones before it are written."
			pieces @env0:do: [:p | self ___printWrite___: p to: target]]
		ifFalse: [self ___printWrite___: (self ___printText___: pieces) to: target].
	flush := kwargs @env0:isNil
		ifTrue: [nil]
		ifFalse: [kwargs @env0:at: 'flush' otherwise: nil].
	(flush @env0:notNil and: [flush ___isTruthy___]) ifTrue: [
		"NOT guarded.  CPython passes an exception from flush() straight
		through -- test_print_flush asserts a RuntimeError raised by a
		file-like object's flush reaches the caller -- so swallowing it here
		would turn a reported failure into a silent one."
		target @env0:isNil
			ifFalse: [target @env1:flush]
			ifTrue: [self ___consoleFlush___: 1]].
	^ None

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _quit: positional kw: kwargs [
	"Python builtin quit() — varargs fast path. Exits the interpreter
	cleanly. Ignores any positional/keyword args."

	^ ExitClientError @env0:signal: 'quit()' status: 0

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _reversed: positional kw: kwargs [
	"reversed() with any other arity, or with keywords: the type's own refusal
	(reversed_iterator class >> ___construct___:kw:)."

	^ reversed_iterator ___construct___: positional kw: kwargs

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _round: positional kw: kwargs [
	"Python builtin round(number[, ndigits]) — varargs fast path.
	The 1-arg case has a fixed-arity fast path (`round:`); this method
	handles 2-arg calls and the kwarg form `round(x, ndigits=n)`."

	| number ndigits multiplier |
	"BOTH PARAMETERS ARE NAMEABLE.  ``round(number=-8.0, ndigits=-1)'' is
	CPython's own spelling and test_round asserts it; Grail read ``ndigits''
	from the keywords but not ``number'', so the arity check below fired first
	and reported the argument as missing when it had been supplied by name."
	((positional @env0:size @env0:= 0)
		@env0:and: [kwargs @env0:notNil @env0:and: [kwargs @env0:includesKey: 'number']])
		ifTrue: [number := kwargs @env0:at: 'number']
		ifFalse: [
			self ___requireArgs___: positional atLeast: 1
				message: 'round() missing required argument ''number'' (pos 1)'.
			number := positional @env0:at: 1].
	"...and there are at most two.  Extra positionals were silently DROPPED, so
	``round(1, 2, 3)'' answered 1 rather than raising -- a wrong answer to a
	call that cannot mean anything."
	positional @env0:size @env0:> 2 ifTrue: [
		^ TypeError ___signal___: 'round() takes at most 2 arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)'].
	TypeError @env0:___refuseKeywordsIn___: kwargs otherThan: #('number' 'ndigits') for: 'round'.
	ndigits := (positional @env0:size @env0:>= 2)
		ifTrue: [positional @env0:at: 2]
		ifFalse: [
			(kwargs == nil)
				ifTrue: [nil]
				ifFalse: [kwargs @env0:at: 'ndigits' ifAbsent: [nil]]
		].
	"__round__:/___round__:kw: first (CPython protocol) -- see round:'s
	twin comment for the three-shape dispatch order (varargs form for
	a Python-source dunder with a defaulted parameter e.g. fractions.py,
	then the plain kernel-style 1-arg dunder, then the raw fallback);
	the kernel arithmetic below MNUs on PythonInstances, including
	round(x, None) which must raise a TypeError from the type's own
	None-check rather than crash in `10 raisedTo: nil`."
	((number @env0:class @env0:whichClassIncludesSelector: #'___round__:kw:' environmentId: 1) @env0:notNil)
		ifTrue: [^ number perform: #'___round__:kw:' env: 1
			withArguments: { (ndigits @env0:isNil ifTrue: [{ }] ifFalse: [{ ndigits }]). nil }].
	((number @env0:class @env0:whichClassIncludesSelector: #'__round__:' environmentId: 1) @env0:notNil)
		ifTrue: [^ number perform: #'__round__:' env: 1 withArguments: { ndigits }].
	"...or a class attribute on the TYPE, as round: finds one.  CPython calls it
	with no argument when ndigits is None (builtin_round_impl)."
	(number ___typeDunder___: #'__round__') @env0:ifNotNil: [:___fn |
		^ number ___callTypeAttr___: ___fn
			with: ((ndigits @env0:isNil or: [ndigits == None]) ifTrue: [#()] ifFalse: [{ ndigits }])].
	"An int or float SUBCLASS without one rounds the number it wraps: see round:."
	(self ___wrapsANumber___: number) ifTrue: [
		^ ndigits @env0:isNil
			ifTrue: [self round: number @env0:value]
			ifFalse: [self _round: { number @env0:value. ndigits } kw: nil]].
	"NO __round__ ON THE TYPE and not a number either: CPython's message names
	the type and the method, and Grail fell straight into the arithmetic below
	-- which MNU'd on ``number * multiplier'' with an UNCATCHABLE ``a
	TestNoRound does not understand #'*'''.

	The lookups above are on the TYPE (whichClassIncludesSelector:), which is
	CPython's rule and the point of test_round's last two lines: an INSTANCE
	attribute named __round__ must not be honoured, so ``t.__round__ = lambda
	*args: args'' still raises.  Landing in the arithmetic made that raise the
	wrong exception, uncatchably."
	(number @env0:isKindOf: Number) ifFalse: [
		^ TypeError ___signal___: 'type ' @env0:,
			(number ___pyTypeNameForError___) @env0:asString @env0:,
			' doesn''t define __round__ method'].
	ndigits ifNil: [^ number @env1:___roundHalfToEven___].
	multiplier := 10 @env0:raisedTo: ndigits.
	"Match CPython: ``round(1.234, 2)'' returns the Float 1.23.
	Smalltalk's ``Integer / Integer'' returns a Fraction, so divide
	by the Float form of the multiplier when the input is a Float."
	^ (number isKindOf: Float)
		@env0:ifTrue: [
			((number @env0:* multiplier) @env1:___roundHalfToEven___ @env0:asFloat)
				@env0:/ multiplier @env0:asFloat]
		@env0:ifFalse: [
			((number @env0:* multiplier) @env1:___roundHalfToEven___) @env0:/ multiplier]

]

{ #category : 'Python-Built-in Functions' }
builtins >> _sorted: positional kw: kwargs [
	"Python builtin sorted(iterable, *, key=None, reverse=False) —
	varargs entry handling ``key=`` and ``reverse=`` kwargs that
	the fixed-arity sorted: can't accept.  Jinja2's compiler iterates
	``sorted(self.extensions.values(), key=lambda x: x.priority)``
	at template-load time."

	"isNil must be @env0:-annotated here: isNil is a configurable
	optimized selector, and a host extent that removed it from
	GsNMethod optimizedSelectors compiles a bare isNil as a real
	send — which nothing implements in env 1."
	| iterable keyFn reverse lst iter done sortedArray |
	"EXACTLY ONE positional.  ``key'' and ``reverse'' are keyword-only in
	CPython, so ``sorted(seq, cmp)'' -- the Python 2 spelling, and an easy
	slip -- is a TypeError there and was silently IGNORED here: the second
	argument was dropped and the list came back sorted by its natural
	order, which looks like it worked."
	(positional @env0:size @env0:> 1) ifTrue: [
		^ TypeError ___signal___: ('sorted expected 1 argument, got '
			@env0:, positional @env0:size @env0:printString)].
	self ___requireArgs___: positional atLeast: 1
		message: 'sorted expected 1 argument, got '
			@env0:, positional @env0:size @env0:printString.
	"``sort()'', not ``sorted()'': CPython's sorted hands its keywords to
	list.sort (Python/bltinmodule.c builtin_sorted), which is what refuses."
	TypeError @env0:___refuseKeywordsIn___: kwargs otherThan: #('key' 'reverse') for: 'sort'.
	iterable := positional @env0:at: 1.
	keyFn := kwargs @env0:isNil
		ifTrue: [nil]
		ifFalse: [kwargs @env0:at: 'key' ifAbsent: [nil]].
	"An EXPLICIT key=None means no key (CPython) -- test_heapq passes
	key in [None, itemgetter(0), ...]; calling the None killed the
	test with 'NoneType' object is not callable."
	keyFn == None ifTrue: [keyFn := nil].
	reverse := kwargs @env0:isNil
		ifTrue: [false]
		ifFalse: [kwargs @env0:at: 'reverse' ifAbsent: [false]].
	reverse == None ifTrue: [reverse := false].
	lst := list ___new___.
	iter := iterable __iter__.
	done := false.
	[done] @env0:whileFalse: [
		[
			| item |
			item := iter @env0:___nextOrDrained___.
			lst append: item
		] @env0:on: PythonLoopDrained do: [:ex | done := true]
	].
	"GemStone's sort: returns a fresh sorted Array, not the receiver; copy it
	back over the list's slots so sorted() returns a Python list (not an Array).
	___stableSortedArray: gives CPython-stable ordering and evaluates the key
	once per element (GemStone's @env0:sort: is not stable, and the old inline
	sortBlock recomputed the key on every comparison)."
	sortedArray := lst ___stableSortedArray: keyFn reverse: (reverse ___isTruthy___).
	lst @env0:replaceFrom: 1 to: lst @env0:size with: sortedArray startingAt: 1.
	^ lst

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _sum: positional kw: kwargs [
	"Python ``sum(iterable, /, start=0)'' varargs form — covers the
	keyword call ``sum(items, start=0)'' used by jinja2's
	sync_do_sum once the @pass_environment shim injects environment."

	"EVERY SEND HERE IS @env0:-PREFIXED, and the first one is why: this
	method is compiled in env 1, where a bare ``>=' on a SmallInteger is a
	Python operator that the class does not answer.  The very first line
	therefore raised ``a SmallInteger class does not understand #>='' --
	an UNCATCHABLE MessageNotUnderstood -- so the keyword form has never
	worked at all, for anyone.  The comment above names jinja2's
	sync_do_sum as the caller it was written for."
	| iterable start |
	self ___requireArgs___: positional atLeast: 1
		message: 'sum() takes at least 1 positional argument (0 given)'.
	TypeError @env0:___refuseKeywordsIn___: kwargs otherThan: #('start') for: 'sum'.
	iterable := positional @env0:at: 1.
	start := (positional @env0:size @env0:>= 2)
		ifTrue: [positional @env0:at: 2]
		ifFalse: [(kwargs @env0:notNil
				and: [kwargs @env0:includesKey: 'start'])
			ifTrue: [kwargs @env0:at: 'start']
			ifFalse: [0]].
	^ self sum: iterable _: start

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _vars: positional kw: kwargs [
	"Varargs entry, which exists only to REFUSE -- the same reason _dir: does,
	and worded the same way CPython words it.  Without it the extra argument
	fell through to the generic arity dispatcher, whose ``vars() takes wrong
	number of arguments (2 positional, 0 keyword) - no matching method'' is
	Grail's phrasing for a MISSING METHOD rather than CPython's for a bad
	call, and says ``no matching method'' about a builtin that is present.

	The zero-argument vars() is rewritten to locals() at compile time
	(CallAst), so it does not arrive here."

	TypeError @env0:___refuseKeywordsIn___: kwargs for: 'vars'.
	(positional @env0:size @env0:> 1) ifTrue: [
		^ TypeError ___signal___: ('vars expected at most 1 argument, got '
			@env0:, positional @env0:size @env0:printString)].
	positional @env0:isEmpty ifTrue: [^ self vars].
	^ self vars: (positional @env0:at: 1)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> _zip: positional kw: kwargs [
	"Python builtin zip(*iterables, strict=False) — varargs fast path.
	Each positional element is an iterable; the result is an iterator
	yielding tuples drawn from each one in lockstep, stopping at the
	shortest -- or, under strict=True, raising ValueError when they are
	not all the same length.

	``strict'' used to be ACCEPTED AND IGNORED: zip(a, b, strict=True)
	over mismatched lengths quietly truncated, which is the one outcome
	the keyword exists to rule out."

	"LAZY, as in CPython -- an eager zip looped forever (then
	OOM-killed the session) on infinite sources like
	zip(count(), count(1))."
	^ zip_iterator ___construct___: positional kw: kwargs

]

{ #category : 'Grail-Built-in Functions' }
builtins >> abs: aNumber [
	"Python builtin abs(x) — fixed-arity fast path.

	The handler used to raise a bare ``TypeError signal'' -- right class,
	EMPTY message -- so abs() on anything lacking __abs__ reported nothing
	at all, for every receiver kind including the built-ins.

	It is now a fallback rather than the usual path: object >>
	doesNotUnderstand:args:envId: raises this same TypeError itself, with
	the same wording from the same helper, so a missing __abs__ no longer
	reaches here as a MessageNotUnderstood.  Kept because it costs nothing
	and an unhandled MNU out of abs() would be a worse failure than a
	redundant guard."

	^ [aNumber __abs__] @env0:on: MessageNotUnderstood do: [:ex |
		TypeError @env0:signal:
			(aNumber @env0:___unaryOperandErrorMessage___: #'__abs__')]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> aiter: anObject [
	"Python builtin aiter(x) -- the async counterpart of iter(x), answering
	x.__aiter__().

	Both names were already in the builtin NAME registry below and neither had a
	method, so ``aiter'' / ``anext'' resolved and then failed with
	``NameError: name 'anext' is not defined'' -- which reads as the name being
	absent rather than unimplemented.  CPython's message is used verbatim; it
	names the ARGUMENT's type, not the missing dunder."

	| fn |
	(anObject ___respondsTo___: #'__aiter__') ifTrue: [^ anObject @env1:__aiter__].
	"...or the value its type holds as a class attribute, as ``async for''
	finds it (PythonCoroutine class >> ___grailTypeDunder___:of:)."
	fn := (Python @env0:at: #PythonCoroutine) ___grailTypeDunder___: #'__aiter__' of: anObject.
	fn == nil ifTrue: [
		^ TypeError ___signal___:
			('aiter() argument must be an async iterable, not '
				@env0:, (bytes ___pyTypeNameOf___: anObject))].
	^ anObject ___callTypeAttr___: fn with: #()

]

{ #category : 'Grail-Built-in Functions' }
builtins >> all: anIterable [
	"Python builtin all(iterable) — fixed-arity fast path.

	Truth is ___isTruthy___, the send ``if'' compiles to, NOT a private
	``item __bool__'' probe.  str/list/dict and every other container define no
	__bool__, so the probe's MessageNotUnderstood handler answered TRUE for all
	of them and ``all([\'x\', \'\'])'' was True -- a wrong answer that looks
	plausible, which is how it survived (#1234, found in a Flask roster importer
	whose blank-row check never saw a blank row).  ___truthOf___ goes on to
	__len__ where __bool__ is absent, which is why bool() and ``if'' were always
	right; sharing it is what stops the two diverging again."

	| iter result done |
	iter := anIterable __iter__.
	result := true.
	done := false.
	[done] @env0:whileFalse: [
		| item isTruthy |
		[
			item := iter @env0:___nextOrDrained___.
			isTruthy := item ___isTruthy___.
			isTruthy ifFalse: [
				result := false.
				done := true
			]
		] @env0:on: PythonLoopDrained do: [:ex | done := true]
	].
	^ result

]

{ #category : 'Grail-Built-in Functions' }
builtins >> anext: anIterator [
	"Python builtin anext(ait) -- answers the AWAITABLE that ait.__anext__()
	answers, for the caller to await.  It does not advance anything itself.

	The two-argument ``anext(ait, default)'' form is anext:_: below.

	BOTH arities wrap in PyAnextAwaitable now -- the one-arg form with the
	no-default sentinel (Smalltalk nil, unreachable as a Python value), under
	which exhaustion re-raises StopAsyncIteration instead of reporting a
	default.  The wrap is what applies GET_AWAITABLE validation to the
	__anext__ result; returning it raw let ``await anext(ait)'' accept a bare
	generator through the await-side leniency where CPython raises
	(test_anext_return_generator's one-arg half)."

	((anIterator ___respondsTo___: #'__anext__')
		or: [((Python @env0:at: #PythonCoroutine)
			___grailTypeDunder___: #'__anext__' of: anIterator) ~~ nil]) @env0:ifFalse: [
		^ TypeError ___signal___:
			('''' @env0:, (bytes ___pyTypeNameOf___: anIterator)
				@env0:, ''' object is not an async iterator')].
	^ (Python @env0:at: #PyAnextAwaitable)
		@env0:___on___: anIterator default: nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> anext: anIterator _: aDefault [
	"``anext(ait, default)'' -- answers an awaitable that delegates to
	ait.__anext__() and, at exhaustion, reports StopIteration carrying the
	default instead of letting StopAsyncIteration escape, so ``await
	anext(ait, d)'' evaluates to d.  CPython's anext_awaitable, spelled
	PyAnextAwaitable here (looked up dynamically: builtins files before the
	async-generator machinery)."

	((anIterator ___respondsTo___: #'__anext__')
		or: [((Python @env0:at: #PythonCoroutine)
			___grailTypeDunder___: #'__anext__' of: anIterator) ~~ nil]) @env0:ifFalse: [
		^ TypeError ___signal___:
			('''' @env0:, (bytes ___pyTypeNameOf___: anIterator)
				@env0:, ''' object is not an async iterator')].
	^ (Python @env0:at: #PyAnextAwaitable)
		@env0:___on___: anIterator default: aDefault

]

{ #category : 'Grail-Built-in Functions' }
builtins >> any: anIterable [
	"Python builtin any(iterable) — fixed-arity fast path.

	Truth is ___isTruthy___, the send ``if'' compiles to -- see all: for the
	container case the private __bool__ probe got wrong (#1234).  It also carries
	the two smaller consequences: a MessageNotUnderstood raised INSIDE a user's
	__bool__ was swallowed and read as true, and a __bool__ returning a non-bool
	raised an uncatchable ImproperOperation (error 2085) instead of the catchable
	TypeError bool() gives."

	| iter result done |
	iter := anIterable __iter__.
	result := false.
	done := false.
	[done] @env0:whileFalse: [
		| item isTruthy |
		[
			item := iter @env0:___nextOrDrained___.
			isTruthy := item ___isTruthy___.
			isTruthy ifTrue: [
				result := true.
				done := true
			]
		] @env0:on: PythonLoopDrained do: [:ex | done := true]
	].
	^ result

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ascii: anObject [
	"Python builtin ascii(x) — repr() with non-ASCII characters
	escaped as \\xHH / \\uHHHH / \\UHHHHHHHH."

	| r ws cp hex |
	r := anObject __repr__ @env0:___reprResult___.
	"An all-ASCII repr is answered as it is, as PyObject_ASCII answers it
	(Objects/object.c:851): a str subclass a __repr__ answered stays one.
	Only a code point past 127 is escaped."
	(r @env0:allSatisfy: [:ch | ch @env0:codePoint @env0:< 128]) ifTrue: [^ r].
	ws := AppendStream @env0:on: Unicode7 @env0:new.
	r @env0:do: [:ch |
		cp := ch @env0:codePoint.
		cp @env0:< 128
			ifTrue: [ws @env0:nextPut: ch]
			ifFalse: [
				hex := (cp @env0:printStringRadix: 16) @env0:asLowercase.
				cp @env0:<= 255
					ifTrue: [
						[hex @env0:size @env0:< 2] @env0:whileTrue: [hex := '0' @env0:, hex].
						ws @env0:nextPutAll: '\x'.
						ws @env0:nextPutAll: hex]
					ifFalse: [
						cp @env0:<= 16rFFFF
							ifTrue: [
								[hex @env0:size @env0:< 4] @env0:whileTrue: [hex := '0' @env0:, hex].
								ws @env0:nextPutAll: '\u'.
								ws @env0:nextPutAll: hex]
							ifFalse: [
								[hex @env0:size @env0:< 8] @env0:whileTrue: [hex := '0' @env0:, hex].
								ws @env0:nextPutAll: '\U'.
								ws @env0:nextPutAll: hex]]]].
	^ ws @env0:contents

]

{ #category : 'Grail-Built-in Functions' }
builtins >> bin: aNumber [
	"Python builtin bin(x) — fixed-arity fast path."

	^ self ___radixString___: aNumber prefix: '0b' radix: 2

]

{ #category : 'Grail-Built-in Functions' }
builtins >> callable: anObject [
	"Python builtin callable(x) — fixed-arity fast path.  Classes are
	always callable (instantiation); everything else by the presence of
	``__call__`` (or the Grail call protocol on BoundMethod/closures,
	which both compile ``__call__:``-shaped entries or value:value:)."

	(anObject isKindOf: Behavior) ifTrue: [^ true].
	(anObject isKindOf: BoundMethod) ifTrue: [^ true].
	(anObject isKindOf: ExecBlock) ifTrue: [^ true].
	"UnboundMethod is what ``Cls.method'' answers -- CPython's plain function
	taking self first -- and it is obviously callable, but it implements the
	Grail call protocol as ``value:value:'' rather than ``__call__:'', so the
	respondsTo: probe below missed it and ``callable(Cls.method)'' was False.

	This surfaced through unittest discovery, which is the reason it matters
	beyond introspection: getTestCaseNames keeps a name only if
	``callable(getattr(cls, name))''.  A test method that a decorator had
	rebound (``@unittest.skipIf'' returns the function unchanged, so the
	class attribute becomes the UnboundMethod it was handed) was therefore
	dropped from discovery entirely -- not failed, not skipped, just never
	found."
	(anObject isKindOf: UnboundMethod) ifTrue: [^ true].
	"``def __call__'' compiles to a selector whose shape depends on its
	ARITY, and only the one-argument form was probed.  So an instance of a
	class defining the ordinary no-argument ``__call__(self)'' -- or the
	varargs ``__call__(self, *args)'' -- reported False while calling it
	worked.  Neither object nor PythonInstance defines any of these, so
	responding to one means the class really did declare it."
	((anObject ___respondsTo___: #'__call__')
		or: [(anObject ___respondsTo___: #'__call__:')
		or: [(anObject ___respondsTo___: #'__call__:_:')
		or: [(anObject ___respondsTo___: #'__call__:_:_:')
		or: [anObject ___respondsTo___: #'___call__:kw:']]]])
		ifTrue: [^ true].
	"``__call__'' ASSIGNED in the class body rather than defined there:

		class NewType:
			__call__ = _idfunc

	is CPython 3.14's typing.py, verbatim.  A class-body assignment compiles
	to an accessor PAIR on the metaclass, not to any of the selectors probed
	above, so ``callable(UserId)'' answered False for an object that calls
	perfectly well -- PythonInstance >> value:value: has the matching branch.
	The pair is required for the same reason it is required there: an ordinary
	class-side METHOD named __call__ is not a class attribute holding one."
	(anObject isKindOf: Behavior) ifFalse: [
		(((anObject @env0:class @env0:class
				@env0:whichClassIncludesSelector: #'__call__' environmentId: 1) notNil)
			and: [(anObject @env0:class @env0:class
				@env0:whichClassIncludesSelector: #'__call__:' environmentId: 1) notNil])
				ifTrue: [^ true].
		"...or stored after the class existed, ``Cls.__call__ = f'', which no
		accessor pair records (Object >> ___typeDunder___:'s other sources), or
		held in a ``__slots__'' entry of the name (#3167)."
		((anObject ___typeDunderMayHold___: #'__call__')
			and: [(anObject ___classAttrDunder___: #'__call__') ~~ nil
				or: [(anObject ___typeDunderSlot___: #'__call__') ~~ nil]])
				ifTrue: [^ true]].
	"Same problem once more, for the OTHER shapes of Grail's call protocol.
	functools.partial implements ``value:value:'' rather than ``__call__:'',
	so ``callable(partial(f))'' answered False -- which CPython documents as
	True, and which test_functools asserts on the line before it calls the
	object successfully.

	Asks WHO owns the selector, not merely whether the receiver responds:
	both of these have a base implementation that every object inherits
	(PythonInstance's forwarder, and object's ``not callable'' raiser), so a
	bare respondsTo: would report every object in the image as callable."
	^ self ___definesOwnCallProtocol___: anObject

]

{ #category : 'Grail-Built-in Functions' }
builtins >> chr: anInteger [
	"Python builtin chr(i) — fixed-arity fast path.

	A LONE SURROGATE (0xD800-0xDFFF) answers a PyStrSurrogate, as CPython
	answers a one-character str.  A GemStone Unicode string cannot hold one
	(building it dies with the UNCATCHABLE 'receiver contains a codePoint not
	valid for Unicode', which once killed the whole test_re run via
	test_bigcharset), so chr() used to raise a catchable ValueError instead.
	That was the right call before PR #722 made PyStrSurrogate a working str,
	and the wrong one after: literals, the surrogatepass/surrogateescape
	decoders and _ucd._char all already build surrogate strs, and
	test_urlparse's test_urlsplit_normalization runs chr() over every code
	point up to sys.maxunicode."

	| cp |
	"CPython coerces with __index__, so chr(65.0) is a TypeError, not a
	character.  Grail compared the Float against the range bounds (which
	succeeds), then handed it to Character class>>codePoint: -- an
	UNCATCHABLE ArgumentTypeError (error 2094, rtErrBadArgKind) that ended
	the whole test_builtin run rather than failing chr()'s own test."
	cp := anInteger ___asIndex___.
	(cp @env0:< 0 or: [cp @env0:> 16r10FFFF]) ifTrue: [
		"CPython raises ValueError for a codepoint outside 0..0x10FFFF;
		without this guard Character codePoint: raises an UNCATCHABLE Smalltalk
		OutOfRange (error 2723), which escaped as an ST error rather than the
		re parser's expected `bad escape` PatternError -- the parser probes
		chr(c) precisely to catch that ValueError (test_re
		test_sre_character_literals / _class_literals: \U00110000)."
		ValueError ___signal___: 'chr() arg not in range(0x110000)'].
	(cp @env0:>= 16rD800 and: [cp @env0:<= 16rDFFF]) ifTrue: [
		^ PyStrSurrogate @env0:___fromCodePoints___: { cp }].
	^ (Character @env0:codePoint: cp) @env0:asString

]

{ #category : 'Grail-Built-in Functions' }
builtins >> delattr: anObject _: aName [
	"Python builtin delattr(obj, name).  Dispatches through the
	``__delattr__'' protocol so user overrides intercept.  Default
	``object>>__delattr__:'' falls through to ``___pyAttrDelete___:''
	which removes the dynamic-instVar slot (raising AttributeError
	if it was never bound).  Returns None per CPython."
	"THE NAME MUST BE A STRING.  CPython refuses anything else outright,
	and the four here disagreed four different ways -- getattr and delattr
	raised AttributeError (so ``except AttributeError'' swallowed a type
	mistake), hasattr answered False, and setattr SET an attribute under a
	key no attribute lookup would ever produce.  That last one is not a
	missing error at all: it is a silent write to an unreachable slot.  See
	___requireAttrName___:."
	self ___requireAttrName___: aName.

	anObject __delattr__: aName.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
builtins >> dir [
	"dir() with no argument reached as a VALUE: ``builtins.dir()'', a call
	through an alias, or a module's own ``def dir'' called before it is bound
	(#2374).  A direct ``dir()'' never comes here -- CallAst compiles it to the
	scope it lists -- so this used to answer the dir function itself.

	CPython's dir() answers the CALLING frame's names, sorted, so this walks to
	the innermost Python frame that is not its own, as locals does, and lists
	what locals() answers there."

	| frame answer |

	frame := BaseException @env0:___liveFrameChain___.
	[(frame @env0:~~ nil) and: [(frame @env0:~~ None) and: [
		((sys @env0:___instance___) @env1:___frameName___: frame) @env0:= 'dir']]]
		whileTrue: [frame := frame @env0:dynamicInstVarAt: #'f_back'].
	((frame @env0:== nil) or: [frame @env0:== None]) ifTrue: [
		^ RuntimeError ___signal___: 'dir(): no current frame'].
	answer := frame f_locals.
	(answer @env0:isKindOf: PyFrameLocals) ifTrue: [answer := answer ___snapshot___].
	^ self ___dirOfNamespace___: answer

]

{ #category : 'Grail-Built-in Functions' }
builtins >> dir: anObject [
	"Python builtin dir(x) — fixed-arity fast path.

	THE RESULT OF __dir__ IS NOT THE RESULT OF dir().  CPython takes what
	__dir__ answers, converts it to a LIST and SORTS it, so dir() always
	answers a sorted list of names whatever the object's own hook returned.
	Grail handed the hook's value straight back, which cost three things at
	once (test_builtin test_dir):

	    def __dir__(self): return ('b', 'c', 'a')   dir() -> ('b','c','a')
	                                                -- a TUPLE, unsorted
	    def __dir__(self): return {'b', 'c', 'a'}   dir() -> a SET
	    def __dir__(self): return 7                 dir() -> 7

	The last is the one that matters: dir() is documented to answer a list,
	so every caller that indexes or sorts the result got an error far from
	the class that caused it.  CPython raises ``'int' object is not iterable''
	at the dir() call.

	SORTED ONLY WHEN IT CAN BE, which is a DELIBERATE divergence and not an
	oversight.  CPython's dir() sorts unconditionally, so a custom __dir__ that
	mixes non-strings in with strings makes dir() ITSELF raise TypeError.
	Upstream treats that as a wart -- gh-131001 and gh-139933 were fixed by
	giving traceback.py a ``_get_safe___dir__'' that calls obj.__dir__()
	directly, NOT by changing dir() -- and Grail already decided to tolerate
	it (EllipsisSingletonTestCase testGrailDirDoesNotRaiseOnAnUnsortableDir,
	which is what caught an earlier draft of this method reintroducing the
	raise).  Matching CPython here would mean making a working call start
	raising, for a behaviour upstream itself routes around.

	The ITERATION is not protected, only the sort: a __dir__ that answers
	something not iterable at all is a different fault, and CPython's
	``'int' object is not iterable'' is the right report for it.

	A __dir__ that is a class attribute -- ``C.__dir__ = f'', a descriptor --
	is found on the TYPE, as CPython's _PyObject_LookupSpecial finds it, and
	bound by the descriptor protocol: the compiled object.__dir__ every
	instance answers would otherwise win (test_descr
	test_special_method_lookup).  Not for a class, whose own attributes are
	not its type's.

	For a CLASS the type is its metaclass, and CPython's dir(C) is
	``type(C).__dir__(C)'': a metaclass that defines __dir__ decides what
	dir() lists for every class it makes.  Grail sent __dir__ to the class,
	which answered type's listing of the class's own attributes whatever the
	metaclass said, so inspect.classify_class_attrs never saw a name only the
	metaclass knows (test_inspect test_classify_metaclass_class_attribute,
	test_classify_VirtualAttribute).  ___metaclassDir___: finds the
	metaclass's def; a class whose metaclass is type, or one that inherits
	type's __dir__, keeps the class's own listing."

	| lst iter done sortedArray fn |
	lst := list ___new___.
	fn := (anObject @env0:isKindOf: Behavior)
		ifTrue: [self ___metaclassDir___: anObject]
		ifFalse: [anObject ___typeDunder___: #'__dir__'].
	iter := (fn == nil
		ifTrue: [anObject __dir__]
		ifFalse: [anObject ___callTypeAttr___: fn with: #()]) __iter__.
	done := false.
	[done] @env0:whileFalse: [
		[lst append: iter @env0:___nextOrDrained___]
			@env0:on: PythonLoopDrained do: [:ex | done := true]].
	sortedArray := [lst ___stableSortedArray: nil reverse: false]
		@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	sortedArray @env0:notNil ifTrue: [
		lst @env0:replaceFrom: 1 to: lst @env0:size with: sortedArray startingAt: 1].
	^ lst

]

{ #category : 'Grail-Built-in Functions' }
builtins >> divmod: x _: y [
	"Python builtin divmod(x, y).  A complex operand has no divmod: CPython
	raises TypeError naming ``divmod()'' -- test_fractions
	test_complex_handling."

	| tn |
	((x @env0:isKindOf: complex) or: [y @env0:isKindOf: complex]) ifTrue: [
		tn := [:v | | n | n := v @env0:class @env0:name @env0:asString.
			(#('Integer' 'SmallInteger' 'LargeInteger' 'LargePositiveInteger'
				'LargeNegativeInteger') @env0:includes: n) ifTrue: ['int'] ifFalse: [n]].
		^ TypeError ___signal___: ('unsupported operand type(s) for divmod(): '''
			@env0:, (tn @env0:value: x) @env0:, ''' and ''' @env0:, (tn @env0:value: y) @env0:, '''')].
	"__divmod__/__rdivmod__ FIRST, because that is the protocol CPython
	dispatches divmod() on -- computing the pair here asks __floordiv__ and
	__mod__ instead, so a class defining __divmod__ and neither of those got
	``unsupported operand type(s) for //'' from a divmod() call
	(test_decimal's test_rop).  Int, Float and complex all define __divmod__,
	and a class that defines none of them reaches the same TypeError through
	___binOpFallback___, now naming divmod() as CPython does.

	The pair is still what builds the RESULT for the numeric types whose
	__divmod__ is itself the pair; this only changes WHO is asked."
	^ x ___binOpDivMod___: y

]

{ #category : 'Grail-Built-in Functions' }
builtins >> filter: aFunction _: anIterable [
	"Python builtin filter(func, iter) — keep items where func(item)
	is truthy; filter(None, iter) keeps truthy items.  LAZY, as in
	CPython (see map:_:)."

	^ filter_iterator ___on: aFunction source: (self ___pyIter___: anIterable)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> format: aValue [
	"Python builtin format(value) — defaults to format-spec ''''."

	^ self format: aValue _: ''

]

{ #category : 'Grail-Built-in Functions' }
builtins >> format: aValue _: aFormatSpec [
	"Python builtin format(value, spec) — fixed-arity fast path.
	Delegates to value.__format__(spec).  Emitted by f-string codegen
	for placeholders that carry a format spec (e.g. ``f''{x:>4d}''``).

	THE SPEC IS CHECKED FIRST.  Unchecked, a non-str reached
	___formatValue___:spec:, which sends #isEmpty to it -- and
	``format(1, 2)'' answered ``a SmallInteger does not understand
	#isEmpty'', an uncatchable Smalltalk error out of a builtin.  Any Python
	str passes, as ___isPyStr___ answers it: one holding a lone surrogate
	(``f'{x:\\udc80>4}''', #2674) is a str CPython hands to __format__, and
	asking for a CharacterCollection refused it as ``must be str, not str''."

	| result |
	(aFormatSpec @env0:___isPyStr___) ifFalse: [
		^ TypeError ___signal___: ('format() argument 2 must be str, not '
			@env0:, (self ___pyArgTypeName___: aFormatSpec))].
	"AND SO IS THE RESULT.  __format__ is required to answer a str; CPython
	checks and raises rather than passing a non-str on to whatever asked for
	the formatted text.  Grail returned it unchecked, so ``format(x)'' could
	answer an int -- and the f-string codegen calls straight through here, so
	``f'{x}''' would then try to concatenate one."
	result := aValue __format__: aFormatSpec.
	((result @env0:isKindOf: CharacterCollection)
		@env0:or: [result @env0:isKindOf: PyStrSurrogate]) ifFalse: [
		^ TypeError ___signal___: ('__format__ must return a str, not '
			@env0:, (result ___pyTypeNameForError___) @env0:asString)].
	^ result

]

{ #category : 'Grail-Built-in Functions' }
builtins >> getattr: anObject _: aName [
	"Python builtin getattr(obj, name) — 2-arg form.  Raises
	AttributeError on miss; the 3-arg form (with default) lives at
	``_getattr:kw:``."
	"THE NAME MUST BE A STRING.  CPython refuses anything else outright,
	and the four here disagreed four different ways -- getattr and delattr
	raised AttributeError (so ``except AttributeError'' swallowed a type
	mistake), hasattr answered False, and setattr SET an attribute under a
	key no attribute lookup would ever produce.  That last one is not a
	missing error at all: it is a silent write to an unreachable slot.  See
	___requireAttrName___:."
	self ___requireAttrName___: aName.

	^ (self ___attrLoad___: anObject named: aName)

]

{ #category : 'Grail-Built-in Functions' }
builtins >> globals [

	"globals() reached as a VALUE: ``_globals = globals'' and a call through it
	later, which is how timeit reads the namespace of whoever constructs a
	Timer.  A direct ``globals()'' never comes here -- CallAst compiles it to
	the module's own namespace -- so there was nothing to call, and the
	assignment was a NameError.

	CPython's globals() answers the CALLING frame's globals, so this answers
	the innermost Python frame's f_globals, skipping its own."

	| frame |

	frame := BaseException @env0:___liveFrameChain___.
	[(frame @env0:~~ nil) and: [(frame @env0:~~ None) and: [
		((sys @env0:___instance___) @env1:___frameName___: frame) @env0:= 'globals']]]
		whileTrue: [frame := frame @env0:dynamicInstVarAt: #'f_back'].
	((frame @env0:== nil) or: [frame @env0:== None]) ifTrue: [
		^ RuntimeError ___signal___: 'globals(): no current frame'].
	^ frame f_globals

]

{ #category : 'Grail-Built-in Functions' }
builtins >> hasattr: anObject _: aName [
	"Python builtin hasattr(obj, name) — return True if obj has an
	attribute named `name`, False if accessing the attribute raises
	any exception (CPython 3 behavior: only AttributeError, but
	Grail collapses ``except (TypeError, AttributeError):`` paths
	through env-1 dispatch errors that show up as MNUs here too).

	Catch both the Smalltalk ``Error`` family (covers MNUs and other
	GS-side faults) and Python ``AttributeError`` (which inherits
	from AbstractException, not Error — ``___pyAttrLoad___`` now
	raises a real AttributeError on miss rather than DNU-ing).

	Used heavily by MarkupSafe, itsdangerous, and Werkzeug to detect
	``__html__`` / ``__call__`` / duck-typed protocols."
	"THE NAME MUST BE A STRING.  CPython refuses anything else outright,
	and the four here disagreed four different ways -- getattr and delattr
	raised AttributeError (so ``except AttributeError'' swallowed a type
	mistake), hasattr answered False, and setattr SET an attribute under a
	key no attribute lookup would ever produce.  That last one is not a
	missing error at all: it is a silent write to an unreachable slot.  See
	___requireAttrName___:."
	self ___requireAttrName___: aName.

	^ [[(self ___probingAttr___: anObject named: aName).
	    true]
		@env0:on: AttributeError do: [:___ex___ | false]]
		@env0:on: Error do: [:___ex___ |
			BaseException @env0:___passStackOverflow___: ___ex___.
			false]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> hash: anObject [
	"Python builtin hash(x) — fixed-arity fast path.

	A CLASS hashes by IDENTITY.  CPython computes hash(SomeClass) with
	type.__hash__, never with the class's own ``__hash__'' -- that one
	describes its INSTANCES.  Reading it off the class is wrong twice over:
	for a mapping type it is the None that makes instances unhashable
	(collections.UserDict sets exactly that), so hash() answered None and the
	set machinery then died on ``nil doesNotUnderstand: #\\''.

	Not a corner case: copy.py keys its atomic-type tables as SETS OF
	CLASSES, so every copy.copy hashes the type first.

	AND THE ANSWER MUST BE AN INTEGER.  A __hash__ returning 1.0 was
	handed straight back, so the float travelled on as a hash -- into
	dict and set bucket arithmetic, where it is a wrong answer rather
	than an error (test_builtin test_invalid_hash_typeerror)."

	"...by type.__hash__, which a METACLASS may replace: ``class M(type):
	__hash__ = None'' makes every class of M unhashable, as test_typing's
	union of such classes checks (``unhashable type: 'M''')."
	(anObject @env0:isKindOf: Behavior) ifTrue: [
		(anObject ___grailMetaclass___) @env0:ifNotNil: [:meta |
			((meta @env0:isKindOf: Behavior)
				and: [([meta @env1:___pyAttrLoad___: #'__hash__']
						@env0:on: AbstractException do: [:ex | ex @env0:return: nil]) == None])
				ifTrue: [
					^ TypeError ___signal___: 'unhashable type: '''
						@env0:, (meta @env1:___pyAttrLoad___: #'__name__') @env0:asString
						@env0:, '''']].
		"...or computes its own: typing's _UnionGenericAliasMeta hashes as Union."
		(anObject ___grailMetaclassDefines___: #'__hash__') ifTrue: [
			^ self ___requireHashInteger___:
				((UnboundMethod definingClass: anObject ___grailMetaclass___
					selector: #'__hash__') ___pyCallValue___: { anObject } kw: nil)].
		^ anObject @env0:identityHash].
	^ self ___requireHashInteger___: ([anObject __hash__]
		@env0:on: MessageNotUnderstood do: [:ex |
			TypeError ___signal___: 'unhashable type'])

]

{ #category : 'Grail-Built-in Functions' }
builtins >> help [
	"Python builtin help() — Grail has no interactive help system."

	self ___consoleWrite___: 'Grail: call help(obj) to print obj.__doc__.'.
	self ___console___ @env0:cr.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
builtins >> help: anObject [
	"Python builtin help(obj) — minimal: print the docstring."

	| doc |
	doc := [anObject __doc__] @env0:on: Error do: [:ex | nil].
	(doc == nil or: [doc == None]) ifTrue: [
		doc := 'No documentation available.'].
	self ___consoleWrite___: doc @env0:asString.
	self ___console___ @env0:cr.
	^ None

]

{ #category : 'Grail-Built-in Functions' }
builtins >> hex: aNumber [
	"Python builtin hex(x) — fixed-arity fast path."

	^ (self ___radixString___: aNumber prefix: '0x' radix: 16) @env0:asLowercase

]

{ #category : 'Grail-Built-in Functions' }
builtins >> id: anObject [
	"Python builtin id(x) — fixed-arity fast path.  Not identityHash, which
	collides between an int and an ordinary object: see Object>>___pyId___."

	^ anObject ___pyId___

]

{ #category : 'Grail-Initialization' }
builtins >> initialize [
	"Eagerly populate this module's namespace with the CPython builtin TYPES,
	EXCEPTIONS and CONSTANTS so ``builtins.int`` / ``builtins.ValueError`` /
	``builtins.None`` resolve via getattr AND appear in vars(builtins) /
	dir(builtins) -- matching CPython, whose builtins module contains every
	builtin type, the whole exception hierarchy, and the constants.  Builtin
	FUNCTIONS (len, abs, ...) already answer through the builtins method path and
	are untouched here.

	Types and exceptions live in the Python dict (install.gs Step 3 maps
	int->Integer etc.; the object-subclass builtins like slice/tuple/set and every
	exception class live there too).  A CPython builtin Grail implements as a
	FUNCTION rather than a class is simply absent from the dict and skipped --
	the method path answers getattr for it -- and one whose class is spelled
	differently (super, map, filter, zip, reversed) is bound below by its
	Python name.  Only CURATED name lists are consulted,
	never the whole Python dict: the dict is Grail's global namespace (vendored
	modules, iterators, PyCode, and non-builtin exceptions like UnsupportedOperation)
	and is NOT builtins.  The exception list is shared with
	object>>___pythonBuiltinExceptionNames___ so getattr and __module__ agree.

	Constants: None resolves to its NoneType singleton and NotImplemented /
	Ellipsis to their Python-dict values; True / False / __debug__ are the
	Smalltalk booleans (Python __debug__ is True).  Stored as dynamic-instVars,
	the same store module globals use, so getattr and vars() both see them.
	Session-local (the builtins singleton is per session)."

	| pd typeNames excNames constNames |
	pd := System @env0:myUserProfile @env0:symbolList @env0:objectNamed: #'Python'.
	(pd @env0:isNil) @env0:ifTrue: [^ self].
	typeNames := #( #bool #bytearray #bytes #complex #dict #enumerate #filter #float
	   #frozenset #int #list #map #memoryview #object #property #range
	   #reversed #set #slice #staticmethod #classmethod #str #super #tuple
	   #type #zip ).
	excNames := Object ___pythonBuiltinExceptionNames___.
	"Types and exceptions: bind only names that resolve to a CLASS in the dict."
	(typeNames @env0:, excNames) @env0:do: [:n | | v |
		v := pd @env0:at: n otherwise: nil.
		((v @env0:notNil) @env0:and: [v @env0:isKindOf: Behavior]) @env0:ifTrue: [
			self @env0:dynamicInstVarAt: n put: v]].
	"``super'' is the one name in typeNames whose Smalltalk class is spelled
	DIFFERENTLY: the class is ``Super'', because ``super'' is a Smalltalk
	pseudo-variable and so cannot be a class name at all.  The loop above
	therefore looked up #super, found nothing, and moved on -- silently, since
	it binds only names that resolve -- leaving ``builtins.super'' absent while
	every peer (type, object, property, staticmethod) was present.  Observable
	as ``hasattr(builtins, 'super')'' being False and ``super'' missing from
	dir(builtins), which is what unittest.mock's patch consults to decide that a
	builtin name may be shadowed on a module (test_super's
	test_shadowed_dynamic).  Bind it under its PYTHON name."
	self @env0:dynamicInstVarAt: #'super' put: Super.
	"map, filter and zip are CLASSES in CPython -- ``isinstance(x, map)'',
	``class M(map)'' -- and Grail's are the iterator classes their calls
	build, spelled differently in Smalltalk, so they are bound here by their
	Python names as super is.  A call still takes the fast path
	(builtins >> map:_:); this binds the VALUE a bare name reads."
	self @env0:dynamicInstVarAt: #'map' put: map_iterator.
	self @env0:dynamicInstVarAt: #'filter' put: filter_iterator.
	self @env0:dynamicInstVarAt: #'zip' put: zip_iterator.
	"reversed too: CPython's is a type (Objects/enumobject.c, PyReversed_Type),
	whose call answers a sequence's own __reversed__ or a reversed object."
	self @env0:dynamicInstVarAt: #'reversed' put: reversed_iterator.
	"Constants that are Smalltalk booleans."
	self @env0:dynamicInstVarAt: #'True' put: true.
	self @env0:dynamicInstVarAt: #'False' put: false.
	self @env0:dynamicInstVarAt: #'__debug__' put: true.
	"Singleton constants resolved from the Python dict (None / NotImplemented /
	Ellipsis)."
	constNames := #( #'None' #'NotImplemented' #'Ellipsis' ).
	constNames @env0:do: [:n | | v |
		v := pd @env0:at: n otherwise: nil.
		(v @env0:notNil) @env0:ifTrue: [self @env0:dynamicInstVarAt: n put: v]].
	"The module's own dunders, which CPython's builtins.__dict__ holds and a
	name lookup that falls through to builtins therefore finds: code run with
	``exec(src, {})'' reads ``__name__'' as 'builtins' (``if __name__ ==
	'__main__':'' in a snippet), where it was a NameError (#1527).  In the
	module's own slots, where the module accessors (__doc__, __package__,
	__loader__, __name__) read them.  __loader__ is None as for every other
	Grail built-in module: there is no BuiltinImporter (sys.__loader__ too).
	A bare ``__name__'' in a MODULE never comes here -- codegen binds the five
	module dunders to the enclosing module (___builtinNamespaceNames___)."
	self @env0:at: #'__name__' put: 'builtins'.
	self @env0:at: #'__doc__' put: 'Built-in functions, types, exceptions, and other objects.

This module provides direct access to all ''built-in''
identifiers of Python; for example, builtins.len is
the full name for the built-in function len().

This module is not normally accessed explicitly by most
applications, but can be useful in modules that provide
objects with the same name as a built-in value, but in
which the built-in of that name is also needed.'.
	self @env0:at: #'__package__' put: ''.
	self @env0:at: #'__loader__' put: None

]

{ #category : 'Grail-Built-in Functions' }
builtins >> isinstance: anObject _: aClassOrTuple [
	"Python builtin isinstance(obj, classinfo) — fixed-arity fast path.
	Supports Abstract Base Classes (ABCs) via __instancecheck__.

	`classinfo` may be either a single class or a tuple of classes.  Codegen
	emits builtin class names like ``str`` / ``int`` as a BoundMethod on
	``builtins`` (because they have a fast-path keyword form), so when we
	see a BoundMethod here we unwrap to the underlying Smalltalk class via
	``Python at: selector``.  Tuples are handled by recursing on each
	element until a match is found."

	^ self ___isInstance___: anObject of: aClassOrTuple depth: 0

]

{ #category : 'Grail-Built-in Functions' }
builtins >> issubclass: aClass _: aClassOrTuple [
	"Python builtin issubclass(cls, classinfo) — True if `cls` is a
	subclass of `classinfo` (or any class in the tuple form).  Mirrors
	the BoundMethod-unwrap + tuple-recursion shape of `isinstance:_:`.
	When `cls` is a BoundMethod wrapping a builtin class name (Grail
	emits ``str`` / ``int`` as such), unwrap to the underlying class
	before walking the hierarchy."

	^ self ___isSubclass___: aClass of: aClassOrTuple depth: 0

]

{ #category : 'Grail-Built-in Functions' }
builtins >> iter: anObject [
	"Python builtin iter(x) — return an iterator over x by calling
	x.__iter__().  Raises TypeError if x has no __iter__ method.

	The two-arg sentinel form ``iter(callable, sentinel)`` is the
	``iter:_:`` method below."

	| result |
	"CPython sentinel: a class that explicitly sets ``__iter__ = None''
	is NOT iterable, and iter(x) raises TypeError even when x defines
	__getitem__.  Without this, Grail falls through (below) to
	``anObject __iter__'', whose PythonInstance fallback walks the legacy
	__getitem__(0..n) sequence protocol EAGERLY — on an unbounded
	__getitem__ (test_iter's NoIterClass) that materialises without bound
	into an uncatchable VM OutOfMemory.  ___classAttrDunder___ reads a
	dunder set as a class-body ATTRIBUTE (the None singleton here) and
	answers nil for a real __iter__ method or an absent one, so a genuine
	iterable is unaffected."
	(anObject ___classAttrDunder___: #'__iter__') == None
		ifTrue: [
			TypeError ___signal___: ('''' @env0:,
				(anObject ___pyTypeNameForError___) @env0:,
				''' object is not iterable')
		].

	"``___respondsTo___:`` walks the inheritance chain — needed because
	``__iter__`` lives on CharacterCollection for strings, on SetProtocol
	for sets, etc., not on the leaf class."
	(anObject ___respondsTo___: #'__iter__')
		ifFalse: [
			TypeError ___signal___: ('''' @env0:,
				(anObject ___pyTypeNameForError___) @env0:,
				''' object is not iterable')
		].

	"CPython's PyObject_GetIter verifies that the object returned by
	__iter__ is itself an iterator (defines __next__) and raises
	``iter() returned non-iterator of type '...''' otherwise
	(test_iter's test_new_style_iter_class: __iter__ returns self, but
	the class has no __next__).  ``___respondsTo___:'' cannot see this:
	PythonInstance carries a catchable-TypeError __next__ FALLBACK on
	every instance, so it always answers true.  ``___hasProtocol___:''
	asks the real question -- is __next__ defined BELOW that fallback
	level -- so a genuine iterator (seq_iterator/str_iterator/... define a
	real __next__) is unaffected."
	result := anObject __iter__.
	"...and asks it the way CPython's tp_iternext slot does, which follows a
	CLASS ATTRIBUTE under __next__ as well as a def: a MagicMock's magic
	methods are descriptors set on its private class, and iter() refused the
	mock that answered itself from __iter__ (test_types test_duck_gen)."
	(result ___hasProtocolForCall___: '__next__')
		ifFalse: [
			TypeError ___signal___: ('iter() returned non-iterator of type ''' @env0:,
				(result @env0:class @env0:name @env0:asString) @env0:,
				'''')
		].
	^ result

]

{ #category : 'Grail-Built-in Functions' }
builtins >> iter: aCallable _: aSentinel [
	"Python builtin iter(callable, sentinel) — the two-argument form.
	Returns a callable_iterator that calls ``aCallable()'' with no arguments
	on each next() and raises StopIteration once a returned value equals
	(Python ==) aSentinel.  aCallable must be callable (a function or an
	instance whose class defines __call__); CPython raises TypeError for a
	non-callable first argument."

	(self callable: aCallable)
		@env0:ifFalse: [
			TypeError @env0:signal: 'iter(v, w): v must be callable'].
	^ callable_iterator ___on: aCallable sentinel: aSentinel

]

{ #category : 'Grail-Built-in Functions' }
builtins >> len: anObject [
	"Python builtin len(x) — fixed-arity fast path.

	__len__ IS CHECKED, because len() promises an int and a __len__ that
	answers something else was handed straight back:

	    class C:
	        def __len__(self): return 'not an int'
	    len(C())        CPython TypeError;  Grail 'not an int'

	which is a WRONG ANSWER, not a missing error -- and one that travels,
	since everything downstream of len() is entitled to assume an integer.
	A negative one is the other half, and CPython's complaint about it is a
	ValueError rather than a TypeError.

	TOO BIG is the third: len() has to fit an index, so a __len__ answering
	``sys.maxsize + 1'' is an OverflowError in CPython and was handed back
	whole here.  The bound is read from sys.maxsize rather than hardcoded --
	the test writes the case as ``sys.maxsize + 1'', so reading the same
	number the test reads is what makes it mean what it says.  ORDER MATTERS: a
	hugely NEGATIVE length stays the ValueError, which is what
	``-sys.maxsize-10'' asserts."

	| className errorMsg result |
	result := [anObject __len__] @env0:on: MessageNotUnderstood do: [:ex |
		className := anObject ___pyTypeNameForError___.
		errorMsg := 'object of type ''' @env0:, className.
		errorMsg := errorMsg @env0:, ''' has no len()'.
		TypeError ___signal___: errorMsg
	].
	"The common answer, checked inline: anything else is ___lengthFrom___:'s."
	((result @env0:class @env0:== SmallInteger) and: [result @env0:>= 0])
		ifTrue: [^ result].
	^ self ___lengthFrom___: result

]

{ #category : 'Grail-Built-in Functions' }
builtins >> locals [
	"locals() reached as a VALUE: ``builtins.locals()'', ``getattr(builtins,
	'locals')()'' or a call through an alias.  pytest's assertion rewriting
	emits ``@py_builtins.locals()'' to explain a failed assert, so without
	this every failing assert reported an AttributeError instead (#2298).  A
	direct ``locals()'' never comes here -- CallAst compiles it to the
	scope's own namespace.

	The counterpart of globals, and found the same way: CPython's locals()
	answers the CALLING frame's, so this walks to the innermost Python frame
	that is not its own.  A function frame's f_locals is a live view, and
	CPython's locals() there answers a fresh dict snapshot (PEP 667), so the
	view is copied; a module frame's f_locals is its globals mapping, which
	is also what CPython's locals() answers at module scope."

	| frame answer |

	frame := BaseException @env0:___liveFrameChain___.
	[(frame @env0:~~ nil) and: [(frame @env0:~~ None) and: [
		((sys @env0:___instance___) @env1:___frameName___: frame) @env0:= 'locals']]]
		whileTrue: [frame := frame @env0:dynamicInstVarAt: #'f_back'].
	((frame @env0:== nil) or: [frame @env0:== None]) ifTrue: [
		^ RuntimeError ___signal___: 'locals(): no current frame'].
	answer := frame f_locals.
	(answer @env0:isKindOf: PyFrameLocals) ifTrue: [^ answer ___snapshot___].
	^ answer

]

{ #category : 'Python-Built-in Functions' }
builtins >> map: aFunction _: anIterable [
	"Python builtin map(func, iter) — LAZY, as in CPython.  Eager
	materialization looped forever (then OOM-killed the session) on
	infinite sources: take(4, map(f, itertools.count()))."

	^ map_iterator ___on: aFunction sources: { self ___pyIter___: anIterable }

]

{ #category : 'Grail-Built-in Functions' }
builtins >> max: anIterable [
	"Python builtin max(iterable) — fixed-arity fast path."

	| iter maxVal first done |
	iter := anIterable __iter__.
	first := true.
	maxVal := nil.
	done := false.
	[done] @env0:whileFalse: [
		| item |
		[
			item := iter @env0:___nextOrDrained___.
			first ifTrue: [
				maxVal := item.
				first := false
			] ifFalse: [
				(item ___cmpGt___: maxVal) ___isTruthy___ ifTrue: [maxVal := item]
			]
		] @env0:on: PythonLoopDrained do: [:ex | done := true]
	].
	"An EMPTY iterable used to answer Smalltalk nil -- not None, not an
	error, but the one value Python has no name for, handed back into
	Python code to fail somewhere else entirely.  CPython raises here."
	first ifTrue: [
		ValueError ___signal___: 'max() iterable argument is empty'].
	^ maxVal

]

{ #category : 'Python-Built-in Functions' }
builtins >> max: a _: b [
	"Python builtin max(a, b) — 2-arg fast path.  See min:_: for why the
	comparison goes through ___cmpGt___ and not __gt__."

	^ (a ___cmpGt___: b) ___isTruthy___ ifTrue: [a] ifFalse: [b]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> memoryview: aBytesObject [
	"Python builtin ``memoryview(obj)'' -- a 1-D view over the object's bytes.

	This was an IDENTITY STUB (it answered its argument unchanged) whose comment
	said ``revisit when something actually trips this''.  Something did:
	wave.py's _write_frames does ``memoryview(data).cast('B')'' for any non-bytes
	buffer, so ``writeframes(array.array('h', frames))'' raised ``'_array' object
	has no attribute 'cast'''.

	That message named the wrong thing, which is why it is worth recording:
	NEITHER CPython's array NOR its bytes has ``cast'' -- ``hasattr(array('h'),
	'cast')'' is False there.  memoryview has it.  The stub made every
	``memoryview(x)'' answer x, so the missing method appeared on whatever the
	caller happened to pass, and the type that should have carried it was invisible.

	See Python>>memoryview for what the view does and does not model."

	^ memoryview @env1:__new__: aBytesObject

]

{ #category : 'Python-Built-in Functions' }
builtins >> min: anIterable [
	"Python builtin min(iterable) — fixed-arity fast path.  See min:_: for why
	the comparison goes through ___cmpLt___ and not __lt__."

	| iter minVal first done |
	iter := anIterable __iter__.
	first := true.
	minVal := nil.
	done := false.
	[done] @env0:whileFalse: [
		| item |
		[
			item := iter @env0:___nextOrDrained___.
			first ifTrue: [
				minVal := item.
				first := false
			] ifFalse: [
				(item ___cmpLt___: minVal) ___isTruthy___ ifTrue: [minVal := item]
			]
		] @env0:on: PythonLoopDrained do: [:ex | done := true]
	].
	"An EMPTY iterable used to answer Smalltalk nil -- not None, not an
	error, but the one value Python has no name for, handed back into
	Python code to fail somewhere else entirely.  CPython raises here."
	first ifTrue: [
		ValueError ___signal___: 'min() iterable argument is empty'].
	^ minVal

]

{ #category : 'Grail-Built-in Functions' }
builtins >> min: a _: b [
	"Python builtin min(a, b) — 2-arg fast path.

	Compares through ___cmpLt___/___cmpGt___ -- the OPERATOR-level comparison
	-- rather than sending the __lt__/__gt__ dunder directly.  A dunder may
	answer the NotImplemented sentinel, which is not a Boolean: ``min(3j, 1j)''
	died with an uncatchable ``Expected NotImplemented to be a
	Boolean'' where CPython raises TypeError.  The operator level is what turns
	the sentinel into the reflected call and then into that TypeError, and it is
	what CPython's min/max use (PyObject_RichCompare).

	The comparison's RESULT is then tested for truth, as CPython's
	PyObject_RichCompareBool does: a rich comparison may answer any object,
	and numpy's answers numpy.bool, so ``min(5, np.int64(3))'' died with an
	uncatchable ``Expected numpy.bool to be a Boolean'' (np.load's chunk
	loop calls exactly that).
	"

	^ (a ___cmpLt___: b) ___isTruthy___ ifTrue: [a] ifFalse: [b]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> next: anIterator [
	"Python builtin next(it) — call it.__next__().  Propagates
	StopIteration when the iterator is exhausted; caller can wrap
	in try/except or use the two-arg form below.

	Grail compiles a generator EXPRESSION ``(x for x in ...)'' to an
	eager OrderedCollection rather than a lazy iterator, so a receiver
	that answers ``__iter__'' but not ``__next__'' is materialised to
	its iterator first — ``next(genexp)'' then yields its first
	element (the ``first match'' idiom in django's accepted_type)."

	^ (self ___asIterator___: anIterator) __next__

]

{ #category : 'Grail-Built-in Functions' }
builtins >> next: anIterator _: aDefault [
	"Python builtin next(it, default) — return default instead of
	propagating StopIteration when the iterator is exhausted.
	Used by re/__init__.py's `next(iter(_cache))` LRU pop pattern
	(though that one always pops a real key, so the default path
	is the safety net)."

	^ [(self ___asIterator___: anIterator) @env0:___nextOrDrained___]
		@env0:on: PythonLoopDrained
		do: [:ex | aDefault]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> oct: aNumber [
	"Python builtin oct(x) — fixed-arity fast path."

	^ self ___radixString___: aNumber prefix: '0o' radix: 8

]

{ #category : 'Grail-Built-in Functions' }
builtins >> open: file [
	"Python builtin open(file) — fixed-arity fast path; text read mode.
	Implementation lives in FileIO class >> ___open___:mode:encoding:."

	^ FileIO ___open___: file mode: nil encoding: nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> open: file _: mode [
	"Python builtin open(file, mode) — fixed-arity fast path."

	^ FileIO ___open___: file mode: mode encoding: nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> open: file _: mode _: buffering [
	"Python builtin open(file, mode, buffering) — fixed-arity fast path."

	^ FileIO ___open___: file mode: mode buffering: buffering encoding: nil
		errors: nil newline: nil closefd: true

]

{ #category : 'Grail-Built-in Functions' }
builtins >> open: file _: mode _: buffering _: encoding [
	"Python builtin open(file, mode, buffering, encoding) — fixed-arity
	fast path."

	^ FileIO ___open___: file mode: mode buffering: buffering encoding: encoding
		errors: nil newline: nil closefd: true

]

{ #category : 'Grail-Built-in Functions' }
builtins >> ord: aString [
	"Python builtin ord(c) — fixed-arity fast path."

	| size char errorMsg sizeStr |
	"Not a str or bytes-like object at all: CPython names its type.  The size test
	below answered ``string of length 0'' for an object() instead."
	((aString isKindOf: CharacterCollection)
		or: [(aString isKindOf: ByteArray) or: [aString isKindOf: AbstractPyStr]]) ifFalse: [
		^ TypeError ___signal___: ('ord() expected string of length 1, but '
			@env0:, aString ___pyTypeNameForError___ @env0:, ' found')].
	size := aString @env0:size.
	(size == 1) ifFalse: [
		sizeStr := size @env0:asString.
		errorMsg := 'ord() expected a character, but string of length ' @env0:, sizeStr.
		errorMsg := errorMsg @env0:, ' found'.
		TypeError ___signal___: errorMsg
	].
	"A str holding a LONE SURROGATE has no Character to fetch -- GemStone's
	Character cannot hold D800..DFFF, which is why PyStrSurrogate keeps raw
	code points instead of indexable slots.  ``at:'' on one answered an
	uncatchable OffsetError (``object does not have varying instVars''), so
	``ord('\udce9')'' -- an ordinary thing to do to a surrogateescape'd byte
	-- brought the session down rather than answering 56553."
	(aString isKindOf: PyStrSurrogate) ifTrue: [
		^ (aString @env0:___codePoints___) @env0:at: 1].
	char := aString @env0:at: 1.
	"A str yields a Character (-> codePoint); a bytes/bytearray yields the
	byte value directly as an Integer (ord(b'A') == 65)."
	^ (char @env0:isKindOf: Integer) ifTrue: [char] ifFalse: [char @env0:codePoint]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> pow: x _: y [
	"Python builtin pow(x, y) — fixed-arity fast path (2-arg form).
	The 3-arg form `pow(x, y, z)` lives at `_pow:kw:`.

	``x ** y'', reflected __rpow__ included: CPython's builtin is
	PyNumber_Power (Python/bltinmodule.c:2197-2202), the operator's own
	dispatch, so ``pow(2, I(3))'' runs ``class I(int)'''s __rpow__."

	^ x ___binOpPow___: y

]

{ #category : 'Grail-Built-in Functions' }
builtins >> property [
	"``property()'' called through the builtins BoundMethod value (``p =
	property; p()'').  The bare NAME ``property'' resolves to this builtins
	method, not the class, so a call THROUGH A VARIABLE lands here rather than
	on the class constructor -- and every arity must therefore be served here,
	not just the 1-arg form above (test_property test_issue41287 iterates ``for
	ps in property, PropertySub, ...: ps(getter, None, None, doc)'')."

	^ PropertyDescriptor @env1:__new__

]

{ #category : 'Grail-Built-in Functions' }
builtins >> property: fn [
	"``property(fget)'' — build a real read-only descriptor.

	This used to be an identity stub returning fn (the comment said ``no
	descriptor protocol yet''), which made the ONE-argument call form behave
	unlike every other arity: property(), property(g, s), property(g, s, d) and
	the doc= keyword all already reached PropertyDescriptor's constructors, so
	only property(g) answered a bare function.  Reading such an attribute gave
	back the function rather than calling it, which is why
	``__bases__ = property(getbases)'' -- the legacy abstract-class protocol
	CPython's test_isinstance exercises throughout -- looked like a
	non-conforming classinfo and raised TypeError.

	Kept as a builtins method rather than deleted so the 1-argument call site
	resolves exactly as before; only the value it answers changes."

	^ PropertyDescriptor @env1:__new__: fn

]

{ #category : 'Grail-Built-in Functions' }
builtins >> property: fg _: fs [
	"``property(fget, fset)'' through the builtins BoundMethod value."

	^ PropertyDescriptor @env1:__new__: fg _: fs

]

{ #category : 'Grail-Built-in Functions' }
builtins >> property: fg _: fs _: fd [
	"``property(fget, fset, fdel)'' through the builtins BoundMethod value."

	^ PropertyDescriptor @env1:__new__: fg _: fs _: fd

]

{ #category : 'Grail-Built-in Functions' }
builtins >> property: fg _: fs _: fd _: dc [
	"``property(fget, fset, fdel, doc)'' through the builtins BoundMethod value."

	^ PropertyDescriptor @env1:__new__: fg _: fs _: fd _: dc

]

{ #category : 'Grail-Built-in Functions' }
builtins >> repr: anObject [
	"Python builtin repr(x) — fixed-arity fast path.

	``__repr__ = None'' in a class body BLOCKS repr, and CPython says so
	with the ordinary not-callable complaint.  Grail read the attribute,
	found None, and answered it -- so ``repr(x)'' returned the None
	singleton rather than a string, which every caller then treated as
	text."

	| slot |
	slot := [anObject ___pyAttrLoad___: #'__repr__']
		@env0:on: AbstractException do: [:ex |
			"CATCH BROADLY, BUT NEVER A STACK OVERFLOW.  A __repr__ that reprs
			 itself -- test_xml_etree's test_recursive_repr, whose Element's tag
			 is the Element -- recurses through here once per level, so the VM's
			 one-shot AlmostOutOfStack can trip INSIDE this block.  Answering nil
			 for it consumed that warning without reducing depth: the recursion
			 carried on into the Red Zone as an uncatchable ERROR 2502 and took
			 the whole scoring session down (nightly 36136723364, on Linux only,
			 because which frame the trip lands in is set by frame widths).
			 Convert it HERE rather than pass it, for dict>>__eq__:'s reason: a
			 pass leaves conversion to ___recursionGuard___, whose resignalAs:
			 restarts the search at the signal point and so finds this handler
			 again -- which must then let the RecursionError through, as it
			 must one raised by the attribute read itself."
			((ex @env0:isKindOf: AlmostOutOfStack)
				or: [ex @env0:isKindOf: AlmostOutOfStackError]) ifTrue: [
				RecursionError ___signal___:
					'maximum recursion depth exceeded while getting the repr of an object'].
			(ex @env0:isKindOf: RecursionError) ifTrue: [ex @env0:pass].
			ex @env0:return: nil].
	slot == None ifTrue: [
		^ TypeError ___signal___: '''NoneType'' object is not callable'].
	^ anObject __repr__ @env0:___reprResult___

]

{ #category : 'Grail-Built-in Functions' }
builtins >> reversed: aSequence [
	"Python builtin reversed(seq) -- the fixed-arity fast path of a call of the
	reversed TYPE (reversed_iterator class >> ___reversing___:, which has
	CPython's rules)."

	^ reversed_iterator ___reversing___: aSequence

]

{ #category : 'Grail-Built-in Functions' }
builtins >> round: aNumber [
	"Python builtin round(x) — fixed-arity fast path (1-arg form).
	The 2-arg form `round(x, ndigits)` lives at `_round:kw:`.
	__round__ first (CPython protocol): vendored fractions.Fraction
	implements banker's rounding there; the kernel #rounded was an
	uncatchable MNU on PythonInstances.

	Three possible shapes for a type's __round__, tried in order:
	  1. ___round__:kw: -- the VARARGS form Grail's Python-class
	     compiler generates for a user-defined dunder with a keyword/
	     default argument, e.g. fractions.py's
	     ``def __round__(self, ndigits=None)``.  This is NOT dead code
	     (a previous pass here deleted an earlier copy of this check
	     believing no class ever defines it, having only grepped for
	     OTHER call sites of the same selector) -- every Python-source
	     class with a defaulted dunder parameter compiles to exactly
	     this selector, never a bare __round__.
	  2. __round__ -- the plain 0-arg kernel-style dunder (Float, Int,
	     the native AbstractFraction kernel classes).
	  3. neither -- fall back to the kernel's own #rounded.
	whichClassIncludesSelector:environmentId: (not ___respondsTo___:)
	because a small Fraction value is a native GemStone SmallFraction
	under the hood, which -- like AbstractPyInt/AbstractPyFloat's
	kernel siblings -- does NOT descend from Grail's ``object'' root,
	so it does not understand ___respondsTo___: at all
	(MessageNotUnderstood, not just a false answer)."

	((aNumber @env0:class @env0:whichClassIncludesSelector: #'___round__:kw:' environmentId: 1) @env0:notNil)
		ifTrue: [^ aNumber perform: #'___round__:kw:' env: 1 withArguments: { { }. nil }].
	((aNumber @env0:class @env0:whichClassIncludesSelector: #'__round__' environmentId: 1) @env0:notNil)
		ifTrue: [^ aNumber @env0:perform: #'__round__' env: 1].
	"...or a class attribute on the TYPE -- ``C.__round__ = f'', a descriptor
	-- found as CPython's _PyObject_LookupSpecial finds it and bound by the
	descriptor protocol (test_descr test_special_method_lookup)."
	(aNumber ___typeDunder___: #'__round__') @env0:ifNotNil: [:___fn |
		^ aNumber ___callTypeAttr___: ___fn with: #()].
	"An instance of an int or float SUBCLASS wraps its number, and the class
	implements no __round__ for the lookups above to find.  It inherits the
	number's: the kernel's #rounded takes halves away from zero, so
	round(F(2.5)) was 3 (#3849)."
	(self ___wrapsANumber___: aNumber) ifTrue: [^ self round: aNumber @env0:value].
	"A non-number reaches the kernel's #rounded, which it does not understand
	-- an UNCATCHABLE MessageNotUnderstood where CPython raises a perfectly
	ordinary TypeError.  gettext._as_int is built on catching exactly that
	(``try: round(n) / except TypeError:'' is how it rejects a non-integer
	plural value), so the MNU escaped the except clause and killed the test.
	Converted the same way len: converts its own MNU, and worded as CPython
	words it: ``type str doesn't define __round__ method''."
	^ [aNumber @env0:rounded] @env0:on: MessageNotUnderstood do: [:ex |
		TypeError ___signal___: ('type ' @env0:,
			(bytes ___pyTypeNameOf___: aNumber) @env0:,
			' doesn''t define __round__ method')]

]

{ #category : 'Grail-Built-in Functions' }
builtins >> setattr: anObject _: aName _: aValue [
	"Python builtin setattr(obj, name, value).  Dispatches through the
	``__setattr__'' protocol so user overrides intercept (see
	AttributeProtocolTestCase).  Default ``object>>__setattr__:_:''
	falls through to ``___pyAttrStore___:put:'' (instance →
	dynamicInstVarAt:put:; class → env-1 class-side setter).

	Per CPython, setattr returns None regardless of the underlying
	store's internal return — discard whatever __setattr__ yields."
	"THE NAME MUST BE A STRING.  CPython refuses anything else outright,
	and the four here disagreed four different ways -- getattr and delattr
	raised AttributeError (so ``except AttributeError'' swallowed a type
	mistake), hasattr answered False, and setattr SET an attribute under a
	key no attribute lookup would ever produce.  That last one is not a
	missing error at all: it is a silent write to an unreachable slot.  See
	___requireAttrName___:."
	self ___requireAttrName___: aName.

	anObject __setattr__: aName _: aValue.
	^ None

]

{ #category : 'Python-Built-in Functions' }
builtins >> sorted: anIterable [
	"Python builtin sorted(iterable) — fixed-arity fast path."

	| lst iter done sortedArray |
	lst := list ___new___.
	iter := anIterable __iter__.
	done := false.
	[done] @env0:whileFalse: [
		[
			| item |
			item := iter @env0:___nextOrDrained___.
			lst append: item
		] @env0:on: PythonLoopDrained do: [:ex | done := true]
	].
	"GemStone's sort: returns a fresh sorted Array, not the receiver; copy it
	back over the list's slots so sorted() returns a Python list (not an Array,
	which is not a list: isinstance/== against a list literal would fail).
	___stableSortedArray: gives CPython-stable ordering (GemStone's @env0:sort:
	is not stable)."
	sortedArray := lst ___stableSortedArray: nil reverse: false.
	lst @env0:replaceFrom: 1 to: lst @env0:size with: sortedArray startingAt: 1.
	^ lst

]

{ #category : 'Grail-Built-in Functions' }
builtins >> sum: anIterable [
	"Python builtin sum(iterable) — fixed-arity fast path."

	^ self sum: anIterable _: 0

]

{ #category : 'Grail-Built-in Functions' }
builtins >> sum: anIterable _: start [
	"Python ``sum(iterable, start=0)'' two-positional form.

	STRINGS AND BYTES ARE REFUSED, as CPython refuses them: repeated
	concatenation is quadratic, so sum() points at join() instead of
	quietly doing the slow thing.  Grail summed them happily --
	``sum(['a', 'b'], '')'' answered 'ab' where CPython raises."

	| iter total |
	self ___refuseSumStart___: start.
	total := start.
	iter := anIterable __iter__.
	[true] @env0:whileTrue: [
		[
			| item |
			item := iter @env0:___nextOrDrained___.
			total := total __add__: item
		] @env0:on: PythonLoopDrained do: [:ex | ^total].
	].

]

{ #category : 'Grail-Built-in Functions' }
builtins >> type: anObject [
	"Python builtin type(x) — fixed-arity fast path.

	ONE ROUTE for both spellings.  CPython's ``x.__class__ is type(x)'' is an
	invariant, and these two used to disagree for every class receiver:
	__class__ answered the per-class Smalltalk metaclass and this answered the
	canonical ``type'', so the two were never the same object.

	An ordinary class still answers that canonical ``type'' -- object >>
	___pyMetaclass___ ends there -- so ``type(cls) is type'' keeps holding and
	stays consistent with ``isinstance(cls, type)'', which keys off ``isKindOf:
	Behavior''.  What changes is a class that HAS a Python metaclass: an enum
	now answers EnumType, and a ``metaclass='' class answers what it declared.
	The note this replaced said enum and abc carried no Python-level metaclass
	machinery; enum does now, and test_enum asserts it."

	^ anObject ___pyMetaclass___

]

{ #category : 'Grail-Built-in Functions' }
builtins >> type: className _: bases _: namespace [
	"The ordinary three-argument type(), which a literal ``type(name, bases,
	ns)'' compiles to.  It is type's call, not the build: type class >>
	_new:kw: passes it to a more derived metaclass of the bases first, and
	builds with the kw: variant below otherwise."

	^ type _new: { className. bases. namespace } kw: nil

]

{ #category : 'Grail-Built-in Functions' }
builtins >> type: className _: bases _: namespace kw: classKeywords [
	"Python builtin type(name, bases, namespace) — the 3-argument
	metaclass form that builds a class dynamically.  Mirrors the
	compile-time path in ClassDefAst: pick the storage base from
	``bases'' as the Smalltalk superclass, create an anonymous subclass,
	then merge the other Python bases' methods (importlib
	___selectStorageBase___ / ___mergeSecondaryBases___).  An EMPTY
	namespace is supported — e.g. werkzeug's
	``type('WrapperTestResponse', (TestResponse, wrapper), {})''.

	A NON-EMPTY namespace is stored as class attributes below.  That store
	used to RAISE -- ``type('B', (), {'z': 5})'' died with ``'B' object has
	no attribute 'z''' from inside the constructor, so the AttributeError
	escaped the class statement rather than the load, and a Python
	``try/except'' around the read could not catch it because the failure
	had already happened.  The cause was the holder, not the store: a
	class built here has no ``___dynInstVars___'' accessor pair, which is where
	``___pyAttrStore___'' puts a class attribute, and which the compile-time
	path in ClassDefAst emits for every class it builds.  Ensured below."

	| il baseArray storageBase nameSym newClass ownAttrNames orderedKeys slotNames |
	"INSIDE a class statement whose ``metaclass='' is no class, the callable's
	own ``type(name, bases, ns)'' for that class is the type.__new__ the
	statement is waiting for (object class >> ___grailDispatchMetaclassCallable___:):
	it answers the class already built, whose methods and cells the body bound,
	rather than a copy built from the namespace."
	(self ___isCallForClassUnderConstruction___: className) ifTrue: [
		SessionTemps @env0:current @env0:at: #'GrailTypeNewKwargs' put: classKeywords.
		^ [type __new__: type _: className _: bases _: namespace]
			@env0:ensure: [SessionTemps @env0:current
				@env0:removeKey: #'GrailTypeNewKwargs' ifAbsent: [nil]]].
	"VALIDATE FIRST.  type() built a class from almost anything -- a bytes
	name, a list of bases, a mappingproxy namespace, a __slots__ of '42' --
	and every one of those is a TypeError in CPython.  Building instead of
	refusing is not a lenient version of the same thing: the caller asked for
	a class it cannot have, and gets one that is subtly wrong (``type(b'A',
	(), {})'' made a class NAMED 'aByteArray') instead of being told.
	test_builtin test_bad_args and test_bad_slots."
	slotNames := self ___validateTypeArgs___: className bases: bases namespace: namespace.
	"A NON-STRING KEY is legal but warned about, as type_new warns (gh-55664):
	it can never be an attribute name.  A metaclass that adds one before its
	``super().__new__'' arrives here too (test_descr's test_gh55664)."
	((namespace @env0:isKindOf: AbstractDictionary)
		and: [namespace @env0:keys @env0:anySatisfy: [:k | (k @env0:___isPyStr___) @env0:not]])
			ifTrue: [
				| warningsMod |
				warningsMod := (importlib @env1:modules) @env0:at: #warnings ifAbsent: [nil].
				warningsMod ifNotNil: [
					warningsMod
						warn: 'non-string key in the __dict__ of class ' @env0:, className @env0:asString
						_: RuntimeWarning]].
	il := Python @env0:at: #importlib.
	baseArray := Array @env0:withAll: bases.
	"CPython REFUSES to resolve __mro_entries__ here: ``type('Bad', (c,),
	{})'' for a non-class ``c'' that defines the hook raises rather than
	substituting, because type() is the low-level builder and the
	substitution belongs to the class STATEMENT.  types.new_class() is the
	sanctioned way to get it, and resolves the bases before calling type()
	(test_genericclass test_mro_entry_type_call).

	Grail built the class instead, and then died with an UNCATCHABLE
	``does not understand ___dynInstVars___'' -- a Smalltalk error escaping
	Python's except entirely, which is strictly worse than the wrong answer
	it was covering for."
	baseArray @env0:do: [:b |
		((b @env0:isKindOf: Behavior) @env0:not
			and: [(b ___grailMroEntriesMethod___) ~~ nil]) ifTrue: [
				^ TypeError ___signal___:
					'type() doesn''t support MRO entry resolution; use types.new_class()']].
	"The same class twice among the bases is refused as type.__new__ and a
	class statement refuse it (importlib class >> ___refuseDuplicateBases___:):
	``type('X', (A, A), {})'' built a class over A once (test_descr
	test_mro_disagreement)."
	il @env0:___refuseUnacceptableBases___: baseArray.
	il @env0:___refuseDuplicateBases___: baseArray.
	baseArray @env0:isEmpty ifTrue: [ baseArray := { PythonInstance } ].
	storageBase := il @env0:___selectStorageBase___: baseArray.
	"THE SMALLTALK NAME AND THE PYTHON NAME ARE NOW TWO THINGS.

	They used to be one: ___asSmalltalkClassName___ only turns `.' into `_',
	and cls.__name__ read the Smalltalk class name straight back.  That works
	for the names Python programs usually pick and fails for the ones CPython
	explicitly allows -- ``type('42', (), {})'', ``type('', (), {})'' and
	``type('\U0001f40d', (), {})'' are all legal there and all rejected by
	GemStone, which requires an identifier; and ``type('B.A', (), {})''
	silently answered a class whose __name__ was 'B_A'.

	So the class gets a name GemStone will take, and the name the CALLER asked
	for is stored in ___name___ / ___qualname___ -- the same two slots
	``cls.__name__ = ...'' has written since namedtuple needed them, read by
	the same accessors.  test_builtin test_type_name."
	nameSym := self ___smalltalkClassNameFor___: className.
	"``___dynInstVars___'' is the class-side SLOT the class-attribute holder lives in,
	and it is requested here rather than added later because a Smalltalk class's
	instVars are fixed at creation.  ClassDefAst declares it for every class it
	compiles; a class built here did not have it, so ___ensureClassAttrHolder___
	could compile an accessor whose variable did not exist -- a compile failure,
	which installs the codegen-gap STUB, so the store then died with ``Grail
	could not compile this method'' instead of the AttributeError it used to
	give.  ___subclass___: filters the name against the parent's hierarchy, so
	asking for it when a base already declares it is a no-op."
	"A type() call while a module body runs keeps its class across rebuilds of
	that module, as the module's class statements do (importlib class >>
	___builtSubclassOf:..., #1802): the call claims the creation just below.
	That covers a metaclass call and a metaclass that rewrites a class
	statement's bases too, which both come down to this method."
	il @env0:___claimBuiltClass___: className.
	newClass := storageBase ___subclass___: nameSym instVarNames: #()
		classInstVarNames: #('___dynInstVars___').
	"A base whose own ___subclass___: is not Class's leaves the claim untaken;
	it must not fall to whatever class is created next."
	il @env0:___claimBuiltClass___: nil.
	"The mark object >> ___grailIsPythonClass___ reads for a class type()
	built, as ___pyDefinedClass___ is for a class statement's.  It used to
	infer one from the metaclass's OWN ___dynInstVars___ accessor, which a
	class over a Python base inherits instead -- so ``type('V', (B,), {})''
	read as a built-in: its __class__ could not be assigned, and dir(V)
	missed its own __dict__."
	newClass ___compileMethod: '___pyTypeBuiltClass___
	^ true' category: 'Grail-Slots'.
	"Symbols: ___inheritClassAttrs___ compares against ``allInstVarNames'',
	which answers symbols."
	ownAttrNames := IdentitySet @env0:new.
	il @env0:___mergeSecondaryBases___: newClass bases: baseArray.
	"Non-empty namespace: store each binding as a class attribute via
	the polymorphic attribute store (values land in the per-class
	___dynInstVars___ holder, where ___pyAttrLoad___'s class branch finds
	them).  Callables become class attrs too — enough for django's
	``BaseManager.from_queryset(QuerySet)'' (its copied queryset
	methods are invoked through instance attribute dispatch)."
	(namespace @env0:isNil @env0:not and: [namespace @env0:isEmpty @env0:not])
		ifTrue: [
			"The holder a class attribute lands in.  ClassDefAst emits this pair
			for every class it compiles; a class built here never had it, so the
			first store raised out of the constructor.  Same guard PyEnumTypes
			uses for a functional-API enum, which is the other path that builds
			a class without going through ClassDefAst."
			il @env0:___ensureClassAttrHolder___: newClass.
			"Iterated in PYTHON order, not through the Smalltalk protocol:
			``keysAndValuesDo:'' answers a dict's entries in HASH order, so
			``type('C', (), OrderedDict([('b',2),('a',1)]))'' stored a before b
			and the class dict came out in the wrong order -- which bpo-34320
			made CPython preserve and test_builtin's test_namespace_order
			asserts.  The keys are materialised through list() because a
			dict_keys view has no Smalltalk enumeration protocol.

			Falls back to the Smalltalk walk when the namespace is not
			dict-like, so a caller passing something else is unaffected."
			orderedKeys := [list @env1:__new__: (namespace @env1:keys)]
				@env0:on: AbstractException do: [:e | e @env0:return: nil].
			orderedKeys @env0:isNil
				ifFalse: [
					orderedKeys @env0:do: [:k |
						ownAttrNames @env0:add: k @env0:asSymbol.
						self ___typeNamespaceStore___:
								(self ___typeNamespaceValue___: (namespace @env1:__getitem__: k)
									named: k)
							named: k in: newClass].
					"...and the class's __dict__ lists them in it, which the holder
					they land in cannot answer (#3031)."
					newClass ___grailNoteTypeNamespaceOrder___: orderedKeys]
				ifTrue: [
			namespace @env0:keysAndValuesDo: [:k :v |
				ownAttrNames @env0:add: k @env0:asSymbol.
				self ___typeNamespaceStore___: (self ___typeNamespaceValue___: v named: k)
					named: k in: newClass
			]]
		].
	"No parent-value copy: a class attribute is a holder entry read through a
	getter that walks the superclass chain, so ``type('WrapperTestResponse',
	(TestResponse, Response), {})'' reads ``Response.implicit_sequence_conversion''
	off Response, and ``type('Derived', (Base,), {'kind': 'derived'})'' keeps its
	own namespace store because nothing overwrites it afterwards
	(docs/Class_Attribute_Single_Home.md)."
	"EVERY CLASS CARRIES A __doc__, which is how CPython makes an undocumented
	class answer None rather than inheriting its base's docstring:

	    class Base: 'bdoc'
	    class Sub(Base): pass
	    Sub.__doc__        -- None, not 'bdoc'

	ClassDefAst emits a __doc__ accessor for every class the class STATEMENT
	builds, so those have been right all along.  A class built here had no
	entry and no accessor, so the read fell through to object>>__doc__ and
	every one of them claimed object's own docstring -- ``The base class of
	the class hierarchy...'' -- whatever the caller passed in the namespace.
	test_builtin test_type_doc."
	"THE NAME THE CALLER ASKED FOR, kept beside the Smalltalk one.  Stored even
	when the two agree: the accessors read ___name___ when it is set and fall
	back to the Smalltalk class otherwise, so writing it unconditionally is
	what makes the answer independent of how the Smalltalk name was derived.
	A namespace that supplies __qualname__ has already been copied above, so
	it wins -- CPython's rule."
	il @env0:___ensureClassAttrHolder___: newClass.
	newClass ___classHolderAttrStore___: #'___name___' put: className.
	(ownAttrNames @env0:includes: #'__qualname__') ifFalse: [
		newClass ___classHolderAttrStore___: #'___qualname___' put: className].
	(ownAttrNames @env0:includes: #'__doc__') ifFalse: [
		"ENSURE THE HOLDER FIRST.  The namespace-copy loop above ensures it, but
		only on the branch it takes when the namespace is NON-EMPTY -- and the
		class that most needs a __doc__ entry is ``type('A', (), {})'', whose
		namespace is empty.  Without this the store fell through
		___pyAttrStore___ to its ``no ___dynInstVars___'' arm and raised
		``cannot set '__doc__' attribute of immutable type 'A''', which broke
		type() outright.

		Marked as a namespace store, as ___typeNamespaceStore___:named:in:
		marks the namespace's own entries: CPython's type_new sets this one
		in the type's dict, so a metaclass __setattr__ never sees it (#3180)."
		il @env0:___ensureClassAttrHolder___: newClass.
		newClass ___grailApplyingTypeNamespaceDo___: [
			newClass ___pyAttrStore___: #'__doc__' put: None]].
	"__module__ comes from the CALLER, not from the bases.  CPython's type_new
	stamps it from ``PyEval_GetGlobals()['__name__']'' whenever the namespace
	did not supply one, and a class statement always supplies one -- so this
	fires exactly for a hand-written ``type('X', (), {})''.

	Without it the class had NO __module__ at all, which reads two different
	ways depending on the bases and neither of them is right:

	    type('X', ())        .__module__   -- AttributeError
	    type('X', (Base,))   .__module__   -- a raw Smalltalk nil, leaked into
	                                          Python as <UndefinedObject ...>

	The second is the worse one: the base's accessor pair is inherited but the
	subclass's own slot was never set, so the read succeeds and answers
	something no Python code can handle.  It also decides repr -- a class with
	no module reprs as ``<class 'X'>'' where CPython says ``<class 'mod.X'>''.

	Asked ONLY when the namespace omitted it, because the answer costs a stack
	capture (see importlib>>___callerModuleName___), and nil is left alone: no
	identifiable caller module is exactly CPython's ``globals had no __name__''
	case, where it stamps nothing."
	((namespace @env0:isNil @env0:not
		and: [namespace @env0:includesKey: '__module__'])
		@env0:or: [ownAttrNames @env0:includes: #'__module__']) ifFalse: [
			| modName |
			modName := il @env1:___callerModuleName___.
			modName @env0:notNil ifTrue: [
				il @env0:___ensureClassAttrHolder___: newClass.
				"WRITTEN TO THE HOLDER DIRECTLY, not through ___pyAttrStore___.
				A ``__module__'' store now clears ``__firstlineno__'' (CPython's
				rule -- a class that claims a different module has no valid
				recorded line), and this is type() filling in a DEFAULT, not a
				caller moving the class.  Routing it through the store made
				``type('A', (), {'__firstlineno__': 42})'' lose the entry it
				had just been given."
				newClass ___classHolderAttrStore___: #'__module__' put: modName]].
	"``type(name, bases, ns)'' IS type.__new__, so a ``__classcell__'' in the
	namespace binds here on the same terms as in a class statement -- and is
	REFUSED when it already points at another class.  test_super
	test___classcell___wrong_cell is precisely that: a metaclass builds a second
	class from the namespace it was handed, whose cell is by then filled with
	the first, and re-pointing it would leave the first class's methods reading
	the second."
	newClass @env1:___grailApplyClassCell___: namespace.
	"A FUNCTION from the namespace must be reachable by a self-send, which a
	class attribute is not -- see ___grailInstallAttrFunctionForwarder___:value:."
	ownAttrNames @env0:do: [:k |
		[newClass ___grailInstallAttrFunctionForwarder___: k
			value: (newClass ___classAttrOwnOrInherited___: k)]
				@env0:on: AbstractException do: [:ex |
					(ex @env0:isKindOf: AlmostOutOfStackError) ifTrue: [ex @env0:pass].
					ex @env0:return: nil]].
	"__slots__ HANDED TO type() GETS ITS ACCESSORS, as the class statement's
	do: ClassDefAst emits ___grailInstallInferredSlots___:declared:... at the
	end of every class build, and a class built here never had the line.  So a
	declared slot had no storage of its own, and under a STRICT slotted base
	(``__slots__ = ()'') the store was refused and the read raised -- which is
	every ``@dataclass(slots=True)'' over such a base, since CPython's
	dataclasses rebuilds the class through type(): annotated_types' Predicate,
	and pydantic with it.  Names as type() accepted them above; the value is
	not read again, since a generator would be spent (#2722)."
	slotNames == nil ifFalse: [newClass ___grailLayOutSlots___: slotNames bases: bases].
	"...and with no __slots__ at all a class has a __dict__ whatever its bases
	declare -- the class statement's mirror rule (ClassDefAst), which type()
	did not apply: ``type('U', (Empty,), {})'' over ``__slots__ = ()'' could
	take no attribute (#1658)."
	((namespace isNil or: [((namespace @env1:__contains__: '__slots__') ___isTruthy___) @env0:not])
		and: [newClass ___pyInheritsStrictSlots___]) ifTrue: [
			newClass ___compileMethod: '___pySlotsStrict___
	^ false' category: 'Grail-Slots'].
	"PEP 487, WHICH type() RUNS AND THIS DID NOT.  CPython fires both halves
	from type.__new__ -- __set_name__ over the namespace, then
	__init_subclass__ on the nearest base that defines one -- so a class built
	dynamically got neither, while the identical class STATEMENT got both.
	Measured: ``type('X', (Base,), {})'' left Base's hook unrun and a
	descriptor in the namespace never learned its own name.

	The class statement reaches these through ___pyClassDefined___:, the
	METACLASS hook, which is deliberately not sent here: one of its steps
	belongs to a class statement (an __orig_bases__ stash left in SessionTemps
	by the PEP 560 sole-base path, which type() refuses to take).  Sending it
	would let a stash belonging to some earlier class statement land on this
	class.  So the steps type() does need -- the two PEP 487 halves and the
	attr-method shadow install -- are sent directly.

	``classKeywords'' are CPython's ``type(name, bases, ns, **kwds)'' -- the
	3.6+ form, forwarded to __init_subclass__ exactly as a class header's
	keywords are.  nil for the ordinary three-argument call."
	"THE METACLASS IS SETTLED FIRST.  ``type.__new__(M, name, bases, ns)''
	builds a class whose type IS M before either PEP 487 half runs, so an
	__init_subclass__ asking ``type(cls)'' sees M -- typing's
	_generic_init_subclass allows ``Generic'' among a TypedDict's bases only
	when type(cls) is _TypedDictMeta.  type >> __new__:_:_:_: and a direct
	metaclass call leave M here for the one class they are about to build."
	(SessionTemps @env0:current @env0:at: #'GrailTypeBuildMetaclass' otherwise: nil)
		@env0:ifNotNil: [:m |
			SessionTemps @env0:current @env0:removeKey: #'GrailTypeBuildMetaclass'.
			newClass @env1:___grailSetMetaclass___: m].
	"THE ATTR-METHOD SHADOWS, the third step of ___pyClassDefined___: and the
	one this did need (#1526).  type() stores the WHOLE namespace as class
	attributes -- a def a class statement would compile to a method arrives here
	as a function value -- so a builtin base's own implementation, which sends
	its method directly, never saw the override: datetime ran tzinfo's default
	utcoffset under a tz class built by six.add_metaclass, as every
	python-dateutil one is.  ___grailInstallAttrMethodShadows___: compiles a
	forwarder for each inherited selector a callable here shadows, exactly as
	it does for a class body's assignments.  Sent directly, like the two PEP
	487 halves below and for the reason given above."
	newClass @env1:___grailInstallAttrMethodShadows___: ownAttrNames @env0:asArray.
	"...and its first: a base's ``self.m = f'' over a method of this class."
	newClass @env0:___grailNoteOverridingStores___.
	"A TUPLE SUBCLASS given as the bases is what __bases__ answers, the very
	object: CPython stores the argument (test_types'
	test_tuple_subclass_as_bases).  Behavior >> __bases__ reads it back."
	((bases @env0:class ~~ tuple) and: [bases @env0:isKindOf: tuple]) ifTrue: [
		[(newClass @env0:perform: #'___dynInstVars___' env: 1)
			@env0:dynamicInstVarAt: #'___basesObject___' put: bases]
				@env0:on: AbstractException do: [:ex | ex @env0:return: nil]].
	newClass @env0:___grailMarkDataDescriptors___.
	newClass @env1:___invokeSetNameHooks___: ownAttrNames @env0:asArray.
	newClass @env1:___grailInitSubclass___: classKeywords.
	^ newClass

]

{ #category : 'Grail-Built-in Functions' }
builtins >> vars [
	"vars() with no argument reached as a VALUE: ``builtins.vars()'', a call
	through an alias, or a module's own ``def vars'' called before it is bound
	(#2374).  A direct ``vars()'' never comes here -- CallAst compiles it to
	locals() -- so this used to answer the vars function itself.

	CPython's vars() with no argument IS locals(): the CALLING frame's names,
	found as locals finds them."

	| frame answer |

	frame := BaseException @env0:___liveFrameChain___.
	[(frame @env0:~~ nil) and: [(frame @env0:~~ None) and: [
		((sys @env0:___instance___) @env1:___frameName___: frame) @env0:= 'vars']]]
		whileTrue: [frame := frame @env0:dynamicInstVarAt: #'f_back'].
	((frame @env0:== nil) or: [frame @env0:== None]) ifTrue: [
		^ RuntimeError ___signal___: 'vars(): no current frame'].
	answer := frame f_locals.
	(answer @env0:isKindOf: PyFrameLocals) ifTrue: [^ answer ___snapshot___].
	^ answer

]

{ #category : 'Grail-Built-in Functions' }
builtins >> vars: anObject [
	"Python builtin vars(obj) — the instance namespace as a fresh
	dict: dynamic instVars plus non-nil named instVars (nil means
	unbound in Grail); module/dict-backed receivers also contribute
	their dict entries.  The zero-arg vars() is rewritten to locals()
	at compile time (CallAst), matching CPython's equivalence."

	| d inferredPairs hidden |
	"Reject receivers that cannot carry attributes BEFORE touching the
	dynamic-instVar API — signaling from inside an on:Error handler
	around dynamicInstVarPairs on a special (immediate) object loops
	the signal machinery into AlmostOutOfStack."
	((anObject == nil)
		or: [(anObject == None)
		or: [(anObject isKindOf: Number)
		or: [(anObject isKindOf: Boolean)
		or: [(anObject isKindOf: CharacterCollection)
		or: [(anObject @env0:class @env0:isPointers) @env0:not]]]]]) ifTrue: [
		TypeError ___signal___: 'vars() argument must have __dict__ attribute'].
	"A WHEEL'S OWN OBJECT OR TYPE answers __dict__ in C -- a type's is a
	read-only view of its own entries -- and one with none is CPython's
	TypeError.  It fell to the instance-variable scan below, which listed
	the proxy's Smalltalk slots (cPtr, typeName, ...).

	SO DOES A FUNCTION OR A METHOD, whichever of Grail's three classes it is:
	the scan listed a block's kernel fields (_method, staticLink, ...) or the
	handle's selectors, and for a block not one attribute (#3618)."
	((anObject ___respondsTo___: #'___grailForeignTypeCheck___:subclass:')
		or: [(anObject isKindOf: ExecBlock)
		or: [(anObject isKindOf: BoundMethod)
		or: [anObject isKindOf: UnboundMethod]]]) ifTrue: [ | missing found |
		missing := false.
		found := [anObject ___pyAttrLoad___: #'__dict__']
			@env0:on: AttributeError do: [:ex | missing := true. ex @env0:return: nil].
		missing ifTrue: [TypeError ___signal___: 'vars() argument must have __dict__ attribute'].
		^ found].
	"A Python class that defines __dict__ ITSELF -- a property, typically --
	is asked for it: CPython's vars() is ``obj.__dict__'' through the
	attribute protocol, so the property runs (and may raise).  FastAPI's
	jsonable_encoder tells an unserializable object by exactly that raise
	(test_jsonable_encoder test_encode_unsupported)."
	((anObject @env0:isKindOf: Behavior) not and: [(anObject isKindOf: module) not]) ifTrue: [
		(anObject @env0:class @env0:whichClassIncludesSelector: #'__dict__' environmentId: 1)
			@env0:ifNotNil: [:owner |
				(owner @env0:includesSelector: #'___pyDefinedClass___' environmentId: 1)
					ifTrue: [^ anObject ___pyAttrLoad___: #'__dict__']]].
	"vars(module) IS the module's __dict__ in CPython -- a LIVE mapping.
	Return the PyModuleDict view (same object semantics as globals()
	inside the module) instead of a snapshot that would drop writes."
	(anObject isKindOf: module) ifTrue: [
		^ (Python @env0:at: #'PyModuleDict') @env0:on: anObject].
	"vars(cls) IS cls.__dict__ in CPython -- the class's own namespace as a
	mappingproxy.  The generic walk below enumerates the receiver's instVars,
	and a class's instVars are its METACLASS's slots: the kernel's ``name'',
	``format'', ``methDicts'', ...  While a class attribute was a classInstVar
	that walk happened to list the class body's names among the kernel ones;
	now that class attributes live in the per-class holder
	(docs/Class_Attribute_Single_Home.md) it would list only the kernel slots.
	Route to the class __dict__ read, which assembles the namespace from the
	holder, the accessor pairs, the class's own methods and the session
	overlay (object >> ___classDict___)."
	(anObject isKindOf: Behavior) ifTrue: [
		^ anObject ___pyAttrLoad___: #'__dict__'].
	"A TYPE THAT SUPPLIES ITS OWN __dict__ decides the answer, because vars(obj)
	IS obj.__dict__ in CPython -- not an enumeration that usually agrees with
	it.  The walk below reads the receiver's instVars, so a class whose
	__dict__ is a property or any other descriptor was ignored entirely and
	vars() answered {} while ``obj.__dict__'' answered the property's value.

	    class C:
	        def getDict(self): return {'a': 2}
	        __dict__ = property(fget=getDict)

	Gated on the type DECLARING the name, not on the attribute being readable:
	every object can be asked for __dict__ and ordinary ones fall through
	___pyAttrLoad___ to a synthesized view or a method wrap, so reading it
	unconditionally would replace the walk for every receiver -- and hand back
	a callable for the ones that have no view.  test_builtin test_vars."
	((anObject @env0:class @env1:___dynamicClassAttr___: #'__dict__') @env0:notNil)
		ifTrue: [^ anObject ___pyAttrLoad___: #'__dict__'].
	"An instance of a STRICT-slots class has no __dict__ at all, so vars()
	refuses it as CPython does; the walk below answered {} -- or the slot
	values -- instead.  Strict, not merely slotted: a slotted class under a
	plain base still has a __dict__ (cached_property asks the same thing).
	test_statistics test_slots: ``vars(NormalDist(300, 23))''."
	(anObject ___respondsTo___: #'___pySlotsStrict___') ifTrue: [
		anObject ___pySlotsStrict___ ifTrue: [
			^ TypeError ___signal___: 'vars() argument must have __dict__ attribute']].
	"An EXCEPTION is a kernel object whose named instVars are GemStone's own
	(gsNumber, gsResumable, gsStack, ...): the walk below listed them all,
	stack included, where CPython answers only what Python code stored.
	BaseException >> __dict__ is that view."
	(anObject isKindOf: BaseException) ifTrue: [^ anObject __dict__].
	"AN INSTANCE OF A PYTHON CLASS answers the LIVE view ``obj.__dict__''
	answers, because vars(obj) IS obj.__dict__.  The snapshot below dropped
	every write made through it: ``vars(self).update(name=...)'' is how a
	class whose __setattr__ refuses stores initialises itself
	(importlib.metadata's EntryPoint), and ``vars(res).update(vars(orig))''
	how one copies another's state (its _adapters.Message) -- both were
	silently lost (#1657).  The walk stays for kernel objects, which have no
	such view."
	(anObject @env0:class ___grailIsPythonClass___) ifTrue: [
		^ anObject ___pyAttrLoad___: #'__dict__'].
	d := dict ___new___.
	(anObject isKindOf: SymbolDictionary) ifTrue: [
		anObject @env0:keysDo: [:k |
			d __setitem__: k @env0:asString @env0:asUnicodeString _: (anObject @env0:at: k)]].
	"INFERRED slots (GRAIL_INFERRED_SLOTS) first, under their Python names --
	they are instance attributes -- then the dynamic instVars."
	inferredPairs := anObject ___pyInferredSlotPairs___.
	1 @env0:to: inferredPairs @env0:size @env0:by: 2 do: [:i |
		d __setitem__: ((inferredPairs @env0:at: i) @env0:asString @env0:asUnicodeString)
			_: (inferredPairs @env0:at: i @env0:+ 1)].
	"An object's IMPLEMENTATION state is no attribute of it (object >>
	___pyHiddenStateNames___), here as in __getstate__: a str subclass's
	instance holding a lone surrogate (PyStrSurrogate class >> ___twinFor___:)
	listed its 'codePoints' beside the attributes its __new__ set."
	hidden := (anObject ___respondsTo___: #'___pyHiddenStateNames___')
		ifTrue: [anObject ___pyHiddenStateNames___]
		ifFalse: [#()].
	"A dynamic instVar named like a SET slot is a promotion leftover: the slot
	is the home the read answers from, so it is reported once, above."
	(anObject @env0:dynamicInstanceVariables) @env0:do: [:nm | | shadowed |
		shadowed := hidden @env0:includes: nm.
		1 @env0:to: inferredPairs @env0:size @env0:by: 2 do: [:i |
			(inferredPairs @env0:at: i) == nm ifTrue: [shadowed := true]].
		shadowed ifFalse: [
			d __setitem__: (nm @env0:asString @env0:asUnicodeString)
				_: (anObject @env0:dynamicInstVarAt: nm)]].
	(anObject @env0:class @env0:allInstVarNames) @env0:doWithIndex: [:nm :i |
		| v |
		v := anObject @env0:instVarAt: i.
		"An inferred slot's ``___slot_x___'' instVar was already reported above
		under its Python name; skip the raw spelling.  Everything else is
		reported as before."
		(v == nil or: [(hidden @env0:includes: nm) or: [inferredPairs @env0:size @env0:> 0
				and: [(nm @env0:asString @env0:size @env0:> 11)
				and: [(nm @env0:asString @env0:copyFrom: 1 to: 8) @env0:= '___slot_'
				and: [inferredPairs @env0:includes:
					(nm @env0:asString @env0:copyFrom: 9 to: nm @env0:asString @env0:size @env0:- 3) @env0:asSymbol]]]]]) ifFalse: [
			d __setitem__: (nm @env0:asString @env0:asUnicodeString) _: v]].
	^ d

]
