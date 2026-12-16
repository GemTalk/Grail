# How inspect and help() describe a functools.singledispatchmethod.
#
# inspect.isroutine said no to one, so classify_class_attrs called it 'data' and
# help() printed ``m = <single dispatch method A.m>'' under "Data and other
# attributes" where CPython prints ``m(self, x: int) -> str'' under "Methods".
# The causes, each with a wider reach:
#
#  * inspect.ismethoddescriptor was a stub, False for nearly every descriptor;
#  * inspect.signature() answered ``()'' for an object that is not callable;
#  * an instance given a function's annotations (functools.update_wrapper) had
#    the signature ``() -> T'' when __wrapped__ was not followed;
#  * Signature.format ignored quote_annotation_strings, so help() quoted every
#    annotation: ``f(x: 'int') -> 'str''';
#  * the descriptor in the class's __dict__ reported the name, doc, module and
#    annotations of the method it decorates.
#
# EXPECTED holds CPython 3.14's answers, not Grail's.

import functools
import inspect
import pydoc
import re

r = {}


class Described:
    "A class to describe."

    @functools.singledispatchmethod
    def m(self, x: int, y=1, *, k=None) -> str:
        "Doc of m."

    @m.register(int)
    def m_int(self, x, y=1, *, k=None):
        return 'int'

    @functools.singledispatchmethod
    @classmethod
    def c(cls, x: int) -> str:
        "Doc of c."

    @functools.singledispatchmethod
    @staticmethod
    def s(x: 'int') -> str:
        "Doc of s."

    @functools.singledispatchmethod
    def undocumented(self, x):
        pass

    def plain(self, x: int):
        "Doc of plain."


class Inherits(Described):
    "A subclass."

    @functools.singledispatchmethod
    def own(self, z):
        "Doc of own."


def predicates(value):
    names = ('ismethod', 'isfunction', 'isbuiltin', 'isclass', 'isdatadescriptor',
             'ismethoddescriptor', 'isroutine')
    return [name for name in names if getattr(inspect, name)(value)]


def raised(callable_, *args, **kwargs):
    try:
        return callable_(*args, **kwargs)
    except Exception as exc:
        return '%s: %s' % (type(exc).__name__,
                           re.sub(r' at 0x[0-9a-fA-F]+', '', str(exc)))


def text_of(value):
    """help()'s text without its first line, which names the module."""
    return pydoc.plain(pydoc.render_doc(value)).split('\n', 2)[2]


def section_names(cls):
    """{help() section: [first line of each entry]}."""
    sections, current = {}, None
    for line in text_of(cls).splitlines():
        if line.startswith(' |  ') and line.endswith(':'):
            current = sections.setdefault(line[4:-1], [])
        elif current is not None and re.match(r' \|  \w', line):
            current.append(line[4:])
    return sections


NAMES = ('m', 'c', 's', 'undocumented')

# --- The predicates -----------------------------------------------------------

r['a_read_is_a_routine'] = [
    predicates(getattr(owner, name))
    for owner in (Described, Described(), Inherits, Inherits()) for name in NAMES]
r['the_descriptor_is_a_method_descriptor'] = [
    predicates(Described.__dict__[name]) for name in NAMES]
r['functools_names_the_class'] = [
    functools._singledispatchmethod_get is type(Described.m),
    isinstance(Described().m, functools._singledispatchmethod_get),
    isinstance(Described.__dict__['m'], functools._singledispatchmethod_get)]


class OnlyGet:
    def __get__(self, obj, cls=None):
        return self


class GetAndSet(OnlyGet):
    def __set__(self, obj, value):
        pass


class GetAndDelete(OnlyGet):
    def __delete__(self, obj):
        pass


class OnlySet:
    def __set__(self, obj, value):
        pass


class Holder:
    def method(self):
        pass

    @classmethod
    def class_method(cls):
        pass

    @staticmethod
    def static_method():
        pass

    @property
    def prop(self):
        return 1

    @functools.cached_property
    def cached(self):
        return 1

    partial_method = functools.partialmethod(method)


r['other_descriptors'] = {
    name: predicates(value) for name, value in (
        ('only __get__', OnlyGet()), ('and __set__', GetAndSet()),
        ('and __delete__', GetAndDelete()), ('only __set__', OnlySet()),
        ('classmethod', Holder.__dict__['class_method']),
        ('staticmethod', Holder.__dict__['static_method']),
        ('property', Holder.__dict__['prop']),
        ('cached_property', Holder.__dict__['cached']),
        ('partialmethod', Holder.__dict__['partial_method']),
        ('str.upper', str.upper), ('dict fromkeys', dict.__dict__['fromkeys']),
        ('object.__eq__', object.__eq__))}
