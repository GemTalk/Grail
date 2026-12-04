"""Helper for module_nested_classes_ir.py: a module whose NESTED class
statements raise at import, chosen by the importer through
GRAIL_NESTED_CLASSES_FIXTURE_RAISE.  Each shape is an uncaught error out of
the body of a class in a module-level compound statement, walked to the
importer."""
import os

WHAT = os.environ.get('GRAIL_NESTED_CLASSES_FIXTURE_RAISE', '')
SEEN = 'GRAIL_NESTED_CLASSES_FIXTURE_SEEN'


def seen(what):
    # A failed import drops the module, so what ran on the way out is kept
    # where the importer can read it.
    os.environ[SEEN] = os.environ.get(SEEN, '') + what + ' '


class Ctx:
    def __enter__(self):
        return self

    def __exit__(self, t, v, tb):
        seen('exit:%s' % (t.__name__ if t else None))
        return False


if WHAT == 'if':
    class InIf:  # @raise_if_class
        x = 1
        raise KeyError('if')  # @raise_if

for k in range(3):
    class InLoop:  # @raise_loop_class
        if WHAT == 'loop' and k == 2:
            raise IndexError('loop')  # @raise_loop

with Ctx():
    class InWith:  # @raise_with_class
        if WHAT == 'with':
            raise RuntimeError('with')  # @raise_with

try:
    class InTry:  # @raise_try_class
        if WHAT == 'try':
            raise LookupError('try')  # @raise_try
finally:
    seen('finally')
