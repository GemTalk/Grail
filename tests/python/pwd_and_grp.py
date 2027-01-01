"""The pwd and grp modules: the system's users and groups (#3956).

Neither existed, so pathlib's owner() and group() raised UnsupportedOperation,
shutil.chown() could not look up a name, expanduser('~root') changed nothing and
tarfile stored no names.  The rows hold on any Unix: root, and what is refused.

EXPECTED is CPython 3.14's answers.  Run this file to compare, or with --emit to
print them.
"""

import copy
import grp
import io
import os
import pathlib
import pickle
import pwd
import shutil
import sys
import tarfile

r = {}


def outcome(f, *args, **kwargs):
    try:
        return f(*args, **kwargs)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class Name(str):
    pass


class Index:
    def __index__(self):
        return 0


root = pwd.getpwuid(0)
wheel = grp.getgrgid(0)

r['root'] = [root.pw_name, root.pw_uid, root.pw_gid, pwd.getpwnam('root') == root,
             root[0], root[2], len(root), [type(each).__name__ for each in root]]
r['the group 0'] = [wheel.gr_name in ('root', 'wheel'), wheel.gr_gid, grp.getgrnam(wheel.gr_name) == wheel,
                    len(wheel), [type(each).__name__ for each in wheel],
                    all(type(each) is str for each in wheel.gr_mem)]
r['types'] = [
    type(root) is pwd.struct_passwd, type(wheel) is grp.struct_group,
    pwd.struct_passwd.__name__, pwd.struct_passwd.__module__, grp.struct_group.__module__,
    issubclass(pwd.struct_passwd, tuple), isinstance(root, tuple),
    pwd.struct_passwd.n_fields, pwd.struct_passwd.n_sequence_fields, grp.struct_group.n_fields,
    pwd.struct_passwd.__match_args__, grp.struct_group.__match_args__]
r['made by hand'] = [
    repr(pwd.struct_passwd(('a', 'x', 1, 2, 'A', '/a', '/bin/sh'))),
    repr(grp.struct_group(['g', 'x', 3, ['a', 'b']])),
    outcome(pwd.struct_passwd, ('a',)), outcome(grp.struct_group, 'abcde')]
r['copies'] = [copy.copy(root) == root, type(copy.deepcopy(wheel)) is grp.struct_group,
               pickle.loads(pickle.dumps(root)) == root, root._replace(pw_name='r').pw_name
               if hasattr(root, '_replace') else copy.replace(root, pw_name='r').pw_name]
r['ways to name one'] = [
    pwd.getpwnam(Name('root')) == root, pwd.getpwuid(Index()) == root, pwd.getpwuid(False) == root,
    grp.getgrgid(id=0) == wheel, grp.getgrnam(name=Name(wheel.gr_name)) == wheel, grp.getgrgid(Index()) == wheel]
users, groups = pwd.getpwall(), grp.getgrall()
r['all of them'] = [
    type(users).__name__, type(groups).__name__, root in users, 0 in [g.gr_gid for g in groups],
    all(type(u) is pwd.struct_passwd for u in users), all(type(g) is grp.struct_group for g in groups),
    pwd.getpwall() == users, pwd.getpwall() is users]

NO_ONE = 'no such user\n'
r['not found'] = [
    outcome(pwd.getpwnam, NO_ONE), outcome(pwd.getpwnam, ''), outcome(pwd.getpwuid, 3999999999),
    outcome(pwd.getpwuid, -1), outcome(pwd.getpwuid, 2**128), outcome(pwd.getpwuid, -2**128),
    outcome(pwd.getpwuid, -2), outcome(pwd.getpwuid, 2**32),
    outcome(grp.getgrnam, NO_ONE), outcome(grp.getgrnam, 'né'), outcome(grp.getgrgid, 3999999999),
    outcome(grp.getgrgid, 2**128), outcome(grp.getgrgid, -2**128),
    outcome(grp.getgrgid, -2)]
r['refused'] = [
    outcome(pwd.getpwuid), outcome(pwd.getpwuid, 0, 0), outcome(pwd.getpwuid, 0.0),
    outcome(pwd.getpwuid, 'root'), outcome(pwd.getpwuid, uidobj=0), outcome(pwd.getpwuid, None),
    outcome(pwd.getpwnam), outcome(pwd.getpwnam, 'root', 0), outcome(pwd.getpwnam, 42),
    outcome(pwd.getpwnam, b'root'), outcome(pwd.getpwnam, None), outcome(pwd.getpwnam, name='root'),
    outcome(pwd.getpwnam, 'root\x00'), outcome(pwd.getpwnam, 'roo\udc74'), outcome(pwd.getpwall, 42),
    outcome(grp.getgrgid), outcome(grp.getgrgid, 0, 0), outcome(grp.getgrgid, 3.14), outcome(grp.getgrgid, gid=0),
    outcome(grp.getgrnam), outcome(grp.getgrnam, 42), outcome(grp.getgrnam, b'root'), outcome(grp.getgrnam, None),
    outcome(grp.getgrnam, 'a\x00b'), outcome(grp.getgrall, 42), outcome(grp.getgrall, x=1)]

SAVED = os.environ.pop('HOME', None)
try:
    r['expanduser'] = [
        os.path.expanduser('~root') == root.pw_dir, os.path.expanduser('~root/a') == os.path.join(root.pw_dir, 'a'),
        os.path.expanduser('~%s' % NO_ONE) == '~%s' % NO_ONE,
        os.path.expanduser('~') == (pwd.getpwuid(os.getuid()).pw_dir
                                    if os.getuid() in [u.pw_uid for u in users] else '~')]
