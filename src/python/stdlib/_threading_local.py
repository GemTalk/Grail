"""Thread-local objects.

GRAIL ADAPTATION: CPython's module is a second, pure-Python threading.local,
for an interpreter built without ``_thread._local``.  It works by swapping the
object's ``__dict__`` for the calling thread's on every access, and a Grail
object's attributes are not kept in a dict that can be swapped.  threading.local
has the same behaviour, so it is the one class here too.
"""

from threading import local

__all__ = ["local"]