r['not_descriptors'] = {
    name: predicates(value) for name, value in (
        ('function', predicates), ('lambda', lambda: 1), ('method', Holder().method),
        ('method of class', Holder.method), ('classmethod', Holder.class_method),
        ('staticmethod', Holder.static_method), ('len', len), ('append', [].append),
        ('class', Holder), ('instance', Holder()), ('int', 3), ('None', None),
        ('module', functools))}

# --- classify_class_attrs and getmembers --------------------------------------


def kinds(cls):
    return sorted((a.name, a.kind, a.defining_class.__name__)
                  for a in inspect.classify_class_attrs(cls) if not a.name.startswith('__'))


r['classified_as_methods'] = [kinds(Described), kinds(Inherits)]
r['getmembers_finds_them'] = [
    [name for name, _ in inspect.getmembers(owner, inspect.isroutine) if not name.startswith('__')]
    for owner in (Described, Described())]

# --- signature ----------------------------------------------------------------

r['signature_of_a_read'] = [
    str(inspect.signature(getattr(owner, name)))
    for owner in (Described, Described()) for name in NAMES]
r['signature_without_following'] = [
    [str(sig), list(sig.parameters), [str(p.kind) for p in sig.parameters.values()]]
    for sig in (inspect.signature(owner.m, follow_wrapped=False)
                for owner in (Described, Described()))]
spec = inspect.getfullargspec(Described.m)
r['getfullargspec'] = [spec.varargs, spec.varkw, spec.annotations]
r['signature_of_the_descriptor'] = raised(inspect.signature, Described.__dict__['m'])
r['signature_of_what_is_not_callable'] = [
    raised(inspect.signature, value)
    for value in (3, 'text', None, Holder(), Holder.__dict__['prop'], OnlyGet())]


class Wrapper:
    def __init__(self, function):
        functools.update_wrapper(self, function)

    def __call__(self, *args, **kwargs):
        return None


def annotated(a: int, b: 'str' = 'x') -> float:
    "Doc of annotated."


def only_returns() -> int:
    pass


r['signature_of_a_wrapper_object'] = [
    [str(inspect.signature(Wrapper(f))), str(inspect.signature(Wrapper(f), follow_wrapped=False))]
    for f in (annotated, only_returns)]
r['signature_of_only_returns'] = str(inspect.signature(only_returns))

# --- The descriptor is an object of its own -----------------------------------

descriptor = Described.__dict__['m']
r['metadata_of_the_descriptor'] = [
    inspect.getdoc(descriptor), descriptor.__module__, type(descriptor).__doc__ == descriptor.__doc__,
    [hasattr(descriptor, name) for name in ('__name__', '__qualname__', '__annotations__')],
    repr(descriptor)]
r['missing_name'] = raised(lambda: descriptor.__name__)
r['metadata_of_a_read'] = [
    [inspect.getdoc(read), read.__module__ == __name__, read.__name__, read.__qualname__,
     sorted(read.__annotations__), inspect.getmodule(read).__name__ == __name__]
    for read in (Described.m, Described().m)]

# --- help() -------------------------------------------------------------------

r['help_of_the_class'] = {
    name: lines for name, lines in section_names(Described).items() if 'ethods' in name or 'other' in name}
r['help_of_a_subclass'] = {
    name: lines for name, lines in section_names(Inherits).items() if 'ethods' in name or 'other' in name}
r['help_of_a_read'] = [text_of(getattr(owner, name))
                       for owner in (Described, Described()) for name in ('m', 'c', 's')]
r['help_of_the_descriptor'] = pydoc.plain(pydoc.render_doc(descriptor))
r['html_of_a_read'] = pydoc.html.document(Described.m, 'm')
r['help_does_not_quote_annotations'] = text_of(annotated)

# --- Signature.format ---------------------------------------------------------

signature = inspect.signature(annotated)
r['format'] = [
    signature.format(), signature.format(quote_annotation_strings=False),
    signature.format(max_width=10), signature.format(max_width=10, quote_annotation_strings=False),
    str(signature)]


READS = '(self, x: int, y=1, *, k=None) -> str'
METHODS = [('c', 'method', 'Described'), ('m', 'method', 'Described'),
           ('m_int', 'method', 'Described'), ('plain', 'method', 'Described'),
           ('s', 'method', 'Described'), ('undocumented', 'method', 'Described')]
LINES = ['c(cls, x: int) -> str', 'm' + READS, 'm_int(self, x, y=1, *, k=None)',
         'plain(self, x: int)', 's(x: int) -> str', 'undocumented(self, x)']

