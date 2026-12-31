"""Three classes in a chain, made afresh by each call.

SelfSendOverrideTestCase installs the self-send dispatchers of all three, as a
new session does for the classes a committed override is recorded for.
"""


def make():
    class Base:
        def spam(self, x, flag=False):
            return ('original', x, flag)

        def calls_spam(self):
            return self.spam(1), self.spam(2, flag=True)

        def _spam(self):
            return 'another method'

        @classmethod
        def build(cls, x):
            return ('built', x)

    class Mid(Base):
        pass

    class Leaf(Mid):
        pass

    return [Base, Mid, Leaf]


def outcome(classes):
    """What the last class's own calls run, before and after a store."""
    leaf = classes[-1]()
    before = leaf.calls_spam(), leaf._spam(), classes[-1].build(3)
    leaf.spam = lambda x, flag=False: ('patched', x, flag)
    return before, leaf.calls_spam(), classes[-1]().calls_spam()


EXPECTED = (
    ((('original', 1, False), ('original', 2, True)), 'another method', ('built', 3)),
    (('patched', 1, False), ('patched', 2, True)),
    (('original', 1, False), ('original', 2, True)),
)


if __name__ == '__main__':
    print('OK' if outcome(make()) == EXPECTED else 'FAIL')
