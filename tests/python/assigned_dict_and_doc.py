"""__dict__ and __doc__ bound by an assignment in a class body, read through an
instance, over each built-in base.

EXPECTED is CPython 3.14's: run this file under it to check.
"""
r = {}


def says(call, *args):
    try:
        return call(*args)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class Getter:
    def __get__(self, instance, owner=None):
        return ('got', instance is None, owner.__name__)


def reads(obj):
    """Each read twice, and as a method's own self.x: the ways a read compiles."""
    return [says(lambda: obj.__dict__), says(lambda: obj.__dict__),
            says(getattr, obj, '__dict__'), says(vars, obj), says(obj.own_dict),
            says(lambda: obj.__doc__), says(lambda: obj.__doc__),
            says(getattr, obj, '__doc__'), says(obj.own_doc)]


a_dict = property(lambda self: {'a': 3})
a_doc = property(lambda self: 'doc')

for base in (object, int, str, tuple, list, dict, set, float, bytes, frozenset,
             Exception, bytearray, complex):
    class Methods(base):
        def own_dict(self):
            return self.__dict__

        def own_doc(self):
            return self.__doc__

    class Property(Methods):
        __dict__ = a_dict
        __doc__ = a_doc

    class Below(Property):
        pass

    class Redocumented(Property):
        __doc__ = 'text'

    class Descriptor(Methods):
        __dict__ = Getter()
        __doc__ = Getter()

    class Plain(Methods):
        __dict__ = 5
        __doc__ = 6

    class Text(Methods):
        __doc__ = 'text'

    class BelowText(Text):
        pass

    class Decorated(Methods):
        @property
        def __dict__(self):
            return {'x': 1}

        @property
        def __doc__(self):
            return 'decorated'

    class BelowDecorated(Decorated):
        pass

    class TwoBelow(BelowDecorated):
        pass

    class TextOverDecorated(Decorated):
        __doc__ = 'text'

    class PropertyOverDecorated(Decorated):
        __dict__ = a_dict
        __doc__ = a_doc

    class DecoratedAgain(BelowDecorated):
        @property
        def __doc__(self):
            return 'again'

    Made = type('Made', (Methods,), {'__dict__': a_dict, '__doc__': a_doc})
    for cls in (Property, Below, Redocumented, Descriptor, Plain, Text, BelowText,
                Decorated, BelowDecorated, TwoBelow, TextOverDecorated,
                PropertyOverDecorated, DecoratedAgain, Made):
        answers = reads(cls())
        if cls in (Text, BelowText):
            answers = [dict(a) for a in answers[:5]] + answers[5:]
        # The same answer every time is one answer.
        first, last = answers[:5], answers[5:]
        r['%s %s' % (base.__name__, cls.__name__)] = (
            first[0] if all(a == first[0] for a in first) else first,
            last[0] if all(a == last[0] for a in last) else last)
    r[base.__name__ + ' itself'] = says(lambda: base().__doc__ == base.__doc__)
    r[base.__name__ + ' classes'] = (Below.__doc__, Redocumented.__doc__, Descriptor.__doc__,
                                     Plain.__doc__, Plain.__dict__['__dict__'], BelowText.__doc__,
                                     Property.__doc__ is a_doc, Made.__doc__ is a_doc)

