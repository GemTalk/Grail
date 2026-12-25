def f(a: int) -> str: ...

try:
    __annotate__
    BARE = 'bound'
except NameError:
    BARE = 'NameError'


def from_a_function():
    return globals().get('__annotate__', 'absent')
