"""Helper for module_class_frames_ir.py: a module whose class statements raise
at import, chosen by the importer through RAISE_WHAT.  Each shape is an
uncaught error out of a MODULE-LEVEL class statement, walked to the importer."""
import os

WHAT = os.environ.get('GRAIL_FRAMES_FIXTURE_RAISE', '')


class Fine:
    pass


class BodyRaises:  # @class_body_raises
    x = 1
    if WHAT == 'body':
        raise KeyError('body')  # @raise_body


class Meta(type):
    def __new__(mcls, name, bases, ns):
        if WHAT == 'meta' and name == 'Built':
            raise ValueError('meta')  # @raise_meta
        return super().__new__(mcls, name, bases, ns)


class Built(metaclass=Meta):  # @class_built
    pass


def method_raises():
    raise TypeError('method')  # @raise_method


class CallsAMethod:  # @class_calls
    if WHAT == 'call':
        method_raises()  # @call_method