EXPECTED = {
    'object Property':
        ({'a': 3}, 'doc'),
    'object Below':
        ({'a': 3}, None),
    'object Redocumented':
        ({'a': 3}, 'text'),
    'object Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'object Plain':
        (5, 6),
    'object Text':
        ({}, 'text'),
    'object BelowText':
        ({}, None),
    'object Decorated':
        ({'x': 1}, 'decorated'),
    'object BelowDecorated':
        ({'x': 1}, None),
    'object TwoBelow':
        ({'x': 1}, None),
    'object TextOverDecorated':
        ({'x': 1}, 'text'),
    'object PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'object DecoratedAgain':
        ({'x': 1}, 'again'),
    'object Made':
        ({'a': 3}, 'doc'),
    'object itself':
        True,
    'object classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'int Property':
        ({'a': 3}, 'doc'),
    'int Below':
        ({'a': 3}, None),
    'int Redocumented':
        ({'a': 3}, 'text'),
    'int Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'int Plain':
        (5, 6),
    'int Text':
        ({}, 'text'),
    'int BelowText':
        ({}, None),
    'int Decorated':
        ({'x': 1}, 'decorated'),
    'int BelowDecorated':
        ({'x': 1}, None),
    'int TwoBelow':
        ({'x': 1}, None),
    'int TextOverDecorated':
        ({'x': 1}, 'text'),
    'int PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'int DecoratedAgain':
        ({'x': 1}, 'again'),
    'int Made':
        ({'a': 3}, 'doc'),
    'int itself':
        True,
    'int classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'str Property':
        ({'a': 3}, 'doc'),
    'str Below':
        ({'a': 3}, None),
    'str Redocumented':
        ({'a': 3}, 'text'),
    'str Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'str Plain':
        (5, 6),
    'str Text':
        ({}, 'text'),
    'str BelowText':
        ({}, None),
    'str Decorated':
        ({'x': 1}, 'decorated'),
    'str BelowDecorated':
        ({'x': 1}, None),
    'str TwoBelow':
        ({'x': 1}, None),
    'str TextOverDecorated':
        ({'x': 1}, 'text'),
    'str PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'str DecoratedAgain':
        ({'x': 1}, 'again'),
    'str Made':
        ({'a': 3}, 'doc'),
    'str itself':
        True,
    'str classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'tuple Property':
        ({'a': 3}, 'doc'),
    'tuple Below':
        ({'a': 3}, None),
    'tuple Redocumented':
        ({'a': 3}, 'text'),
    'tuple Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'tuple Plain':
        (5, 6),
    'tuple Text':
        ({}, 'text'),
    'tuple BelowText':
        ({}, None),
    'tuple Decorated':
        ({'x': 1}, 'decorated'),
    'tuple BelowDecorated':
        ({'x': 1}, None),
    'tuple TwoBelow':
        ({'x': 1}, None),
    'tuple TextOverDecorated':
        ({'x': 1}, 'text'),
    'tuple PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'tuple DecoratedAgain':
        ({'x': 1}, 'again'),
    'tuple Made':
        ({'a': 3}, 'doc'),
    'tuple itself':
        True,
    'tuple classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'list Property':
        ({'a': 3}, 'doc'),
    'list Below':
        ({'a': 3}, None),
    'list Redocumented':
        ({'a': 3}, 'text'),
    'list Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'list Plain':
        (5, 6),
    'list Text':
        ({}, 'text'),
    'list BelowText':
        ({}, None),
    'list Decorated':
        ({'x': 1}, 'decorated'),
    'list BelowDecorated':
        ({'x': 1}, None),
    'list TwoBelow':
        ({'x': 1}, None),
    'list TextOverDecorated':
        ({'x': 1}, 'text'),
    'list PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'list DecoratedAgain':
        ({'x': 1}, 'again'),
    'list Made':
        ({'a': 3}, 'doc'),
    'list itself':
        True,
    'list classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'dict Property':
        ({'a': 3}, 'doc'),
    'dict Below':
        ({'a': 3}, None),
    'dict Redocumented':
        ({'a': 3}, 'text'),
    'dict Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'dict Plain':
        (5, 6),
    'dict Text':
        ({}, 'text'),
    'dict BelowText':
        ({}, None),
    'dict Decorated':
        ({'x': 1}, 'decorated'),
    'dict BelowDecorated':
        ({'x': 1}, None),
    'dict TwoBelow':
        ({'x': 1}, None),
    'dict TextOverDecorated':
        ({'x': 1}, 'text'),
    'dict PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'dict DecoratedAgain':
        ({'x': 1}, 'again'),
    'dict Made':
        ({'a': 3}, 'doc'),
    'dict itself':
        True,
    'dict classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'set Property':
        ({'a': 3}, 'doc'),
    'set Below':
        ({'a': 3}, None),
    'set Redocumented':
        ({'a': 3}, 'text'),
    'set Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'set Plain':
        (5, 6),
    'set Text':
        ({}, 'text'),
    'set BelowText':
        ({}, None),
    'set Decorated':
        ({'x': 1}, 'decorated'),
    'set BelowDecorated':
        ({'x': 1}, None),
    'set TwoBelow':
        ({'x': 1}, None),
    'set TextOverDecorated':
        ({'x': 1}, 'text'),
    'set PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'set DecoratedAgain':
        ({'x': 1}, 'again'),
    'set Made':
        ({'a': 3}, 'doc'),
    'set itself':
        True,
    'set classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'float Property':
        ({'a': 3}, 'doc'),
    'float Below':
        ({'a': 3}, None),
    'float Redocumented':
        ({'a': 3}, 'text'),
    'float Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'float Plain':
        (5, 6),
    'float Text':
        ({}, 'text'),
    'float BelowText':
        ({}, None),
    'float Decorated':
        ({'x': 1}, 'decorated'),
    'float BelowDecorated':
        ({'x': 1}, None),
    'float TwoBelow':
        ({'x': 1}, None),
    'float TextOverDecorated':
        ({'x': 1}, 'text'),
    'float PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'float DecoratedAgain':
        ({'x': 1}, 'again'),
    'float Made':
        ({'a': 3}, 'doc'),
    'float itself':
        True,
    'float classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'bytes Property':
        ({'a': 3}, 'doc'),
    'bytes Below':
        ({'a': 3}, None),
    'bytes Redocumented':
        ({'a': 3}, 'text'),
    'bytes Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'bytes Plain':
        (5, 6),
    'bytes Text':
        ({}, 'text'),
    'bytes BelowText':
        ({}, None),
    'bytes Decorated':
        ({'x': 1}, 'decorated'),
    'bytes BelowDecorated':
        ({'x': 1}, None),
    'bytes TwoBelow':
        ({'x': 1}, None),
    'bytes TextOverDecorated':
        ({'x': 1}, 'text'),
    'bytes PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'bytes DecoratedAgain':
        ({'x': 1}, 'again'),
    'bytes Made':
        ({'a': 3}, 'doc'),
    'bytes itself':
        True,
    'bytes classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'frozenset Property':
        ({'a': 3}, 'doc'),
    'frozenset Below':
        ({'a': 3}, None),
    'frozenset Redocumented':
        ({'a': 3}, 'text'),
    'frozenset Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'frozenset Plain':
        (5, 6),
    'frozenset Text':
        ({}, 'text'),
    'frozenset BelowText':
        ({}, None),
    'frozenset Decorated':
        ({'x': 1}, 'decorated'),
    'frozenset BelowDecorated':
        ({'x': 1}, None),
    'frozenset TwoBelow':
        ({'x': 1}, None),
    'frozenset TextOverDecorated':
        ({'x': 1}, 'text'),
    'frozenset PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'frozenset DecoratedAgain':
        ({'x': 1}, 'again'),
    'frozenset Made':
        ({'a': 3}, 'doc'),
    'frozenset itself':
        True,
    'frozenset classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'Exception Property':
        ({'a': 3}, 'doc'),
    'Exception Below':
        ({'a': 3}, None),
    'Exception Redocumented':
        ({'a': 3}, 'text'),
    'Exception Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'Exception Plain':
        (5, 6),
    'Exception Text':
        ({}, 'text'),
    'Exception BelowText':
        ({}, None),
    'Exception Decorated':
        ({'x': 1}, 'decorated'),
    'Exception BelowDecorated':
        ({'x': 1}, None),
    'Exception TwoBelow':
        ({'x': 1}, None),
    'Exception TextOverDecorated':
        ({'x': 1}, 'text'),
    'Exception PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'Exception DecoratedAgain':
        ({'x': 1}, 'again'),
    'Exception Made':
        ({'a': 3}, 'doc'),
    'Exception itself':
        True,
    'Exception classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'bytearray Property':
        ({'a': 3}, 'doc'),
    'bytearray Below':
        ({'a': 3}, None),
    'bytearray Redocumented':
        ({'a': 3}, 'text'),
    'bytearray Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'bytearray Plain':
        (5, 6),
    'bytearray Text':
        ({}, 'text'),
    'bytearray BelowText':
        ({}, None),
    'bytearray Decorated':
        ({'x': 1}, 'decorated'),
    'bytearray BelowDecorated':
        ({'x': 1}, None),
    'bytearray TwoBelow':
        ({'x': 1}, None),
    'bytearray TextOverDecorated':
        ({'x': 1}, 'text'),
    'bytearray PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'bytearray DecoratedAgain':
        ({'x': 1}, 'again'),
    'bytearray Made':
        ({'a': 3}, 'doc'),
    'bytearray itself':
        True,
    'bytearray classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
    'complex Property':
        ({'a': 3}, 'doc'),
    'complex Below':
        ({'a': 3}, None),
    'complex Redocumented':
        ({'a': 3}, 'text'),
    'complex Descriptor':
        (('got', False, 'Descriptor'), ('got', False, 'Descriptor')),
    'complex Plain':
        (5, 6),
    'complex Text':
        ({}, 'text'),
    'complex BelowText':
        ({}, None),
    'complex Decorated':
        ({'x': 1}, 'decorated'),
    'complex BelowDecorated':
        ({'x': 1}, None),
    'complex TwoBelow':
        ({'x': 1}, None),
    'complex TextOverDecorated':
        ({'x': 1}, 'text'),
    'complex PropertyOverDecorated':
        ({'a': 3}, 'doc'),
    'complex DecoratedAgain':
        ({'x': 1}, 'again'),
    'complex Made':
        ({'a': 3}, 'doc'),
    'complex itself':
        True,
    'complex classes':
        (None, 'text', ('got', True, 'Descriptor'), 6, 5, None, True, True),
}


def mismatches():
    return [(k, r.get(k, 'missing'), EXPECTED.get(k, 'unexpected'))
            for k in {**EXPECTED, **r} if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]]


if __name__ == '__main__':
    bad = {k: (got, want) for k, got, want in mismatches()}
    for name in EXPECTED:
        if name in bad:
            print('FAIL', name, 'got %r, want %r' % bad[name])
        else:
            print('OK  ', name)
