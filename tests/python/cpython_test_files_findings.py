"""What CPython's own test_configparser, test_binascii, test_fileio,
test_multibytecodec and test_rlcompleter found in Grail.
"""

import binascii
import codecs
import configparser
import io
import os
import re
import rlcompleter
import tempfile
import warnings


class Str(str):
    pass


def attempt(f, *args, **kwargs):
    try:
        return f(*args, **kwargs)
    except Exception as e:
        return type(e).__name__, str(e)


r = {}

# A str subclass holding a character past U+FFFF ended the program in any
# regular expression.
for name, text in (('ascii', 'xab'), ('latin', 'xab\xe9'), ('bmp', 'xab\u4e00'),
                   ('astral', 'xab\U0001f408'), ('both', '\xe9\U0001f408ab\u4e00')):
    s = Str(text)
    p = re.compile('(a)(b)')
    m = p.search(s)
    r['re ' + name] = (m.span(), m.group(), ascii(p.sub('-', s)), ascii(p.split(s)),
                       ascii(re.findall(r'\w', s)), re.fullmatch('.*', s).span())
for delimiter in ' =:;#x\t\0\N{RS}\N{CEDILLA}\N{CAT}':
    c = configparser.ConfigParser(delimiters=(delimiter,), inline_comment_prefixes=None)
    c.read_string(f'[all]\nfoo {delimiter} bar=baz')
    r['delimiter %#x' % ord(delimiter)] = (c.options('all'), c.get('all', 'foo'))

r['a2b_uu of nothing'] = [attempt(binascii.a2b_uu, x) for x in (b'', bytearray(), '', b' ', b'#86)C')]

path = os.path.join(tempfile.mkdtemp(), 'f')
f = io.FileIO(path, 'w')
r['_finalizing'] = (f._finalizing, 'property' if isinstance(io.FileIO._finalizing, property)
                    else type(io.FileIO._finalizing).__name__)
r['_finalizing refuses'] = (attempt(setattr, f, '_finalizing', 1),
                            attempt(setattr, f, '_finalizing', None),
                            attempt(delattr, f, '_finalizing'))
f._finalizing = True
r['_finalizing set'] = (f._finalizing, vars(f) == {'name': path}, '_finalizing' in dir(f))
with warnings.catch_warnings(record=True) as caught:
    warnings.simplefilter('always')
    f.close()
    f.close()
r['closed while finalizing'] = [(w.category.__name__, str(w.message).replace(path, 'PATH'))
                                for w in caught]
with warnings.catch_warnings(record=True) as caught:
    warnings.simplefilter('always')
    with io.FileIO(path) as f:
        f._finalizing = True
        f._finalizing = False
r['closed otherwise'] = len(caught)
os.remove(path)
os.rmdir(os.path.dirname(path))

for name in ('iso-2022-jp', 'iso-2022-kr'):
    for state in (0, 0xff, 0x4242, 0xff42, 0x1000042ff):
        rows = []
        for data in (b'!', b'!!', b'\x1b(Ba', b'\n!'):
            d = codecs.getincrementaldecoder(name)()
            d.setstate((b'', state))
            text = attempt(d.decode, data, True)
            rows.append((ascii(text), d.getstate() if isinstance(text, str) else None))
        r['%s decoder from %#x' % (name, state)] = rows
    d = codecs.getincrementaldecoder(name)('replace')
    d.setstate((b'', 0xff))
    r[name + ' replaces'] = ascii(d.decode(b'!!a', True))
for name in ('iso-2022-jp', 'hz'):
    e = codecs.getincrementalencoder(name)()
    text = '\u4e00'
    r[name + ' encoder after a final'] = (
        e.encode(text, True), e.getstate(), e.encode(text), e.reset(), e.getstate(),
        e.encode(text), e.setstate(0), e.encode('a' + text, True))


class Slots:
    __slots__ = ('boom',)
    reads = 0

    def __getattribute__(self, name):
        if name == 'boom':
            type(self).reads += 1
        return super().__getattribute__(name)


class Exploding:
    reads = 0

    def __get__(self, obj, owner):
        if obj is None:
            return self
        type(self).reads += 1
        raise RuntimeError('exploded')


class Owner:
    boom = Exploding()

    @property
    def quiet(self):
        Exploding.reads += 1

    def method(self):
        pass


matches = rlcompleter.Completer({'s': Slots(), 'o': Owner()}).attr_matches
r['completing reads no descriptor'] = (matches('s.bo'), matches('o.bo'), matches('o.qu'),
                                       matches('o.me'), Slots.reads, Exploding.reads)

