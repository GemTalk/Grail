# CPython defines WeakSet here so that abc.py can load it before anything else.
# GRAIL: weakref defines it (its comment says why) and imports nothing that
# needs abc, so abc.py loads it from there.

from weakref import WeakSet

__all__ = ['WeakSet']
