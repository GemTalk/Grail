"""A failing store or delete is blamed on its TARGET.

When ``h.absent = 1`` raises, CPython's traceback position is ``h.absent``:
STORE_ATTR, STORE_SUBSCR, DELETE_ATTR and DELETE_SUBSCR carry the target's
location.  Grail blamed whatever position the statement held at the time:
the whole line on one arm and the right-hand side on the other for a plain
store, the receiver alone for ``h.absent += 1``, the iterable for
``for h.absent in ...`` (#3086).

An augmented assignment has three operations, blamed separately: the LOAD
and the STORE on the target, the OPERATION on the whole statement.

Each position is (first line, last line, start column, end column), the
lines counted from the function's ``def`` so the file can move.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import contextlib
import sys
import traceback


class H:
    __slots__ = ('present',)


class Refuses:
    def __setattr__(self, name, value):
        raise AttributeError(name)

    def __delattr__(self, name):
        raise AttributeError(name)


class ReadOnly:
    @property
    def p(self):
        return 1


def position(fn):
    """The position of the innermost frame that is not Refuses' own raise."""
    try:
        fn()
    except Exception as e:
        frames = [f for f in traceback.extract_tb(e.__traceback__)
                  if f.name not in ('__setattr__', '__delattr__')]
        f = frames[-1]
        first = fn.__code__.co_firstlineno
        return (f.lineno - first, f.end_lineno - first, f.colno, f.end_colno)
    return 'no exception'


def rendered(fn):
    try:
        fn()
    except Exception as e:
        return traceback.format_tb(e.__traceback__)[-1].splitlines()[1:]
    return 'no exception'


def attribute_store():
    h = H()
    h.absent = 1


def attribute_store_of_a_call():
    h = H()
    h.absent = len('ab')


def attribute_store_whose_value_raises():
    h = H()
    h.present = 1 / 0


def attribute_store_refused_by_setattr():
    r = Refuses()
    r.anything = 1


def attribute_store_on_self():
    class C(Refuses):
        def set(self):
            self.anything = 1
    C().set()


def attribute_store_chained():
    h = H()
    x = [0]
    h.absent = x[0] = 2


def attribute_store_in_a_tuple():
    h = H()
    h.present, h.absent = 1, 2


def attribute_store_across_lines():
    h = H()
    (h
     .absent) = 1


def class_change():
    h = H()
    h.__class__ = int


def attribute_delete():
    h = H()
    del h.absent


def attribute_delete_across_lines():
    h = H()
    del (h
         .absent)


def attribute_delete_refused_by_delattr():
    r = Refuses()
    del r.anything


def augmented_attribute_load():
    h = H()
    h.absent += 1


def augmented_attribute_operation():
    h = H()
    h.present = 'a'
    h.present += 1


def augmented_attribute_store():
    r = ReadOnly()
    r.p += 1


def augmented_attribute_on_self():
    class C:
        __slots__ = ('present',)

        def bump(self):
            self.absent += 1
    C().bump()


def subscript_store():
    d = ()
    d[0] = 1


def subscript_delete():
    d = ()
    del d[0]


def augmented_subscript_load():
    d = {}
    d['k'] += 1


def augmented_subscript_operation():
    d = {'k': 'a'}
    d['k'] += 1


def augmented_subscript_store():
    d = (1,)
    d[0] += 1


def for_target():
    h = H()
    for h.absent in [1]:
        pass


def with_target():
    h = H()
    with contextlib.nullcontext(1) as h.absent:
        pass


# A def's FIRST statement: no earlier statement left a span for the text
# arm's traceback reader to start from.
def delete_as_the_first_statement(h=H()):
    del h.absent


def augmented_assignment_as_the_first_statement(d={}):
    d['k'] += 1


# A comprehension's target (``[0 for h.absent in xs]``) is stored the same
# way, but every exception inside a comprehension is blamed on its first
# iterable (#3161), which hides the store's position.


CASES = [
    attribute_store,
    attribute_store_of_a_call,
    attribute_store_whose_value_raises,
    attribute_store_refused_by_setattr,
    attribute_store_on_self,
    attribute_store_chained,
    attribute_store_in_a_tuple,
    attribute_store_across_lines,
    class_change,
    attribute_delete,
    attribute_delete_across_lines,
    attribute_delete_refused_by_delattr,
    augmented_attribute_load,
    augmented_attribute_operation,
    augmented_attribute_store,
    augmented_attribute_on_self,
    subscript_store,
    subscript_delete,
    augmented_subscript_load,
    augmented_subscript_operation,
    augmented_subscript_store,
    for_target,
    with_target,
    delete_as_the_first_statement,
    augmented_assignment_as_the_first_statement,
]

RESULTS = {fn.__name__: position(fn) for fn in CASES}

# What the reader sees: the target underlined, where a whole-line span is not.
RESULTS['attribute store, rendered'] = rendered(attribute_store)
RESULTS['augmented operation, rendered'] = rendered(augmented_attribute_operation)


EXPECTED = {
    'attribute_store': (2, 2, 4, 12),
    'attribute_store_of_a_call': (2, 2, 4, 12),
    'attribute_store_whose_value_raises': (2, 2, 16, 21),
    'attribute_store_refused_by_setattr': (2, 2, 4, 14),
    'attribute_store_on_self': (3, 3, 12, 25),
    'attribute_store_chained': (3, 3, 4, 12),
    'attribute_store_in_a_tuple': (2, 2, 15, 23),
    'attribute_store_across_lines': (3, 3, 6, 12),
    'class_change': (2, 2, 4, 15),
    'attribute_delete': (2, 2, 8, 16),
    'attribute_delete_across_lines': (3, 3, 10, 16),
    'attribute_delete_refused_by_delattr': (2, 2, 8, 18),
    'augmented_attribute_load': (2, 2, 4, 12),
    'augmented_attribute_operation': (3, 3, 4, 18),
    'augmented_attribute_store': (2, 2, 4, 7),
    'augmented_attribute_on_self': (5, 5, 12, 23),
    'subscript_store': (2, 2, 4, 8),
    'subscript_delete': (2, 2, 8, 12),
    'augmented_subscript_load': (2, 2, 4, 10),
    'augmented_subscript_operation': (2, 2, 4, 15),
    'augmented_subscript_store': (2, 2, 4, 8),
    'for_target': (2, 2, 8, 16),
    'with_target': (2, 2, 38, 46),
    'delete_as_the_first_statement': (1, 1, 8, 16),
    'augmented_assignment_as_the_first_statement': (1, 1, 4, 10),
    'attribute store, rendered': ['    h.absent = 1', '    ^^^^^^^^'],
    'augmented operation, rendered': ['    h.present += 1'],
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
