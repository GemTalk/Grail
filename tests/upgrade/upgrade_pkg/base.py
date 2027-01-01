"""See upgrade_pkg/__init__.py."""
from . import events


class Server(events.AbstractServer):
    def port(self):
        return events.helpers.DEFAULT_PORT
