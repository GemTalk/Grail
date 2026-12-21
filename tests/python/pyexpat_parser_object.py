"""The pyexpat parser object as CPython's is, where test_pyexpat found it wrong.

  * the parser took any attribute, so ``p.returns_unicode = 1`` -- a name
    Python 3 dropped -- or a misspelt handler passed silently.  CPython's type
    has no __dict__;
  * ordered_attributes and its siblings read back whatever was assigned
    (0, 2) instead of a bool, and ErrorCode could be assigned;
  * buffer_text held all text whatever its size: there was no buffer_size or
    buffer_used.  CPython's buffer flushes when the next piece would overflow
    it, and a piece bigger than the buffer goes out alone;
  * input in an encoding other than UTF-8 is converted through expat's
    1024-byte buffer, so a long run of text reaches the handler in pieces of
    at most 1024 UTF-8 bytes.  Grail delivered it whole;
  * a run of text cut by the end of a Parse call was held until a ``<''
    arrived.  expat delivers it at the end of the call, keeping back only a
    reference without its ``;'' or a ``]'' that may start ``]]>'';
  * NotStandaloneHandler was never called, and UseForeignDTD did nothing;
  * a Parse after the final one parsed again instead of failing;
  * the billion-laughs protection was missing: no setters, and no limit on
    entity expansion;
  * an encoding expat refuses because it maps a high byte onto XML syntax
    (mac_arabic) was accepted, a non-text codec (hex_codec) failed with an
    internal error, and a document starting with a zero byte was not read
    as UTF-16.

Not checked here:
- MemoryProtectionTest's allocation tracker (expat 2.7.2): Grail's pyexpat
  reports 2.6.0 and has no SetAllocTracker* methods, so test_pyexpat skips it.
- An amplification error's line and column: Grail reports the entity
  reference, expat the token it was processing when the total crossed the
  limit.  Only the code is compared.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import pyexpat
import sys

r = {}


def outcome(f):
    try:
        return repr(f())
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def error_code(f):
    """The ExpatError's code, or the call's answer: for errors whose position
    is not compared."""
    try:
        return repr(f())
    except pyexpat.ExpatError as e:
        return 'ExpatError %d' % e.code
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def flag_values(name):
    p = pyexpat.ParserCreate()
    out = [getattr(p, name)]
    for v in (0, 1, 2, 0):
        setattr(p, name, v)
        out.append(getattr(p, name))
    return out


for _name in ('buffer_text', 'namespace_prefixes', 'ordered_attributes',
              'specified_attributes'):
    r['flag %s reads back as a bool' % _name] = outcome(
        lambda: flag_values(_name))


def store(name):
    p = pyexpat.ParserCreate()
    setattr(p, name, 1)
    return getattr(p, name)


def _refusal(f):
    try:
        f(pyexpat.ParserCreate())
    except Exception as e:
        return e
    return None


r['no returns_unicode to set'] = outcome(lambda: store('returns_unicode'))
r['no returns_unicode to read'] = outcome(
    lambda: pyexpat.ParserCreate().returns_unicode)
r['a misspelt handler is refused'] = outcome(
    lambda: type(_refusal(
        lambda p: setattr(p, 'StartElementHandlr', print))).__name__)
r['ErrorCode is read-only'] = outcome(
    lambda: type(_refusal(lambda p: setattr(p, 'ErrorCode', 1))).__name__)
r['XMLParserType is the parser type'] = outcome(
    lambda: type(pyexpat.ParserCreate()) is pyexpat.XMLParserType)


def set_buffer_size(v):
    p = pyexpat.ParserCreate()
    p.buffer_size = v
    return (p.buffer_size, p.buffer_text)


r['buffer_size default'] = outcome(
    lambda: pyexpat.ParserCreate().buffer_size)
for _v in (512, True, 512.0, 0, -1, 2 ** 63, 2 ** 31):
    r['buffer_size = %r' % (_v,)] = outcome(lambda: set_buffer_size(_v))


def calls(chunks, bt=True, bs=None, then=None):
    """The length of each CharacterDataHandler call, with '|' at the end of
    each non-final Parse call."""
    out = []
    p = pyexpat.ParserCreate()
    p.CharacterDataHandler = lambda t: out.append(len(t))
    if bs is not None:
        p.buffer_size = bs
    p.buffer_text = bt
    for k, c in enumerate(chunks):
        last = k == len(chunks) - 1
        p.Parse(c, last)
        if not last:
            out.append('|')
            if then:
                then(p, k)
    return out


LATIN = b"<?xml version='1.0' encoding='iso8859'?>"

r['buffered: a piece that overflows flushes first'] = outcome(
    lambda: calls([LATIN + b'<s>' + b'a' * 1025 + b'</s>'], bs=1024))
r['buffered: a run that fits is one call'] = outcome(
    lambda: calls([LATIN + b'<s>' + b'a' * 1000 + b'</s>'], bs=1024))


def halve(p, k):
    p.buffer_size = p.buffer_size // 2


r['buffered: shrinking the buffer between Parse calls'] = outcome(
    lambda: calls([LATIN + b'<a>a<s>' + b'a' * 1023,
                   b'aaa</s><s>' + b'a' * 1025 + b'</s></a>'],
                  bs=2048, then=halve))
r['buffered: UTF-8 input is not cut'] = outcome(
    lambda: calls([b'<s>' + b'a' * 3000 + b'</s>'], bs=1024))


def used_after_parse():
    p = pyexpat.ParserCreate()
    p.buffer_text = True
    p.CharacterDataHandler = lambda t: None
    p.Parse(b'<a>abc', False)
    return p.buffer_used


r['buffer_used after a Parse call'] = outcome(used_after_parse)

r['converted input reaches the handler in 1024-byte pieces'] = outcome(
    lambda: calls([LATIN + b'<a>' + b'a' * 3000, b'</a>'], bt=False))
r['latin-1 text is cut by its UTF-8 length'] = outcome(
    lambda: calls([b"<?xml version='1.0' encoding='iso-8859-1'?><a>"
                   + b'\xe9' * 600 + b'</a>'], bt=False))
r['text cut by a Parse call is delivered at its end'] = outcome(
    lambda: calls([b'<a>xyz', b'</a>'], bt=False))
r['a newline at the end of a Parse call is delivered'] = outcome(
    lambda: calls([b'<a>x\ny\n', b'z</a>'], bt=False))
r['a reference without its semicolon waits'] = outcome(
    lambda: calls([b'<a>x&amp;', b'y&am', b'p;z</a>'], bt=False))
r['a closing bracket at the end waits'] = outcome(
    lambda: calls([b'<a>x]]]', b'y</a>'], bt=False))


def not_standalone_events(doc, answer=1, param=None):
    events = []
    p = pyexpat.ParserCreate()
    if param is not None:
        p.SetParamEntityParsing(param)

    def ns():
        events.append('NotStandalone')
        return answer
    p.NotStandaloneHandler = ns
    p.StartDoctypeDeclHandler = lambda *a: events.append('StartDoctype')
    p.EndDoctypeDeclHandler = lambda: events.append('EndDoctype')
    p.EntityDeclHandler = lambda *a: events.append('Entity ' + a[0])
    p.StartElementHandler = lambda *a: events.append('Start ' + a[0])
    try:
        p.Parse(doc, True)
    except Exception as e:
        events.append('%s: %s' % (type(e).__name__, e))
    return events


DOC = (b'<!DOCTYPE d SYSTEM "d.dtd" [<!ENTITY e "x"> %pe; <!ENTITY f "y">]>'
       b'<d/>')
r['NotStandaloneHandler at the system id and each PE reference'] = outcome(
    lambda: not_standalone_events(DOC))
r['NotStandaloneHandler: a zero answer'] = outcome(
    lambda: not_standalone_events(b'<!DOCTYPE d SYSTEM "x"><d/>', answer=0))
r['NotStandaloneHandler: answering None'] = outcome(
    lambda: not_standalone_events(b'<!DOCTYPE d SYSTEM "x"><d/>',
                                  answer=None))
r['NotStandaloneHandler: answering a float'] = outcome(
    lambda: not_standalone_events(b'<!DOCTYPE d SYSTEM "x"><d/>',
                                  answer=1.5))
r['NotStandaloneHandler: not asked of a standalone document'] = outcome(
    lambda: not_standalone_events(
        b'<?xml version="1.0" standalone="yes"?><!DOCTYPE d SYSTEM "x"><d/>',
        answer=0))
r['NotStandaloneHandler: not asked at the id with PE parsing on'] = outcome(
    lambda: not_standalone_events(
        b'<!DOCTYPE d SYSTEM "x"><d/>', answer=0,
        param=pyexpat.XML_PARAM_ENTITY_PARSING_ALWAYS))


def foreign(doc, flag=True, read=False):
    seen = []
    p = pyexpat.ParserCreate()
    p.UseForeignDTD(flag)
    p.SetParamEntityParsing(pyexpat.XML_PARAM_ENTITY_PARSING_ALWAYS)
    p.NotStandaloneHandler = lambda: seen.append('NotStandalone') or 1

    def ref(context, base, sysid, pubid):
        seen.append((context, sysid, pubid))
        if read:
            sub = p.ExternalEntityParserCreate(context)
            sub.Parse(b'<!ENTITY e "from the foreign DTD">', True)
        return 1
    p.ExternalEntityRefHandler = ref
    p.CharacterDataHandler = lambda t: seen.append(t)
    p.Parse(doc, True)
    return seen


r['UseForeignDTD with no DOCTYPE'] = outcome(
    lambda: foreign(b"<?xml version='1.0'?><element/>"))
r['UseForeignDTD: a DOCTYPE with ids wins'] = outcome(
    lambda: foreign(
        b"<?xml version='1.0'?><!DOCTYPE foo PUBLIC 'bar' 'baz'><element/>"))
r['UseForeignDTD: the subset it reads declares entities'] = outcome(
    lambda: foreign(b'<d>&e;</d>', read=True))
r['UseForeignDTD(False)'] = outcome(
    lambda: foreign(b'<d/>', flag=False))


def foreign_too_late():
    p = pyexpat.ParserCreate()
    p.Parse(b'<a>', False)
    try:
        p.UseForeignDTD(True)
    except pyexpat.ExpatError as e:
        return str(e), e.code
    return None


r['UseForeignDTD once parsing has begun'] = outcome(foreign_too_late)


def parse_again():
    p = pyexpat.ParserCreate()
    p.Parse(b'<a></a>', True)
    try:
        p.Parse(b'', True)
    except pyexpat.ExpatError as e:
        return str(e), e.code, pyexpat.ErrorString(e.code)
    return None


r['a Parse after the final one'] = outcome(parse_again)


def bad_setter(name, value, sub=False):
    p = pyexpat.ParserCreate()
    if sub:
        p = p.ExternalEntityParserCreate(None)
    try:
        return getattr(p, name)(value)
    except pyexpat.ExpatError as e:
        return 'ExpatError: %s (code %d)' % (e, e.code)


THRESHOLD = 'SetBillionLaughsAttackProtectionActivationThreshold'
FACTOR = 'SetBillionLaughsAttackProtectionMaximumAmplification'
for _v in (3, True, 1.0, -5, 2 ** 64):
    r['activation threshold %r' % (_v,)] = outcome(
        lambda: bad_setter(THRESHOLD, _v))
for _v in (1.0, 1, float('inf'), None, 'abc', float('nan'), 0.99):
    r['maximum amplification %r' % (_v,)] = outcome(
        lambda: bad_setter(FACTOR, _v))
r['activation threshold on a sub-parser'] = outcome(
    lambda: bad_setter(THRESHOLD, 12345, sub=True))
r['maximum amplification on a sub-parser'] = outcome(
    lambda: bad_setter(FACTOR, 123.45, sub=True))


def laughs(nrows, ncols, text='.'):
    rows = '\n'.join('<!ENTITY row%d "%s">' % (k + 1, ('&row%d;' % k) * ncols)
                     for k in range(nrows))
    return ('<?xml version="1.0"?>\n<!DOCTYPE doc [\n<!ENTITY row0 "%s">\n'
            '<!ELEMENT doc (#PCDATA)>\n%s\n]>\n<doc>&row%d;</doc>'
            % (text, rows, nrows))


def amplified(threshold, factor, nrows, ncols):
    p = pyexpat.ParserCreate()
    if threshold is not None:
        p.SetBillionLaughsAttackProtectionActivationThreshold(threshold)
    p.SetBillionLaughsAttackProtectionMaximumAmplification(factor)
    return p.Parse(laughs(nrows, ncols), True)


r['amplification over the threshold is refused'] = error_code(
    lambda: amplified(3, 1.0, 4, 10))
r['amplification under the threshold is allowed'] = error_code(
    lambda: amplified(10 ** 5, 1.0, 4, 10))
r['any expansion exceeds a factor of 1'] = error_code(
    lambda: amplified(0, 1.0, 2, 1))
r['a small expansion is within 1e4'] = error_code(
    lambda: amplified(0, 1e4, 2, 1))
r['the default limits refuse a billion laughs'] = error_code(
    lambda: pyexpat.ParserCreate().Parse(laughs(4, 10, 'x' * 1000), True))


def declared(encoding, text=None):
    p = pyexpat.ParserCreate()
    doc = '<?xml version="1.0" encoding="%s"?>\n<root></root>' % encoding
    return p.Parse(doc.encode(), True)


for _enc in ('mac_arabic', 'mac_farsi', 'cp864', 'cp1252', 'hex_codec',
             'rot_13', 'big5'):
    r['declared encoding %s' % _enc] = outcome(lambda: declared(_enc))

for _doc in (b'\0\r\n', b'\xff\xfe<\x00a\x00>\x00x',
             b'\xff\xfe<\x00a\x00>\x00x\x00\x00\xd8', b'\x00<\x00a\x00/\x00>',
             b'<\x00a\x00/\x00>\x00'):
    r['document %r' % (_doc,)] = outcome(
        lambda: pyexpat.ParserCreate().Parse(_doc, True))

r['errors: every expat code'] = outcome(
    lambda: (len(pyexpat.errors.codes), sorted(pyexpat.errors.codes.values())
             == list(range(1, 45)),
             pyexpat.errors.codes[pyexpat.errors.XML_ERROR_FINISHED],
             hasattr(pyexpat.errors, 'XML_ERROR_NONE')))


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'ErrorCode is read-only': "'AttributeError'",
    'NotStandaloneHandler at the system id and each PE reference': "['NotStandalone', 'StartDoctype', 'Entity e', 'NotStandalone', 'EndDoctype', 'Start d']",
    'NotStandaloneHandler: a zero answer': "['NotStandalone', 'ExpatError: document is not standalone: line 1, column 19']",
    'NotStandaloneHandler: answering None': '[\'NotStandalone\', "TypeError: \'NoneType\' object cannot be interpreted as an integer"]',
    'NotStandaloneHandler: answering a float': '[\'NotStandalone\', "TypeError: \'float\' object cannot be interpreted as an integer"]',
    'NotStandaloneHandler: not asked at the id with PE parsing on': "['StartDoctype', 'EndDoctype', 'Start d']",
    'NotStandaloneHandler: not asked of a standalone document': "['StartDoctype', 'EndDoctype', 'Start d']",
    'UseForeignDTD once parsing has begun': "('cannot change setting once parsing has begun: line 1, column 3', 26)",
    'UseForeignDTD with no DOCTYPE': '[(None, None, None)]',
    'UseForeignDTD(False)': '[]',
    'UseForeignDTD: a DOCTYPE with ids wins': "[(None, 'baz', 'bar')]",
    'UseForeignDTD: the subset it reads declares entities': "[(None, None, None), 'NotStandalone', 'from the foreign DTD']",
    'XMLParserType is the parser type': 'True',
    'a Parse after the final one': "('parsing finished: line 1, column 7', 36, 'parsing finished')",
    'a closing bracket at the end waits': "[2, '|', 3]",
    'a misspelt handler is refused': "'AttributeError'",
    'a newline at the end of a Parse call is delivered': "[1, 1, 1, 1, '|', 1]",
    'a reference without its semicolon waits': "[1, 1, '|', 1, '|', 1, 1]",
    'a small expansion is within 1e4': '1',
    'activation threshold -5': 'ValueError: Cannot convert negative int',
    'activation threshold 1.0': "TypeError: 'float' object cannot be interpreted as an integer",
    'activation threshold 18446744073709551616': 'OverflowError: Python int too large for C unsigned long long',
    'activation threshold 3': 'None',
    'activation threshold True': 'None',
    'activation threshold on a sub-parser': "'ExpatError: parser must be a root parser (code 41)'",
    'amplification over the threshold is refused': 'ExpatError 43',
    'amplification under the threshold is allowed': '1',
    'any expansion exceeds a factor of 1': 'ExpatError 43',
    'buffer_size = -1': 'ValueError: buffer_size must be greater than zero',
    'buffer_size = 0': 'ValueError: buffer_size must be greater than zero',
    'buffer_size = 2147483648': 'ValueError: buffer_size must not be greater than 2147483647',
    'buffer_size = 512': '(512, True)',
    'buffer_size = 512.0': 'TypeError: buffer_size must be an integer',
    'buffer_size = 9223372036854775808': 'OverflowError: Python int too large to convert to C long',
    'buffer_size = True': '(1, True)',
    'buffer_size default': '8192',
    'buffer_used after a Parse call': '0',
    'buffered: UTF-8 input is not cut': '[3000]',
    'buffered: a piece that overflows flushes first': '[1024, 1]',
    'buffered: a run that fits is one call': '[1000]',
    'buffered: shrinking the buffer between Parse calls': "[1024, '|', 3, 1024, 1]",
    'converted input reaches the handler in 1024-byte pieces': "[1024, 1024, 952, '|']",
    'declared encoding big5': 'ValueError: multi-byte encodings are not supported',
    'declared encoding cp1252': '1',
    'declared encoding cp864': 'ExpatError: unknown encoding: line 1, column 30',
    'declared encoding hex_codec': "LookupError: 'hex_codec' is not a text encoding; use codecs.decode() to handle arbitrary codecs",
    'declared encoding mac_arabic': 'ExpatError: unknown encoding: line 1, column 30',
    'declared encoding mac_farsi': 'ExpatError: unknown encoding: line 1, column 30',
    'declared encoding rot_13': "LookupError: 'rot_13' is not a text encoding; use codecs.decode() to handle arbitrary codecs",
    "document b'<\\x00a\\x00/\\x00>\\x00'": '1',
    "document b'\\x00<\\x00a\\x00/\\x00>'": '1',
    "document b'\\x00\\r\\n'": 'ExpatError: unclosed token: line 2, column 0',
    "document b'\\xff\\xfe<\\x00a\\x00>\\x00x'": 'ExpatError: unclosed token: line 1, column 4',
    "document b'\\xff\\xfe<\\x00a\\x00>\\x00x\\x00\\x00\\xd8'": 'ExpatError: partial character: line 1, column 5',
    'errors: every expat code': '(44, True, 36, False)',
    'flag buffer_text reads back as a bool': '[False, False, True, True, False]',
    'flag namespace_prefixes reads back as a bool': '[False, False, True, True, False]',
    'flag ordered_attributes reads back as a bool': '[False, False, True, True, False]',
    'flag specified_attributes reads back as a bool': '[False, False, True, True, False]',
    'latin-1 text is cut by its UTF-8 length': '[512, 88]',
    "maximum amplification 'abc'": 'TypeError: must be real number, not str',
    'maximum amplification 0.99': '"ExpatError: \'max_factor\' must be at least 1.0 (code 41)"',
    'maximum amplification 1': 'None',
    'maximum amplification 1.0': 'None',
    'maximum amplification None': 'TypeError: must be real number, not NoneType',
    'maximum amplification inf': 'None',
    'maximum amplification nan': '"ExpatError: \'max_factor\' must be at least 1.0 (code 41)"',
    'maximum amplification on a sub-parser': "'ExpatError: parser must be a root parser (code 41)'",
    'no returns_unicode to read': "AttributeError: 'pyexpat.xmlparser' object has no attribute 'returns_unicode'",
    'no returns_unicode to set': "AttributeError: 'pyexpat.xmlparser' object has no attribute 'returns_unicode' and no __dict__ for setting new attributes",
    'text cut by a Parse call is delivered at its end': "[3, '|']",
    'the default limits refuse a billion laughs': 'ExpatError 43',
}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL',
                                  k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)
