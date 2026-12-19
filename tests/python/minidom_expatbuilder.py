"""xml.dom.minidom parses, through xml.dom.expatbuilder and Grail's pyexpat.

    from xml.dom import minidom
    minidom.parseString('<a/>')     # ImportError: cannot import name
                                    # 'expatbuilder' from 'xml.dom'

minidom.parse and parseString, xml.dom.xmlbuilder's DOMBuilder and
getDOMImplementation().createDocument's callers all build through
expatbuilder, the one xml.dom module Grail had not vendored.  It is CPython
3.14.8's, verbatim.  What it needed from pyexpat was the parser's `intern`
dict: CPython's ParserCreate gives each parser one unless the caller passes
its own, or None to turn interning off, and reports each element and
attribute name through it, so a name seen twice is one string.

Every expectation was measured against CPython 3.14.
"""

import io
import pyexpat
from xml.dom import minidom, expatbuilder, xmlbuilder

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:300])


DOC = ('<?xml version="1.0"?>'
       '<!DOCTYPE r [<!ENTITY e "x"><!NOTATION n SYSTEM "n.dtd">]>'
       '<r a="1" xmlns:p="urn:p"><p:c q="2">t&amp;u&e;</p:c>'
       '<!-- c --><?pi d?><![CDATA[<z>]]></r>')


def tree(node):
    out = []
    for c in node.childNodes:
        out.append((c.nodeType, c.nodeName, c.nodeValue,
                    tree(c) if c.childNodes else None))
    return out


def error_of(fn):
    try:
        fn()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)
    return 'no error'


# ------------------------------------------------------------ the builder

check('parseString_round_trips',
      lambda: minidom.parseString(DOC).toxml(),
      '<?xml version="1.0" ?><!DOCTYPE r [<!ENTITY e "x"><!NOTATION n SYSTEM'
      ' "n.dtd">]><r xmlns:p="urn:p" a="1"><p:c q="2">t&amp;ux</p:c>'
      '<!-- c --><?pi d?><![CDATA[<z>]]></r>')

check('parseString_builds_every_node_type',
      lambda: tree(minidom.parseString(DOC)),
      [(10, 'r', None, None),
       (1, 'r', None, [(1, 'p:c', None, [(3, '#text', 't&ux', None)]),
                       (8, '#comment', ' c ', None),
                       (7, 'pi', 'd', None),
                       (4, '#cdata-section', '<z>', None)])])

check('parse_reads_a_binary_file',
      lambda: minidom.parse(io.BytesIO(b'<a><b x="1"/>t</a>')).toxml(),
      '<?xml version="1.0" ?><a><b x="1"/>t</a>')


def _doctype():
    d = minidom.parseString(DOC).doctype
    return (d.name,
            [d.entities.item(i).nodeName for i in range(d.entities.length)],
            [d.notations.item(i).nodeName for i in range(d.notations.length)],
            d.internalSubset)


check('doctype_entities_and_notations', _doctype,
      ('r', ['e'], ['n'], '<!ENTITY e "x"><!NOTATION n SYSTEM "n.dtd">'))


def _namespaced():
    c = minidom.parseString(DOC).getElementsByTagNameNS('urn:p', 'c')[0]
    return (c.tagName, c.prefix, c.localName, c.namespaceURI,
            c.getAttributeNode('q').namespaceURI)


check('namespaced_element_and_attribute', _namespaced,
      ('p:c', 'p', 'c', 'urn:p', None))


def _no_namespaces():
    d = expatbuilder.parseString(DOC, namespaces=False)
    c = d.getElementsByTagName('p:c')[0]
    return c.tagName, c.namespaceURI


check('non_namespace_builder_keeps_qnames', _no_namespaces, ('p:c', None))


def _fragment():
    context = minidom.parseString('<a/>').documentElement
    f = expatbuilder.parseFragmentString('<b>x</b>y<c/>', context)
    return [n.toxml() for n in f.childNodes]


check('fragment_in_a_context', _fragment, ['<b>x</b>', 'y', '<c/>'])

check('malformed_input_raises_ExpatError',
      lambda: error_of(lambda: minidom.parseString('<a><b></a>')),
      'ExpatError: mismatched tag: line 1, column 8')


def _dombuilder():
    source = xmlbuilder.DOMInputSource()
    source.byteStream = io.BytesIO(b'<a>1</a>')
    return xmlbuilder.DOMBuilder().parse(source).toxml()


check('xmlbuilder_DOMBuilder_parses_an_input_source', _dombuilder,
      '<?xml version="1.0" ?><a>1</a>')

check('getDOMImplementation_createDocument',
      lambda: minidom.getDOMImplementation()
      .createDocument(None, 'root', None).toxml(),
      '<?xml version="1.0" ?><root/>')

# ------------------------------------------------------ pyexpat's intern

check('intern_is_a_dict_by_default',
      lambda: type(pyexpat.ParserCreate().intern).__name__, 'dict')

check('intern_None_turns_interning_off',
      lambda: pyexpat.ParserCreate(intern=None).intern, None)

check('intern_must_be_a_dict',
      lambda: error_of(lambda: pyexpat.ParserCreate(intern=[])),
      'TypeError: intern must be a dictionary')

check('intern_is_read_only',
      lambda: error_of(
          lambda: setattr(pyexpat.ParserCreate(), 'intern', {})),
      'AttributeError: readonly attribute')


def _given_dict():
    d = {}
    return pyexpat.ParserCreate(intern=d).intern is d


check('a_given_intern_dict_is_used', _given_dict, True)


def _identity():
    # test_pyexpat InterningTest's shape, with an attribute added.
    p = pyexpat.ParserCreate()
    names = []
    p.StartElementHandler = lambda n, a: names.extend([n] + list(a))
    p.EndElementHandler = names.append
    p.Parse(b'<e k="1"> <e k="2"/> <e></e> </e>', True)
    return (len(names), all(n is names[0] for n in names if n == 'e'),
            sum(n == 'k' for n in names))


check('repeated_names_are_one_string', _identity, (8, True, 2))


def _filled():
    p = pyexpat.ParserCreate()
    p.StartElementHandler = lambda n, a: None
    p.Parse(b'<a x="1"><b y="2"/></a>', True)
    return sorted(p.intern)


check('interned_names_fill_the_dict', _filled, ['a', 'b', 'x', 'y'])


def _shared():
    p = pyexpat.ParserCreate()
    return p.ExternalEntityParserCreate('e').intern is p.intern


check('an_external_entity_parser_shares_intern', _shared, True)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
