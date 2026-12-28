"""What modulefinder asks a module's bytecode, answered from its source.

modulefinder finds the modules a module imports, and the global names it
binds, through two private helpers of CPython's dis, _find_imports and
_find_store_names.  Each reads one code object's instructions, and
modulefinder takes their union over the module's code object and every one
nested in it.

Grail compiles Python to Smalltalk methods and keeps no bytecode, but a
compile() result keeps its source.  So scan() parses that and walks the tree
once, answering the same union.  Where the answer depends on CPython 3.14's
compiler, it follows the compiler:

* which stores are STORE_NAME or STORE_GLOBAL: those in a module or class
  body, and of a name a function declares global;
* private-name mangling (``__x`` in class ``C`` is ``_C__x``);
* the names a module or class body stores without a statement saying so
  (``__doc__``, ``__qualname__``, ``__classcell__``, ``__annotate__``, ...);
* the code the compiler drops as unreachable (``if 0:``, ``if not
  __debug__:``, ``False and ...``, whatever follows a return).

It agrees with CPython 3.14's dis on every file of CPython's Lib.
"""

import ast

__all__ = ['scan']


def scan(source, filename='<string>', mode='exec', optimize=-1):
    """Answer (imports, stores) for the code compile() makes of ``source``.

    ``imports`` lists the (name, level, fromlist) triples dis._find_imports
    yields, ``stores`` the names dis._find_store_names yields, each over the
    module's code object and every code object nested in it.
    """
    scanner = _SourceScan(optimize)
    scanner.module(ast.parse(source, filename, mode))
    return scanner.imports, scanner.stores


class _Scope:
    """One of CPython's code objects, as far as the two questions need it."""

    __slots__ = ('kind', 'parent', 'private', 'node', 'globals', 'nonlocals',
                 'uses_class_cell')

    def __init__(self, kind, parent, private, body=(), node=None):
        # kind: 'module', 'class', 'function' (a def or a lambda), 'genexp',
        # or 'comp', a list, set or dict comprehension, which the compiler
        # inlines into the scope around it.
        self.kind = kind
        self.parent = parent
        self.private = private      # the class name that mangles, or None
        self.node = node            # the def, lambda or class, if any
        self.globals = set()
        self.nonlocals = set()
        self.uses_class_cell = False
        for stmt in _own_statements(body):
            if isinstance(stmt, ast.Global):
                self.globals.update(_mangle(private, n) for n in stmt.names)
            elif isinstance(stmt, ast.Nonlocal):
                self.nonlocals.update(_mangle(private, n) for n in stmt.names)

    def stores_by_name(self, name):
        """Does storing ``name`` here compile to STORE_NAME or STORE_GLOBAL?"""
        if name in self.globals:
            return True
        if self.kind in ('module', 'class'):
            return name not in self.nonlocals
        return False

    def walrus_scope(self):
        """The scope an assignment expression here binds in."""
        scope = self
        while scope.kind in ('comp', 'genexp'):
            scope = scope.parent
        return scope

    def class_for_cell(self):
        """The class whose ``__class__`` cell a read of it here reaches.

        A function reads the cell of the class it is defined in.  A class
        body, and a comprehension inlined into one, passes the name outward,
        so a class nested in a method reads the method's class's cell, and
        a class at module level reads none.  A scope that binds
        ``__class__`` itself ends the search.
        """
        scope, in_function = self, False
        while scope is not None:
            if scope.kind in ('function', 'genexp'):
                if scope.node is not None and _binds(scope.node, '__class__'):
                    return None
                in_function = True
            elif scope.kind == 'class':
                if in_function:
                    return scope
                if _binds(scope.node, '__class__'):
                    return None
            scope = scope.parent
        return None

    def reads_super_cell(self):
        """Is a read of ``super`` here an implicit read of ``__class__``?"""
        scope = self
        while scope.kind == 'comp':
            scope = scope.parent
        return scope.kind in ('function', 'genexp')