EXPECTED = {
    'a_read_is_a_routine': [['isroutine']] * 16,
    'the_descriptor_is_a_method_descriptor': [['ismethoddescriptor', 'isroutine']] * 4,
    'functools_names_the_class': [True, True, False],
    'other_descriptors': {
        'only __get__': ['ismethoddescriptor', 'isroutine'],
        'and __set__': ['isdatadescriptor'],
        'and __delete__': ['isdatadescriptor'],
        'only __set__': ['isdatadescriptor'],
        'classmethod': ['ismethoddescriptor', 'isroutine'],
        'staticmethod': ['ismethoddescriptor', 'isroutine'],
        'property': ['isdatadescriptor'],
        'cached_property': ['ismethoddescriptor', 'isroutine'],
        'partialmethod': ['ismethoddescriptor', 'isroutine'],
        'str.upper': ['ismethoddescriptor', 'isroutine'],
        'dict fromkeys': ['ismethoddescriptor', 'isroutine'],
        'object.__eq__': ['ismethoddescriptor', 'isroutine']},
    'not_descriptors': {
        'function': ['isfunction', 'isroutine'],
        'lambda': ['isfunction', 'isroutine'],
        'method': ['ismethod', 'isroutine'],
        'method of class': ['isfunction', 'isroutine'],
        'classmethod': ['ismethod', 'isroutine'],
        'staticmethod': ['isfunction', 'isroutine'],
        'len': ['isbuiltin', 'isroutine'],
        'append': ['isbuiltin', 'isroutine'],
        'class': ['isclass'],
        'instance': [], 'int': [], 'None': [], 'module': []},
    'classified_as_methods': [
        METHODS,
        METHODS[:3] + [('own', 'method', 'Inherits')] + METHODS[3:]],
    'getmembers_finds_them': [['c', 'm', 'm_int', 'plain', 's', 'undocumented']] * 2,
    'signature_of_a_read': [READS, '(cls, x: int) -> str', "(x: 'int') -> str", '(self, x)'] * 2,
    'signature_without_following': [
        ['(*args, **kwargs)', ['args', 'kwargs'], ['VAR_POSITIONAL', 'VAR_KEYWORD']]] * 2,
    'getfullargspec': ['args', 'kwargs', {}],
    'signature_of_the_descriptor':
        'TypeError: <single dispatch method descriptor Described.m> is not a callable object',
    'signature_of_what_is_not_callable': [
        'TypeError: 3 is not a callable object',
        "TypeError: 'text' is not a callable object",
        'TypeError: None is not a callable object',
        'TypeError: <%s.Holder object> is not a callable object' % __name__,
        'TypeError: <property object> is not a callable object',
        'TypeError: <%s.OnlyGet object> is not a callable object' % __name__],
    'signature_of_a_wrapper_object': [
        ["(a: int, b: 'str' = 'x') -> float", '(*args, **kwargs)'],
        ['() -> int', '(*args, **kwargs)']],
    'signature_of_only_returns': '() -> int',
    'metadata_of_the_descriptor': [
        'Single-dispatch generic method descriptor.\n\nSupports wrapping existing descriptors.',
        'functools', True, [False, False, False],
        '<single dispatch method descriptor Described.m>'],
    'missing_name': "AttributeError: 'singledispatchmethod' object has no attribute '__name__'",
    'metadata_of_a_read': [
        ['Doc of m.', True, 'm', 'Described.m', ['return', 'x'], True]] * 2,
    'help_of_the_class': {'Methods defined here': LINES},
    'help_of_a_subclass': {
        'Methods defined here': ['own(self, z)'],
        'Methods inherited from Described': LINES},
    'help_of_a_read': ['m' + READS + '\n    Doc of m.\n',
                       'c(cls, x: int) -> str\n    Doc of c.\n',
                       's(x: int) -> str\n    Doc of s.\n'] * 2,
    'help_of_the_descriptor':
        'Python Library Documentation: singledispatchmethod in module functools\n\n'
        '<single dispatch method descriptor Described.m>',
    'html_of_a_read':
        '<dl><dt><a name="-m"><strong>m</strong></a>(self, x: int, y=1, *, k=None) -&gt; str</dt>'
        '<dd><span class="code">Doc&nbsp;of&nbsp;m.</span></dd></dl>\n',
    'help_does_not_quote_annotations':
        "annotated(a: int, b: str = 'x') -> float\n    Doc of annotated.\n",
    'format': [
        "(a: int, b: 'str' = 'x') -> float", "(a: int, b: str = 'x') -> float",
        "(\n    a: int,\n    b: 'str' = 'x'\n) -> float",
        "(\n    a: int,\n    b: str = 'x'\n) -> float",
        "(a: int, b: 'str' = 'x') -> float"],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-42s -> %s' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, ascii(actual)))
    print(SUMMARY)
