from __future__ import annotations

x: int = 1

try:
    __annotate__
    BARE = 'bound'
except NameError:
    BARE = 'NameError'