finally:
    if SAVED is not None:
        os.environ['HOME'] = SAVED
r['pathlib'] = [pathlib.Path('/').owner(), pathlib.Path('/').group() == wheel.gr_name]
r['shutil'] = [shutil._get_uid('root'), shutil._get_gid(wheel.gr_name), shutil._get_uid(NO_ONE),
               outcome(shutil.chown, '/no such file', user=NO_ONE)]


def names_in_archive():
    with tarfile.open(fileobj=io.BytesIO(), mode='w') as archive:
        info = archive.gettarinfo('/')
        return [info.uname, info.gname == wheel.gr_name]


r['tarfile'] = names_in_archive()

EXPECTED = {
    'root':
        ['root', 0, 0, True, 'root', 0, 7, ['str', 'str', 'int', 'int', 'str', 'str', 'str']],
    'the group 0':
        [True, 0, True, 4, ['str', 'str', 'int', 'list'], True],
    'types':
        [True, True, 'struct_passwd', 'pwd', 'grp', True, True, 7, 7, 4, ('pw_name', 'pw_passwd', 'pw_uid', 'pw_gid', 'pw_gecos', 'pw_dir', 'pw_shell'), ('gr_name', 'gr_passwd', 'gr_gid', 'gr_mem')],
    'made by hand':
        ["pwd.struct_passwd(pw_name='a', pw_passwd='x', pw_uid=1, pw_gid=2, pw_gecos='A', pw_dir='/a', pw_shell='/bin/sh')", "grp.struct_group(gr_name='g', gr_passwd='x', gr_gid=3, gr_mem=['a', 'b'])", 'TypeError: pwd.struct_passwd() takes a 7-sequence (1-sequence given)', 'TypeError: grp.struct_group() takes a 4-sequence (5-sequence given)'],
    'copies':
        [True, True, True, 'r'],
    'ways to name one':
        [True, True, True, True, True, True],
    'all of them':
        ['list', 'list', True, True, True, True, True, False],
    'not found':
        ['KeyError: "getpwnam(): name not found: \'no such user\\\\n\'"', 'KeyError: "getpwnam(): name not found: \'\'"', "KeyError: 'getpwuid(): uid not found: 3999999999'", "KeyError: 'getpwuid(): uid not found: -1'", "KeyError: 'getpwuid(): uid not found'", "KeyError: 'getpwuid(): uid not found'", "KeyError: 'getpwuid(): uid not found'", "KeyError: 'getpwuid(): uid not found'", 'KeyError: "getgrnam(): name not found: \'no such user\\\\n\'"', 'KeyError: "getgrnam(): name not found: \'né\'"', "KeyError: 'getgrgid(): gid not found: 3999999999'", 'OverflowError: gid is greater than maximum', 'OverflowError: gid is less than minimum', 'OverflowError: gid is less than minimum'],
    'refused':
        ['TypeError: pwd.getpwuid() takes exactly one argument (0 given)', 'TypeError: pwd.getpwuid() takes exactly one argument (2 given)', 'TypeError: uid should be integer, not float', 'TypeError: uid should be integer, not str', 'TypeError: pwd.getpwuid() takes no keyword arguments', 'TypeError: uid should be integer, not NoneType', 'TypeError: pwd.getpwnam() takes exactly one argument (0 given)', 'TypeError: pwd.getpwnam() takes exactly one argument (2 given)', 'TypeError: getpwnam() argument must be str, not int', 'TypeError: getpwnam() argument must be str, not bytes', 'TypeError: getpwnam() argument must be str, not NoneType', 'TypeError: pwd.getpwnam() takes no keyword arguments', 'ValueError: embedded null byte', "UnicodeEncodeError: 'utf-8' codec can't encode character '\\udc74' in position 3: surrogates not allowed", 'TypeError: pwd.getpwall() takes no arguments (1 given)', "TypeError: getgrgid() missing required argument 'id' (pos 1)", 'TypeError: getgrgid() takes at most 1 argument (2 given)', 'TypeError: gid should be integer, not float', "TypeError: getgrgid() missing required argument 'id' (pos 1)", "TypeError: getgrnam() missing required argument 'name' (pos 1)", "TypeError: getgrnam() argument 'name' must be str, not int", "TypeError: getgrnam() argument 'name' must be str, not bytes", "TypeError: getgrnam() argument 'name' must be str, not None", 'ValueError: embedded null byte', 'TypeError: grp.getgrall() takes no arguments (1 given)', 'TypeError: grp.getgrall() takes no keyword arguments'],
    'expanduser':
        [True, True, True, True],
    'pathlib':
        ['root', True],
    'shutil':
        [0, 0, None, "LookupError: no such user: 'no such user\\n'"],
    'tarfile':
        ['root', True],
}

RESULTS = {name: r.get(name) == EXPECTED[name] for name in EXPECTED}
RESULTS['every row has an expected value'] = set(r) == set(EXPECTED)


def mismatches():
    return ['%s: got %r, not %r' % (name, r.get(name), EXPECTED.get(name))
            for name, passed in RESULTS.items() if not passed]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        print('EXPECTED = {')
        for name in r:
            print('    %r:\n        %r,' % (name, r[name]))
        print('}')
        sys.exit()
    for name, passed in RESULTS.items():
        print(('OK   ' if passed else 'FAIL ') + name
              + ('' if passed else '\n     got      %r\n     expected %r'
                 % (r.get(name), EXPECTED.get(name))))
