"""A package of the app's own, imported by upgrade_app, for
tests/scripts/run_grail_upgrade_test.sh.

Shaped like CPython's asyncio: ``events'' imports a sibling, and ``base'' takes
a class from ``events'' as it is defined, so ``events'' runs only when the
package has started first. The package itself needs upgrade_wire, which sorts
after it: an install's redeploy (scripts/redeployModules.gs) cannot rebuild it
on the first pass, nor ``events'' on its own, and the second pass rebuilds
``events'' with the package. It must not then report ``events'' as failed.
"""
import upgrade_wire

from .base import Server
from .events import AbstractServer


def served():
    return [upgrade_wire.wired(Server().port()), issubclass(Server, AbstractServer)]