EXPECTED = {
    're ascii': ((1, 3), 'ab', "'x-'", "['x', 'a', 'b', '']", "['x', 'a', 'b']", (0, 3)),
    're latin': ((1, 3), 'ab', "'x-\\xe9'", "['x', 'a', 'b', '\\xe9']", "['x', 'a', 'b', '\\xe9']", (0, 4)),
    're bmp': ((1, 3), 'ab', "'x-\\u4e00'", "['x', 'a', 'b', '\\u4e00']", "['x', 'a', 'b', '\\u4e00']", (0, 4)),
    're astral': ((1, 3), 'ab', "'x-\\U0001f408'", "['x', 'a', 'b', '\\U0001f408']", "['x', 'a', 'b']", (0, 4)),
    're both': ((2, 4), 'ab', "'\\xe9\\U0001f408-\\u4e00'", "['\\xe9\\U0001f408', 'a', 'b', '\\u4e00']", "['\\xe9', 'a', 'b', '\\u4e00']", (0, 5)),
    'delimiter 0x20': (['foo'], 'bar=baz'),
    'delimiter 0x3d': (['foo'], 'bar=baz'),
    'delimiter 0x3a': (['foo'], 'bar=baz'),
    'delimiter 0x3b': (['foo'], 'bar=baz'),
    'delimiter 0x23': (['foo'], 'bar=baz'),
    'delimiter 0x78': (['foo'], 'bar=baz'),
    'delimiter 0x9': (['foo'], 'bar=baz'),
    'delimiter 0x0': (['foo'], 'bar=baz'),
    'delimiter 0x1e': (['foo'], 'bar=baz'),
    'delimiter 0xb8': (['foo'], 'bar=baz'),
    'delimiter 0x1f408': (['foo'], 'bar=baz'),
    'a2b_uu of nothing': [('Error', 'Missing length byte'), ('Error', 'Missing length byte'), ('Error', 'Missing length byte'), b'', b'abc'],
    '_finalizing': (False, 'member_descriptor'),
    '_finalizing refuses': (('TypeError', 'attribute value type must be bool'), ('TypeError', 'attribute value type must be bool'), ('TypeError', "can't delete numeric/char attribute")),
    '_finalizing set': (True, True, True),
    'closed while finalizing': [('ResourceWarning', "unclosed file <_io.FileIO name='PATH' mode='wb' closefd=True>")],
    'closed otherwise': 0,
    'iso-2022-jp decoder from 0x0': [('(\'UnicodeDecodeError\', "\'iso2022_jp\' codec can\'t decode byte 0x21 in position 0: illegal multibyte sequence")', None), ('(\'UnicodeDecodeError\', "\'iso2022_jp\' codec can\'t decode byte 0x21 in position 0: illegal multibyte sequence")', None), ("'a'", (b'', 66)), ('(\'UnicodeDecodeError\', "\'iso2022_jp\' codec can\'t decode byte 0x21 in position 1: illegal multibyte sequence")', None)],
    'iso-2022-jp decoder from 0xff': [('(\'UnicodeDecodeError\', "\'iso2022_jp\' codec can\'t decode byte 0x21 in position 0: illegal multibyte sequence")', None), ('(\'UnicodeDecodeError\', "\'iso2022_jp\' codec can\'t decode byte 0x21 in position 0: illegal multibyte sequence")', None), ("'a'", (b'', 66)), ('(\'UnicodeDecodeError\', "\'iso2022_jp\' codec can\'t decode byte 0x21 in position 1: illegal multibyte sequence")', None)],
    'iso-2022-jp decoder from 0x4242': [("'!'", (b'', 16962)), ("'!!'", (b'', 16962)), ("'a'", (b'', 16962)), ("'\\n!'", (b'', 16962))],
    'iso-2022-jp decoder from 0xff42': [("'!'", (b'', 65346)), ("'!!'", (b'', 65346)), ("'a'", (b'', 65346)), ("'\\n!'", (b'', 65346))],
    'iso-2022-jp decoder from 0x1000042ff': [("'!'", (b'', 4294984447)), ("'!!'", (b'', 4294984447)), ("'a'", (b'', 4294984258)), ('(\'UnicodeDecodeError\', "\'iso2022_jp\' codec can\'t decode byte 0x21 in position 1: illegal multibyte sequence")', None)],
    'iso-2022-jp replaces': "'\\ufffd\\ufffd\\ufffd'",
    'iso-2022-kr decoder from 0x0': [('(\'UnicodeDecodeError\', "\'iso2022_kr\' codec can\'t decode byte 0x21 in position 0: illegal multibyte sequence")', None), ('(\'UnicodeDecodeError\', "\'iso2022_kr\' codec can\'t decode byte 0x21 in position 0: illegal multibyte sequence")', None), ("'a'", (b'', 66)), ('(\'UnicodeDecodeError\', "\'iso2022_kr\' codec can\'t decode byte 0x21 in position 1: illegal multibyte sequence")', None)],
    'iso-2022-kr decoder from 0xff': [('(\'UnicodeDecodeError\', "\'iso2022_kr\' codec can\'t decode byte 0x21 in position 0: illegal multibyte sequence")', None), ('(\'UnicodeDecodeError\', "\'iso2022_kr\' codec can\'t decode byte 0x21 in position 0: illegal multibyte sequence")', None), ("'a'", (b'', 66)), ('(\'UnicodeDecodeError\', "\'iso2022_kr\' codec can\'t decode byte 0x21 in position 1: illegal multibyte sequence")', None)],
    'iso-2022-kr decoder from 0x4242': [("'!'", (b'', 16962)), ("'!!'", (b'', 16962)), ("'a'", (b'', 16962)), ("'\\n!'", (b'', 16962))],
    'iso-2022-kr decoder from 0xff42': [("'!'", (b'', 65346)), ("'!!'", (b'', 65346)), ("'a'", (b'', 65346)), ("'\\n!'", (b'', 65346))],
    'iso-2022-kr decoder from 0x1000042ff': [("'!'", (b'', 4294984447)), ("'!!'", (b'', 4294984447)), ("'a'", (b'', 4294984258)), ('(\'UnicodeDecodeError\', "\'iso2022_kr\' codec can\'t decode byte 0x21 in position 1: illegal multibyte sequence")', None)],
    'iso-2022-kr replaces': "'\\ufffd\\ufffd\\ufffd'",
    'iso-2022-jp encoder after a final': (b'\x1b$B0l\x1b(B', 4342272, b'\x1b$B0l', None, 4342272, b'\x1b$B0l', None, b'\x1b(Ba\x1b$B0l\x1b(B'),
    'hz encoder after a final': (b'~{R;~}', 0, b'~{R;', None, 0, b'~{R;', None, b'a~{R;~}'),
    'completing reads no descriptor': (['s.boom'], ['o.boom'], ['o.quiet'], ['o.method()'], 0, 0),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
