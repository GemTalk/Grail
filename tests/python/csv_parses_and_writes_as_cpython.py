"""csv over a port of CPython's _csv (test_csv: 23F 79E before).

Grail's csv was its own reduced module: dialects only as keyword arguments,
no Dialect, Sniffer, registry or strict mode, a quoted field's line endings
replaced with \\n (#1235), and each field built a character at a time with a
concatenation.  csv.py is now CPython 3.14.8's, verbatim, over _csv.py, a
port of Modules/_csv.c: its Dialect validation, reader state machine,
writer quoting, registry and field size limit, with its messages.

What must match CPython is every answer below: dialect validation and its
messages, the argument errors, reading in each state of _csv.c's machine
(quoted line endings kept, escapes, an escaped line ending, strict mode, the
field size limit, QUOTE_NOTNULL and QUOTE_STRINGS), writing in every quoting
mode, the registry, and the Sniffer.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import csv
import io
import sys
from decimal import Decimal

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def outcome(thunk):
    try:
        return repr(thunk())
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def read(lines, **kw):
    return outcome(lambda: list(csv.reader(lines, **kw)))


def write(rows, **kw):
    def go():
        buf = io.StringIO()
        w = csv.writer(buf, **kw)
        for row in rows:
            w.writerow(row)
        return buf.getvalue()
    return outcome(go)


def attrs(d):
    return [getattr(d, k) for k in ('delimiter', 'doublequote', 'escapechar',
                                    'lineterminator', 'quotechar', 'quoting',
                                    'skipinitialspace', 'strict')]


D = csv.reader([]).dialect.__class__

t('the default dialect', lambda: attrs(csv.reader([]).dialect))
t('a dialect from keywords', lambda: attrs(csv.writer(io.StringIO(), delimiter=':', doublequote=0, escapechar='\\', lineterminator='\r', quotechar='*', quoting=csv.QUOTE_NONE, skipinitialspace=1, strict=[1]).dialect))
t('a dialect from a class with keyword overrides',
  lambda: [attrs(csv.reader([], csv.excel_tab).dialect), attrs(csv.reader([], 'unix', quoting=csv.QUOTE_MINIMAL).dialect), attrs(csv.reader([], dialect='excel-tab', delimiter=';').dialect)])
t('quotechar=None without quoting means QUOTE_NONE',
  lambda: [D(quotechar=None).quoting, outcome(lambda: D(quotechar=None, quoting=csv.QUOTE_ALL))])
t('a Dialect with nothing to change is reused',
  lambda: (lambda d: [D(d) is d, D(d, strict=True) is d, D(dialect=d) is d])(D()))
t('dialect type errors', lambda: [outcome(lambda: D(**kw)) for kw in (
    {'delimiter': None}, {'delimiter': ''}, {'delimiter': 'ab'}, {'delimiter': 1},
    {'escapechar': 1}, {'escapechar': ''}, {'quotechar': 'ab'}, {'lineterminator': 1},
    {'lineterminator': None}, {'quoting': None}, {'quoting': True}, {'quoting': 2 ** 40},
    {'quoting': 9}, {'quoting': -1}, {'quoting': csv.QUOTE_ALL, 'quotechar': None})])
t('dialect value errors', lambda: [outcome(lambda: attrs(D(**kw))) for kw in (
    {'delimiter': '\n'}, {'escapechar': '\r'}, {'quotechar': '\n'},
    {'escapechar': ' ', 'skipinitialspace': True}, {'quotechar': ' ', 'skipinitialspace': True},
    {'delimiter': ' ', 'skipinitialspace': True}, {'delimiter': 'x', 'lineterminator': 'xy'},
    {'escapechar': 'y', 'lineterminator': 'xy'}, {'delimiter': '^', 'escapechar': '^'},
    {'delimiter': '^', 'quotechar': '^'}, {'escapechar': '^', 'quotechar': '^'},
    {'delimiter': '\x85', 'lineterminator': '\x85'})])
t('dialect argument errors', lambda: [
    outcome(lambda: D(*range(10))),
    outcome(lambda: D(**dict.fromkeys('abcdefghij'))),
    outcome(lambda: D('excel', dialect='excel')),
    outcome(lambda: D(bad_attr=0)),
    outcome(lambda: D(delimitr=',')),
    outcome(lambda: D('no such dialect'))])
t('a dialect is read-only', lambda: [
    outcome(lambda: setattr(D(), 'delimiter', ';')),
    outcome(lambda: delattr(D(), 'quoting')),
    outcome(lambda: setattr(D(), 'strict', True)),
    outcome(lambda: delattr(D(), 'doublequote')),
    outcome(lambda: D().__reduce_ex__(2)),
    outcome(lambda: D().__reduce__())])
t('reader and writer argument errors', lambda: [
    outcome(lambda: csv.reader()),
    outcome(lambda: csv.reader([], 'excel', 'x')),
    outcome(lambda: csv.reader(None)),
    outcome(lambda: csv.reader([], 'nope')),
    outcome(lambda: csv.writer()),
    outcome(lambda: csv.writer(object())),
    outcome(lambda: csv.writer(io.StringIO(), 'excel', 'x'))])

QUOTED_EOLS = ['a,"b\r\n', 'c"\r\n', 'x,"MATH 106-B\n\r (1420)"\r\n']
t('line endings inside a quoted field are kept (#1235)', lambda: [
    read(QUOTED_EOLS),
    read(['a,"b\r\nc"\r\nd,e\r\n']),
    read(io.StringIO('a,"b\r\nc"\r\nd,e\r\n', newline='')),
    read(io.StringIO('a,"b\rc"\rd,e\r', newline=''))])
t('records, empty lines and line endings', lambda: [
    read(['']), read(['\r\n']), read(['a,b\r\n', '\r\n', 'c\n']), read(['a,', ',b', ',']),
    read(['a\rb']), read(['a\nb']), read(['"a"b']), read(['"a" b,c']), read(['a"b"c']),
    read(['"a""b"']), read(['""']), read(['"', ''])])
t('quoting and doublequote', lambda: [
    read(['"a,b",c']), read(['"a""b",c'], doublequote=False),
    read(["'a,b',c"], quotechar="'"), read(['"a,b",c'], quoting=csv.QUOTE_NONE),
    read(['"a,b",c'], quotechar=None)])
t('escapechar', lambda: [
    read(['a\\,b,c'], escapechar='\\'), read(['"a\\"b",c'], escapechar='\\'),
    read(['a\\', 'b'], escapechar='\\'), read(['a\\\nb', 'c,d'], escapechar='\\'),
    read(['a\\\n', 'b,c'], escapechar='\\'), read(['a\\\nb,x', 'c,d'], escapechar='\\'),
    read(['"a\\', 'b"'], escapechar='\\'), read(['a,b\\'], escapechar='\\', quoting=csv.QUOTE_NONE),
    read(['\\a,b'], escapechar='\\')])
t('skipinitialspace', lambda: [
    read(['a, b,  "c, d"'], skipinitialspace=True), read(['a, , b'], skipinitialspace=True),
    read([' '], skipinitialspace=True), read(['a  b'], delimiter=' ', skipinitialspace=True)])
t('strict mode', lambda: [
    read(['"a"b'], strict=True), read(['"a'], strict=True), read(['"a"'], strict=True),
    read(['a;"b"c'], delimiter=';', strict=True), read(['"ab"'], strict=True)])
t('QUOTE_NONNUMERIC, QUOTE_STRINGS and QUOTE_NOTNULL when reading', lambda: [
    read(['1,"2",3.5,"x",'], quoting=csv.QUOTE_NONNUMERIC),
    read(['1,abc'], quoting=csv.QUOTE_NONNUMERIC),
    read(['1,"2",,""'], quoting=csv.QUOTE_STRINGS),
    read(['1,"2",,""'], quoting=csv.QUOTE_NOTNULL),
    read([','], quoting=csv.QUOTE_NOTNULL)])
t('reader errors', lambda: [
    read([b'a,b']), read([1]), read(['a,b\x00c']),
    outcome(lambda: next(csv.reader(iter(())))),
    outcome(lambda: list(csv.reader(io.StringIO('a,b\nc\r\nd,"e\nf"\n', newline=''))))])


def line_nums():
    rd = csv.reader(['a,b\r\n', '"c\r\n', 'd",e\r\n', '\r\n', 'f\r\n'])
    out = [rd.line_num]
    for row in rd:
        out.append((row, rd.line_num))
    return out


t('line_num counts physical lines', line_nums)


def field_limits():
    old = csv.field_size_limit()
    try:
        out = [old, csv.field_size_limit(5), csv.field_size_limit()]
        out.append(read(['12345,"12345"']))
        out.append(read(['123456']))
        out.append(read(['"123456"']))
        out.append(read(['12\\345'], escapechar='\\'))
        csv.field_size_limit(0)
        out.append(read(['a']))
        out.append(read([',,']))
        out.append(outcome(lambda: csv.field_size_limit('5')))
        out.append(outcome(lambda: csv.field_size_limit(True)))
        out.append(outcome(lambda: csv.field_size_limit(2 ** 70)))
    finally:
        csv.field_size_limit(old)
    out.append(csv.field_size_limit())
    return out


t('the field size limit', field_limits)
t('a long field', lambda: (lambda x: [len(row[1]) for row in csv.reader(['a,"%s"' % x, 'b,%s' % x, 'c,"%s' % x[:1000], x[1000:] + '"'])])('y' * 100000))

ROWS = [['a', 'b,c', 'd"e', 'f\ng', 'h\ri', '', None, 1, 2.5, True, Decimal('1.5'), 'j k']]
t('writing in each quoting mode', lambda: [
    write(ROWS), write(ROWS, quoting=csv.QUOTE_ALL), write(ROWS, quoting=csv.QUOTE_NONNUMERIC),
    write(ROWS, quoting=csv.QUOTE_STRINGS), write(ROWS, quoting=csv.QUOTE_NOTNULL),
    write(ROWS, quoting=csv.QUOTE_NONE, escapechar='\\'), write(ROWS, quoting=csv.QUOTE_NONE)])
t('writing with escapechar, doublequote and lineterminator', lambda: [
    write([['a"b', 'c\\d']], escapechar='\\'), write([['a"b']], doublequote=False),
    write([['a"b', 'c\\d']], doublequote=False, escapechar='\\'), write([['a"b']], quotechar="'"),
    write([['a;b', 'c!d']], lineterminator='!\n'), write([['a', 'b']], lineterminator=''),
    write([['a', 'b']], delimiter='\t'), write([['é', '\u20ac', '\U0001F600,']])])
t('writing empty fields and rows', lambda: [
    write([[]]), write([['']]), write([[None]]), write([['', '']]), write([['']], quoting=csv.QUOTE_NONE),
    write([[None]], quoting=csv.QUOTE_NOTNULL), write([['']], quoting=csv.QUOTE_NOTNULL),
    write([[None]], quoting=csv.QUOTE_STRINGS), write([['', 'a']], delimiter=' ', skipinitialspace=True),
    write([[None, 'a']], delimiter=' ', skipinitialspace=True, quoting=csv.QUOTE_NOTNULL),
    write([['', 'a']], delimiter=' ', skipinitialspace=True, quoting=csv.QUOTE_NONE)])


class Raising:
    def __str__(self):
        raise ValueError('no str')


t('writer errors', lambda: [
    write([1]), write([[Raising()]]), write([['a,b']], quoting=csv.QUOTE_NONE),
    outcome(lambda: csv.writer(io.StringIO()).writerows(1)),
    outcome(lambda: csv.writer(io.StringIO()).writerow('ab')),
    outcome(lambda: csv.writer(io.StringIO()).writerows([['a'], ['b']]))])


def registry():
    out = [sorted(csv.list_dialects())]
    csv.register_dialect('grail-test', delimiter=';', quoting=csv.QUOTE_ALL)
    try:
        out.append(attrs(csv.get_dialect('grail-test')))
        out.append(write([['a', 1]], dialect='grail-test'))
        csv.register_dialect('grail-test', 'unix', lineterminator='\r')
        out.append(attrs(csv.get_dialect('grail-test')))
        out.append('grail-test' in csv.list_dialects())
    finally:
        csv.unregister_dialect('grail-test')
    out.append(sorted(csv.list_dialects()))
    out.append([outcome(f) for f in (
        lambda: csv.get_dialect('grail-test'), lambda: csv.unregister_dialect('grail-test'),
        lambda: csv.register_dialect(1), lambda: csv.register_dialect(),
        lambda: csv.register_dialect('x', 'excel', 'y'), lambda: csv.register_dialect('x', bad=1),
        lambda: csv.get_dialect([]))])
    return out


t('the dialect registry', registry)


class Semicolons(csv.Dialect):
    delimiter = ';'
    quotechar = '"'
    doublequote = True
    skipinitialspace = False
    lineterminator = '\n'
    quoting = csv.QUOTE_MINIMAL


class Incomplete(csv.Dialect):
    delimiter = ';'


t('csv.Dialect subclasses', lambda: [
    read(['a;"b;c"'], dialect=Semicolons), write([['a', 'b;c']], dialect=Semicolons),
    outcome(lambda: Semicolons()._valid), outcome(lambda: Incomplete()),
    outcome(lambda: csv.Dialect())])

def sniffed(d):
    # A sniffed dialect is a csv.Dialect subclass, with no strict.
    return [getattr(d, k) for k in ('delimiter', 'doublequote', 'escapechar',
                                    'lineterminator', 'quotechar', 'quoting',
                                    'skipinitialspace')]


SAMPLE = 'name;qty;price\r\napple;3;1.25\r\npear;10;0.5\r\n"fig, dried";7;2.0\r\n'
t('Sniffer', lambda: [
    sniffed(csv.Sniffer().sniff(SAMPLE)), csv.Sniffer().has_header(SAMPLE),
    sniffed(csv.Sniffer().sniff("'a'|'b'\n'c'|'d'\n")),
    outcome(lambda: csv.Sniffer().sniff('abc')),
    outcome(lambda: csv.Sniffer().sniff(SAMPLE, delimiters=','))])
t('DictReader and DictWriter', lambda: [
    outcome(lambda: list(csv.DictReader(['a,b', '1,2,3', '4']))),
    outcome(lambda: list(csv.DictReader(['a;b', '1;2'], delimiter=';'))),
    outcome(lambda: (lambda b: (csv.DictWriter(b, ['a', 'b'], dialect='unix').writerow({'a': 1}), b.getvalue()))(io.StringIO()))])
t('module names', lambda: [
    sorted(n for n in csv.__all__), csv.__version__, csv.QUOTE_STRINGS, csv.QUOTE_NOTNULL,
    csv.Error.__module__, csv.Error.__mro__[1].__name__, issubclass(csv.Error, Exception),
    D.__name__, D.__module__, csv.reader.__module__, csv.reader.__doc__.splitlines()[0],
    sys.modules['_csv'].__doc__])


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'DictReader and DictWriter': '["[{\'a\': \'1\', \'b\': \'2\', None: [\'3\']}, {\'a\': \'4\', \'b\': None}]", "[{\'a\': \'1\', \'b\': \'2\'}]", \'(7, \\\'"1",""\\\\n\\\')\']',
    'QUOTE_NONNUMERIC, QUOTE_STRINGS and QUOTE_NOTNULL when reading': '["[[1.0, \'2\', 3.5, \'x\', \'\']]", "ValueError: could not convert string to float: \'abc\'", "[[1.0, \'2\', None, \'\']]", "[[\'1\', \'2\', None, \'\']]", \'[[None, None]]\']',
    'Sniffer': '[[\';\', False, None, \'\\r\\n\', \'"\', 0, False], True, [\'|\', False, None, \'\\r\\n\', "\'", 0, False], "<class \'csv.Sniffer.sniff.<locals>.dialect\'>", \'Error: Could not determine delimiter\']',
    'a Dialect with nothing to change is reused': '[True, False, True]',
    'a dialect from a class with keyword overrides': '[[\'\\t\', True, None, \'\\r\\n\', \'"\', 0, False, False], [\',\', True, None, \'\\n\', \'"\', 0, False, False], [\';\', True, None, \'\\r\\n\', \'"\', 0, False, False]]',
    'a dialect from keywords': "[':', False, '\\\\', '\\r', '*', 3, True, True]",
    'a dialect is read-only': '["AttributeError: attribute \'delimiter\' of \'_csv.Dialect\' objects is not writable", "AttributeError: attribute \'quoting\' of \'_csv.Dialect\' objects is not writable", \'AttributeError: readonly attribute\', \'AttributeError: readonly attribute\', "TypeError: cannot pickle \'Dialect\' instances", "TypeError: cannot pickle \'Dialect\' instances"]',
    'a long field': '[100000, 100000, 100000]',
    'csv.Dialect subclasses': '["[[\'a\', \'b;c\']]", \'\\\'a;"b;c"\\\\n\\\'\', \'True\', \'Error: "lineterminator" must be a string, not NoneType\', \'Error: "delimiter" must be a unicode character, not NoneType\']',
    'dialect argument errors': '[\'TypeError: function takes at most 9 arguments (10 given)\', \'TypeError: function takes at most 9 keyword arguments (10 given)\', "TypeError: argument for function given by name (\'dialect\') and position (1)", "TypeError: this function got an unexpected keyword argument \'bad_attr\'", "TypeError: this function got an unexpected keyword argument \'delimitr\'. Did you mean \'delimiter\'?", \'Error: unknown dialect\']',
    'dialect type errors': '[\'TypeError: "delimiter" must be a unicode character, not NoneType\', \'TypeError: "delimiter" must be a unicode character, not a string of length 0\', \'TypeError: "delimiter" must be a unicode character, not a string of length 2\', \'TypeError: "delimiter" must be a unicode character, not int\', \'TypeError: "escapechar" must be a unicode character or None, not int\', \'TypeError: "escapechar" must be a unicode character or None, not a string of length 0\', \'TypeError: "quotechar" must be a unicode character or None, not a string of length 2\', \'TypeError: "lineterminator" must be a string, not int\', \'TypeError: "lineterminator" must be a string, not NoneType\', \'TypeError: "quoting" must be an integer, not NoneType\', \'TypeError: "quoting" must be an integer, not bool\', \'OverflowError: Python int too large to convert to C int\', \'TypeError: bad "quoting" value\', \'TypeError: bad "quoting" value\', \'TypeError: quotechar must be set if quoting enabled\']',
    'dialect value errors': '[\'ValueError: bad delimiter value\', \'ValueError: bad escapechar value\', \'ValueError: bad quotechar value\', \'ValueError: bad escapechar value\', \'ValueError: bad quotechar value\', \'[\\\' \\\', True, None, \\\'\\\\r\\\\n\\\', \\\'"\\\', 0, True, False]\', \'ValueError: bad delimiter or lineterminator value\', \'ValueError: bad escapechar or lineterminator value\', \'ValueError: bad delimiter or escapechar value\', \'ValueError: bad delimiter or quotechar value\', \'ValueError: bad escapechar or quotechar value\', \'ValueError: bad delimiter or lineterminator value\']',
    'escapechar': '["[[\'a,b\', \'c\']]", \'[[\\\'a"b\\\', \\\'c\\\']]\', "[[\'a\\\\nb\']]", "[[\'a\\\\nbc\', \'d\']]", "[[\'a\\\\nb\', \'c\']]", "[[\'a\\\\nb\', \'x\'], [\'c\', \'d\']]", "[[\'a\\\\nb\']]", "[[\'a\', \'b\\\\n\']]", "[[\'a\', \'b\']]"]',
    'line endings inside a quoted field are kept (#1235)': '["[[\'a\', \'b\\\\r\\\\nc\'], [\'x\', \'MATH 106-B\\\\n\\\\r (1420)\']]", "Error: new-line character seen in unquoted field - do you need to open the file with newline=\'\'?", "[[\'a\', \'b\\\\r\\\\nc\'], [\'d\', \'e\']]", "[[\'a\', \'b\\\\rc\'], [\'d\', \'e\']]"]',
    'line_num counts physical lines': "[0, (['a', 'b'], 1), (['c\\r\\nd', 'e'], 3), ([], 4), (['f'], 5)]",
    'module names': "[['Dialect', 'DictReader', 'DictWriter', 'Error', 'QUOTE_ALL', 'QUOTE_MINIMAL', 'QUOTE_NONE', 'QUOTE_NONNUMERIC', 'QUOTE_NOTNULL', 'QUOTE_STRINGS', 'Sniffer', 'excel', 'excel_tab', 'field_size_limit', 'get_dialect', 'list_dialects', 'reader', 'register_dialect', 'unix_dialect', 'unregister_dialect', 'writer'], '1.0', 4, 5, '_csv', 'Exception', True, 'Dialect', '_csv', '_csv', 'Return a reader object that will process lines from the given iterable.', 'CSV parsing and writing.\\n']",
    'quotechar=None without quoting means QUOTE_NONE': "[3, 'TypeError: quotechar must be set if quoting enabled']",
    'quoting and doublequote': '["[[\'a,b\', \'c\']]", \'[[\\\'a"b"\\\', \\\'c\\\']]\', "[[\'a,b\', \'c\']]", \'[[\\\'"a\\\', \\\'b"\\\', \\\'c\\\']]\', \'[[\\\'"a\\\', \\\'b"\\\', \\\'c\\\']]\']',
    'reader and writer argument errors': '[\'TypeError: reader expected at least 1 argument, got 0\', \'TypeError: reader expected at most 2 arguments, got 3\', "TypeError: \'NoneType\' object is not iterable", \'Error: unknown dialect\', \'TypeError: writer expected at least 1 argument, got 0\', \'TypeError: argument 1 must have a "write" method\', \'TypeError: writer expected at most 2 arguments, got 3\']',
    'reader errors': '[\'Error: iterator should return strings, not bytes (the file should be opened in text mode)\', \'Error: iterator should return strings, not int (the file should be opened in text mode)\', "[[\'a\', \'b\\\\x00c\']]", \'StopIteration: \', "[[\'a\', \'b\'], [\'c\'], [\'d\', \'e\\\\nf\']]"]',
    'records, empty lines and line endings': '[\'[[]]\', \'[[]]\', "[[\'a\', \'b\'], [], [\'c\']]", "[[\'a\', \'\'], [\'\', \'b\'], [\'\', \'\']]", "Error: new-line character seen in unquoted field - do you need to open the file with newline=\'\'?", "Error: new-line character seen in unquoted field - do you need to open the file with newline=\'\'?", "[[\'ab\']]", "[[\'a b\', \'c\']]", \'[[\\\'a"b"c\\\']]\', \'[[\\\'a"b\\\']]\', "[[\'\']]", "[[\'\']]"]',
    'skipinitialspace': '["[[\'a\', \'b\', \'c, d\']]", "[[\'a\', \'\', \'b\']]", "[[\'\']]", "[[\'a\', \'b\']]"]',
    'strict mode': '[\'Error: \\\',\\\' expected after \\\'"\\\'\', \'Error: unexpected end of data\', "[[\'a\']]", \'Error: \\\';\\\' expected after \\\'"\\\'\', "[[\'ab\']]"]',
    'the default dialect': '[\',\', True, None, \'\\r\\n\', \'"\', 0, False, False]',
    'the dialect registry': '[[\'excel\', \'excel-tab\', \'unix\'], [\';\', True, None, \'\\r\\n\', \'"\', 1, False, False], \'\\\'"a";"1"\\\\r\\\\n\\\'\', [\',\', True, None, \'\\r\', \'"\', 1, False, False], True, [\'excel\', \'excel-tab\', \'unix\'], [\'Error: unknown dialect\', \'Error: unknown dialect\', \'TypeError: dialect name must be a string\', \'TypeError: register_dialect expected at least 1 argument, got 0\', \'TypeError: register_dialect expected at most 2 arguments, got 3\', "TypeError: this function got an unexpected keyword argument \'bad\'", "TypeError: cannot use \'list\' as a dict key (unhashable type: \'list\')"]]',
    'the field size limit': '[131072, 131072, 5, "[[\'12345\', \'12345\']]", \'Error: field larger than field limit (5)\', \'Error: field larger than field limit (5)\', "[[\'12345\']]", \'Error: field larger than field limit (0)\', "[[\'\', \'\', \'\']]", \'TypeError: limit must be an integer\', \'TypeError: limit must be an integer\', \'OverflowError: Python int too large to convert to C ssize_t\', 131072]',
    'writer errors': '[\'Error: iterable expected, not int\', \'ValueError: no str\', \'Error: need to escape, but no escapechar set\', "TypeError: \'int\' object is not iterable", \'5\', \'None\']',
    'writing empty fields and rows': '["\'\\\\r\\\\n\'", \'\\\'""\\\\r\\\\n\\\'\', \'\\\'""\\\\r\\\\n\\\'\', "\',\\\\r\\\\n\'", \'Error: single empty field record must be quoted\', \'Error: single empty field record must be quoted\', \'\\\'""\\\\r\\\\n\\\'\', \'Error: single empty field record must be quoted\', \'\\\'"" a\\\\r\\\\n\\\'\', \'Error: empty field must be quoted if delimiter is a space and skipinitialspace is true\', \'Error: empty field must be quoted if delimiter is a space and skipinitialspace is true\']',
    'writing in each quoting mode': '[\'\\\'a,"b,c","d""e","f\\\\ng","h\\\\ri",,,1,2.5,True,1.5,j k\\\\r\\\\n\\\'\', \'\\\'"a","b,c","d""e","f\\\\ng","h\\\\ri","","","1","2.5","True","1.5","j k"\\\\r\\\\n\\\'\', \'\\\'"a","b,c","d""e","f\\\\ng","h\\\\ri","","",1,2.5,True,1.5,"j k"\\\\r\\\\n\\\'\', \'\\\'"a","b,c","d""e","f\\\\ng","h\\\\ri","",,1,2.5,True,1.5,"j k"\\\\r\\\\n\\\'\', \'\\\'"a","b,c","d""e","f\\\\ng","h\\\\ri","",,"1","2.5","True","1.5","j k"\\\\r\\\\n\\\'\', \'\\\'a,b\\\\\\\\,c,d\\\\\\\\"e,f\\\\\\\\\\\\ng,h\\\\\\\\\\\\ri,,,1,2.5,True,1.5,j k\\\\r\\\\n\\\'\', \'Error: need to escape, but no escapechar set\']',
    'writing with escapechar, doublequote and lineterminator': '[\'\\\'"a""b",c\\\\\\\\\\\\\\\\d\\\\r\\\\n\\\'\', \'Error: need to escape, but no escapechar set\', \'\\\'a\\\\\\\\"b,c\\\\\\\\\\\\\\\\d\\\\r\\\\n\\\'\', \'\\\'a"b\\\\r\\\\n\\\'\', \'\\\'a;b,"c!d"!\\\\n\\\'\', "\'a,b\'", "\'a\\\\tb\\\\r\\\\n\'", \'\\\'é,€,"😀,"\\\\r\\\\n\\\'\']',
}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)
