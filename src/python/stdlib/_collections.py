"""The types CPython writes in C and keeps in _collections.

Grail writes them in collections, so this names them for a program that asks
for the C module, as CPython's tests do to find the C versions.
"""

from collections import (OrderedDict, defaultdict, deque, _count_elements,
                         _deque_iterator, _tuplegetter)
