"""See upgrade_pkg/__init__.py."""
from . import helpers


class AbstractServer:
    def port(self):
        raise NotImplementedError