def _mangle(private, name):
    """CPython's private-name mangling: ``__x`` in class ``C`` is ``_C__x``."""
    if (private is None or not name.startswith('__') or name.endswith('__')
            or '.' in name):
        return name
    stripped = private.lstrip('_')
    return '_' + stripped + name if stripped else name


def _own_statements(body):
    """The statements of one scope, without those of the scopes nested in it."""
    stack = list(body)
    while stack:
        node = stack.pop()
        yield node
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef,
                             ast.ClassDef)):
            continue
        for child in ast.iter_child_nodes(node):
            if isinstance(child, ast.stmt):
                stack.append(child)
            elif isinstance(child, (ast.excepthandler, ast.match_case)):
                stack.extend(child.body)


def _binds(scope_node, name):
    """Does a def, lambda or class bind ``name`` itself, in its own scope?"""
    args = getattr(scope_node, 'args', None)
    if args is not None and any(
            arg is not None and arg.arg == name
            for arg in (args.posonlyargs + args.args + args.kwonlyargs
                        + [args.vararg, args.kwarg])):
        return True
    stack = (list(scope_node.body) if isinstance(scope_node.body, list)
             else [scope_node.body])
    while stack:
        node = stack.pop()
        if isinstance(node, ast.Name):
            if node.id == name and isinstance(node.ctx, ast.Store):
                return True
        elif isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef,
                               ast.ClassDef)):
            if node.name == name:
                return True
        elif not isinstance(node, (ast.Lambda, ast.GeneratorExp)):
            stack.extend(ast.iter_child_nodes(node))
    return False


def _breaks(loop_body):
    """Does a ``break`` in this loop body leave the loop?"""
    stack = list(loop_body)
    while stack:
        node = stack.pop()
        if isinstance(node, ast.Break):
            return True
        if isinstance(node, (ast.For, ast.AsyncFor, ast.While)):
            stack.extend(node.orelse)       # a break there leaves ours
        elif not isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef,
                                   ast.ClassDef)):
            for child in ast.iter_child_nodes(node):
                if isinstance(child, ast.stmt):
                    stack.append(child)
                elif isinstance(child, (ast.excepthandler, ast.match_case)):
                    stack.extend(child.body)
    return False


def _irrefutable(case):
    """Does this ``case`` match anything, so no later code runs unmatched?"""
    return (case.guard is None and isinstance(case.pattern, ast.MatchAs)
            and case.pattern.pattern is None)


