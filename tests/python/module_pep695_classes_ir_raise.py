"""Helper for module_pep695_classes_ir.py: a module whose PEP 695 class
statement raises at import, chosen by the importer through
GRAIL_PEP695_FIXTURE_RAISE.  Each shape is an uncaught error walked to the
importer: out of the class body, out of a decorator, out of a base, and the
class naming itself as its base (``class C[T](C)'', which reads the earlier
C: the annotation scope does not bind the class's name)."""
import os

WHAT = os.environ.get('GRAIL_PEP695_FIXTURE_RAISE', '')


def bad(cls):
    raise ValueError('decorator')  # @deco_raise


def bad_base():
    raise KeyError('base')  # @base_raise


if WHAT == 'body':
    class InBody[T]:  # @body_class
        x = 1
        raise KeyError('body')  # @body_raise

if WHAT == 'decorator':
    @bad  # @deco_line
    class Decorated[T]:
        pass

if WHAT == 'base':
    class FromBase[T: int](  # @base_class
            bad_base()):  # @base_call
        pass

if WHAT == 'self_base':
    class Same:
        def f(self):
            return 'S1'

    class Same[T](Same):
        def f(self):
            return 'S2>' + super().f()

    raise LookupError(Same().f())  # @self_raise