class _SourceScan:
    """One walk of a module's tree, collecting what the two helpers yield."""

    def __init__(self, optimize):
        self.debug = optimize < 1           # the value of __debug__
        self.lazy_annotations = True
        self.imports = []
        self.stores = []

    def store(self, scope, name):
        name = _mangle(scope.private, name)
        if scope.stores_by_name(name):
            self.stores.append(name)

    def truth(self, test):
        """The truth of a test the compiler folds away, or None."""
        if isinstance(test, ast.Constant):
            return bool(test.value)
        if isinstance(test, ast.Name) and test.id == '__debug__':
            return self.debug
        if isinstance(test, ast.UnaryOp) and isinstance(test.op, ast.Not):
            inner = self.truth(test.operand)
            return None if inner is None else not inner
        if isinstance(test, ast.BoolOp):
            # One constant decides where a jump goes, whatever runs first:
            # ``f() and False`` never reaches an if's body.
            decisive = isinstance(test.op, ast.Or)
            truths = [self.truth(value) for value in test.values]
            if decisive in truths:
                return decisive
            if all(truth is not None for truth in truths):
                return not decisive
        return None

    # -- statements: each answers whether control can run past it ---------

    def module(self, tree):
        if isinstance(tree, ast.Expression):
            self.expr(tree.body, _Scope('module', None, None))
            return
        scope = _Scope('module', None, None, tree.body)
        # ``from __future__ import annotations`` makes every annotation a
        # string, so no __annotate__ function is made for a module or class.
        self.lazy_annotations = not any(
            isinstance(node, ast.ImportFrom) and node.module == '__future__'
            and any(alias.name == 'annotations' for alias in node.names)
            for node in tree.body)
        if (isinstance(tree, ast.Module)
                and ast.get_docstring(tree, clean=False) is not None):
            self.stores.append('__doc__')
        annotations = [node for node in _own_statements(tree.body)
                       if isinstance(node, ast.AnnAssign)]
        if annotations:
            self.stores.append('__conditional_annotations__')
            if self.lazy_annotations and any(n.simple for n in annotations):
                self.stores.append('__annotate__')
        self.body(tree.body, scope)

    def body(self, statements, scope):
        for node in statements:
            if not self.statement(node, scope):
                return False        # the compiler drops the rest
        return True

    def statement(self, node, scope):
        if isinstance(node, (ast.Return, ast.Raise, ast.Break, ast.Continue)):
            self.children(node, scope)
            return False
        if isinstance(node, ast.If):
            self.expr(node.test, scope)
            truth = self.truth(node.test)
            runs_on = False
            if truth is not False:
                runs_on |= self.body(node.body, scope)
            if truth is not True:
                runs_on |= self.body(node.orelse, scope)
            return runs_on
        if isinstance(node, ast.While):
            self.expr(node.test, scope)
            truth = self.truth(node.test)
            if truth is False:
                return self.body(node.orelse, scope)
            self.body(node.body, scope)
            if truth is True:       # only a break leaves; it skips the else
                return _breaks(node.body)
            self.body(node.orelse, scope)
            return True
        if isinstance(node, (ast.Try, ast.TryStar)):
            runs_on = self.body(node.body, scope)
            if runs_on:
                runs_on = self.body(node.orelse, scope)
            for handler in node.handlers:
                if handler.type is not None:
                    self.expr(handler.type, scope)
                if handler.name:
                    self.store(scope, handler.name)
                runs_on |= self.body(handler.body, scope)
            return self.body(node.finalbody, scope) and runs_on
        if isinstance(node, ast.Match):
            self.expr(node.subject, scope)
            runs_on = not (node.cases and _irrefutable(node.cases[-1]))
            for case in node.cases:
                self.pattern(case.pattern, scope)
                if case.guard is not None:
                    self.expr(case.guard, scope)
                runs_on |= self.body(case.body, scope)
            return runs_on
        if isinstance(node, ast.Import):
            for alias in node.names:
                self.imports.append(
                    (_mangle(scope.private, alias.name), 0, None))
                self.store(scope, alias.asname or alias.name.partition('.')[0])
        elif isinstance(node, ast.ImportFrom):
            names = tuple(alias.name for alias in node.names)
            self.imports.append(
                (_mangle(scope.private, node.module or ''), node.level, names))
            for alias in node.names:
                if alias.name != '*':
                    self.store(scope, alias.asname or alias.name)
        elif isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
            # Annotations are evaluated lazily, in a scope of their own.
            self.exprs(node.decorator_list, scope)
            self.exprs(node.args.defaults, scope)
            self.exprs([d for d in node.args.kw_defaults if d], scope)
            self.body(node.body, _Scope('function', scope, scope.private,
                                        node.body, node))
            self.store(scope, node.name)
        elif isinstance(node, ast.ClassDef):
            self.class_def(node, scope)
        elif isinstance(node, ast.AnnAssign):
            if node.value is not None:
                self.expr(node.value, scope)
                self.expr(node.target, scope)
            elif not isinstance(node.target, ast.Name):
                self.expr(node.target, scope)
        elif isinstance(node, ast.TypeAlias):
            self.store(scope, node.name.id)
        else:
            self.children(node, scope)
        return True

    def class_def(self, node, outer):
        self.exprs(node.decorator_list, outer)
        self.exprs(node.bases, outer)
        self.exprs([kw.value for kw in node.keywords], outer)
        scope = _Scope('class', outer, node.name, node.body, node)
        for name in ('__module__', '__qualname__', '__firstlineno__'):
            self.store(scope, name)
        if node.type_params:
            self.store(scope, '__type_params__')
        if ast.get_docstring(node, clean=False) is not None:
            self.store(scope, '__doc__')
        if self.body(node.body, scope):
            # These follow the body, so a body that cannot finish drops them.
            # __classdictcell__ is stored when a scope nested in the body
            # reads the class's namespace: a def's annotations or the body's
            # own, when they are lazy, a type parameter list, a type alias.
            own = list(_own_statements(node.body))
            lazy = self.lazy_annotations
            if lazy and any(isinstance(n, ast.AnnAssign) and n.simple
                            for n in own):
                self.store(scope, '__annotate_func__')
            self.store(scope, '__static_attributes__')
            if any(isinstance(n, ast.TypeAlias)
                   or (isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef))
                       and (lazy or n.type_params))
                   or (isinstance(n, ast.ClassDef) and n.type_params)
                   or (isinstance(n, ast.AnnAssign) and lazy)
                   for n in own):
                self.store(scope, '__classdictcell__')
            if scope.uses_class_cell:
                self.store(scope, '__classcell__')
        self.store(outer, node.name)

    def children(self, node, scope):
        for field, value in ast.iter_fields(node):
            if isinstance(value, list) and value and isinstance(value[0],
                                                                ast.stmt):
                self.body(value, scope)     # a for's or a with's body
                continue
            for item in value if isinstance(value, list) else [value]:
                if isinstance(item, ast.expr):
                    self.expr(item, scope)
                elif isinstance(item, ast.AST):
                    self.children(item, scope)

    def pattern(self, node, scope):
        for field, value in ast.iter_fields(node):
            for item in value if isinstance(value, list) else [value]:
                if isinstance(item, ast.pattern):
                    self.pattern(item, scope)
                elif isinstance(item, ast.expr):
                    self.expr(item, scope)
        name = (node.name if isinstance(node, (ast.MatchAs, ast.MatchStar))
                else node.rest if isinstance(node, ast.MatchMapping)
                else None)
        if name:
            self.store(scope, name)

    # -- expressions -------------------------------------------------------

    def exprs(self, nodes, scope):
        for node in nodes:
            self.expr(node, scope)

    def expr(self, node, scope):
        if isinstance(node, ast.Constant):
            return                  # most of a big literal: nothing below it
        if isinstance(node, ast.Name):
            if isinstance(node.ctx, ast.Store):
                self.store(scope, node.id)
            if isinstance(node.ctx, ast.Load) and (
                    node.id == '__class__'
                    or (node.id == 'super' and scope.reads_super_cell())):
                owner = scope.class_for_cell()
                if owner is not None:
                    owner.uses_class_cell = True
        elif isinstance(node, ast.NamedExpr):
            self.expr(node.value, scope)
            self.store(scope.walrus_scope(), node.target.id)
        elif isinstance(node, ast.BoolOp):
            stop = isinstance(node.op, ast.Or)
            for value in node.values:
                self.expr(value, scope)
                if self.truth(value) is stop:
                    break           # the rest is never evaluated
        elif isinstance(node, ast.IfExp):
            truth = self.truth(node.test)
            self.expr(node.test, scope)
            if truth is not False:
                self.expr(node.body, scope)
            if truth is not True:
                self.expr(node.orelse, scope)
        elif isinstance(node, ast.Lambda):
            self.exprs(node.args.defaults, scope)
            self.exprs([d for d in node.args.kw_defaults if d], scope)
            self.expr(node.body, _Scope('function', scope, scope.private,
                                        node=node))
        elif isinstance(node, (ast.ListComp, ast.SetComp, ast.DictComp,
                               ast.GeneratorExp)):
            self.expr(node.generators[0].iter, scope)
            kind = 'genexp' if isinstance(node, ast.GeneratorExp) else 'comp'
            inner = _Scope(kind, scope, scope.private)
            for i, generator in enumerate(node.generators):
                if i:
                    self.expr(generator.iter, inner)
                self.expr(generator.target, inner)
                self.exprs(generator.ifs, inner)
            if isinstance(node, ast.DictComp):
                self.expr(node.key, inner)
                self.expr(node.value, inner)
            else:
                self.expr(node.elt, inner)
        else:
            self.children(node, scope)
