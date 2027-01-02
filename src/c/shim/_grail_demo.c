/*
 * _grail_demo — A small C extension module that compiles unchanged
 * against either CPython's Python.h or Grail's cpython.h.
 *
 * Build for CPython:
 *   cc -shared -fPIC -o _grail_demo$(python3-config --extension-suffix) \
 *      $(python3-config --includes) _grail_demo.c
 *
 * Build for Grail:
 *   Compiled into libcpython_ua via the Makefile (with -DGRAIL_SHIM).
 *
 * Functions:
 *   add(a, b)              — integer addition
 *   dot_product(xs, ys)    — float dot product of two lists
 *   scale(xs, factor)      — multiply each float in a list, return new list
 *   function_name(obj)     — obj's ml_name if it is a builtin function, else
 *                            None (CPython build only; see below)
 *   same_object(a, b)      — whether a and b are one C object (CPython build
 *                            only)
 *   make_box(value)        — a Box: an object of this module's own type, with
 *                            struct members and an instance __dict__ (CPython
 *                            build only)
 *   getattr_in_c(obj, name) — PyObject_GetAttrString, asked from C (CPython
 *                            build only)
 *   setattr_in_c(obj, name, value) — PyObject_SetAttrString, from C (CPython
 *                            build only)
 *   Dispatcher, NdLike, OverLike — numpy's _ArrayFunctionDispatcher in
 *                            miniature (CPython build only; see below)
 */

#ifdef GRAIL_SHIM
#include "cpython.h"
#else
#include <Python.h>
#endif
#ifndef GRAIL_SHIM
#include <frameobject.h>   /* PyFrame_New */
#endif
#include <stddef.h>   /* offsetof */
#if defined(__APPLE__)
#include <malloc/malloc.h>   /* malloc_zone_statistics: capi("shim_memory") */
#elif defined(__GLIBC__)
#include <malloc.h>          /* mallinfo2 */
#endif
/* The shim's release counters (cpython.cc); weak, so this module still
   loads under CPython, where they are absent. */
#ifdef __cplusplus
extern "C" {
#endif
void _grail_dealloc_stats(size_t *allocated, size_t *released, size_t *quarantined) __attribute__((weak));
int _grail_dealloc_set_mode(int mode) __attribute__((weak));
/* CPython's API, exported by the shim but not declared in cpython.h:
   capi("new_refs"). */
PyObject *PyNumber_Add(PyObject *a, PyObject *b);
PyObject *PyContextVar_New(const char *name, PyObject *default_value);
PyObject *PyContextVar_Set(PyObject *var, PyObject *value);
int PyContextVar_Get(PyObject *var, PyObject *default_value, PyObject **value);
#ifdef __cplusplus
}
#endif
enum { GRAIL_DEALLOC_QUARANTINE = 1 };   /* as cpython.cc numbers the modes */
#include <errno.h>
#include <fenv.h>
#include <stdarg.h>
#include <stdint.h>

/* ------------------------------------------------------------------ */
/* add(a, b) -> a + b  (integers)                                      */
/* ------------------------------------------------------------------ */

static PyObject *
grail_add(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError,
            "add expected 2 arguments, got %zd", nargs);
        return NULL;
    }
    Py_ssize_t a = PyLong_AsSsize_t(args[0]);
    if (a == -1 && PyErr_Occurred()) return NULL;
    Py_ssize_t b = PyLong_AsSsize_t(args[1]);
    if (b == -1 && PyErr_Occurred()) return NULL;
    return PyLong_FromSsize_t(a + b);
}

/* ------------------------------------------------------------------ */
/* dot_product(xs, ys) -> sum of xs[i]*ys[i]  (float lists)            */
/* ------------------------------------------------------------------ */

static PyObject *
grail_dot_product(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError,
            "dot_product expected 2 arguments, got %zd", nargs);
        return NULL;
    }
    if (!PyList_Check(args[0]) || !PyList_Check(args[1])) {
        PyErr_SetString(PyExc_TypeError, "both arguments must be lists");
        return NULL;
    }

    Py_ssize_t n = PyList_Size(args[0]);
    if (PyList_Size(args[1]) != n) {
        PyErr_SetString(PyExc_ValueError, "lists must have equal length");
        return NULL;
    }

    double sum = 0.0;
    for (Py_ssize_t i = 0; i < n; i++) {
        double x = PyFloat_AsDouble(PyList_GetItem(args[0], i));
        if (x == -1.0 && PyErr_Occurred()) return NULL;
        double y = PyFloat_AsDouble(PyList_GetItem(args[1], i));
        if (y == -1.0 && PyErr_Occurred()) return NULL;
        sum += x * y;
    }
    return PyFloat_FromDouble(sum);
}

/* ------------------------------------------------------------------ */
/* scale(xs, factor) -> [x * factor for x in xs]  (float list)         */
/* ------------------------------------------------------------------ */

static PyObject *
grail_scale(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError,
            "scale expected 2 arguments, got %zd", nargs);
        return NULL;
    }
    if (!PyList_Check(args[0])) {
        PyErr_SetString(PyExc_TypeError, "first argument must be a list");
        return NULL;
    }
    double factor = PyFloat_AsDouble(args[1]);
    if (factor == -1.0 && PyErr_Occurred()) return NULL;

    Py_ssize_t n = PyList_Size(args[0]);
    PyObject *result = PyList_New(0);
    if (!result) return NULL;

    for (Py_ssize_t i = 0; i < n; i++) {
        double x = PyFloat_AsDouble(PyList_GetItem(args[0], i));
        if (x == -1.0 && PyErr_Occurred()) return NULL;
        PyObject *val = PyFloat_FromDouble(x * factor);
        if (!val) return NULL;
        if (PyList_Append(result, val) < 0) return NULL;
        Py_DECREF(val);
    }
    return result;
}

#ifndef GRAIL_SHIM
/* ------------------------------------------------------------------ */
/* function_name(obj), same_object(a, b)                               */
/*                                                                     */
/* What a wheel sees when Grail hands it one of the module's own       */
/* functions back.  numpy's add_docstring writes a function's ml_doc   */
/* only when ``Py_TYPE(obj) == &PyCFunction_Type'', and refused every  */
/* one Grail passed it (CPythonShim>>___functionObjectFor:).  Built    */
/* only against the real Python.h: the shim's cpython.h declares no    */
/* PyCFunctionObject, and the copy compiled into libcpython_ua is not  */
/* the one these are for.                                              */
/* ------------------------------------------------------------------ */

static PyObject *
grail_function_name(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 1) {
        PyErr_SetString(PyExc_TypeError, "function_name() takes 1 argument");
        return NULL;
    }
    if (Py_TYPE(args[0]) != &PyCFunction_Type)
        Py_RETURN_NONE;
    return PyUnicode_FromString(((PyCFunctionObject *)args[0])->m_ml->ml_name);
}

static PyObject *
grail_same_object(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 2) {
        PyErr_SetString(PyExc_TypeError, "same_object() takes 2 arguments");
        return NULL;
    }
    return PyBool_FromLong(args[0] == args[1]);
}

/* metaclass_in_c(cls, meta): Py_TYPE(cls), whether that is the object meta
   crosses as, and whether cls is a type and meta one of its metaclass's
   bases -- the comparisons pydantic_core and PyO3 make to know a class. */
static PyObject *
grail_metaclass_in_c(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 2) {
        PyErr_SetString(PyExc_TypeError, "metaclass_in_c() takes 2 arguments");
        return NULL;
    }
    PyTypeObject *mt = Py_TYPE(args[0]);
    return Py_BuildValue("(Oiii)", (PyObject *)mt, (PyObject *)mt == args[1],
                         PyType_IsSubtype(mt, &PyType_Type),
                         PyType_IsSubtype(mt, (PyTypeObject *)args[1]));
}

/* iter_check(x): PyIter_Check. */
static PyObject *
grail_iter_check(PyObject *module, PyObject *x)
{
    (void)module;
    return PyBool_FromLong(PyIter_Check(x));
}

/* instance_in_c(a, b, sub): PyObject_IsInstance, or PyObject_IsSubclass. */
static PyObject *
grail_instance_in_c(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 3) {
        PyErr_SetString(PyExc_TypeError, "instance_in_c() takes 3 arguments");
        return NULL;
    }
    int r = args[2] == Py_True ? PyObject_IsSubclass(args[0], args[1])
                               : PyObject_IsInstance(args[0], args[1]);
    return r < 0 ? NULL : PyBool_FromLong(r);
}

/* ------------------------------------------------------------------ */
/* Box: the shape of numpy's _ArrayFunctionDispatcher and dtype as     */
/* Grail sees them -- an object of the wheel's own type, never a Grail */
/* one.  ``value'', ``count'' and ``tag'' are struct members           */
/* (tp_members; ``tag'' is a _Py_T_OBJECT, as dtype.type is, and reads */
/* None while unset); attributes stored on it land in its instance dict*/
/* at tp_dictoffset, and its ``__dict__'' is PyObject_GenericGetDict,  */
/* as the dispatcher's is.                                             */
/* ------------------------------------------------------------------ */

typedef struct {
    PyObject_HEAD
    PyObject *value;
    int count;
    PyObject *tag;
    PyObject *dict;
} BoxObject;

static PyMemberDef box_members[] = {
    {"value", Py_T_OBJECT_EX, offsetof(BoxObject, value), Py_READONLY, NULL},
    {"count", Py_T_INT, offsetof(BoxObject, count), Py_READONLY, NULL},
    {"tag", _Py_T_OBJECT, offsetof(BoxObject, tag), 0, NULL},
    {NULL, 0, 0, 0, NULL}
};

static PyGetSetDef box_getset[] = {
    {"__dict__", PyObject_GenericGetDict, PyObject_GenericSetDict, NULL, NULL},
    {NULL, NULL, NULL, NULL, NULL}
};

/* Box's operators delegate to its value -- enough to see Grail's operator
   protocol reach a wheel's slots: Box(3) + 4, 4 + Box(3), -Box(3),
   Box(3) == 3, hash(Box(3)), Box([1, 2])[0], len(...), iter(...), in. */
static PyTypeObject Box_Type;
#define BOX_VALUE(o) (((BoxObject *)(o))->value)
static PyObject *box_unbox(PyObject *o) { return PyObject_TypeCheck(o, &Box_Type) ? BOX_VALUE(o) : o; }
static PyObject *box_add(PyObject *a, PyObject *b) { return PyNumber_Add(box_unbox(a), box_unbox(b)); }
static PyObject *box_neg(PyObject *a) { return PyNumber_Negative(BOX_VALUE(a)); }
static int box_bool(PyObject *a) { return PyObject_IsTrue(BOX_VALUE(a)); }
static PyObject *box_richcompare(PyObject *a, PyObject *b, int op) {
    return PyObject_RichCompare(box_unbox(a), box_unbox(b), op);
}
static Py_hash_t box_hash(PyObject *a) { return PyObject_Hash(BOX_VALUE(a)); }
static PyObject *box_getitem(PyObject *a, PyObject *k) { return PyObject_GetItem(BOX_VALUE(a), k); }
static Py_ssize_t box_len(PyObject *a) { return PyObject_Length(BOX_VALUE(a)); }
static PyObject *box_iter(PyObject *a) { return PyObject_GetIter(BOX_VALUE(a)); }
static int box_contains(PyObject *a, PyObject *v) { return PySequence_Contains(BOX_VALUE(a), v); }
static PyObject *box_twice(PyObject *self, PyObject *noargs) {
    (void)noargs;
    return PyNumber_Add(BOX_VALUE(self), BOX_VALUE(self));
}
static PyNumberMethods box_as_number = { .nb_add = box_add, .nb_negative = box_neg, .nb_bool = box_bool };
static PyMappingMethods box_as_mapping = { .mp_length = box_len, .mp_subscript = box_getitem };
static PySequenceMethods box_as_sequence = { .sq_contains = box_contains };
static PyMethodDef box_methods[] = {
    {"twice", box_twice, METH_NOARGS, "value + value"},
    {NULL, NULL, 0, NULL}
};

static PyTypeObject Box_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Box",
    .tp_basicsize = sizeof(BoxObject),
    .tp_dictoffset = offsetof(BoxObject, dict),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_members = box_members,
    .tp_getset = box_getset,
    .tp_methods = box_methods,
    .tp_as_number = &box_as_number,
    .tp_as_mapping = &box_as_mapping,
    .tp_as_sequence = &box_as_sequence,
    .tp_richcompare = box_richcompare,
    .tp_hash = box_hash,
    .tp_iter = box_iter,
};

/* BoxChild: a type on Box that defines one operator of its own, __neg__,
   and makes itself unhashable, as ndarray does.  Its __dict__ has those
   two -- ``__hash__'' as None -- and none of the operators it inherits from
   Box: CPython's add_operators lists the slots a type sets itself. */
static PyObject *boxchild_neg(PyObject *a) { return PyNumber_Positive(BOX_VALUE(a)); }
static PyNumberMethods boxchild_as_number = { .nb_negative = boxchild_neg };
static PyTypeObject BoxChild_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.BoxChild",
    .tp_basicsize = sizeof(BoxObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_base = &Box_Type,
    .tp_as_number = &boxchild_as_number,
    .tp_hash = PyObject_HashNotImplemented,
};

/* Plain: no slots at all -- == is identity and hash is object's, as for a
   numpy DType class.  NoHash: compares, never hashes -- ndarray's case. */
typedef struct { PyObject_HEAD } PlainObject;
static PyTypeObject Plain_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Plain",
    .tp_basicsize = sizeof(PlainObject),
    .tp_flags = Py_TPFLAGS_DEFAULT,
};
static PyObject *nohash_richcompare(PyObject *a, PyObject *b, int op) {
    if (op == Py_EQ) return PyBool_FromLong(a == b);
    Py_RETURN_NOTIMPLEMENTED;
}
static PyTypeObject NoHash_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.NoHash",
    .tp_basicsize = sizeof(PlainObject),
    .tp_flags = Py_TPFLAGS_DEFAULT,
    .tp_richcompare = nohash_richcompare,
    .tp_hash = PyObject_HashNotImplemented,
};

/* MyFloat: a float subclass of the wheel's own, built through float's
   tp_new as numpy.float64 is. */
static PyTypeObject MyFloat_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.MyFloat",
    .tp_basicsize = sizeof(PyFloatObject),
    .tp_flags = Py_TPFLAGS_DEFAULT,
};

/* Cplx: numpy.complex128's hash in miniature.  It compares by a slot of its
   own, and its tp_hash is the one complex has, copied before PyType_Ready. */
static PyObject *cplx_richcompare(PyObject *a, PyObject *b, int op) {
    const double *x = (const double *)((char *)a + sizeof(PyObject));
    PyObject *v = PyComplex_FromDoubles(x[0], x[1]);
    PyObject *r = v ? PyObject_RichCompare(v, b, op) : NULL;
    Py_XDECREF(v);
    return r;
}
static PyTypeObject Cplx_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Cplx",
    .tp_basicsize = sizeof(PyComplexObject),
    .tp_flags = Py_TPFLAGS_DEFAULT,
    .tp_richcompare = cplx_richcompare,
};

/* Marker, Dual and DualC: numpy's scalar types in miniature.  numpy.float64
   has two bases, (numpy.floating, float), set in tp_bases before
   PyType_Ready -- float's layout is the instance's, and float is in the MRO
   only through the second base.  Dual is (Marker, float); DualC is (Marker,
   complex), as numpy.complex128 is. */
static PyTypeObject Marker_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Marker",
    .tp_basicsize = sizeof(PyObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
};
static PyTypeObject Dual_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Dual",
    .tp_basicsize = sizeof(PyFloatObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
};
static PyTypeObject DualC_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.DualC",
    .tp_basicsize = sizeof(PyComplexObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
};

/* Guard: a context manager, as numpy.nditer is, with the special methods a
   type keeps in its method table (round(), math.trunc(), bytes()).  __exit__
   answers what it was given in Guard.seen and suppresses a KeyError.  Its
   instances have a __name__ of their own, as a ufunc does. */
typedef struct { PyObject_HEAD PyObject *seen; } GuardObject;
static PyObject *guard_enter(PyObject *self, PyObject *unused) {
    (void)unused;
    return Py_NewRef(self);
}
static PyObject *guard_exit(PyObject *self, PyObject *args) {
    PyObject *type = PyTuple_GetItem(args, 0);
    if (type == NULL) return NULL;
    Py_INCREF(args);
    Py_XSETREF(((GuardObject *)self)->seen, args);
    return PyBool_FromLong(type == PyExc_KeyError);
}
static PyObject *guard_round(PyObject *self, PyObject *args) {
    (void)self;
    return Py_BuildValue("(sO)", "round", args);
}
static PyObject *guard_trunc(PyObject *self, PyObject *unused) {
    (void)self; (void)unused;
    return PyUnicode_FromString("trunc");
}
static PyObject *guard_bytes(PyObject *self, PyObject *unused) {
    (void)self; (void)unused;
    return PyBytes_FromString("guard");
}
static PyObject *guard_seen(PyObject *self, void *closure) {
    (void)closure;
    PyObject *seen = ((GuardObject *)self)->seen;
    return Py_NewRef(seen ? seen : Py_None);
}
static PyObject *guard_name(PyObject *self, void *closure) {
    (void)self; (void)closure;
    return PyUnicode_FromString("a guard");
}
static void guard_dealloc(PyObject *self) {
    Py_XDECREF(((GuardObject *)self)->seen);
    Py_TYPE(self)->tp_free(self);
}
static PyMethodDef guard_methods[] = {
    {"__enter__", guard_enter, METH_NOARGS, NULL},
    {"__exit__", guard_exit, METH_VARARGS, NULL},
    {"__round__", guard_round, METH_VARARGS, NULL},
    {"__trunc__", guard_trunc, METH_NOARGS, NULL},
    {"__bytes__", guard_bytes, METH_NOARGS, NULL},
    {NULL, NULL, 0, NULL}
};
static PyGetSetDef guard_getset[] = {
    {"seen", guard_seen, NULL, NULL, NULL},
    {"__name__", guard_name, NULL, NULL, NULL},
    {NULL, NULL, NULL, NULL, NULL}
};
static PyTypeObject Guard_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Guard",
    .tp_basicsize = sizeof(GuardObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_new = PyType_GenericNew,
    .tp_dealloc = guard_dealloc,
    .tp_methods = guard_methods,
    .tp_getset = guard_getset,
};

/* Grid: a 2 x 3 array of int16 whose buffer has strides, columns first, as
   numpy's for an array's transpose: no contiguous request is granted.  It has
   an __index__ that refuses, as ndarray has. */
typedef struct { PyObject_HEAD Py_ssize_t shape[2], strides[2]; short items[6]; } GridObject;
static PyObject *grid_new(PyTypeObject *type, PyObject *args, PyObject *kwds) {
    (void)args; (void)kwds;
    GridObject *g = (GridObject *)type->tp_alloc(type, 0);
    if (g == NULL) return NULL;
    g->shape[0] = 2; g->shape[1] = 3;
    g->strides[0] = 2; g->strides[1] = 4;
    for (short i = 0; i < 6; i++) g->items[i] = (short)(i + 1);
    return (PyObject *)g;
}
static int grid_getbuffer(PyObject *self, Py_buffer *view, int flags) {
    GridObject *g = (GridObject *)self;
    if ((flags & PyBUF_STRIDES) != PyBUF_STRIDES
            || (flags & PyBUF_C_CONTIGUOUS) == PyBUF_C_CONTIGUOUS) {
        PyErr_SetString(PyExc_BufferError, "Grid is not contiguous");
        view->obj = NULL;
        return -1;
    }
    view->buf = g->items;
    view->obj = Py_NewRef(self);
    view->len = sizeof(g->items);
    view->itemsize = sizeof(short);
    view->readonly = 1;
    view->ndim = 2;
    view->format = (flags & PyBUF_FORMAT) ? (char *)"h" : NULL;
    view->shape = g->shape;
    view->strides = g->strides;
    view->suboffsets = NULL;
    view->internal = NULL;
    return 0;
}
static PyObject *grid_index(PyObject *self) {
    (void)self;
    PyErr_SetString(PyExc_TypeError, "only one item can be an index");
    return NULL;
}
static PyObject *grid_item(PyObject *self, Py_ssize_t i) {
    if (i < 0 || i >= 6) { PyErr_SetNone(PyExc_IndexError); return NULL; }
    return PyLong_FromLong(((GridObject *)self)->items[i]);
}
static PyBufferProcs grid_as_buffer = { .bf_getbuffer = grid_getbuffer };
static PyNumberMethods grid_as_number = { .nb_index = grid_index };
static PySequenceMethods grid_as_sequence = { .sq_item = grid_item };
static PyTypeObject Grid_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Grid",
    .tp_basicsize = sizeof(GridObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_new = grid_new,
    .tp_as_buffer = &grid_as_buffer,
    .tp_as_number = &grid_as_number,
    .tp_as_sequence = &grid_as_sequence,
};

/* Text: numpy.str_ in miniature -- a str subtype whose instance str's own
   tp_new builds, printing through str's tp_str and tp_repr on a fresh exact
   str, as numpy's unicodetype_str does. */
static PyObject *text_new(PyTypeObject *type, PyObject *args, PyObject *kwds) {
    return PyUnicode_Type.tp_new(type, args, kwds);
}
static PyObject *text_print(PyObject *self, int want_repr) {
    Py_ssize_t len = PyUnicode_GetLength(self);
    Py_UCS4 *ip = PyUnicode_AsUCS4Copy(self);
    if (ip == NULL) return NULL;
    PyObject *fresh = PyUnicode_FromKindAndData(PyUnicode_4BYTE_KIND, ip, len);
    PyMem_Free(ip);
    if (fresh == NULL) return NULL;
    PyObject *r = want_repr ? PyUnicode_Type.tp_repr(fresh) : PyUnicode_Type.tp_str(fresh);
    Py_DECREF(fresh);
    if (r == NULL || !want_repr) return r;
    PyObject *w = PyUnicode_FromFormat("Text(%U)", r);
    Py_DECREF(r);
    return w;
}
static PyObject *text_str(PyObject *self) { return text_print(self, 0); }
static PyObject *text_repr(PyObject *self) { return text_print(self, 1); }
static PyTypeObject Text_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Text",
    .tp_basicsize = sizeof(PyUnicodeObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_new = text_new,
    .tp_str = text_str,
    .tp_repr = text_repr,
};

/* Generic, GenericStr and GenericBytes: numpy.generic, numpy.str_ and
   numpy.bytes_ in miniature.  GenericStr is (str, Generic) with str as its
   tp_base, so Generic is in its MRO and not on its tp_base chain, and what
   Generic defines -- a getset, a method, a class method -- is found only by
   the MRO.  __format__ is here because str, which comes first, has one too.
   Generic's tp_new answers None: a subtype that ran it instead of its own
   would show. */
static PyObject *generic_item(PyObject *self, PyObject *ignored) {
    (void)ignored;
    return PyUnicode_FromFormat("item of %s", strrchr(Py_TYPE(self)->tp_name, '.') + 1);
}
static PyObject *generic_make(PyObject *cls, PyObject *ignored) {
    (void)ignored;
    return PyUnicode_FromFormat("made by %s", strrchr(((PyTypeObject *)cls)->tp_name, '.') + 1);
}
static PyObject *generic_format(PyObject *self, PyObject *spec) {
    (void)self; (void)spec;
    return PyUnicode_FromString("Generic's format");
}
static PyObject *generic_dtype(PyObject *self, void *closure) {
    (void)closure;
    return PyUnicode_FromFormat("dtype of %s", strrchr(Py_TYPE(self)->tp_name, '.') + 1);
}
static PyObject *generic_new(PyTypeObject *type, PyObject *args, PyObject *kwds) {
    (void)type; (void)args; (void)kwds;
    Py_RETURN_NONE;
}
static PyMethodDef generic_methods[] = {
    {"item", generic_item, METH_NOARGS, NULL},
    {"make", generic_make, METH_NOARGS | METH_CLASS, NULL},
    {"__format__", generic_format, METH_O, NULL},
    {NULL, NULL, 0, NULL}
};
static PyGetSetDef generic_getset[] = {
    {"dtype", generic_dtype, NULL, NULL, NULL},
    {NULL, NULL, NULL, NULL, NULL}
};
static PyTypeObject Generic_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Generic",
    .tp_basicsize = sizeof(PyObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_new = generic_new,
    .tp_methods = generic_methods,
    .tp_getset = generic_getset,
};
static PyTypeObject GenericStr_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.GenericStr",
    .tp_basicsize = sizeof(PyUnicodeObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_new = text_new,
};
/* numpy.bytes_'s repr and str are bytes' own slots, called on fresh bytes
   for one and here on the instance for the other. */
static PyObject *genericbytes_new(PyTypeObject *type, PyObject *args, PyObject *kwds) {
    return PyBytes_Type.tp_new(type, args, kwds);
}
/* A spec type with a __module__ of its own, as Cython's function type has. */
static PyObject *ownmodule_get(PyObject *self, void *closure) {
    (void)self; (void)closure;
    return PyUnicode_FromString("the instance's own");
}
static PyGetSetDef ownmodule_getset[] = {
    {"__module__", ownmodule_get, NULL, NULL, NULL},
    {NULL, NULL, NULL, NULL, NULL}
};
static PyType_Slot ownmodule_slots[] = { {Py_tp_getset, ownmodule_getset}, {0, NULL} };
static PyType_Spec ownmodule_spec = {
    .name = "_grail_demo.OwnModule",
    .basicsize = sizeof(PyObject),
    .flags = Py_TPFLAGS_DEFAULT,
    .slots = ownmodule_slots,
};

static PyObject *badrepr_repr(PyObject *self) {
    (void)self;
    PyErr_SetString(PyExc_ValueError, "no repr today");
    return NULL;
}
/* A type whose tp_repr raises: repr() of an instance raises that. */
static PyTypeObject BadRepr_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.BadRepr",
    .tp_basicsize = sizeof(PyObject),
    .tp_flags = Py_TPFLAGS_DEFAULT,
    .tp_repr = badrepr_repr,
};

static PyObject *genericbytes_repr(PyObject *self) {
    PyObject *fresh = PyBytes_FromStringAndSize(PyBytes_AsString(self), PyBytes_Size(self));
    if (fresh == NULL) return NULL;
    PyObject *r = PyBytes_Type.tp_repr(fresh);
    Py_DECREF(fresh);
    if (r == NULL) return NULL;
    PyObject *w = PyUnicode_FromFormat("GenericBytes(%U)", r);
    Py_DECREF(r);
    return w;
}
static PyObject *genericbytes_str(PyObject *self) { return PyBytes_Type.tp_str(self); }
static PyTypeObject GenericBytes_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.GenericBytes",
    .tp_basicsize = sizeof(PyBytesObject),
    .tp_itemsize = 1,
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_new = genericbytes_new,
    .tp_repr = genericbytes_repr,
    .tp_str = genericbytes_str,
};
/* A str whose type has an upper of its own: Grail must not take it for a plain
   str, whose upper a direct call would run. */
static PyObject *loudstr_upper(PyObject *self, PyObject *ignored) {
    (void)ignored;
    return PyUnicode_FromFormat("LoudStr's upper of %U", self);
}
static PyMethodDef loudstr_methods[] = {
    {"upper", loudstr_upper, METH_NOARGS, NULL},
    {NULL, NULL, 0, NULL}
};
static PyTypeObject LoudStr_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.LoudStr",
    .tp_basicsize = sizeof(PyUnicodeObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_new = text_new,
    .tp_methods = loudstr_methods,
};

/* Buf: an object exporting a writable buffer of three C ints. */
typedef struct {
    PyObject_HEAD
    int data[3];
} BufObject;
static PyObject *buf_new(PyTypeObject *type, PyObject *args, PyObject *kwds) {
    (void)args; (void)kwds;
    BufObject *self = (BufObject *)type->tp_alloc(type, 0);
    if (self == NULL) return NULL;
    self->data[0] = 10; self->data[1] = 20; self->data[2] = 30;
    return (PyObject *)self;
}
static Py_ssize_t buf_shape[1] = { 3 };
static Py_ssize_t buf_strides[1] = { sizeof(int) };
static int buf_getbuffer(PyObject *self, Py_buffer *view, int flags) {
    (void)flags;
    view->obj = Py_NewRef(self);
    view->buf = ((BufObject *)self)->data;
    view->len = sizeof(((BufObject *)self)->data);
    view->readonly = 0;
    view->itemsize = sizeof(int);
    view->format = "i";
    view->ndim = 1;
    view->shape = buf_shape;
    view->strides = buf_strides;
    view->suboffsets = NULL;
    view->internal = NULL;
    return 0;
}
static void buf_releasebuffer(PyObject *self, Py_buffer *view) { (void)self; (void)view; }
static PyBufferProcs buf_as_buffer = { buf_getbuffer, buf_releasebuffer };
static PyObject *buf_values(PyObject *self, PyObject *noargs) {
    (void)noargs;
    BufObject *b = (BufObject *)self;
    return Py_BuildValue("(iii)", b->data[0], b->data[1], b->data[2]);
}
/* buf.inline(seq=...): a keyword argument read with the inline list and
   tuple macros, as numpy's ndarray.view(dtype=[...]) reads its dtype list. */
static PyObject *buf_inline(PyObject *self, PyObject *const *args, Py_ssize_t nargs,
                            PyObject *kwnames) {
    (void)self;
    PyObject *seq = NULL;
    Py_ssize_t nkw = kwnames ? PyTuple_GET_SIZE(kwnames) : 0;
    for (Py_ssize_t i = 0; i < nkw; i++)
        if (PyUnicode_CompareWithASCIIString(PyTuple_GET_ITEM(kwnames, i), "seq") == 0)
            seq = args[nargs + i];
    if (seq == NULL) Py_RETURN_NONE;
    PyObject *items = PyList_New(0);
    if (PyList_Check(seq)) {
        for (Py_ssize_t i = 0; i < PyList_GET_SIZE(seq); i++) {
            PyObject *it = PyList_GET_ITEM(seq, i);
            PyList_Append(items, PyTuple_Check(it) ? PyLong_FromSsize_t(PyTuple_GET_SIZE(it)) : it);
        }
    } else if (PyTuple_Check(seq)) {
        for (Py_ssize_t i = 0; i < PyTuple_GET_SIZE(seq); i++)
            PyList_Append(items, PyTuple_GET_ITEM(seq, i));
    }
    return items;
}
static PyMethodDef buf_methods[] = {
    {"values", buf_values, METH_NOARGS, "the three ints, read in C"},
    {"inline", (PyCFunction)(void (*)(void))buf_inline, METH_FASTCALL | METH_KEYWORDS,
     "a keyword argument read inline"},
    {NULL, NULL, 0, NULL}
};
/* sq_concat beside an nb_add that takes anything, as numpy's ndarray has
   both: operator.concat answers sq_concat, and refuses a list + Buf that
   + would let Buf's nb_add answer. */
static PyObject *buf_concat(PyObject *self, PyObject *other) {
    (void)self;
    return Py_BuildValue("(sO)", "buf_concat", other);
}
static PyObject *buf_add(PyObject *a, PyObject *b) {
    return Py_BuildValue("(sOO)", "buf_add", a, b);
}
static PySequenceMethods buf_as_sequence = { .sq_concat = buf_concat };
static PyNumberMethods buf_as_number = { .nb_add = buf_add };
static PyTypeObject Buf_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Buf",
    .tp_basicsize = sizeof(BufObject),
    .tp_flags = Py_TPFLAGS_DEFAULT,
    .tp_new = buf_new,
    .tp_as_buffer = &buf_as_buffer,
    .tp_as_sequence = &buf_as_sequence,
    .tp_as_number = &buf_as_number,
    .tp_methods = buf_methods,
};

/* ByteSub: a bytes subclass of the wheel's own, built through bytes' tp_new
   and read inline (PyBytes_AS_STRING) as numpy.bytes_ is. */
static PyTypeObject ByteSub_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.ByteSub",
    .tp_basicsize = sizeof(PyBytesObject),
    .tp_itemsize = 1,
    .tp_flags = Py_TPFLAGS_DEFAULT,
};

/* WithMeta: a type whose METATYPE subclasses type, as numpy's DTypes are
   instances of _DTypeMeta.  Meta's getset ``_legacy'' answers the type's
   name, read off WithMeta the way numpy reads ``type(dtype)._legacy''. */
static PyObject *meta_legacy(PyObject *type, void *closure) {
    (void)closure;
    return PyUnicode_FromFormat("legacy:%s", ((PyTypeObject *)type)->tp_name);
}
static PyGetSetDef meta_getset[] = {
    {"_legacy", meta_legacy, NULL, NULL, NULL},
    {NULL, NULL, NULL, NULL, NULL}
};
static PyTypeObject Meta_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Meta",
    .tp_basicsize = sizeof(PyHeapTypeObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE | Py_TPFLAGS_TYPE_SUBCLASS,
    .tp_getset = meta_getset,
};
static PyTypeObject WithMeta_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.WithMeta",
    .tp_basicsize = sizeof(PlainObject),
    .tp_flags = Py_TPFLAGS_DEFAULT,
};

static PyObject *
grail_make_box(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 1) {
        PyErr_SetString(PyExc_TypeError, "make_box() takes 1 argument");
        return NULL;
    }
    BoxObject *box = PyObject_New(BoxObject, &Box_Type);
    if (box == NULL) return NULL;
    Py_INCREF(args[0]);
    box->value = args[0];
    box->count = 1;
    box->tag = NULL;
    box->dict = NULL;
    return (PyObject *)box;
}

#define ONE_ARG(fn) if (nargs != 1) { PyErr_SetString(PyExc_TypeError, fn "() takes 1 argument"); return NULL; }

static PyObject *
grail_make_plain(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module; (void)args; (void)nargs;
    return (PyObject *)PyObject_New(PlainObject, &Plain_Type);
}

static PyObject *
grail_make_nohash(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module; (void)args; (void)nargs;
    return (PyObject *)PyObject_New(PlainObject, &NoHash_Type);
}

/* The definition a descriptor reads through, at CPython's offset -- what
   numpy's add_docstring does. */
static PyObject *
grail_descr_def_name(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    ONE_ARG("descr_def_name")
    PyObject *d = args[0];
    if (Py_TYPE(d) == &PyMethodDescr_Type)
        return PyUnicode_FromString(((PyMethodDescrObject *)d)->d_method->ml_name);
    if (Py_TYPE(d) == &PyMemberDescr_Type)
        return PyUnicode_FromString(((PyMemberDescrObject *)d)->d_member->name);
    if (Py_TYPE(d) == &PyGetSetDescr_Type)
        return PyUnicode_FromString(((PyGetSetDescrObject *)d)->d_getset->name);
    Py_RETURN_NONE;
}

static PyObject *
grail_singletons(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 2) {
        PyErr_SetString(PyExc_TypeError, "singletons() takes 2 arguments");
        return NULL;
    }
    return Py_BuildValue("(OO)", args[0] == Py_NotImplemented ? Py_True : Py_False,
                         args[1] == Py_Ellipsis ? Py_True : Py_False);
}

static PyObject *
grail_give_singletons(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module; (void)args; (void)nargs;
    return Py_BuildValue("(OO)", Py_NotImplemented, Py_Ellipsis);
}

/* A float read inline (PyFloat_AS_DOUBLE), as a wheel built against the
   full API reads one. */
static PyObject *
grail_float_inline(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    ONE_ARG("float_inline")
    if (!PyFloat_Check(args[0])) Py_RETURN_NONE;
    return PyFloat_FromDouble(PyFloat_AS_DOUBLE(args[0]));
}

/* Lists and tuples read inline: the sum of a list of ints, and of a list
   of (int, int) pairs. */
static PyObject *
grail_sum_inline(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    ONE_ARG("sum_inline")
    PyObject *l = args[0];
    if (!PyList_Check(l)) { PyErr_SetString(PyExc_TypeError, "a list"); return NULL; }
    long total = 0;
    for (Py_ssize_t i = 0; i < PyList_GET_SIZE(l); i++) {
        PyObject *x = PyList_GET_ITEM(l, i);
        if (PyTuple_Check(x)) {
            for (Py_ssize_t j = 0; j < PyTuple_GET_SIZE(x); j++)
                total += PyLong_AsLong(PyTuple_GET_ITEM(x, j));
        } else {
            total += PyLong_AsLong(x);
        }
    }
    return PyLong_FromLong(total);
}

static PyObject *
grail_seq_fast_len(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    ONE_ARG("seq_fast_len")
    PyObject *f = PySequence_Fast(args[0], "not a sequence");
    if (f == NULL) return NULL;
    Py_ssize_t n = PySequence_Fast_GET_SIZE(f);
    PyObject *first = n > 0 ? PySequence_Fast_GET_ITEM(f, 0) : Py_None;
    PyObject *r = Py_BuildValue("(nO)", n, first);
    Py_DECREF(f);
    return r;
}

static PyObject *
grail_as_long_overflow(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    ONE_ARG("as_long_overflow")
    int overflow = 99;
    long v = PyLong_AsLongAndOverflow(args[0], &overflow);
    if (v == -1 && overflow == 0 && PyErr_Occurred()) return NULL;
    int overflow2 = 99;
    long long w = PyLong_AsLongLongAndOverflow(args[0], &overflow2);
    if (w == -1 && overflow2 == 0 && PyErr_Occurred()) return NULL;
    return Py_BuildValue("(lili)", v, overflow, (long)w, overflow2);
}

static PyObject *
grail_interp_matches(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module; (void)args; (void)nargs;
    return PyBool_FromLong(PyThreadState_Get()->interp == PyInterpreterState_Main());
}

static PyObject *
grail_optional_attr(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 2) {
        PyErr_SetString(PyExc_TypeError, "optional_attr() takes 2 arguments");
        return NULL;
    }
    PyObject *v = (PyObject *)0x1;   /* must be overwritten */
    int rc = PyObject_GetOptionalAttr(args[0], args[1], &v);
    if (rc < 0) return NULL;
    return Py_BuildValue("(iO)", rc, v == NULL ? Py_None : v);
}

/* PyDict_Values read with the inline sequence macros, as numpy's ufunc
   dispatch reads its loop table. */
static PyObject *
grail_dict_values_inline(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    ONE_ARG("dict_values_inline")
    PyObject *vals = PyDict_Values(args[0]);
    if (vals == NULL) return NULL;
    Py_ssize_t n = PySequence_Fast_GET_SIZE(vals);
    PyObject *out = PyTuple_New(n);
    for (Py_ssize_t i = 0; i < n; i++) {
        PyObject *x = PySequence_Fast_GET_ITEM(vals, i);
        Py_INCREF(x);
        PyTuple_SET_ITEM(out, i, x);
    }
    return out;
}

static PyObject *
grail_getattr_in_c(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 2 || !PyUnicode_Check(args[1])) {
        PyErr_SetString(PyExc_TypeError, "getattr_in_c() takes an object and a str");
        return NULL;
    }
    const char *name = PyUnicode_AsUTF8(args[1]);
    if (name == NULL) return NULL;
    return PyObject_GetAttrString(args[0], name);
}

/* PyUnicode_Compare and PyUnicode_Contains, from C: (compare, contains). */
static PyObject *
grail_unicode_compare(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 2) {
        PyErr_SetString(PyExc_TypeError, "unicode_compare() takes 2 arguments");
        return NULL;
    }
    int c = PyUnicode_Compare(args[0], args[1]);
    if (c == -1 && PyErr_Occurred()) return NULL;
    int k = PyUnicode_Contains(args[0], args[1]);
    if (k < 0) return NULL;
    const char *b = PyUnicode_AsUTF8(args[1]);
    if (b == NULL) return NULL;
    return Py_BuildValue("(iOi)", c, k ? Py_True : Py_False,
                         PyUnicode_CompareWithASCIIString(args[0], b));
}

/* PyObject_SetAttrString, asked from C (numpy's finfo fills an empty
   instance this way, _populate_finfo_constants). */
static PyObject *
grail_setattr_in_c(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 3 || !PyUnicode_Check(args[1])) {
        PyErr_SetString(PyExc_TypeError, "setattr_in_c() takes an object, a str and a value");
        return NULL;
    }
    const char *name = PyUnicode_AsUTF8(args[1]);
    if (name == NULL || PyObject_SetAttrString(args[0], name, args[2]) < 0) return NULL;
    Py_RETURN_NONE;
}

/* capi(name, *args): one C-API entry point each, called from C, so a test
   can compare Grail's shim with CPython for the same calls.  These were
   shim_numpy.cc stubs that answered as if they had succeeded. */
static PyObject *capi_formatv(PyObject *exc, const char *fmt, ...) {
    va_list va;
    va_start(va, fmt);
    PyErr_FormatV(exc, fmt, va);
    va_end(va);
    return NULL;
}
static PyTypeObject Cell_Type;   /* below */
static PyTypeObject Marker_Type;
static PyObject *ucs4_list(const Py_UCS4 *buf, Py_ssize_t n) {
    PyObject *out = PyList_New(n);
    for (Py_ssize_t i = 0; i < n; i++) PyList_SetItem(out, i, PyLong_FromLong((long)buf[i]));
    return out;
}
/* capi("parse", how, format, args): a format of ONE unit, given to
   PyArg_ParseTuple ("tuple"), PyArg_Parse ("single"),
   PyArg_ParseTupleAndKeywords ("keywords", its parameter named x) or
   PyArg_ParseTuple with a 4-byte buffer of the caller's for "es#" ("buffer").
   Answers the converted value, as the unit stored it. */
static int parse_converter(PyObject *o, void *out) {
    if (o == Py_None) return 0;     /* refused, without an exception */
    *(long *)out = PyLong_AsLong(o) + 1;
    return !PyErr_Occurred();
}
static PyObject *parse_one(const char *how, const char *format, PyObject *args) {
    static char *kwlist[] = {"x", NULL};
    union { unsigned char b; short h; unsigned short H; int i; unsigned int I; long l;
            unsigned long k; long long L; unsigned long long K; Py_ssize_t n; float f;
            double d; Py_complex D; char c; PyObject *O; const char *s; Py_buffer view; } v;
    char mine[4], *encoded = strcmp(how, "buffer") == 0 ? mine : NULL;
    Py_ssize_t size = encoded ? (Py_ssize_t)sizeof(mine) : -1;
    const char *u = format;
    while (*u == '|' || *u == '(' || *u == '$') u++;
    void *one = &v, *two = &size, *three = NULL;
    memset(&v, 0, sizeof(v));
    if (*u == 'e') { one = (void *)"latin-1"; two = &encoded; three = &size; }
    if (*u == 'O' && u[1] == '!') { one = &PyTuple_Type; two = &v; }
    if (*u == 'O' && u[1] == '&') { one = (void *)parse_converter; two = &v; }
    int ok = strcmp(how, "single") == 0 ? PyArg_Parse(args, format, one, two, three)
        : strcmp(how, "keywords") == 0
            ? PyArg_ParseTupleAndKeywords(args, NULL, format, kwlist, one, two, three)
        : PyArg_ParseTuple(args, format, one, two, three);
    if (!ok) return NULL;
    if (u[0] && u[1] == '*') {
        PyObject *r = Py_BuildValue("(NO)", PyBytes_FromStringAndSize((const char *)v.view.buf, v.view.len),
                                    v.view.readonly ? Py_True : Py_False);
        PyBuffer_Release(&v.view);
        return r;
    }
    switch (*u) {
    case 'b': case 'B': return PyLong_FromLong(v.b);
    case 'h': return PyLong_FromLong(v.h);
    case 'H': return PyLong_FromLong(v.H);
    case 'i': case 'p': case 'C': return PyLong_FromLong(v.i);
    case 'I': return PyLong_FromUnsignedLong(v.I);
    case 'l': return PyLong_FromLong(v.l);
    case 'k': return PyLong_FromUnsignedLong(v.k);
    case 'L': return PyLong_FromLongLong(v.L);
    case 'K': return PyLong_FromUnsignedLongLong(v.K);
    case 'n': return PyLong_FromSsize_t(v.n);
    case 'f': return PyFloat_FromDouble((double)v.f);
    case 'd': return PyFloat_FromDouble(v.d);
    case 'D': return PyComplex_FromDoubles(v.D.real, v.D.imag);
    case 'c': return PyBytes_FromStringAndSize(&v.c, 1);
    case 's': case 'z': case 'y':
        if (v.s == NULL) return Py_NewRef(Py_None);
        return PyBytes_FromStringAndSize(v.s, size < 0 ? (Py_ssize_t)strlen(v.s) : size);
    case 'e': {
        PyObject *r = PyBytes_FromStringAndSize(encoded, size < 0 ? (Py_ssize_t)strlen(encoded) : size);
        if (encoded != mine) PyMem_Free(encoded);
        return r;
    }
    case 'O': if (u[1] == '&') return PyLong_FromLong(v.l);     /* fall through */
    case 'S': case 'Y': case 'U': return Py_NewRef(v.O);
    }
    return Py_NewRef(Py_None);
}
static PyObject *
grail_capi(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    if (nargs < 1 || !PyUnicode_Check(args[0])) {
        PyErr_SetString(PyExc_TypeError, "capi() takes a name");
        return NULL;
    }
    const char *n = PyUnicode_AsUTF8(args[0]);
    PyObject *a = nargs > 1 ? args[1] : NULL, *b = nargs > 2 ? args[2] : NULL;
    PyObject *c = nargs > 3 ? args[3] : NULL;
#define IS(x) (strcmp(n, x) == 0)
    if (IS("bytes_from_string")) return PyBytes_FromString(PyUnicode_AsUTF8(a));
    if (IS("bytes_as_string_and_size")) {
        char *s; Py_ssize_t len;
        if (PyBytes_AsStringAndSize(a, &s, &len) < 0) return NULL;
        return PyTuple_Pack(2, PyLong_FromSsize_t(len), PyBytes_FromStringAndSize(s, len));
    }
    if (IS("bytes_as_string_no_len")) {
        char *s;
        if (PyBytes_AsStringAndSize(a, &s, NULL) < 0) return NULL;
        return PyBytes_FromString(s);
    }
    if (IS("dict_contains_string")) return PyBool_FromLong(PyDict_ContainsString(a, PyUnicode_AsUTF8(b)));
    /* The dict API, which answers -1 (or NULL) with the error pending. */
    if (IS("dict_del")) { if (PyDict_DelItem(a, b) < 0) return NULL; Py_RETURN_NONE; }
    if (IS("dict_set")) { if (PyDict_SetItem(a, b, Py_None) < 0) return NULL; Py_RETURN_NONE; }
    if (IS("dict_setdefault")) return Py_XNewRef(PyDict_SetDefault(a, b, Py_None));
    if (IS("dict_merge")) { if (PyDict_Merge(a, b, 1) < 0) return NULL; Py_RETURN_NONE; }
    if (IS("dict_has")) { int r = PyDict_Contains(a, b); return r < 0 ? NULL : PyBool_FromLong(r); }
    if (IS("dict_pop")) {
        PyObject *v;
        int r = PyDict_Pop(a, b, &v);
        if (r < 0) return NULL;
        return r == 0 ? PyUnicode_FromString("absent") : v;
    }
    if (IS("err_formatv")) return capi_formatv(PyExc_ValueError, "x=%d y=%s", 5, "abc");
    if (IS("normalize")) {
        PyObject *t, *v, *tb;
        PyErr_SetString(PyExc_KeyError, "k");
        PyErr_Fetch(&t, &v, &tb);
        PyErr_NormalizeException(&t, &v, &tb);
        return PyTuple_Pack(2, PyBool_FromLong(PyObject_IsInstance(v, t) == 1), v);
    }
    if (IS("set_from_errno")) { errno = ENOENT; return PyErr_SetFromErrno(PyExc_OSError); }
    if (IS("warn_format")) {
        if (PyErr_WarnFormat(PyExc_UserWarning, 1, "warned %d %s", 7, "times") < 0) return NULL;
        Py_RETURN_NONE;
    }
    if (IS("print_clears")) {
        PyErr_SetString(PyExc_ValueError, "printed by capi");
        PyErr_Print();
        return PyBool_FromLong(PyErr_Occurred() == NULL);
    }
    if (IS("unraisable_clears")) {
        PyErr_SetString(PyExc_ValueError, "unraisable from capi");
        PyErr_WriteUnraisable(a);
        return PyBool_FromLong(PyErr_Occurred() == NULL);
    }
    if (IS("builtins_len")) {
        PyObject *d = PyEval_GetBuiltins();
        if (d == NULL) return NULL;
        PyObject *v = PyDict_GetItemString(d, "len");
        if (v == NULL) Py_RETURN_NONE;
        Py_INCREF(v);
        return v;
    }
    if (IS("set_cause")) {
        Py_INCREF(b);
        PyException_SetCause(a, b);
        PyException_SetContext(a, c);
        if (PyException_SetTraceback(a, Py_None) < 0) return NULL;
        Py_INCREF(a);
        return a;
    }
    if (IS("float_from_string")) return PyFloat_FromString(a);
    if (IS("long_from_unicode")) return PyLong_FromUnicodeObject(a, (int)PyLong_AsLong(b));
    if (IS("void_ptr_roundtrip")) {
        void *p = PyLong_AsVoidPtr(a);
        if (p == NULL && PyErr_Occurred()) return NULL;
        return PyLong_FromVoidPtr(p);
    }
    if (IS("long_is_zero")) return PyLong_FromLong(PyLong_IsZero(a));
    if (IS("mapping_get_item_string")) return PyMapping_GetItemString(a, PyUnicode_AsUTF8(b));
    if (IS("memoryview_bytes")) {
        PyObject *mv = PyMemoryView_FromObject(a);
        if (mv == NULL) return NULL;
        PyObject *r = PyObject_Bytes(mv);
        Py_DECREF(mv);
        return r;
    }
    if (IS("method_new_call")) {
        PyObject *m = PyMethod_New(a, b);
        if (m == NULL) return NULL;
        PyObject *r = PyObject_CallNoArgs(m);
        Py_DECREF(m);
        return r;
    }
    if (IS("as_fd")) {
        int fd = PyObject_AsFileDescriptor(a);
        if (fd < 0) return NULL;
        return PyLong_FromLong(fd);
    }
    if (IS("object_bytes")) return PyObject_Bytes(a);
    if (IS("object_format")) return PyObject_Format(a, b);
    if (IS("generic_getattr")) return PyObject_GenericGetAttr(a, b);
    if (IS("length_hint")) {
        Py_ssize_t h = PyObject_LengthHint(a, PyLong_AsSsize_t(b));
        if (h < 0) return NULL;
        return PyLong_FromSsize_t(h);
    }
    if (IS("object_not")) return PyLong_FromLong(PyObject_Not(a));
    if (IS("object_print")) {
        FILE *fp = tmpfile();
        if (fp == NULL) Py_RETURN_NONE;
        if (PyObject_Print(a, fp, 0) < 0 || PyObject_Print(a, fp, 1) < 0) { fclose(fp); return NULL; }
        long len = ftell(fp);
        rewind(fp);
        char buf[256];
        size_t got = fread(buf, 1, len < 255 ? (size_t)len : 255, fp);
        fclose(fp);
        return PyUnicode_FromStringAndSize(buf, (Py_ssize_t)got);
    }
    if (IS("seq_concat")) return PySequence_Concat(a, b);
    if (IS("seq_repeat")) return PySequence_Repeat(a, PyLong_AsSsize_t(b));
    if (IS("seq_inplace_concat")) {
        PyObject *r = PySequence_InPlaceConcat(a, b);
        if (r == NULL) return NULL;
        return PyTuple_Pack(2, r, PyBool_FromLong(r == a));
    }
    if (IS("seq_inplace_repeat")) {
        PyObject *r = PySequence_InPlaceRepeat(a, PyLong_AsSsize_t(b));
        if (r == NULL) return NULL;
        return PyTuple_Pack(2, r, PyBool_FromLong(r == a));
    }
    if (IS("last_argument")) return Py_BuildValue("nO", nargs, args[nargs - 1]);
    if (IS("index_check")) return PyBool_FromLong(PyIndex_Check(a));
    if (IS("raises_invalid")) {        /* a() leaves FE_INVALID raised? */
        feclearexcept(FE_ALL_EXCEPT);
        PyObject *r = PyObject_CallNoArgs(a);
        int raised = fetestexcept(FE_INVALID);
        if (r == NULL) return NULL;
        Py_DECREF(r);
        return PyBool_FromLong(raised != 0);
    }
    if (IS("as_ulong")) {
        unsigned long v = PyLong_AsUnsignedLong(a);
        if (v == (unsigned long)-1 && PyErr_Occurred()) return NULL;
        return PyLong_FromUnsignedLong(v);
    }
    if (IS("as_ulonglong")) {
        unsigned long long v = PyLong_AsUnsignedLongLong(a);
        if (v == (unsigned long long)-1 && PyErr_Occurred()) return NULL;
        return PyLong_FromUnsignedLongLong(v);
    }
    if (IS("as_ulonglong_mask")) {
        unsigned long long v = PyLong_AsUnsignedLongLongMask(a);
        if (v == (unsigned long long)-1 && PyErr_Occurred()) return NULL;
        return PyLong_FromUnsignedLongLong(v);
    }
    if (IS("long_as_double")) {
        double v = PyLong_AsDouble(a);
        if (v == -1.0 && PyErr_Occurred()) return NULL;
        return PyFloat_FromDouble(v);
    }
    if (IS("long_from_double")) return PyLong_FromDouble(PyFloat_AsDouble(a));
    if (IS("type_new")) return ((PyTypeObject *)a)->tp_new((PyTypeObject *)a, b, NULL);
    if (IS("as_ascii")) return PyUnicode_AsASCIIString(a);
    if (IS("as_latin1")) return PyUnicode_AsLatin1String(a);
    if (IS("as_encoded")) return PyUnicode_AsEncodedString(a, PyUnicode_AsUTF8(b), NULL);
    if (IS("as_ucs4")) {
        Py_UCS4 buf[64];
        if (PyUnicode_AsUCS4(a, buf, 64, 1) == NULL) return NULL;
        return ucs4_list(buf, PyUnicode_GetLength(a));
    }
    if (IS("as_ucs4_short_buffer")) {
        Py_UCS4 buf[2];
        if (PyUnicode_AsUCS4(a, buf, 2, 1) == NULL) return NULL;
        Py_RETURN_NONE;
    }
    if (IS("as_ucs4_copy")) {
        Py_UCS4 *buf = PyUnicode_AsUCS4Copy(a);
        if (buf == NULL) return NULL;
        PyObject *r = ucs4_list(buf, PyUnicode_GetLength(a));
        PyMem_Free(buf);
        return r;
    }
    if (IS("from_kind_and_data")) {
        int kind = (int)PyLong_AsLong(a);
        Py_ssize_t size = PyList_Size(b);
        uint32_t buf4[64]; uint16_t buf2[64]; uint8_t buf1[64];
        for (Py_ssize_t i = 0; i < size && i < 64; i++) {
            long v = PyLong_AsLong(PyList_GetItem(b, i));
            buf4[i] = (uint32_t)v; buf2[i] = (uint16_t)v; buf1[i] = (uint8_t)v;
        }
        return PyUnicode_FromKindAndData(kind, kind == 1 ? (void *)buf1 : kind == 2 ? (void *)buf2 : (void *)buf4, size);
    }
    if (IS("unicode_format")) return PyUnicode_Format(a, b);
    if (IS("from_encoded")) return PyUnicode_FromEncodedObject(a, PyUnicode_AsUTF8(b), NULL);
    if (IS("unicode_replace")) return PyUnicode_Replace(a, b, c, nargs > 4 ? PyLong_AsSsize_t(args[4]) : -1);
    if (IS("tailmatch")) {
        return PyTuple_Pack(2,
            PyLong_FromSsize_t(PyUnicode_Tailmatch(a, b, 0, PY_SSIZE_T_MAX, -1)),
            PyLong_FromSsize_t(PyUnicode_Tailmatch(a, b, 0, PY_SSIZE_T_MAX, 1)));
    }
    if (IS("char_classes")) {
        Py_UCS4 ch = (Py_UCS4)PyLong_AsLong(a);
        return Py_BuildValue("(iiiiiiii)",
            _PyUnicode_IsAlpha(ch) != 0, _PyUnicode_IsDecimalDigit(ch) != 0,
            _PyUnicode_IsDigit(ch) != 0, _PyUnicode_IsLowercase(ch) != 0,
            _PyUnicode_IsNumeric(ch) != 0, _PyUnicode_IsTitlecase(ch) != 0,
            _PyUnicode_IsUppercase(ch) != 0, _PyUnicode_IsWhitespace(ch) != 0);
    }
    if (IS("hash_double")) return PyLong_FromSsize_t(_Py_HashDouble(a, PyFloat_AsDouble(a)));
    if (IS("capsule")) {
        static int target = 42, ctx = 7;
        PyObject *cap = PyCapsule_New(&target, "first", NULL);
        if (cap == NULL) return NULL;
        int before = PyCapsule_GetContext(cap) == NULL;
        if (PyCapsule_SetContext(cap, &ctx) < 0 || PyCapsule_SetName(cap, "second") < 0) return NULL;
        int *ptr = (int *)PyCapsule_GetPointer(cap, "second");
        int *got = (int *)PyCapsule_GetContext(cap);
        Py_DECREF(cap);
        if (ptr == NULL) return NULL;
        return Py_BuildValue("(iii)", before, *ptr, got == NULL ? -1 : *got);
    }
    /* A pointer into a bytes object stays valid while C holds the object:
       kept here in one call and read back in a later one, as numpy's
       frombuffer keeps the view's buf in the array it returns. */
    if (IS("buffer_keep")) {
        static Py_buffer kept;
        static int have = 0;
        if (a != NULL) {
            if (have) PyBuffer_Release(&kept);
            if (PyObject_GetBuffer(a, &kept, PyBUF_SIMPLE) < 0) { have = 0; return NULL; }
            have = 1;
            Py_RETURN_NONE;
        }
        if (!have) Py_RETURN_NONE;
        /* Reuse whatever memory of that size has been freed since, so a
           buffer that did not outlive its call reads back as scribble. */
        void *junk[64];
        for (int i = 0; i < 64; i++) {
            junk[i] = malloc((size_t)kept.len + 1);
            if (junk[i] != NULL) memset(junk[i], 0x5a, (size_t)kept.len + 1);
        }
        PyObject *r = PyBytes_FromStringAndSize((const char *)kept.buf, kept.len);
        for (int i = 0; i < 64; i++) free(junk[i]);
        PyBuffer_Release(&kept);
        have = 0;
        return r;
    }
    if (IS("getbuffer")) {
        Py_buffer v;
        if (PyObject_GetBuffer(a, &v, (int)PyLong_AsLong(b)) < 0) return NULL;
        PyObject *r = Py_BuildValue("(inziin)", v.readonly, v.len, v.format, v.ndim,
                                    v.shape != NULL, v.shape != NULL ? v.shape[0] : (Py_ssize_t)-1);
        PyBuffer_Release(&v);
        return r;
    }
    if (IS("sequence_check")) return PyLong_FromLong(PySequence_Check(a));
    if (IS("check_buffer")) return PyLong_FromLong(PyObject_CheckBuffer(a));
    /* numpy's setup_scalartypes readies the builtin types it derives from;
       that must leave them what they were. */
    if (IS("ready_then_call")) {
        if (PyType_Ready(&PyBytes_Type) < 0 || PyType_Ready(&PyUnicode_Type) < 0
                || PyType_Ready(&PyLong_Type) < 0)
            return NULL;
        PyObject *x = PyObject_CallOneArg((PyObject *)&PyBytes_Type, a);
        PyObject *y = PyObject_CallOneArg((PyObject *)&PyUnicode_Type, b);
        PyObject *z = PyObject_Bytes(a);
        PyObject *w = PyObject_CallOneArg((PyObject *)&PyLong_Type, y);
        if (x == NULL || y == NULL || z == NULL || w == NULL) return NULL;
        return Py_BuildValue("(NNNN)", x, y, z, w);
    }
    if (IS("bytesub")) {
        PyObject *o = PyObject_CallOneArg((PyObject *)&ByteSub_Type, a);
        if (o == NULL) return NULL;
        PyObject *r = Py_BuildValue("(snN)", Py_TYPE(o)->tp_name, Py_SIZE(o),
                                    PyBytes_FromStringAndSize(PyBytes_AS_STRING(o), Py_SIZE(o)));
        Py_DECREF(o);
        return r;
    }
    /* A tuple value read out of a dict with the inline macros, as numpy reads
       an __array_interface__'s "shape"; and whether two lookups answer the
       same object, as they do in CPython. */
    if (IS("dict_tuple_inline")) {
        PyObject *v = PyDict_GetItemString(a, "k");
        PyObject *w = NULL;
        if (v == NULL || !PyTuple_Check(v)) Py_RETURN_NONE;
        if (PyDict_GetItemStringRef(a, "k", &w) < 0) return NULL;
        PyObject *items = PyList_New(0);
        for (Py_ssize_t i = 0; i < PyTuple_GET_SIZE(v); i++)
            PyList_Append(items, PyTuple_GET_ITEM(v, i));
        PyObject *r = Py_BuildValue("(nNO)", PyTuple_GET_SIZE(v), items, v == w ? Py_True : Py_False);
        Py_XDECREF(w);
        return r;
    }
    /* PyTuple_GetSlice read with the inline macros, as numpy's dtype parser
       reads a field tuple sliced past its name. */
    if (IS("tuple_slice_inline")) {
        static const Py_ssize_t bounds[][2] = { {1, 3}, {0, 10}, {-5, 2}, {2, 1} };
        PyObject *out = PyList_New(0);
        for (size_t k = 0; k < sizeof(bounds) / sizeof(bounds[0]); k++) {
            PyObject *s = PyTuple_GetSlice(a, bounds[k][0], bounds[k][1]);
            if (s == NULL) { Py_DECREF(out); return NULL; }
            PyObject *items = PyList_New(0);
            for (Py_ssize_t i = 0; i < PyTuple_GET_SIZE(s); i++)
                PyList_Append(items, PyTuple_GET_ITEM(s, i));
            PyObject *pair = Py_BuildValue("(nN)", PyTuple_GET_SIZE(s), items);
            PyList_Append(out, pair);
            Py_DECREF(pair);
            Py_DECREF(s);
        }
        return out;
    }
    /* The ByteSub itself, for Python's own len() and bool(). */
    if (IS("bytesub_obj")) return PyObject_CallOneArg((PyObject *)&ByteSub_Type, a);
    if (IS("unique_temporary")) return PyLong_FromLong(PyUnstable_Object_IsUniqueReferencedTemporary(a));
    /* Py_BuildValue's small-integer and character units: B and H were
       unsupported, and c built a str where CPython builds a bytes. */
    if (IS("build_value")) return Py_BuildValue("(bBhHcC)", -3, 200, -300, 60000, 'x', 0x20ac);
    /* A complex read inline, as numpy reads one (PyComplexObject.cval), and
       one made in C. */
    if (IS("complex_inline")) {
        if (!PyComplex_Check(a)) return Py_BuildValue("(O)", Py_False);
        Py_complex c = ((PyComplexObject *)a)->cval;
        return Py_BuildValue("(Odd)", PyComplex_CheckExact(a) ? Py_True : Py_False, c.real, c.imag);
    }
    if (IS("complex_from")) return PyComplex_FromDoubles(1.5, -2.0);
    if (IS("own_module")) {
        PyObject *t = PyType_FromSpec(&ownmodule_spec);
        if (t == NULL) return NULL;
        PyObject *o = PyObject_CallNoArgs(t);
        Py_DECREF(t);
        return o;
    }
    if (IS("bad_repr")) {
        if (PyType_Ready(&BadRepr_Type) < 0) return NULL;
        return PyObject_New(PyObject, &BadRepr_Type);
    }
    /* A str the caller also holds, doubled the way Cython's ``s += t'' does
       it: PyUnicode_Resize, then the new characters written at the end. */
    if (IS("double_str")) {
        PyObject *u = Py_NewRef(a);
        Py_ssize_t n = PyUnicode_GET_LENGTH(a);
        if (PyUnicode_Resize(&u, 2 * n) < 0) return NULL;
        if (PyUnicode_CopyCharacters(u, n, a, 0, n) < 0) { Py_DECREF(u); return NULL; }
        return u;
    }
    /* PyArg_ParseTuple's "(...)" unit, "U", and "O!" given a subtype of
       the type it names. */
    if (IS("parse_paren")) {
        int i = 0; PyObject *t = NULL, *u = NULL; const char *str = NULL;
        if (!PyArg_ParseTuple(a, "(iO!s)U:parse_paren", &i, &PyTuple_Type, &t, &str, &u)) return NULL;
        return Py_BuildValue("(iOsO)", i, t, str, u);
    }
    /* PyUnicode_AsUTF8AndSize: the text and its length, or the refusal of what
       is not a str. */
    if (IS("as_utf8")) {
        Py_ssize_t n = 0;
        const char *s = PyUnicode_AsUTF8AndSize(a, &n);
        if (s == NULL || PyUnicode_AsUTF8(a) == NULL) return NULL;
        return Py_BuildValue("(s#n)", s, n, n);
    }
    if (IS("parse")) return parse_one(PyUnicode_AsUTF8(a), PyUnicode_AsUTF8(b), c);
    if (IS("unpack")) {
        PyObject *x = NULL, *y = NULL, *z = NULL;
        const char *name = a == Py_None ? NULL : PyUnicode_AsUTF8(a);
        Py_ssize_t low = PyLong_AsSsize_t(PyTuple_GetItem(b, 0)), high = PyLong_AsSsize_t(PyTuple_GetItem(b, 1));
        if (!PyArg_UnpackTuple(c, name, low, high, &x, &y, &z)) return NULL;
        return PyLong_FromLong((x != NULL) + (y != NULL) + (z != NULL));
    }
    if (IS("parse_subtype")) {
        PyObject *o = NULL;
        /* Marker is a base of Dual only through its MRO, as numpy.floating
           is of a DType's dtype instance. */
        if (!PyArg_ParseTuple(a, "O!:parse_subtype", &Marker_Type, &o)) return NULL;
        return Py_NewRef(Py_True);
    }
    /* PyOS_string_to_double with an end pointer: the value and how many
       characters it took (numpy's loadtxt compares the end with the start);
       without one, the whole string must be a number. */
    if (IS("string_to_double")) {
        const char *str = PyUnicode_AsUTF8(a);
        char *end = NULL;
        double v = PyOS_string_to_double(str, &end, NULL);
        if (v == -1.0 && PyErr_Occurred()) {
            PyObject *t, *val, *tb;
            PyErr_Fetch(&t, &val, &tb);
            PyObject *r = Py_BuildValue("(sOn)", "raised", t, (Py_ssize_t)(end - str));
            Py_XDECREF(t); Py_XDECREF(val); Py_XDECREF(tb);
            return r;
        }
        return Py_BuildValue("(dn)", v, (Py_ssize_t)(end - str));
    }
    if (IS("string_to_double_whole")) {
        double v = PyOS_string_to_double(PyUnicode_AsUTF8(a), NULL, PyExc_OverflowError);
        if (v == -1.0 && PyErr_Occurred()) return NULL;
        return PyFloat_FromDouble(v);
    }
    /* A slice's bounds as C reads them: through __index__, clamped. */
    if (IS("slice_unpack")) {
        Py_ssize_t start, stop, step;
        if (PySlice_Unpack(a, &start, &stop, &step) < 0) return NULL;
        return Py_BuildValue("(nnn)", start, stop, step);
    }
    /* A str subtype's text read through the C API, and str's own slots. */
    if (IS("str_read")) {
        Py_ssize_t n = 0;
        const char *u = PyUnicode_AsUTF8AndSize(a, &n);
        if (u == NULL) return NULL;
        return Py_BuildValue("(ns#)", PyUnicode_GetLength(a), u, n);
    }
    if (IS("str_slots")) {
        PyObject *s1 = PyUnicode_Type.tp_str(a);
        PyObject *s2 = s1 ? PyUnicode_Type.tp_repr(a) : NULL;
        if (s2 == NULL) { Py_XDECREF(s1); return NULL; }
        return Py_BuildValue("(NN)", s1, s2);
    }
    /* Cython's __Pyx_PyObject_LookupSpecial: the type's attribute, bound
       through its type's tp_descr_get, then called (``with obj:''). */
    if (IS("lookup_special")) {
        PyTypeObject *tp = Py_TYPE(a);
        PyObject *r = _PyType_Lookup(tp, b);
        if (r == NULL) Py_RETURN_NONE;
        descrgetfunc f = Py_TYPE(r)->tp_descr_get;
        PyObject *bound = f ? f(r, a, (PyObject *)tp) : Py_NewRef(r);
        if (bound == NULL) return NULL;
        PyObject *res = PyObject_CallNoArgs(bound);
        Py_DECREF(bound);
        return res;
    }
    /* Cython's slice of an untyped object: the mapping slot, its answer
       then read inline as a list or tuple. */
    if (IS("mp_subscript")) {
        PyMappingMethods *mp = Py_TYPE(a)->tp_as_mapping;
        if (mp == NULL || mp->mp_subscript == NULL)
            return PyErr_Format(PyExc_TypeError, "'%.200s' object is unsliceable", Py_TYPE(a)->tp_name);
        PyObject *r = mp->mp_subscript(a, b);
        if (r == NULL) return NULL;
        PyObject *out = NULL;
        if (PyList_CheckExact(r)) {
            out = PyTuple_New(PyList_GET_SIZE(r) + 1);
            PyTuple_SET_ITEM(out, 0, PyUnicode_FromString("list"));
            for (Py_ssize_t i = 0; i < PyList_GET_SIZE(r); i++)
                PyTuple_SET_ITEM(out, i + 1, Py_NewRef(PyList_GET_ITEM(r, i)));
        } else if (PyTuple_CheckExact(r)) {
            out = PyTuple_New(PyTuple_GET_SIZE(r) + 1);
            PyTuple_SET_ITEM(out, 0, PyUnicode_FromString("tuple"));
            for (Py_ssize_t i = 0; i < PyTuple_GET_SIZE(r); i++)
                PyTuple_SET_ITEM(out, i + 1, Py_NewRef(PyTuple_GET_ITEM(r, i)));
        } else {
            out = Py_BuildValue("(sO)", "other", r);
        }
        Py_DECREF(r);
        return out;
    }
    /* PyObject_SetAttr with NULL: a delete. */
    if (IS("delattr")) {
        if (PyObject_SetAttr(a, b, NULL) < 0) return NULL;
        Py_RETURN_TRUE;
    }
    /* The same, on the module object C was given (``del name'' at a Cython
       module's top level). */
    if (IS("setattr_module")) {
        if (PyObject_SetAttr(module, a, b) < 0) return NULL;
        Py_RETURN_TRUE;
    }
    if (IS("delattr_module")) {
        if (PyObject_SetAttr(module, a, NULL) < 0) return NULL;
        Py_RETURN_TRUE;
    }
    if (IS("is_true")) {
        int t = PyObject_IsTrue(a);
        if (t < 0) return NULL;
        return PyLong_FromLong(t);
    }
    /* How many arguments arrived, past the name: a call with more than five
       used to lose the rest on the way, and its count wrapped at eight. */
    if (IS("count")) return PyLong_FromSsize_t(nargs - 1);
    /* Call a Python callable and read the list or tuple it answers INLINE,
       as numpy reads _commastring's list with PyList_GET_ITEM. */
    if (IS("call_inline")) {
        PyObject *r = PyObject_CallNoArgs(a);
        if (r == NULL) return NULL;
        PyObject *out;
        if (PyList_CheckExact(r)) {
            out = PyList_New(0);
            for (Py_ssize_t i = 0; i < PyList_GET_SIZE(r); i++)
                PyList_Append(out, PyList_GET_ITEM(r, i));
        } else if (PyTuple_CheckExact(r)) {
            out = PyList_New(0);
            for (Py_ssize_t i = 0; i < PyTuple_GET_SIZE(r); i++)
                PyList_Append(out, PyTuple_GET_ITEM(r, i));
        } else {
            out = Py_NewRef(r);
        }
        Py_DECREF(r);
        return out;
    }
    /* PyMapping_Items, its list and pairs read INLINE, as PyO3 reads them
       (rpds-py's HashTrieMap(a_dict)).  A pair whose inline size is not 2 is
       answered as that size rather than read past. */
    if (IS("mapping_items_inline")) {
        PyObject *items = PyMapping_Items(a);
        if (items == NULL) return NULL;
        PyObject *out = PyList_New(0);
        for (Py_ssize_t i = 0; out != NULL && i < PyList_GET_SIZE(items); i++) {
            PyObject *pair = PyList_GET_ITEM(items, i);
            Py_ssize_t size = PyTuple_GET_SIZE(pair);
            PyObject *e = size == 2
                ? PyTuple_Pack(2, PyTuple_GET_ITEM(pair, 0), PyTuple_GET_ITEM(pair, 1))
                : PyLong_FromSsize_t(size);
            if (e == NULL || PyList_Append(out, e) < 0) Py_CLEAR(out);
            Py_XDECREF(e);
        }
        Py_DECREF(items);
        return out;
    }
    /* Iterate ``a'' with PyIter_Next and read each item as a pair, INLINE,
       as PyO3 extracts an iterable of (key, value) -- rpds-py's
       HashTrieMap(d.items()).  An item whose inline size is not 2 is
       answered as that size rather than read past. */
    if (IS("iter_pairs_inline")) {
        PyObject *it = PyObject_GetIter(a);
        if (it == NULL) return NULL;
        PyObject *out = PyList_New(0), *item;
        while (out != NULL && (item = PyIter_Next(it)) != NULL) {
            Py_ssize_t size = PyTuple_Check(item) ? PyTuple_GET_SIZE(item) : -1;
            PyObject *e = size == 2
                ? PyTuple_Pack(2, PyTuple_GET_ITEM(item, 0), PyTuple_GET_ITEM(item, 1))
                : PyLong_FromSsize_t(size);
            if (e == NULL || PyList_Append(out, e) < 0) Py_CLEAR(out);
            Py_XDECREF(e);
            Py_DECREF(item);
        }
        Py_DECREF(it);
        if (out != NULL && PyErr_Occurred()) Py_CLEAR(out);
        return out;
    }
    /* Build N one-item tuples and answer the last, as numpy builds a few
       dozen on every ufunc call.  The shim used to stop recording new tuples
       once it had made 131072, and the next one could not be filled. */
    if (IS("many_tuples")) {
        Py_ssize_t n = PyLong_AsSsize_t(a);
        if (n == -1 && PyErr_Occurred()) return NULL;
        PyObject *t = NULL;
        for (Py_ssize_t i = 0; i < n; i++) {
            Py_XDECREF(t);
            t = PyTuple_New(1);
            if (t == NULL) return NULL;
            if (PyTuple_SetItem(t, 0, Py_NewRef(Py_None)) < 0) {
                Py_DECREF(t);
                return NULL;
            }
        }
        if (t == NULL) Py_RETURN_NONE;
        return t;
    }
    /* PyLong_AsLong and PyLong_AsSsize_t, which raise OverflowError for an
       int that does not fit, as numpy's copyto relies on. */
    if (IS("as_long")) {
        long v = PyLong_AsLong(a);
        if (v == -1 && PyErr_Occurred()) return NULL;
        return PyLong_FromLong(v);
    }
    if (IS("as_ssize_t")) {
        Py_ssize_t v = PyLong_AsSsize_t(a);
        if (v == -1 && PyErr_Occurred()) return NULL;
        return PyLong_FromSsize_t(v);
    }
    /* (objects the shim has allocated, released and quarantined, C heap
       bytes in use), for tests/scripts/runShimMemoryTest.gs.  Under CPython
       the shim's counters are absent and read 0. */
    if (IS("shim_memory")) {
        size_t allocated = 0, released = 0, quarantined = 0, heap = 0;
        if (_grail_dealloc_stats != NULL) _grail_dealloc_stats(&allocated, &released, &quarantined);
#if defined(__APPLE__)
        malloc_statistics_t st;
        malloc_zone_statistics(NULL, &st);
        heap = st.size_in_use;
#elif defined(__GLIBC__)
        heap = mallinfo2().uordblks;
#endif
        return Py_BuildValue("(nnnn)", (Py_ssize_t)allocated, (Py_ssize_t)released,
                             (Py_ssize_t)quarantined, (Py_ssize_t)heap);
    }
    /* Whether decrementing a static object's count leaves it unchanged, as
       CPython 3.14 does for an immortal object: the singletons, static
       types, and this module's own type, which the shim's PyType_Ready
       readies.  The count is put back after. */
    if (IS("immortal_statics")) {
        PyObject *objs[] = { Py_None, Py_True, Py_False, Py_NotImplemented, Py_Ellipsis,
                             (PyObject *)&PyLong_Type, (PyObject *)&PyTuple_Type,
                             (PyObject *)&Buf_Type };
        PyObject *out = PyList_New(0);
        for (size_t i = 0; i < sizeof(objs) / sizeof(objs[0]); i++) {
            Py_ssize_t before = Py_REFCNT(objs[i]);
            for (int k = 0; k < 3; k++) Py_INCREF(objs[i]);
            Py_ssize_t during = Py_REFCNT(objs[i]);
            for (int k = 0; k < 3; k++) Py_DECREF(objs[i]);
            PyList_Append(out, before == during ? Py_True : Py_False);
        }
        return out;
    }
    /* PySequence_GetItem answers a new reference, from a list or a tuple
       alike: what it adds to the item's count, which CPython makes 1 each.
       numpy's concatenate DECREFs each item it gets. */
    if (IS("sequence_getitem_ref")) {
        PyObject *item = PyList_New(0);
        PyObject *list = PyList_New(0);
        PyList_Append(list, item);
        PyObject *tuple = PyTuple_Pack(1, item);
        Py_ssize_t before = Py_REFCNT(item);
        PyObject *got = PySequence_GetItem(list, 0);
        Py_ssize_t from_list = Py_REFCNT(item) - before;
        Py_XDECREF(got);
        got = PySequence_GetItem(tuple, 0);
        Py_ssize_t from_tuple = Py_REFCNT(item) - before;
        Py_XDECREF(got);
        Py_DECREF(tuple);
        Py_DECREF(list);
        Py_DECREF(item);
        return Py_BuildValue("(nn)", from_list, from_tuple);
    }
    /* Quarantine mode keeps what it releases.  A Buf has neither destructor
       nor free of its own, as numpy's ndarray has none, so it is released
       through object's.  What one release moves the counts by: (released,
       quarantined), (1, 1) when the block is kept. */
    if (IS("quarantine_keeps")) {
        if (_grail_dealloc_set_mode == NULL || _grail_dealloc_stats == NULL) Py_RETURN_NONE;
        size_t a0, r0, q0, a1, r1, q1;
        PyObject *b = Buf_Type.tp_alloc(&Buf_Type, 0);
        if (b == NULL) return NULL;
        int was = _grail_dealloc_set_mode(GRAIL_DEALLOC_QUARANTINE);
        _grail_dealloc_stats(&a0, &r0, &q0);
        Py_DECREF(b);
        _grail_dealloc_stats(&a1, &r1, &q1);
        _grail_dealloc_set_mode(was);
        return Py_BuildValue("(nn)", (Py_ssize_t)(r1 - r0), (Py_ssize_t)(q1 - q0));
    }
    /* What each API that answers a new reference adds to the count of the C
       object it answers, which CPython makes 1 each.  a is (buf, obj,
       mapping, func, it), where obj.b, obj + obj, obj == obj, mapping['b'],
       func() and next(it) are all buf.  Each reference is released before the next.
       Py_BuildValue's dict is a Grail dict, which holds buf through its
       proxy, and the proxy's one reference is all buf has from Grail: so
       that one adds nothing, where CPython's dict adds 1. */
    if (IS("new_refs")) {
        PyObject *buf = PyTuple_GetItem(a, 0), *obj = PyTuple_GetItem(a, 1);
        PyObject *mapping = PyTuple_GetItem(a, 2), *func = PyTuple_GetItem(a, 3);
        PyObject *key = PyUnicode_FromString("b");
        PyObject *var = PyContextVar_New("_grail_demo_new_refs", NULL);
        PyObject *token = PyContextVar_Set(var, buf);
        PyObject *out = PyList_New(0);
        Py_ssize_t before;
        PyObject *r;
#define NEW_REF_DELTA(expr) do { before = Py_REFCNT(buf); r = (expr); \
            PyObject *n = PyLong_FromSsize_t(Py_REFCNT(buf) - before); \
            PyList_Append(out, n); Py_DECREF(n); Py_XDECREF(r); } while (0)
        NEW_REF_DELTA(PyObject_GetAttrString(obj, "b"));
        NEW_REF_DELTA(PyObject_GetItem(mapping, key));
        NEW_REF_DELTA(PyObject_CallObject(func, NULL));
        NEW_REF_DELTA(PyNumber_Add(obj, obj));
        NEW_REF_DELTA(PyObject_RichCompare(obj, obj, Py_EQ));
        NEW_REF_DELTA(PyTuple_Pack(1, buf));
        NEW_REF_DELTA(Py_BuildValue("(O)", buf));
        Py_INCREF(buf);   /* N takes this one */
        before = Py_REFCNT(buf) - 1;
        r = Py_BuildValue("(N)", buf);
        { PyObject *n = PyLong_FromSsize_t(Py_REFCNT(buf) - before);
          PyList_Append(out, n); Py_DECREF(n); Py_XDECREF(r); }
        NEW_REF_DELTA(Py_BuildValue("[O]", buf));
        NEW_REF_DELTA(Py_BuildValue("{s:O}", "b", buf));
        PyObject *v = NULL;
        before = Py_REFCNT(buf);
        PyContextVar_Get(var, NULL, &v);
        { PyObject *n = PyLong_FromSsize_t(Py_REFCNT(buf) - before);
          PyList_Append(out, n); Py_DECREF(n); Py_XDECREF(v); }
        /* PySequence_Fast's list holds what an iterator gave it, once. */
        NEW_REF_DELTA(PySequence_Fast(PyTuple_GetItem(a, 4), "not iterable"));
#undef NEW_REF_DELTA
        Py_XDECREF(token);
        Py_XDECREF(var);
        Py_DECREF(key);
        return out;
    }
    /* PyIter_Next answers a new reference too: what one call adds to the
       count of the C object a Grail iterator yields, which CPython makes 1. */
    if (IS("iter_next_ref")) {
        PyObject *got = PyIter_Next(a);
        if (got == NULL) Py_RETURN_NONE;
        Py_ssize_t before = Py_REFCNT(got);
        PyObject *again = PyIter_Next(a);
        Py_ssize_t added = again == got ? Py_REFCNT(got) - before : -1;
        Py_XDECREF(again);
        Py_DECREF(got);
        return PyLong_FromSsize_t(added);
    }
    /* The exception types numpy raises from C under np.errstate. */
    if (IS("raise_fpe")) {
        PyErr_SetString(PyExc_FloatingPointError, "invalid value encountered");
        return NULL;
    }
    if (IS("import_warning")) {
        return Py_BuildValue("(OO)", PyExc_ImportWarning, PyExc_FloatingPointError);
    }
    if (IS("ulong")) return Py_BuildValue("(NN)", PyLong_FromUnsignedLong((unsigned long)-1),
                                          PyLong_FromUnsignedLong(1UL << 63));
    /* A slice's bounds read off the struct, as cffi's cdata slicing reads
       them (_cdata_getslicearg). */
    if (IS("slice_inline")) {
        if (!PySlice_Check(a)) Py_RETURN_NONE;
        PySliceObject *sl = (PySliceObject *)a;
        return PyTuple_Pack(3, sl->start, sl->stop, sl->step);
    }
    /* A bytearray read with the inline PyByteArray_GET_SIZE / AS_STRING, as
       cffi reads one -- and whether it passes for bytes, which cffi tests
       first. */
    if (IS("bytearray_inline")) {
        if (!PyByteArray_Check(a)) Py_RETURN_NONE;
        return Py_BuildValue("(iN)", PyBytes_Check(a),
                             PyBytes_FromStringAndSize(PyByteArray_AS_STRING(a),
                                                       PyByteArray_GET_SIZE(a)));
    }
    /* The type's nb_int / nb_float / nb_index, called as cffi calls nb_int:
       ``ob->ob_type->tp_as_number->nb_int(ob)''; None for a NULL slot. */
    if (IS("nb_slots")) {
        PyNumberMethods *nb = Py_TYPE(a)->tp_as_number;
        unaryfunc fs[3] = { nb ? nb->nb_int : NULL, nb ? nb->nb_float : NULL,
                            nb ? nb->nb_index : NULL };
        PyObject *out = PyTuple_New(3);
        for (int i = 0; i < 3; i++) {
            PyObject *r = fs[i] ? fs[i](a) : Py_NewRef(Py_None);
            if (r == NULL) { Py_DECREF(out); return NULL; }
            PyTuple_SET_ITEM(out, i, r);
        }
        return out;
    }
    if (IS("number_index")) return PyNumber_Index(a);
    if (IS("number_long")) return PyNumber_Long(a);
    if (IS("number_float")) return PyNumber_Float(a);
    /* PyObject_CallNoArgs: how cffi calls the weakrefs in its type cache. */
    if (IS("call_no_args")) return PyObject_CallNoArgs(a);
    /* The exception a callable raised, taken as one object the way PyO3
       takes every error (PyErr_GetRaisedException) and handed back, as
       pydantic_core hands a validator's exception back in its error's ctx. */
    if (IS("raised_by")) {
        PyObject *r = PyObject_CallNoArgs(a);
        if (r != NULL) return r;
        return PyErr_GetRaisedException();
    }
#undef IS
    PyErr_Format(PyExc_ValueError, "capi: unknown name %s", n);
    return NULL;
}

/* ------------------------------------------------------------------ */
/* Dispatcher: numpy's _ArrayFunctionDispatcher in miniature -- its    */
/* tp_name and struct layout, which is what Grail recognises it by     */
/* (shimArrayDispatcherParts), and a tp_call that does what numpy's    */
/* does: call the dispatcher for the relevant arguments, hand the call */
/* to an argument's __array_function__ when one overrides it, and      */
/* otherwise call the implementation.  NdLike stands for ndarray (its  */
/* tp_name, and an __array_function__ that is the default); OverLike   */
/* has one of its own.  Dispatcher(None, impl) is numpy's like=        */
/* dispatcher, which has no relevant_arg_func.                         */
/* ------------------------------------------------------------------ */

typedef struct {
    PyObject_HEAD
    void *vectorcall;              /* numpy's vectorcallfunc; unused here */
    PyObject *dict;
    PyObject *relevant_arg_func;
    PyObject *default_impl;
    PyObject *dispatcher_name;
    PyObject *public_name;
} DispatcherObject;

typedef struct { PyObject_HEAD } NdLikeObject;

static PyObject *ndlike_array_function(PyObject *self, PyObject *args) {
    (void)self; (void)args;
    Py_RETURN_NOTIMPLEMENTED;
}
static PyMethodDef ndlike_methods[] = {
    {"__array_function__", ndlike_array_function, METH_VARARGS, NULL},
    {NULL, NULL, 0, NULL}
};
static PyTypeObject NdLike_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "numpy.ndarray",
    .tp_basicsize = sizeof(NdLikeObject),
    .tp_flags = Py_TPFLAGS_DEFAULT,
    .tp_methods = ndlike_methods,
    .tp_new = PyType_GenericNew,
};

static PyObject *overlike_array_function(PyObject *self, PyObject *args) {
    (void)self;
    PyObject *func, *types, *fargs, *fkwargs;
    if (!PyArg_ParseTuple(args, "OOOO", &func, &types, &fargs, &fkwargs)) return NULL;
    return Py_BuildValue("(sO)", "overridden", fargs);
}
static PyMethodDef overlike_methods[] = {
    {"__array_function__", overlike_array_function, METH_VARARGS, NULL},
    {NULL, NULL, 0, NULL}
};
static PyTypeObject OverLike_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.OverLike",
    .tp_basicsize = sizeof(NdLikeObject),
    .tp_flags = Py_TPFLAGS_DEFAULT,
    .tp_methods = overlike_methods,
    .tp_new = PyType_GenericNew,
};

static PyObject *dispatcher_new(PyTypeObject *type, PyObject *args, PyObject *kwds) {
    (void)kwds;
    PyObject *rel, *impl;
    if (!PyArg_ParseTuple(args, "OO", &rel, &impl)) return NULL;
    DispatcherObject *d = (DispatcherObject *)type->tp_alloc(type, 0);
    if (d == NULL) return NULL;
    if (rel != Py_None) { Py_INCREF(rel); d->relevant_arg_func = rel; }
    Py_INCREF(impl);
    d->default_impl = impl;
    return (PyObject *)d;
}

static PyObject *dispatcher_call(PyObject *self, PyObject *args, PyObject *kwargs) {
    DispatcherObject *d = (DispatcherObject *)self;
    if (d->relevant_arg_func == NULL)
        return PyObject_Call(d->default_impl, args, kwargs);
    PyObject *relevant = PyObject_Call(d->relevant_arg_func, args, kwargs);
    if (relevant == NULL) return NULL;
    PyObject *seq = PySequence_Fast(relevant, "dispatcher did not return an iterable");
    Py_DECREF(relevant);
    if (seq == NULL) return NULL;
    for (Py_ssize_t i = 0; i < PySequence_Fast_GET_SIZE(seq); i++) {
        PyObject *a = PySequence_Fast_GET_ITEM(seq, i);
        if (PyObject_TypeCheck(a, &NdLike_Type)) continue;
        PyObject *af = NULL, *name = PyUnicode_FromString("__array_function__");
        int found = name == NULL ? -1 : PyObject_GetOptionalAttr(a, name, &af);
        Py_XDECREF(name);
        if (found < 0) {
            Py_DECREF(seq);
            return NULL;
        }
        if (af == NULL) continue;
        PyObject *kw = kwargs != NULL ? kwargs : PyDict_New();
        PyObject *r = PyObject_CallFunction(af, "O(O)OO", self, (PyObject *)Py_TYPE(a), args, kw);
        if (kw != kwargs) Py_DECREF(kw);
        Py_DECREF(af);
        Py_DECREF(seq);
        return r;
    }
    Py_DECREF(seq);
    return PyObject_Call(d->default_impl, args, kwargs);
}

static PyObject *dispatcher_get_implementation(PyObject *self, void *closure) {
    (void)closure;
    PyObject *impl = ((DispatcherObject *)self)->default_impl;
    Py_INCREF(impl);
    return impl;
}
static PyGetSetDef dispatcher_getset[] = {
    {"__dict__", PyObject_GenericGetDict, PyObject_GenericSetDict, NULL, NULL},
    {"_implementation", dispatcher_get_implementation, NULL, NULL, NULL},
    {NULL, NULL, NULL, NULL, NULL}
};
static PyTypeObject Dispatcher_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "numpy._ArrayFunctionDispatcher",
    .tp_basicsize = sizeof(DispatcherObject),
    .tp_dictoffset = offsetof(DispatcherObject, dict),
    .tp_flags = Py_TPFLAGS_DEFAULT,
    .tp_getset = dispatcher_getset,
    .tp_new = dispatcher_new,
    .tp_call = dispatcher_call,
};
#endif

#ifndef GRAIL_SHIM
/* ------------------------------------------------------------------ */
/* Cell: a subclassable type with its own tp_new and struct, as        */
/* ndarray is -- what ``class Sub(Cell)'' instances exercise          */
/* (docs/Shim_Foreign_Subclassing.md).  tp_new allocates through       */
/* type->tp_alloc, so a Python subclass's instance is a C body of the  */
/* subtype; ``describe'' reads a Python attribute of self from C, as   */
/* numpy reads __array_priority__ and __array_finalize__; ``is_cell''  */
/* is PyObject_TypeCheck, which walks the subtype's tp_mro / tp_base.  */
/* ------------------------------------------------------------------ */

typedef struct {
    PyObject_HEAD
    PyObject *value;
} CellObject;

static PyTypeObject Cell_Type;
#define CELL_VALUE(o) (((CellObject *)(o))->value)

static PyObject *cell_new(PyTypeObject *type, PyObject *args, PyObject *kwds) {
    PyObject *value = Py_None;
    static char *kwlist[] = {"value", NULL};
    if (!PyArg_ParseTupleAndKeywords(args, kwds, "|O:Cell", kwlist, &value))
        return NULL;
    CellObject *self = (CellObject *)type->tp_alloc(type, 0);
    if (self == NULL) return NULL;
    self->value = Py_NewRef(value);
    return (PyObject *)self;
}
static void cell_dealloc(PyObject *self) {
    Py_CLEAR(CELL_VALUE(self));
    Py_TYPE(self)->tp_free(self);
}
static PyObject *cell_get(PyObject *self, PyObject *noargs) {
    (void)noargs;
    return Py_NewRef(CELL_VALUE(self));
}
static PyObject *cell_describe(PyObject *self, PyObject *noargs) {
    (void)noargs;
    PyObject *label = PyObject_GetAttrString(self, "label");
    if (label == NULL) return NULL;
    PyObject *out = PyUnicode_FromFormat("%s:%S", Py_TYPE(self)->tp_name, label);
    Py_DECREF(label);
    return out;
}
/* Cell.__reversed__() -> ('reversed', value): a method-table __reversed__,
   as a PyO3 class has, that a Python subclass inherits (#2300). */
static PyObject *cell_reversed(PyObject *self, PyObject *noargs) {
    (void)noargs;
    return Py_BuildValue("(sO)", "reversed", CELL_VALUE(self));
}
static PyObject *cell_add(PyObject *a, PyObject *b) {
    if (PyObject_TypeCheck(a, &Cell_Type)) return PyNumber_Add(CELL_VALUE(a), b);
    return PyNumber_Add(a, CELL_VALUE(b));
}
static PyNumberMethods cell_as_number = { .nb_add = cell_add };
static PyMemberDef cell_members[] = {
    {"value", Py_T_OBJECT_EX, offsetof(CellObject, value), Py_READONLY, NULL},
    {NULL, 0, 0, 0, NULL}
};
static PyMethodDef cell_methods[] = {
    {"get", cell_get, METH_NOARGS, "the value"},
    {"describe", cell_describe, METH_NOARGS, "tp_name:self.label, read from C"},
    {"__reversed__", cell_reversed, METH_NOARGS, "Return a reverse iterator."},
    {NULL, NULL, 0, NULL}
};
static PyTypeObject Cell_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Cell",
    .tp_basicsize = sizeof(CellObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_new = cell_new,
    .tp_dealloc = cell_dealloc,
    .tp_members = cell_members,
    .tp_methods = cell_methods,
    .tp_as_number = &cell_as_number,
};

/* sig_demo: a function whose doc carries a text signature, as Argument
   Clinic writes one -- ``__doc__'' is the text after the ``--'' line and
   ``__text_signature__'' the signature, which inspect.signature reads. */
static PyObject *
grail_sig_demo(PyObject *mod, PyObject *const *args, Py_ssize_t nargs) {
    (void)mod;
    return PyLong_FromSsize_t(nargs);
}

static PyObject *
grail_is_cell(PyObject *mod, PyObject *const *args, Py_ssize_t nargs) {
    (void)mod;
    if (nargs != 1) {
        PyErr_SetString(PyExc_TypeError, "is_cell takes one argument");
        return NULL;
    }
    return PyBool_FromLong(PyObject_TypeCheck(args[0], &Cell_Type));
}

/* ------------------------------------------------------------------ */
/* cython(name, *args): what Cython-generated code does INLINE rather  */
/* than through the C API -- the reads CYTHON_USE_PYLONG_INTERNALS,    */
/* CYTHON_USE_UNICODE_INTERNALS and CYTHON_FAST_THREAD_STATE compile   */
/* to, and the type slots it calls directly.  numpy.random's modules   */
/* do every one of these.                                              */
/* ------------------------------------------------------------------ */

/* CodedError: an exception type of this module's own, with a field in C, as
   pydantic_core's ValidationError is. */
typedef struct { PyBaseExceptionObject base; Py_ssize_t code; } CodedErrorObject;
static PyObject *
coded_new(PyTypeObject *type, PyObject *args, PyObject *kwds)
{
    if (PyTuple_GET_SIZE(args) == 1 && PyUnicode_Check(PyTuple_GET_ITEM(args, 0))
            && PyUnicode_CompareWithASCIIString(PyTuple_GET_ITEM(args, 0), "refused") == 0) {
        PyErr_SetString(PyExc_LookupError, "no such CodedError");
        return NULL;
    }
    PyObject *self = ((PyTypeObject *)PyExc_ValueError)->tp_new(type, args, kwds);
    if (self != NULL) ((CodedErrorObject *)self)->code = 42;
    return self;
}
static PyObject *
coded_code(PyObject *self, void *closure)
{
    (void)closure;
    return PyLong_FromSsize_t(((CodedErrorObject *)self)->code);
}
static PyObject *
coded_repr(PyObject *self)
{
    return PyUnicode_FromFormat("<coded %zd %R>", ((CodedErrorObject *)self)->code,
                                ((CodedErrorObject *)self)->base.args);
}
static int
coded_init(PyObject *self, PyObject *args, PyObject *kwds)
{
    if (((PyTypeObject *)PyExc_ValueError)->tp_init(self, args, kwds) < 0) return -1;
    ((CodedErrorObject *)self)->code += PyTuple_GET_SIZE(args);
    return 0;
}
static PyGetSetDef coded_getset[] = { {"code", coded_code, NULL, NULL, NULL}, {0} };
static PyTypeObject CodedError_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.CodedError",
    .tp_basicsize = sizeof(CodedErrorObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_new = coded_new,
    .tp_init = coded_init,
    .tp_getset = coded_getset,
    .tp_repr = coded_repr,
};

/* One that prints itself and has everything else from its base. */
static PyObject *
plain_str(PyObject *self)
{
    return PyUnicode_FromFormat("plain %R", ((PyBaseExceptionObject *)self)->args);
}
static PyTypeObject PlainError_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.PlainError",
    .tp_basicsize = sizeof(PyBaseExceptionObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_str = plain_str,
};

/* error_as(how, type, value): raise type from C each way C can.  None is
   CodedError, and True PlainError. */
static PyObject *
grail_raise_as(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 3) {
        PyErr_SetString(PyExc_TypeError, "error_as() takes 3 arguments");
        return NULL;
    }
    PyObject *t = args[1] == Py_None ? (PyObject *)&CodedError_Type
                : args[1] == Py_True ? (PyObject *)&PlainError_Type : args[1];
    const char *how = PyUnicode_AsUTF8(args[0]);
    if (how == NULL) return NULL;
    if (strcmp(how, "object") == 0) PyErr_SetObject(t, args[2]);
    else if (strcmp(how, "none") == 0) PyErr_SetNone(t);
    else if (strcmp(how, "string") == 0) PyErr_SetString(t, PyUnicode_AsUTF8(args[2]));
    else if (strcmp(how, "format") == 0) PyErr_Format(t, "%U and %d", args[2], 7);
    else if (strcmp(how, "restore") == 0) {
        PyObject *a, *b, *c;
        PyErr_SetObject(t, args[2]);
        PyErr_Fetch(&a, &b, &c);
        PyErr_Restore(a, b, c);
    }
    else if (strcmp(how, "cause") == 0) {
        PyObject *a, *b, *c, *cause = PyObject_CallFunction(PyExc_KeyError, "s", "why");
        PyErr_SetObject(t, args[2]);
        PyErr_Fetch(&a, &b, &c);
        PyErr_NormalizeException(&a, &b, &c);
        PyException_SetCause(b, cause);
        PyErr_Restore(a, b, c);
    }
    return NULL;
}

/* Leave a function on an error with an object of its own still to release. */
static PyObject *
cy_fail(PyObject *held)
{
    Py_DECREF(held);
    return NULL;
}

/* A list passed as ``grow='' gets one more item, through the API. */
static int
cy_grow(PyObject *name, PyObject *value)
{
    if (PyUnicode_CompareWithASCIIString(name, "grow") != 0 || !PyList_Check(value)) return 0;
    return PyList_Append(value, Py_None);
}

/* KwInit(*args, **kwargs).seen -> (args, names, values, lengths): an __init__
   called as Cython 3.3 calls one (__Pyx_CallTpinitAsVectorcall).  The keyword
   count is the dict's ma_used, read inline; it sizes an array and a tuple
   that PyDict_Next then fills.  lengths are those of the list and tuple
   values, read inline too, and -1 for any other. */
typedef struct { PyObject_HEAD PyObject *seen; } KwInitObject;
static int
kwinit_vectorcall(PyObject *self, PyObject *const *args, Py_ssize_t nargs, PyObject *kwnames)
{
    Py_ssize_t nkw = kwnames == NULL ? 0 : PyTuple_GET_SIZE(kwnames);
    PyObject *pos = PyTuple_New(nargs), *names = PyList_New(nkw), *values = PyList_New(nkw);
    PyObject *lengths = PyList_New(nkw);
    if (pos == NULL || names == NULL || values == NULL || lengths == NULL) return -1;
    for (Py_ssize_t i = 0; i < nargs; i++) PyTuple_SET_ITEM(pos, i, Py_NewRef(args[i]));
    for (Py_ssize_t i = 0; i < nkw; i++) {
        PyList_SET_ITEM(names, i, Py_NewRef(PyTuple_GET_ITEM(kwnames, i)));
        PyObject *v = args[nargs + i];
        PyList_SET_ITEM(values, i, Py_NewRef(v));
        PyList_SET_ITEM(lengths, i, PyLong_FromSsize_t(PyList_CheckExact(v) || PyTuple_CheckExact(v) ? Py_SIZE(v) : -1));
        if (cy_grow(PyTuple_GET_ITEM(kwnames, i), v) < 0) return -1;
    }
    Py_XSETREF(((KwInitObject *)self)->seen, Py_BuildValue("(NNNN)", pos, names, values, lengths));
    return ((KwInitObject *)self)->seen == NULL ? -1 : 0;
}
static int
kwinit_init(PyObject *self, PyObject *a, PyObject *k)
{
    Py_ssize_t nkw = k ? PyDict_GET_SIZE(k) : 0, nargs = PyTuple_GET_SIZE(a);
    if (nkw == 0) return kwinit_vectorcall(self, &PyTuple_GET_ITEM(a, 0), nargs, NULL);
    PyObject *args[8];
    if (nkw < 0 || nargs + nkw > 8) {       /* not Cython's: it would crash */
        PyErr_Format(PyExc_SystemError, "ma_used is %zd for %zd keywords", nkw, PyDict_Size(k));
        return -1;
    }
    for (Py_ssize_t i = 0; i < nargs; i++) args[i] = PyTuple_GET_ITEM(a, i);
    PyObject *kwnames = PyTuple_New(nkw), *key, *value;
    if (kwnames == NULL) return -1;
    Py_ssize_t pos = 0, n = nargs;
    while (PyDict_Next(k, &pos, &key, &value)) {
        PyTuple_SET_ITEM(kwnames, n - nargs, Py_NewRef(key));
        args[n++] = Py_NewRef(value);
    }
    int r = kwinit_vectorcall(self, args, nargs, kwnames);
    Py_DECREF(kwnames);
    while (n > nargs) Py_DECREF(args[--n]);
    return r;
}
static void
kwinit_dealloc(PyObject *self)
{
    Py_CLEAR(((KwInitObject *)self)->seen);
    Py_TYPE(self)->tp_free(self);
}
static PyMemberDef kwinit_members[] = {
    {"seen", Py_T_OBJECT_EX, offsetof(KwInitObject, seen), Py_READONLY, NULL},
    {NULL, 0, 0, 0, NULL}
};
static PyTypeObject KwInit_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.KwInit",
    .tp_basicsize = sizeof(KwInitObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_new = PyType_GenericNew,
    .tp_init = kwinit_init,
    .tp_dealloc = kwinit_dealloc,
    .tp_members = kwinit_members,
};

/* The size of a dict as ``if d:'' reads it (__Pyx_PyDict_GET_SIZE), after
   each call that can change it: C's own, a method, and an operator. */
static PyObject *
cy_dict_changes(PyObject *other)
{
    Py_ssize_t n[16];
    int i = 0;
    PyObject *d = PyDict_New(), *one = PyLong_FromLong(1), *k = PyUnicode_FromString("k"), *v = NULL;
    if (d == NULL || one == NULL || k == NULL) return NULL;
#define SIZED(call) do { if ((call) < 0) return NULL; n[i++] = PyDict_GET_SIZE(d); } while (0)
#define SIZED_O(call) do { v = (call); if (v == NULL) return NULL; Py_DECREF(v); n[i++] = PyDict_GET_SIZE(d); } while (0)
    SIZED(0);                                                   /* 0 */
    SIZED(PyDict_SetItem(d, k, one));                           /* 1 */
    SIZED(PyDict_SetItem(d, k, k));                             /* 1 */
    SIZED(PyDict_SetItemString(d, "s", one));                   /* 2 */
    SIZED(PyDict_SetDefaultRef(d, one, one, NULL));             /* 3 */
    SIZED(PyDict_Update(d, other));                             /* 3 + len(other) */
    SIZED(PyDict_DelItem(d, k));                                /* one fewer */
    SIZED(PyDict_Pop(d, one, &v)); Py_DECREF(v);                /* one fewer */
    SIZED(PyObject_SetItem(d, one, k));                         /* one more */
    SIZED(PyObject_DelItem(d, one));                            /* one fewer */
    SIZED_O(PyObject_CallMethod(d, "setdefault", "Oi", one, 5));   /* one more */
    SIZED_O(PyNumber_InPlaceOr(d, other));                      /* the same */
    PyDict_Clear(d); SIZED(0);                                  /* 0 */
    SIZED_O(PyObject_CallMethod(d, "update", "O", other));      /* len(other) */
#undef SIZED
#undef SIZED_O
    Py_DECREF(d); Py_DECREF(one); Py_DECREF(k);
    PyObject *out = PyList_New(i);
    for (int j = 0; out != NULL && j < i; j++) PyList_SET_ITEM(out, j, PyLong_FromSsize_t(n[j]));
    return out;
}

static PyObject *
cy_int(PyObject *x)
{
    /* __Pyx_PyLong_Tag / _Sign / _DigitCount / _Digits */
    uintptr_t tag = ((PyLongObject *)x)->long_value.lv_tag;
    Py_ssize_t ndigits = (Py_ssize_t)(tag >> 3);
    const digit *d = ((PyLongObject *)x)->long_value.ob_digit;
    PyObject *digits = PyList_New(ndigits);
    unsigned long long mag = 0;
    for (Py_ssize_t i = ndigits - 1; i >= 0; i--) {
        PyList_SET_ITEM(digits, i, PyLong_FromLong((long)d[i]));
        if (ndigits <= 2) mag = (mag << PyLong_SHIFT) | d[i];
    }
    return Py_BuildValue("(inNK)", (int)(tag & 3), ndigits, digits, mag);
}

static PyObject *
cy_str(PyObject *s)
{
    /* __Pyx_PyUnicode_GET_LENGTH / _KIND / _DATA / _READ */
    Py_ssize_t n = PyUnicode_GET_LENGTH(s);
    int kind = PyUnicode_KIND(s);
    const void *data = PyUnicode_DATA(s);
    PyObject *cps = PyList_New(n);
    for (Py_ssize_t i = 0; i < n; i++)
        PyList_SET_ITEM(cps, i, PyLong_FromLong((long)PyUnicode_READ(kind, data, i)));
    return Py_BuildValue("(niON)", n, kind, PyUnicode_IS_ASCII(s) ? Py_True : Py_False, cps);
}

/* __Pyx_PyUnicode_Equals under CYTHON_USE_UNICODE_INTERNALS: a hash field
   that is set on both sides and differs means unequal, without a look at
   the characters.  Cython matches keyword names this way. */
static int
cy_unicode_equals(PyObject *a, PyObject *b)
{
    if (a == b) return 1;
    Py_ssize_t n = PyUnicode_GET_LENGTH(a);
    if (n != PyUnicode_GET_LENGTH(b)) return 0;
    Py_hash_t ha = ((PyASCIIObject *)a)->hash, hb = ((PyASCIIObject *)b)->hash;
    if (ha != hb && ha != -1 && hb != -1) return 0;
    int kind = PyUnicode_KIND(a);
    if (kind != PyUnicode_KIND(b)) return 0;
    return memcmp(PyUnicode_DATA(a), PyUnicode_DATA(b), (size_t)(n * kind)) == 0;
}

static PyObject *
cy_bytes(PyObject *b)
{
    /* PyBytes_GET_SIZE / PyBytes_AS_STRING, as Cython reads a capsule name
       or a bytes argument */
    Py_ssize_t n = PyBytes_GET_SIZE(b);
    const unsigned char *p = (const unsigned char *)PyBytes_AS_STRING(b);
    long sum = 0;
    for (Py_ssize_t i = 0; i < n; i++) sum += p[i];
    return Py_BuildValue("(nlB)", n, sum, p[n]);
}

static PyObject *
cy_type_names(PyObject *tuple)
{
    if (tuple == NULL) Py_RETURN_NONE;
    Py_ssize_t n = PyTuple_GET_SIZE(tuple);
    PyObject *out = PyList_New(n);
    for (Py_ssize_t i = 0; i < n; i++)
        PyList_SET_ITEM(out, i, PyUnicode_FromString(((PyTypeObject *)PyTuple_GET_ITEM(tuple, i))->tp_name));
    return out;
}

/* type_names(type) -> (tp_name, name, qualname, module): what C code prints of
   a type, and what the three getters answer. */
static PyObject *
grail_type_names(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs != 1 || !PyType_Check(args[0])) {
        PyErr_SetString(PyExc_TypeError, "type_names() takes a type");
        return NULL;
    }
    PyTypeObject *t = (PyTypeObject *)args[0];
    return Py_BuildValue("(sNNN)", t->tp_name, PyType_GetName(t),
                         PyType_GetQualName(t), PyType_GetModuleName(t));
}

static PyObject *
grail_cython(PyObject *module, PyObject *const *args, Py_ssize_t nargs)
{
    (void)module;
    if (nargs < 1 || !PyUnicode_Check(args[0])) {
        PyErr_SetString(PyExc_TypeError, "cython() takes a name");
        return NULL;
    }
    const char *n = PyUnicode_AsUTF8(args[0]);
    PyObject *a = nargs > 1 ? args[1] : NULL, *b = nargs > 2 ? args[2] : NULL;
    PyObject *c = nargs > 3 ? args[3] : NULL;
#define IS(x) (strcmp(n, x) == 0)
    if (IS("int")) return cy_int(a);
    if (IS("str")) return cy_str(a);
    if (IS("bytes")) return cy_bytes(a);
    if (IS("str_eq")) {
        /* Both hashed first, as a dict lookup or an interning would have. */
        if (PyObject_Hash(a) == -1 || PyObject_Hash(b) == -1) return NULL;
        return PyBool_FromLong(cy_unicode_equals(a, b));
    }
    if (IS("bytes_fill")) {
        /* PyBytes_FromStringAndSize(NULL, n), then written in place */
        Py_ssize_t len = PyLong_AsSsize_t(a);
        PyObject *r = PyBytes_FromStringAndSize(NULL, len);
        if (r == NULL) return NULL;
        char *p = PyBytes_AS_STRING(r);
        for (Py_ssize_t i = 0; i < len; i++) p[i] = (char)('a' + i % 26);
        return r;
    }
    /* The pending exception, read and written in the thread state
       (__Pyx_ErrFetchInState / __Pyx_ErrRestoreInState). */
    if (IS("err_fetch")) {
        PyObject *r = PyObject_CallNoArgs(a);
        if (r != NULL) return r;
        PyThreadState *ts = PyThreadState_GetUnchecked();
        PyObject *exc = ts->current_exception;
        ts->current_exception = NULL;
        if (exc == NULL) Py_RETURN_NONE;
        PyObject *out = Py_BuildValue("(sNO)", Py_TYPE(exc)->tp_name, PyObject_Str(exc),
                                      PyErr_Occurred() == NULL ? Py_True : Py_False);
        Py_DECREF(exc);
        return out;
    }
    if (IS("err_restore")) {
        PyThreadState *ts = PyThreadState_GetUnchecked();
        PyObject *old = ts->current_exception;
        ts->current_exception = Py_NewRef(a);
        Py_XDECREF(old);
        return NULL;
    }
    /* raise type(*args) (__Pyx_Raise): the exception's only reference is the
       pending error's once this one goes, and an object freed on the way out
       saves and restores the error.  raise_coded takes the type from C: from
       Python it would come as the class Grail shows for it. */
    if (IS("raise_new") || IS("raise_coded")) {
        if (IS("raise_coded")) a = (PyObject *)&CodedError_Type;
        PyObject *held = PyObject_CallNoArgs((PyObject *)&Buf_Type);
        PyObject *exc = PyObject_Call(a, b, NULL);
        if (held == NULL || exc == NULL) return NULL;
        PyErr_SetObject(a, exc);
        Py_DECREF(exc);
        return cy_fail(held);
    }
    /* The references to a pending exception, ours included, after each call
       that gives the error one or takes it. */
    if (IS("exception_refs")) {
        PyObject *t, *v, *tb, *exc = PyObject_CallFunction(PyExc_ValueError, "s", "x");
        if (exc == NULL) return NULL;
        Py_ssize_t n[6];
        PyErr_SetObject(PyExc_ValueError, exc);  n[0] = Py_REFCNT(exc);
        PyErr_Fetch(&t, &v, &tb);                n[1] = Py_REFCNT(exc);
        PyErr_Restore(t, v, tb);                 n[2] = Py_REFCNT(exc);
        v = PyErr_GetRaisedException();          n[3] = Py_REFCNT(exc);
        PyErr_SetRaisedException(v);             n[4] = Py_REFCNT(exc);
        PyErr_Clear();                           n[5] = Py_REFCNT(exc);
        PyObject *r = Py_BuildValue("(Onnnnnn)", v == exc ? Py_True : Py_False,
                                    n[0], n[1], n[2], n[3], n[4], n[5]);
        Py_DECREF(exc);
        return r;
    }
    /* A callable's exception, still pending while a dict is read with the
       lookup that hides its own errors, and while an object is freed. */
    if (IS("call_then_release")) {
        PyObject *held = PyObject_CallNoArgs((PyObject *)&Buf_Type);
        PyObject *d = PyDict_New();
        if (held == NULL || d == NULL) return NULL;
        PyObject *r = PyObject_CallNoArgs(a);
        if (r != NULL) { Py_DECREF(d); Py_DECREF(held); return r; }
        (void)PyDict_GetItemString(d, "absent");
        Py_DECREF(d);
        return cy_fail(held);
    }
    /* Leaving a ``with'' block on an exception (WithStatNode): a traceback
       entry, then __exit__'s three arguments packed with no test for NULL. */
    if (IS("with_exit")) {
        PyErr_SetString(PyExc_ValueError, "in the block");
        PyObject *globals = PyDict_New();
        PyCodeObject *code = PyCode_NewEmpty("demo.pyx", "f", 1);
        PyFrameObject *frame = PyFrame_New(PyThreadState_GetUnchecked(), code, globals, NULL);
        PyTraceBack_Here(frame);
        PyObject *exc = PyErr_GetRaisedException();
        PyObject *tb = PyException_GetTraceback(exc);
        PyObject *r = tb == NULL ? PyUnicode_FromString("no traceback")
            : PyObject_CallFunctionObjArgs(a, (PyObject *)Py_TYPE(exc), exc, tb, NULL);
        Py_XDECREF(tb); Py_DECREF(exc); Py_DECREF(frame); Py_DECREF(code); Py_DECREF(globals);
        return r;
    }
    /* len() and the truth of a dict, read inline: one Python made, one after
       each change C makes, and one that a callable C calls is handed. */
    if (IS("dict_size")) return PyLong_FromSsize_t(PyDict_GET_SIZE(a));
    if (IS("dict_changes")) return cy_dict_changes(a);
    if (IS("dict_call")) {
        PyObject *r = PyObject_CallFunctionObjArgs(a, b, NULL);
        PyErr_Clear();
        Py_XDECREF(r);
        return PyLong_FromSsize_t(PyDict_GET_SIZE(b));
    }
    /* An int or float in an f-string (__Pyx_PyObject_FormatSimple). */
    if (IS("number_repr")) return Py_TYPE(a)->tp_repr(a);
    if (IS("err_seen")) {
        PyThreadState *ts = PyThreadState_GetUnchecked();
        PyErr_SetString(PyExc_ValueError, "set by the API");
        int set = ts->current_exception != NULL;
        PyObject *same = set ? PyObject_Str(ts->current_exception) : Py_NewRef(Py_None);
        PyErr_Clear();
        int cleared = ts->current_exception == NULL;
        return Py_BuildValue("(ONO)", set ? Py_True : Py_False, same, cleared ? Py_True : Py_False);
    }
    /* A type's own slots, read as a Cython module reads the types it
       imports: tp_basicsize for its size check, tp_bases and tp_mro for
       __Pyx_PyType_Ready and isinstance, tp_dict for its vtable. */
    if (IS("type")) {
        PyTypeObject *t = (PyTypeObject *)a;
        return Py_BuildValue("(sNNOnO)", t->tp_name, cy_type_names(t->tp_bases),
                             cy_type_names(t->tp_mro),
                             t->tp_dict != NULL && PyDict_Check(t->tp_dict) ? Py_True : Py_False,
                             t->tp_basicsize,
                             PyType_Check(a) ? Py_True : Py_False);
    }
    if (IS("basicsize")) {
        PyTypeObject *t = (PyTypeObject *)a;
        return Py_BuildValue("(nn)", t->tp_basicsize, t->tp_itemsize);
    }
    /* Number slots called directly (__Pyx_PyNumber_* fast paths). */
    if (IS("nb")) {
        PyNumberMethods *m = Py_TYPE(b)->tp_as_number;
        const char *op = PyUnicode_AsUTF8(a);
        binaryfunc f = NULL;
        if (m == NULL) Py_RETURN_NONE;
        if (strcmp(op, "and") == 0) f = m->nb_and;
        else if (strcmp(op, "or") == 0) f = m->nb_or;
        else if (strcmp(op, "xor") == 0) f = m->nb_xor;
        else if (strcmp(op, "add") == 0) f = m->nb_add;
        else if (strcmp(op, "mul") == 0) f = m->nb_multiply;
        else if (strcmp(op, "lshift") == 0) f = m->nb_lshift;
        else if (strcmp(op, "floordiv") == 0) f = m->nb_floor_divide;
        if (f == NULL) Py_RETURN_NONE;
        return f(b, c);
    }
    /* next(it) as __Pyx_PyIter_Next: tp_iternext, where NULL with no error
       set means exhausted. */
    if (IS("next")) {
        iternextfunc f = Py_TYPE(a)->tp_iternext;
        if (f == NULL) return PyUnicode_FromString("no tp_iternext");
        PyObject *r = f(a);
        if (r != NULL) return r;
        if (PyErr_Occurred()) {
            if (!PyErr_ExceptionMatches(PyExc_StopIteration)) return NULL;
            PyErr_Clear();
        }
        return PyUnicode_FromString("exhausted");
    }
    if (IS("iter")) {
        getiterfunc f = Py_TYPE(a)->tp_iter;
        if (f == NULL) return PyUnicode_FromString("no tp_iter");
        PyObject *it = f(a);
        if (it == NULL) return NULL;
        PyObject *r = Py_BuildValue("(OO)", it == a ? Py_True : Py_False,
                                    Py_TYPE(it)->tp_iternext != NULL ? Py_True : Py_False);
        Py_DECREF(it);
        return r;
    }
    if (IS("std_exceptions")) {
        return PyTuple_Pack(2, PyExc_GeneratorExit, PyExc_UnboundLocalError);
    }
#undef IS
    PyErr_Format(PyExc_ValueError, "cython: unknown name %s", n);
    return NULL;
}

/* match_kw(**kw): keyword names matched against interned ones the way a
   Cython 3.3 def function matches them (__Pyx_MatchKeywordArg_str): the
   key's hash, from its field or PyObject_Hash, against each interned
   name's hash FIELD, then the text.  Answers (name, position in ("alpha",
   "beta")) for each -- -1 for no match. */
static PyObject *
grail_match_kw(PyObject *module, PyObject *const *args, Py_ssize_t nargs, PyObject *kwnames)
{
    (void)module; (void)args; (void)nargs;
    static PyObject *names[2];
    if (names[0] == NULL) {
        names[0] = PyUnicode_InternFromString("alpha");
        names[1] = PyUnicode_InternFromString("beta");
    }
    Py_ssize_t nk = kwnames == NULL ? 0 : PyTuple_GET_SIZE(kwnames);
    PyObject *out = PyList_New(nk);
    for (Py_ssize_t i = 0; i < nk; i++) {
        PyObject *k = PyTuple_GET_ITEM(kwnames, i);
        Py_hash_t key_hash = ((PyASCIIObject *)k)->hash;
        if (key_hash == -1 && (key_hash = PyObject_Hash(k)) == -1) { Py_DECREF(out); return NULL; }
        int pos = -1;
        for (int j = 0; j < 2 && pos < 0; j++)
            if (((PyASCIIObject *)names[j])->hash == key_hash && cy_unicode_equals(k, names[j]))
                pos = j;
        PyList_SET_ITEM(out, i, Py_BuildValue("(Oi)", k, pos));
    }
    return out;
}

/* Init: a type whose tp_init records its arguments, reached as
   ``Init.__init__(self, ...)'' -- the slot wrapper -- the way a Cython
   subclass's __init__ calls its base's (numpy.random's MT19937 calls
   BitGenerator.__init__). */
typedef struct {
    PyObject_HEAD
    PyObject *args;
    PyObject *kw;
} InitObject;

static int init_init(PyObject *self, PyObject *args, PyObject *kwds) {
    InitObject *o = (InitObject *)self;
    Py_XSETREF(o->args, Py_NewRef(args));
    Py_XSETREF(o->kw, Py_NewRef(kwds != NULL ? kwds : Py_None));
    return 0;
}
static void init_dealloc(PyObject *self) {
    Py_CLEAR(((InitObject *)self)->args);
    Py_CLEAR(((InitObject *)self)->kw);
    Py_TYPE(self)->tp_free(self);
}
static PyMemberDef init_members[] = {
    {"args", _Py_T_OBJECT, offsetof(InitObject, args), Py_READONLY, NULL},
    {"kw", _Py_T_OBJECT, offsetof(InitObject, kw), Py_READONLY, NULL},
    {NULL, 0, 0, 0, NULL}
};
static PyTypeObject Init_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.Init",
    .tp_basicsize = sizeof(InitObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_new = PyType_GenericNew,
    .tp_init = init_init,
    .tp_dealloc = init_dealloc,
    .tp_members = init_members,
};

/* InitChild: a type on Init with a tp_init of its own, which runs Init's
   and then marks the object, as numpy.random's PCG64 runs BitGenerator's.
   Once ``Init.__init__'' had been read, ``InitChild.__init__'' answered
   Init's slot wrapper, and a subclass of InitChild never got its mark.  A
   keyword ``fail'' makes it raise, as a C __init__ refusing its arguments
   does. */
typedef struct {
    InitObject base;
    PyObject *mark;
} InitChildObject;

static int initchild_init(PyObject *self, PyObject *args, PyObject *kwds) {
    if (kwds != NULL && PyDict_GetItemString(kwds, "fail") != NULL) {
        PyErr_SetString(PyExc_ValueError, "InitChild refuses fail");
        return -1;
    }
    if (Init_Type.tp_init(self, args, kwds) < 0) return -1;
    Py_XSETREF(((InitChildObject *)self)->mark, PyUnicode_FromString("child"));
    return ((InitChildObject *)self)->mark == NULL ? -1 : 0;
}
static void initchild_dealloc(PyObject *self) {
    Py_CLEAR(((InitChildObject *)self)->mark);
    init_dealloc(self);
}
static PyMemberDef initchild_members[] = {
    {"mark", _Py_T_OBJECT, offsetof(InitChildObject, mark), Py_READONLY, NULL},
    {NULL, 0, 0, 0, NULL}
};
static PyTypeObject InitChild_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.InitChild",
    .tp_basicsize = sizeof(InitChildObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_base = &Init_Type,
    .tp_init = initchild_init,
    .tp_dealloc = initchild_dealloc,
    .tp_members = initchild_members,
};

/* InitPlain and InitHeap: types on Init with no tp_init of their own, one
   static and one from a spec.  Each inherits Init's, as CPython's type_ready
   copies a base's slots down, so ``InitPlain(1).args'' is (1,).  The shim
   left both NULL, and calling either one skipped Init's __init__.
   inherits_init(T) reads T's tp_init off the struct, as a wheel's C does.
   InitHeap names Init's tp_new as its own. */
static PyTypeObject InitPlain_Type = {
    PyVarObject_HEAD_INIT(NULL, 0)
    .tp_name = "_grail_demo.InitPlain",
    .tp_basicsize = sizeof(InitObject),
    .tp_flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
    .tp_base = &Init_Type,
};
static PyType_Slot initheap_slots[] = {{Py_tp_new, (void *)PyType_GenericNew}, {0, NULL}};
static PyType_Spec initheap_spec = {
    "_grail_demo.InitHeap", sizeof(InitObject), 0,
    Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE, initheap_slots
};
/* NewHeap, Plain and Sealed: spec types that name no tp_new.  NewHeap (on
   Init) and Plain (on object) get their base's, as CPython's
   type_ready_set_new gives a heap type it: ``NewHeap(1).args'' is (1,),
   ``Plain()'' is an instance, and ``Plain(1)'' is object's "Plain() takes
   no arguments".  Sealed sets Py_TPFLAGS_DISALLOW_INSTANTIATION, which
   leaves it none.  The shim gave NewHeap and Plain none either, so calling
   either one, or a Python subclass of it, answered "cannot create".  NewHeap
   names Init's destructor: the shim's type_from_spec does not inherit one. */
static PyType_Slot newheap_slots[] = {{Py_tp_dealloc, (void *)init_dealloc}, {0, NULL}};
static PyType_Spec newheap_spec = {
    "_grail_demo.NewHeap", sizeof(InitObject), 0,
    Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE, newheap_slots
};
static PyType_Slot plain_slots[] = {{0, NULL}};
static PyType_Spec plain_spec = {
    "_grail_demo.Plain", sizeof(PyObject), 0,
    Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE, plain_slots
};
/* Managed: an instance dict the interpreter places (Py_TPFLAGS_MANAGED_DICT),
   as Cython's function type has; ManagedChild inherits it.
   managed_dict_stale(T): an instance's dict goes when the instance does.  An
   attribute is stored on one, which is freed, and then how many of the next
   100, which malloc puts at the same address, have it. */
static int managed_traverse(PyObject *self, visitproc visit, void *arg) {
    Py_VISIT(Py_TYPE(self));
    return PyObject_VisitManagedDict(self, visit, arg);
}
static int managed_clear(PyObject *self) {
    PyObject_ClearManagedDict(self);
    return 0;
}
static void managed_dealloc(PyObject *self) {
    PyTypeObject *t = Py_TYPE(self);
    PyObject_GC_UnTrack(self);
    managed_clear(self);
    t->tp_free(self);
    Py_DECREF(t);
}
static PyGetSetDef managed_getset[] = {
    {"__dict__", PyObject_GenericGetDict, PyObject_GenericSetDict, NULL, NULL},
    {NULL, NULL, NULL, NULL, NULL}
};
static PyType_Slot managed_slots[] = {
    {Py_tp_traverse, (void *)managed_traverse},
    {Py_tp_clear, (void *)managed_clear},
    {Py_tp_dealloc, (void *)managed_dealloc},
    {Py_tp_getset, managed_getset},
    {0, NULL}
};
static PyType_Spec managed_spec = {
    "_grail_demo.Managed", sizeof(PyObject), 0,
    Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE | Py_TPFLAGS_HAVE_GC | Py_TPFLAGS_MANAGED_DICT,
    managed_slots
};
static PyType_Slot managedchild_slots[] = {
    {Py_tp_traverse, (void *)managed_traverse},
    {Py_tp_clear, (void *)managed_clear},
    {Py_tp_dealloc, (void *)managed_dealloc},
    {0, NULL}
};
static PyType_Spec managedchild_spec = {
    "_grail_demo.ManagedChild", sizeof(PyObject), 0,
    Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE | Py_TPFLAGS_HAVE_GC, managedchild_slots
};
static PyObject *grail_managed_dict_stale(PyObject *module, PyObject *type) {
    (void)module;
    long stale = 0;
    for (int i = 0; i < 100; i++) {
        PyObject *o = PyObject_CallNoArgs(type);
        if (o == NULL) return NULL;
        int has = PyObject_HasAttrString(o, "held");
        stale += has;
        if (!has && PyObject_SetAttrString(o, "held", Py_None) < 0) {
            Py_DECREF(o);
            return NULL;
        }
        Py_DECREF(o);
    }
    return PyLong_FromLong(stale);
}
/* wapi(name, a, b, ...): the functions popular wheels import that the shim
   went without (shim_wheels.cc), each called as a wheel calls it. */
static PyObject *wapi_str(char *s) {
    PyObject *r = s != NULL ? PyUnicode_FromString(s) : NULL;
    PyMem_Free(s);
    return r;
}
static PyObject *wapi_int(Py_ssize_t n) {
    return n < 0 && PyErr_Occurred() ? NULL : PyLong_FromSsize_t(n);
}
static PyObject *wapi_none(int rc) {
    if (rc < 0) return NULL;
    Py_RETURN_NONE;
}
static PyObject *wapi_found(int rc, PyObject *v) {
    if (rc < 0) return NULL;
    return rc == 0 ? PyUnicode_FromString("absent") : v;
}
static PyObject *grail_wapi(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    const char *op = nargs > 0 ? PyUnicode_AsUTF8(args[0]) : NULL;
    if (op == NULL) return NULL;
    PyObject *a = nargs > 1 ? args[1] : Py_None, *b = nargs > 2 ? args[2] : Py_None, *c = nargs > 3 ? args[3] : Py_None;
#define OP(s) (strcmp(op, s) == 0)
#define TEXT(x) (x == Py_None ? NULL : PyUnicode_AsUTF8(x))
#define NUM(x) PyLong_AsSsize_t(x)
    if (OP("decode")) return PyUnicode_Decode(PyBytes_AS_STRING(a), PyBytes_GET_SIZE(a), TEXT(b), TEXT(c));
    if (OP("decode_ascii")) return PyUnicode_DecodeASCII(PyBytes_AS_STRING(a), PyBytes_GET_SIZE(a), TEXT(b));
    if (OP("decode_utf16") || OP("decode_utf32")) {
        int order = (int)NUM(b);
        PyObject *u = (OP("decode_utf16") ? PyUnicode_DecodeUTF16 : PyUnicode_DecodeUTF32)(
            PyBytes_AS_STRING(a), PyBytes_GET_SIZE(a), TEXT(c), &order);
        return u != NULL ? Py_BuildValue("(Ni)", u, order) : NULL;
    }
    if (OP("encodings")) return Py_BuildValue("(NNNNs)", PyUnicode_AsUTF16String(a), PyUnicode_AsUTF32String(a),
        PyUnicode_AsUnicodeEscapeString(a), PyUnicode_AsRawUnicodeEscapeString(a), PyUnicode_GetDefaultEncoding());
    if (OP("fs")) {
        PyObject *e = PyUnicode_EncodeFSDefault(a);
        return e != NULL ? Py_BuildValue("(NN)", e, PyUnicode_DecodeFSDefaultAndSize(PyBytes_AS_STRING(e), PyBytes_GET_SIZE(e))) : NULL;
    }
    if (OP("locale")) {
        PyObject *e = PyUnicode_EncodeLocale(a, "strict");
        return e != NULL ? Py_BuildValue("(NN)", e, PyUnicode_DecodeLocale(PyBytes_AS_STRING(e), "strict")) : NULL;
    }
    if (OP("fspath")) return PyOS_FSPath(a);
    if (OP("fsconverter") || OP("fsdecoder")) {
        PyObject *r = NULL;
        return (OP("fsconverter") ? PyUnicode_FSConverter : PyUnicode_FSDecoder)(a, &r) ? r : NULL;
    }
    if (OP("wide")) {
        Py_ssize_t n = 0;
        wchar_t *w = PyUnicode_AsWideCharString(a, &n), small[3] = {0, 0, 7};
        if (w == NULL) return NULL;
        Py_ssize_t got = PyUnicode_AsWideChar(a, small, 2);
        PyObject *r = Py_BuildValue("(nNNni)", n, PyUnicode_FromWideChar(w, n), PyUnicode_FromWideChar(w, -1), got, (int)small[2]);
        PyMem_Free(w);
        return r;
    }
    if (OP("wide_nosize")) {
        wchar_t *w = PyUnicode_AsWideCharString(a, NULL);
        PyObject *r = w != NULL ? PyUnicode_FromWideChar(w, -1) : NULL;
        PyMem_Free(w);
        return r;
    }
    if (OP("split")) return PyUnicode_Split(a, b == Py_None ? NULL : b, NUM(c));
    if (OP("rsplit")) return PyUnicode_RSplit(a, b == Py_None ? NULL : b, NUM(c));
    if (OP("splitlines")) return PyUnicode_Splitlines(a, (int)NUM(b));
    if (OP("partition")) return PyUnicode_Partition(a, b);
    if (OP("rpartition")) return PyUnicode_RPartition(a, b);
    if (OP("find")) return wapi_int(PyUnicode_Find(a, b, 0, PY_SSIZE_T_MAX, (int)NUM(c)));
    if (OP("count")) return wapi_int(PyUnicode_Count(a, b, 0, PY_SSIZE_T_MAX));
    if (OP("readchar")) {
        Py_UCS4 ch = PyUnicode_ReadChar(a, NUM(b));
        return ch == (Py_UCS4)-1 && PyErr_Occurred() ? NULL : PyLong_FromUnsignedLong(ch);
    }
    if (OP("append")) {
        PyObject *l = Py_NewRef(a);
        PyUnicode_Append(&l, b);
        return l;
    }
    if (OP("equal_utf8")) return PyBool_FromLong(PyUnicode_EqualToUTF8(a, PyUnicode_AsUTF8(b)));
    if (OP("ascii")) return PyObject_ASCII(a);
    if (OP("identifier")) return PyBool_FromLong(PyUnicode_IsIdentifier(a));
    if (OP("double")) {                         /* (value, code, precision, flags) */
        int type = -1;
        char *s = PyOS_double_to_string(PyFloat_AsDouble(a), PyUnicode_AsUTF8(b)[0], (int)NUM(c), (int)NUM(args[4]), &type);
        return s != NULL ? Py_BuildValue("(Ni)", wapi_str(s), type) : NULL;
    }
    if (OP("pack")) {
        char p[24] = {0};
        double x = PyFloat_AsDouble(a);
        if (PyFloat_Pack4(x, p, 0) < 0 || PyFloat_Pack4(x, p + 4, 1) < 0
            || PyFloat_Pack8(x, p + 8, 0) < 0 || PyFloat_Pack8(x, p + 16, 1) < 0) return NULL;
        return Py_BuildValue("(y#dddd)", p, (Py_ssize_t)24, PyFloat_Unpack4(p, 0), PyFloat_Unpack4(p + 4, 1),
                             PyFloat_Unpack8(p + 8, 0), PyFloat_Unpack8(p + 16, 1));
    }
    if (OP("tobase")) return PyNumber_ToBase(a, (int)NUM(b));
    if (OP("size_t")) {
        size_t n = PyLong_AsSize_t(a);
        return n == (size_t)-1 && PyErr_Occurred() ? NULL : PyLong_FromSize_t(n);
    }
    if (OP("bytes_format")) return PyBytes_FromFormat("%s=%d %5.2s|%x %c %zd%%", "ab", 7, "xyz", 255, 'q', (Py_ssize_t)-3);
    if (OP("bytes_resize")) {                   /* filled in C, and then resized */
        PyObject *r = PyBytes_FromStringAndSize(NULL, 6);
        if (r == NULL) return NULL;
        memcpy(PyBytes_AS_STRING(r), "abcdef", 6);
        Py_ssize_t had = 6, want = NUM(a);
        if (_PyBytes_Resize(&r, want) < 0) return r == NULL ? NULL : PyUnicode_FromString("kept");
        for (Py_ssize_t i = had; i < want; i++) PyBytes_AS_STRING(r)[i] = '.';
        return r;
    }
    if (OP("bytes_concat")) {
        PyObject *l = Py_NewRef(a);
        PyBytes_ConcatAndDel(&l, Py_NewRef(b));
        return l;
    }
    if (OP("getslice")) return PySequence_GetSlice(a, NUM(b), NUM(c));
    if (OP("setslice")) return wapi_none(PySequence_SetSlice(a, 1, 3, b));
    if (OP("delslice")) return wapi_none(PySequence_DelSlice(a, NUM(b), NUM(c)));
    if (OP("delitem")) return wapi_none(PySequence_DelItem(a, NUM(b)));
    if (OP("seq_count")) return wapi_int(PySequence_Count(a, b));
    if (OP("seq_index")) return wapi_int(PySequence_Index(a, b));
    if (OP("list_extend")) return wapi_none(PyList_Extend(a, b));
    if (OP("list_clear")) return wapi_none(PyList_Clear(a));
    if (OP("set_pop")) return PySet_Pop(a);
    if (OP("mapping")) return PyBool_FromLong(PyMapping_Check(a));
    if (OP("keys")) return PyMapping_Keys(a);
    if (OP("values")) return PyMapping_Values(a);
    if (OP("haskey")) return Py_BuildValue("(ii)", PyMapping_HasKey(a, b), PyMapping_HasKeyString(a, "k"));
    if (OP("optional_item")) { PyObject *v; int rc = PyMapping_GetOptionalItem(a, b, &v); return wapi_found(rc, v); }
    if (OP("optional_attr")) { PyObject *v; int rc = PyObject_GetOptionalAttrString(a, PyUnicode_AsUTF8(b), &v); return wapi_found(rc, v); }
    if (OP("delattr")) return wapi_none(PyObject_DelAttr(a, b));
    if (OP("classmethod")) return PyClassMethod_New(a);
    if (OP("staticmethod")) return PyStaticMethod_New(a);
    if (OP("contiguous")) return PyMemoryView_GetContiguous(a, (int)NUM(b), PyUnicode_AsUTF8(c)[0]);
    if (OP("addmodule")) return Py_XNewRef(PyImport_AddModule(PyUnicode_AsUTF8(a)));
    if (OP("importlevel")) return PyImport_ImportModuleLevel(PyUnicode_AsUTF8(a), NULL, NULL, b == Py_None ? NULL : b, 0);
    if (OP("filename")) return PyModule_GetFilenameObject(a);
    if (OP("handled")) { PyObject *e = PyErr_GetHandledException(); return e != NULL ? e : Py_NewRef(Py_None); }
    if (OP("set_handled")) {                    /* set, read, and put back */
        PyObject *was = PyErr_GetHandledException(), *t, *v, *tb;
        PyErr_SetHandledException(a);
        PyObject *now = PyErr_GetHandledException();
        PyErr_GetExcInfo(&t, &v, &tb);
        int same = now == a && v == a && t == (PyObject *)Py_TYPE(a);
        Py_XDECREF(t); Py_XDECREF(v); Py_XDECREF(tb); Py_XDECREF(now);
        PyErr_SetHandledException(was);
        Py_XDECREF(was);
        return PyBool_FromLong(same);
    }
    if (OP("var_reset")) return wapi_none(PyContextVar_Reset(a, b));
    if (OP("tss")) {
        static Py_tss_t key = Py_tss_NEEDS_INIT;
        int was = PyThread_tss_is_created(&key), x = 5;
        int rc = PyThread_tss_create(&key) + PyThread_tss_create(&key);
        void *before = PyThread_tss_get(&key);
        rc += PyThread_tss_set(&key, &x);
        int got = PyThread_tss_get(&key) == &x;
        PyThread_tss_delete(&key);
        return Py_BuildValue("(iiiii)", was, rc, before == NULL, got, PyThread_tss_is_created(&key));
    }
    if (OP("ident")) return PyLong_FromUnsignedLong(PyThread_get_thread_ident());
    if (OP("version")) return PyUnicode_FromString(Py_GetVersion());
    if (OP("recursion")) return PyLong_FromLong(Py_GetRecursionLimit());
    if (OP("repr_enter")) {
        int first = Py_ReprEnter(a), again = Py_ReprEnter(a), other = Py_ReprEnter(b);
        Py_ReprLeave(a);
        Py_ReprLeave(b);
        int after = Py_ReprEnter(a);
        Py_ReprLeave(a);
        return Py_BuildValue("(iiii)", first, again, other, after);
    }
    if (OP("raise")) {                          /* each static exception type, by name */
#define RAISE(n) if (PyUnicode_CompareWithASCIIString(a, #n) == 0) { PyErr_SetString(PyExc_##n, "why"); return NULL; }
        RAISE(Warning) RAISE(PendingDeprecationWarning) RAISE(SyntaxWarning) RAISE(UnicodeWarning) RAISE(BytesWarning)
        RAISE(ResourceWarning) RAISE(EncodingWarning) RAISE(BlockingIOError) RAISE(ChildProcessError) RAISE(ConnectionError)
        RAISE(BrokenPipeError) RAISE(ConnectionAbortedError) RAISE(ConnectionRefusedError) RAISE(ConnectionResetError)
        RAISE(FileExistsError) RAISE(FileNotFoundError) RAISE(InterruptedError) RAISE(IsADirectoryError)
        RAISE(NotADirectoryError) RAISE(PermissionError) RAISE(ProcessLookupError) RAISE(TimeoutError) RAISE(SyntaxError)
        RAISE(IndentationError) RAISE(TabError) RAISE(SystemExit) RAISE(ReferenceError) RAISE(EnvironmentError)
    }
    if (OP("matches")) {                        /* what a call raised, as C's tests see it */
        PyObject *r = PyObject_CallNoArgs(a);
        if (r != NULL) return r;
        r = Py_BuildValue("(iiii)", PyErr_ExceptionMatches(PyExc_OSError), PyErr_ExceptionMatches(PyExc_FileNotFoundError),
                          PyErr_ExceptionMatches(PyExc_Warning), PyErr_ExceptionMatches(PyExc_ConnectionError));
        PyErr_Clear();
        return r;
    }
    if (strcmp(op, "module_state") == 0) {
        /* Single-phase init: the state is there, zeroed, as soon as the module is. */
        static struct PyModuleDef def = {PyModuleDef_HEAD_INIT, .m_name = "_grail_demo.single", .m_size = 16};
        static PyObject *made = NULL;
        if (made == NULL) made = PyModule_Create(&def);
        long *state = made ? (long *)PyModule_GetState(made) : NULL;
        return made == NULL ? NULL : Py_BuildValue("(ii)", state != NULL, state != NULL && state[0]++ == 0);
    }
    if (strcmp(op, "exception_links") == 0) {
        PyObject *cause = PyException_GetCause(a), *context = PyException_GetContext(a);
        PyObject *r = Py_BuildValue("(OO)", cause ? cause : Py_False, context ? context : Py_False);
        Py_XDECREF(cause);
        Py_XDECREF(context);
        return r;
    }
    if (strcmp(op, "new_exception") == 0)     /* a name; base or bases; a dict */
        return PyErr_NewExceptionWithDoc(PyUnicode_AsUTF8(a), "its doc", b, c == Py_None ? NULL : c);
    if (strcmp(op, "raise_type") == 0) {
        PyErr_SetString(a, "from C");
        return PyErr_ExceptionMatches(b) ? NULL : PyErr_Format(PyExc_SystemError, "no match");
    }
    if (strcmp(op, "tuple_hash") == 0) {
        PyObject *tup = PyList_AsTuple(a);
        PyObject *cut = tup ? PyTuple_GetSlice(tup, 0, 0) : NULL;
        Py_hash_t h = cut ? PyObject_Hash(tup) : -1, h0 = cut ? PyObject_Hash(cut) : -1;
        Py_XDECREF(tup);
        Py_XDECREF(cut);
        return PyErr_Occurred() ? NULL : Py_BuildValue("(nn)", h, h0);
    }
    PyErr_Format(PyExc_ValueError, "wapi: no %s", op);
    return NULL;
#undef OP
#undef TEXT
#undef NUM
#undef RAISE
}
/* ClsHolder.make: a class method put in a C type's dict, as Cython does. */
static PyObject *holder_make(PyObject *cls, PyObject *x) { return Py_BuildValue("(OO)", cls, x); }
static PyMethodDef holder_item_def = {"__class_getitem__", Py_GenericAlias, METH_O, NULL};
static PyMethodDef holder_make_def = {"make", holder_make, METH_O, NULL};
static PyObject *
holder_echo(PyObject *module, PyObject *arg)
{
    (void)module;
    return Py_NewRef(arg);
}
static PyMethodDef holder_echo_def = {"echo", holder_echo, METH_O, NULL};
static PyType_Spec holder_spec = {
    "_grail_demo.ClsHolder", sizeof(PyObject), 0, Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE, plain_slots
};
static PyType_Spec sealed_spec = {
    "_grail_demo.Sealed", sizeof(PyObject), 0,
    Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE | Py_TPFLAGS_DISALLOW_INSTANTIATION, plain_slots
};
/* Descr: a data descriptor as a class in C makes it, for a Python class's
   attribute.  It tells what it was called with. */
static PyObject *descr_get(PyObject *self, PyObject *obj, PyObject *type) {
    (void)self;
    return Py_BuildValue("(sOO)", "get", obj ? obj : Py_None, type ? type : Py_None);
}
static int descr_set(PyObject *self, PyObject *obj, PyObject *value) {
    (void)self;
    PyObject *d = PyObject_GetAttrString(obj, "__dict__");
    int rc = d ? PyObject_SetItem(d, value ? value : Py_None, Py_None) : -1;
    Py_XDECREF(d);
    return rc;
}
static PyObject *descr_set_name(PyObject *self, PyObject *const *args, Py_ssize_t n) {
    (void)self;
    if (n == 2 && PyUnicode_CompareWithASCIIString(args[1], "refused") == 0)
        return PyErr_Format(PyExc_TypeError, "no name %U", args[1]);
    return PyObject_SetAttrString(args[0], "named", args[1]) < 0 ? NULL : Py_NewRef(Py_None);
}
static PyMethodDef descr_methods[] = {
    {"__set_name__", (PyCFunction)(void (*)(void))descr_set_name, METH_FASTCALL, NULL}, {0}
};
static PyType_Slot descr_slots[] = {
    {Py_tp_descr_get, descr_get}, {Py_tp_descr_set, descr_set}, {Py_tp_methods, descr_methods}, {0, NULL}
};
static PyType_Spec descr_spec = {"_grail_demo.Descr", sizeof(PyObject), 0, Py_TPFLAGS_DEFAULT, descr_slots};
static PyObject *grail_inherits_init(PyObject *module, PyObject *t) {
    (void)module;
    if (!PyType_Check(t)) {
        PyErr_SetString(PyExc_TypeError, "inherits_init() takes a type");
        return NULL;
    }
    return PyBool_FromLong(((PyTypeObject *)t)->tp_init == Init_Type.tp_init);
}

/* Vec: a heap type from a spec with a tuple of bases, called through
   vectorcall (its __vectorcalloffset__ member), as a Cython function is.
   Its tp_call answers differently, so the answer says which one ran; a
   Cython function's tp_call reads the keyword dict's size inline. */
typedef struct {
    PyObject_HEAD
    vectorcallfunc vectorcall;
} VecObject;

static PyObject *vec_vectorcall(PyObject *self, PyObject *const *args, size_t nargsf, PyObject *kwnames) {
    (void)self;
    /* A keyword ``inline=[...]'' is read with the inline list macros, as a
       gufunc reads ``axes=[(0,), (), (0,)]''. */
    Py_ssize_t nargs = PyVectorcall_NARGS(nargsf);
    for (Py_ssize_t k = 0; kwnames != NULL && k < PyTuple_GET_SIZE(kwnames); k++) {
        PyObject *v = args[nargs + k];
        if (cy_grow(PyTuple_GET_ITEM(kwnames, k), v) < 0) return NULL;
        if (PyUnicode_CompareWithASCIIString(PyTuple_GET_ITEM(kwnames, k), "inline") == 0
                && PyList_Check(v)) {
            PyObject *sizes = PyList_New(PyList_GET_SIZE(v));
            for (Py_ssize_t i = 0; i < PyList_GET_SIZE(v); i++) {
                PyObject *item = PyList_GET_ITEM(v, i);
                PyList_SET_ITEM(sizes, i, PyLong_FromSsize_t(PyTuple_Check(item) ? PyTuple_GET_SIZE(item) : -1));
            }
            return Py_BuildValue("(sN)", "inline", sizes);
        }
    }
    return Py_BuildValue("(snO)", "vectorcall", nargs,
                         kwnames != NULL ? kwnames : Py_None);
}
static PyObject *vec_call(PyObject *self, PyObject *args, PyObject *kwds) {
    (void)self;
    return Py_BuildValue("(snO)", "tp_call", PyTuple_GET_SIZE(args), kwds != NULL ? kwds : Py_None);
}
static PyObject *vec_new(PyTypeObject *type, PyObject *args, PyObject *kwds) {
    (void)args; (void)kwds;
    VecObject *self = (VecObject *)type->tp_alloc(type, 0);
    if (self != NULL) self->vectorcall = vec_vectorcall;
    return (PyObject *)self;
}
static PyMemberDef vec_members[] = {
    {"__vectorcalloffset__", Py_T_PYSSIZET, offsetof(VecObject, vectorcall), Py_READONLY, NULL},
    {NULL, 0, 0, 0, NULL}
};
static PyType_Slot vec_slots[] = {
    {Py_tp_new, (void *)vec_new},
    {Py_tp_call, (void *)vec_call},
    {Py_tp_members, vec_members},
    {0, NULL}
};
static PyType_Spec vec_spec = {
    .name = "_grail_demo.Vec",
    .basicsize = sizeof(VecObject),
    .flags = Py_TPFLAGS_DEFAULT | Py_TPFLAGS_HAVE_VECTORCALL,
    .slots = vec_slots,
};

/* Pmap: a heap type from a spec whose operators are all slots, as a PyO3
   pyclass's are -- rpds-py's HashTrieMap is one: __getitem__ / __len__ are
   mp_subscript / mp_length, ``in'' is sq_contains, ``|'' is nb_or, == is
   tp_richcompare and hash() tp_hash.  It wraps a dict. */
typedef struct {
    PyObject_HEAD
    PyObject *d;
} PmapObject;

static PyObject *pmap_wrap(PyTypeObject *type, PyObject *d) {
    PmapObject *self = (PmapObject *)type->tp_alloc(type, 0);
    if (self == NULL) { Py_DECREF(d); return NULL; }
    self->d = d;   /* stolen */
    return (PyObject *)self;
}
static PyObject *pmap_new(PyTypeObject *type, PyObject *args, PyObject *kwds) {
    (void)kwds;
    PyObject *src = NULL;
    if (!PyArg_ParseTuple(args, "|O", &src)) return NULL;
    PyObject *d = PyDict_New();
    if (d == NULL) return NULL;
    if (src != NULL && PyDict_Update(d, src) < 0) { Py_DECREF(d); return NULL; }
    return pmap_wrap(type, d);
}
static void pmap_dealloc(PyObject *self) {
    PyTypeObject *tp = Py_TYPE(self);
    Py_XDECREF(((PmapObject *)self)->d);
    tp->tp_free(self);
    Py_DECREF(tp);
}
static Py_ssize_t pmap_length(PyObject *self) { return PyObject_Length(((PmapObject *)self)->d); }
static PyObject *pmap_subscript(PyObject *self, PyObject *key) {
    return PyObject_GetItem(((PmapObject *)self)->d, key);
}
static int pmap_contains(PyObject *self, PyObject *key) {
    return PySequence_Contains(((PmapObject *)self)->d, key);
}
static PyObject *pmap_iter(PyObject *self) { return PyObject_GetIter(((PmapObject *)self)->d); }
static PyObject *pmap_richcompare(PyObject *a, PyObject *b, int op) {
    if (Py_TYPE(b) != Py_TYPE(a) || (op != Py_EQ && op != Py_NE)) Py_RETURN_NOTIMPLEMENTED;
    return PyObject_RichCompare(((PmapObject *)a)->d, ((PmapObject *)b)->d, op);
}
static Py_hash_t pmap_hash(PyObject *self) { return 1000 + pmap_length(self); }
static PyObject *pmap_or(PyObject *a, PyObject *b) {
    if (Py_TYPE(a) != Py_TYPE(b)) Py_RETURN_NOTIMPLEMENTED;
    PyObject *d = PyDict_New();
    if (d == NULL) return NULL;
    if (PyDict_Update(d, ((PmapObject *)a)->d) < 0 || PyDict_Update(d, ((PmapObject *)b)->d) < 0) {
        Py_DECREF(d);
        return NULL;
    }
    return pmap_wrap(Py_TYPE(a), d);
}
static PyType_Slot pmap_slots[] = {
    {Py_tp_new, (void *)pmap_new},
    {Py_tp_dealloc, (void *)pmap_dealloc},
    {Py_mp_length, (void *)pmap_length},
    {Py_mp_subscript, (void *)pmap_subscript},
    {Py_sq_contains, (void *)pmap_contains},
    {Py_tp_iter, (void *)pmap_iter},
    {Py_tp_richcompare, (void *)pmap_richcompare},
    {Py_tp_hash, (void *)pmap_hash},
    {Py_nb_or, (void *)pmap_or},
    {0, NULL}
};
static PyType_Spec pmap_spec = {
    .name = "_grail_demo.Pmap",
    .basicsize = sizeof(PmapObject),
    .flags = Py_TPFLAGS_DEFAULT,
    .slots = pmap_slots,
};

/* Row: a heap type from a spec that IS a sequence -- sq_length and sq_item,
   as a PyO3 pyclass with __len__ and an integer __getitem__ gets when it is
   declared #[pyclass(sequence)].  reversed() takes it, where it refuses
   Pmap, whose subscript is a mapping's (#2313).  It wraps a tuple. */
typedef struct {
    PyObject_HEAD
    PyObject *t;
} RowObject;

static PyObject *row_new(PyTypeObject *type, PyObject *args, PyObject *kwds) {
    (void)kwds;
    PyObject *src = NULL;
    if (!PyArg_ParseTuple(args, "O", &src)) return NULL;
    PyObject *t = PySequence_Tuple(src);
    if (t == NULL) return NULL;
    RowObject *self = (RowObject *)type->tp_alloc(type, 0);
    if (self == NULL) { Py_DECREF(t); return NULL; }
    self->t = t;
    return (PyObject *)self;
}
static void row_dealloc(PyObject *self) {
    PyTypeObject *tp = Py_TYPE(self);
    Py_XDECREF(((RowObject *)self)->t);
    tp->tp_free(self);
    Py_DECREF(tp);
}
static Py_ssize_t row_length(PyObject *self) { return PyTuple_Size(((RowObject *)self)->t); }
static PyObject *row_item(PyObject *self, Py_ssize_t i) {
    return PySequence_GetItem(((RowObject *)self)->t, i);
}
static PyType_Slot row_slots[] = {
    {Py_tp_new, (void *)row_new},
    {Py_tp_dealloc, (void *)row_dealloc},
    {Py_sq_length, (void *)row_length},
    {Py_sq_item, (void *)row_item},
    {0, NULL}
};
static PyType_Spec row_spec = {
    .name = "_grail_demo.Row",
    .basicsize = sizeof(RowObject),
    .flags = Py_TPFLAGS_DEFAULT,
    .slots = row_slots,
};

/* A list C keeps, as rpds-py's HashTrieMap.fromkeys keeps its value (#2301):
   keep(x) stores x, kept() answers it, append_to_kept(v) appends v to it in
   C, and append_to(lst, v) appends v to its argument in place. */
static PyObject *g_kept = NULL;
static PyObject *grail_keep(PyObject *self, PyObject *const *args, Py_ssize_t nargs) {
    (void)self;
    if (nargs != 1) { PyErr_SetString(PyExc_TypeError, "keep(x)"); return NULL; }
    Py_XSETREF(g_kept, Py_NewRef(args[0]));
    Py_RETURN_NONE;
}
static PyObject *grail_kept(PyObject *self, PyObject *const *args, Py_ssize_t nargs) {
    (void)self; (void)args; (void)nargs;
    return Py_NewRef(g_kept ? g_kept : Py_None);
}
static PyObject *grail_append_to_kept(PyObject *self, PyObject *const *args, Py_ssize_t nargs) {
    (void)self;
    if (nargs != 1 || g_kept == NULL || !PyList_Check(g_kept)) {
        PyErr_SetString(PyExc_TypeError, "append_to_kept(v), with a list kept");
        return NULL;
    }
    if (PyList_Append(g_kept, args[0]) < 0) return NULL;
    Py_RETURN_NONE;
}
static PyObject *grail_append_to(PyObject *self, PyObject *const *args, Py_ssize_t nargs) {
    (void)self;
    if (nargs != 2 || !PyList_Check(args[0])) {
        PyErr_SetString(PyExc_TypeError, "append_to(list, v)");
        return NULL;
    }
    if (PyList_Append(args[0], args[1]) < 0) return NULL;
    Py_RETURN_NONE;
}

/* PyArg_ParseTupleAndKeywords, as a wheel calls it; each answers what it
   parsed, None for an argument not given.
     kw_mixed(a, /, b, c=None, *, d=None)   a positional-only, d keyword-only
     kw_plain(x=None)                         no name in the format
     kw_conv(n, s='-', f=0.0)                 converted to C values */
static PyObject *grail_kw_mixed(PyObject *self, PyObject *args, PyObject *kwds) {
    static char *kwlist[] = {"", "b", "c", "d", NULL};
    PyObject *a, *b, *c = NULL, *d = NULL;
    (void)self;
    if (!PyArg_ParseTupleAndKeywords(args, kwds, "OO|O$O:kw_mixed", kwlist, &a, &b, &c, &d))
        return NULL;
    return Py_BuildValue("(OOOO)", a, b, c ? c : Py_None, d ? d : Py_None);
}
static PyObject *grail_kw_plain(PyObject *self, PyObject *args, PyObject *kwds) {
    static char *kwlist[] = {"x", NULL};
    PyObject *x = NULL;
    (void)self;
    if (!PyArg_ParseTupleAndKeywords(args, kwds, "|O", kwlist, &x)) return NULL;
    return Py_NewRef(x ? x : Py_None);
}
static PyObject *grail_kw_conv(PyObject *self, PyObject *args, PyObject *kwds) {
    static char *kwlist[] = {"n", "s", "f", NULL};
    int n;
    const char *s = "-";
    double f = 0.0;
    (void)self;
    if (!PyArg_ParseTupleAndKeywords(args, kwds, "i|sd:kw_conv", kwlist, &n, &s, &f)) return NULL;
    return Py_BuildValue("(isd)", n, s, f);
}
#endif

/* ------------------------------------------------------------------ */
/* Module definition                                                   */
/* ------------------------------------------------------------------ */

static PyMethodDef grail_demo_methods[] = {
    {"add", (PyCFunction)(void *)grail_add,
     METH_FASTCALL, "Add two integers."},
    {"dot_product", (PyCFunction)(void *)grail_dot_product,
     METH_FASTCALL, "Dot product of two float lists."},
    {"scale", (PyCFunction)(void *)grail_scale,
     METH_FASTCALL, "Multiply each element of a float list by a factor."},
#ifndef GRAIL_SHIM
    {"function_name", (PyCFunction)(void *)grail_function_name,
     METH_FASTCALL, "ml_name of a builtin function, else None."},
    {"same_object", (PyCFunction)(void *)grail_same_object,
     METH_FASTCALL, "Whether two arguments are one C object."},
    {"metaclass_in_c", (PyCFunction)(void *)grail_metaclass_in_c, METH_FASTCALL, NULL},
    {"error_as", (PyCFunction)(void *)grail_raise_as, METH_FASTCALL, NULL},
    {"iter_check", (PyCFunction)grail_iter_check, METH_O, NULL},
    {"instance_in_c", (PyCFunction)(void *)grail_instance_in_c, METH_FASTCALL, NULL},
    {"make_box", (PyCFunction)(void *)grail_make_box,
     METH_FASTCALL, "A Box holding a value."},
    {"getattr_in_c", (PyCFunction)(void *)grail_getattr_in_c,
     METH_FASTCALL, "PyObject_GetAttrString, from C."},
    {"make_plain", (PyCFunction)(void *)grail_make_plain, METH_FASTCALL, NULL},
    {"make_nohash", (PyCFunction)(void *)grail_make_nohash, METH_FASTCALL, NULL},
    {"descr_def_name", (PyCFunction)(void *)grail_descr_def_name, METH_FASTCALL, NULL},
    {"singletons", (PyCFunction)(void *)grail_singletons, METH_FASTCALL, NULL},
    {"give_singletons", (PyCFunction)(void *)grail_give_singletons, METH_FASTCALL, NULL},
    {"float_inline", (PyCFunction)(void *)grail_float_inline, METH_FASTCALL, NULL},
    {"sum_inline", (PyCFunction)(void *)grail_sum_inline, METH_FASTCALL, NULL},
    {"seq_fast_len", (PyCFunction)(void *)grail_seq_fast_len, METH_FASTCALL, NULL},
    {"as_long_overflow", (PyCFunction)(void *)grail_as_long_overflow, METH_FASTCALL, NULL},
    {"interp_matches", (PyCFunction)(void *)grail_interp_matches, METH_FASTCALL, NULL},
    {"optional_attr", (PyCFunction)(void *)grail_optional_attr, METH_FASTCALL, NULL},
    {"dict_values_inline", (PyCFunction)(void *)grail_dict_values_inline, METH_FASTCALL, NULL},
    {"setattr_in_c", (PyCFunction)(void *)grail_setattr_in_c, METH_FASTCALL, NULL},
    {"unicode_compare", (PyCFunction)(void *)grail_unicode_compare, METH_FASTCALL, NULL},
    {"capi", (PyCFunction)(void *)grail_capi, METH_FASTCALL, NULL},
    {"is_cell", (PyCFunction)(void *)grail_is_cell, METH_FASTCALL, NULL},
    {"sig_demo", (PyCFunction)(void *)grail_sig_demo, METH_FASTCALL,
     "sig_demo($module, a, /, b=2, *, c=None)\n--\n\nA function with a text signature."},
    {"cython", (PyCFunction)(void *)grail_cython, METH_FASTCALL, NULL},
    {"type_names", (PyCFunction)(void *)grail_type_names, METH_FASTCALL, NULL},
    {"match_kw", (PyCFunction)(void *)grail_match_kw, METH_FASTCALL | METH_KEYWORDS, NULL},
    {"keep", (PyCFunction)(void *)grail_keep, METH_FASTCALL, NULL},
    {"kept", (PyCFunction)(void *)grail_kept, METH_FASTCALL, NULL},
    {"append_to_kept", (PyCFunction)(void *)grail_append_to_kept, METH_FASTCALL, NULL},
    {"append_to", (PyCFunction)(void *)grail_append_to, METH_FASTCALL, NULL},
    {"kw_mixed", (PyCFunction)(void *)grail_kw_mixed, METH_VARARGS | METH_KEYWORDS, NULL},
    {"kw_plain", (PyCFunction)(void *)grail_kw_plain, METH_VARARGS | METH_KEYWORDS, NULL},
    {"kw_conv", (PyCFunction)(void *)grail_kw_conv, METH_VARARGS | METH_KEYWORDS, NULL},
    {"inherits_init", (PyCFunction)(void *)grail_inherits_init, METH_O, NULL},
    {"managed_dict_stale", grail_managed_dict_stale, METH_O, NULL},
    {"wapi", (PyCFunction)(void *)grail_wapi, METH_FASTCALL, NULL},
#endif
    {NULL, NULL, 0, NULL}
};

#ifndef GRAIL_SHIM
/* PyO3's PyModule::add, step for step: its index() reads ``__all__'' off the
   module, and the first time, on AttributeError, makes an EMPTY list and
   setattr's it; each export then appends its name to whatever index()
   answers and setattr's the value.  So ``__all__'' is stored once, empty,
   and filled in place afterwards.  rpds-py's __init__ is
   ``from .rpds import *'', which exported nothing when the empty list was
   all Grail saw. */
static PyObject *
pyo3_style_index(PyObject *mod) {
    PyObject *all = PyObject_GetAttrString(mod, "__all__");
    if (all != NULL) return all;
    if (!PyErr_ExceptionMatches(PyExc_AttributeError)) return NULL;
    PyErr_Clear();
    all = PyList_New(0);
    if (all == NULL) return NULL;
    if (PyObject_SetAttrString(mod, "__all__", all) < 0) { Py_DECREF(all); return NULL; }
    return all;
}

static int
pyo3_style_add(PyObject *mod, const char *name, PyObject *value) {
    PyObject *all = pyo3_style_index(mod);
    if (all == NULL) return -1;
    PyObject *n = PyUnicode_FromString(name);
    int rc = (n == NULL) ? -1 : PyList_Append(all, n);
    Py_XDECREF(n);
    Py_DECREF(all);
    if (rc < 0) return -1;
    return PyObject_SetAttrString(mod, name, value);
}
#endif

/* Multi-phase init: module-level constants. Works on both real CPython
   and Grail (where shimDynLoad runs Py_mod_exec and shimModuleAttrs
   exports the constants as Python attributes). */
static int
grail_demo_exec(PyObject *mod) {
#ifndef GRAIL_SHIM
    if (PyType_Ready(&Box_Type) < 0) return -1;
    if (PyModule_AddObjectRef(mod, "Box", (PyObject *)&Box_Type) < 0) return -1;
    if (PyType_Ready(&BoxChild_Type) < 0
            || PyModule_AddObjectRef(mod, "BoxChild", (PyObject *)&BoxChild_Type) < 0)
        return -1;
    if (PyType_Ready(&Plain_Type) < 0 || PyType_Ready(&NoHash_Type) < 0) return -1;
    MyFloat_Type.tp_base = &PyFloat_Type;
    if (PyType_Ready(&MyFloat_Type) < 0) return -1;
    if (PyModule_AddObjectRef(mod, "MyFloat", (PyObject *)&MyFloat_Type) < 0) return -1;
    ByteSub_Type.tp_base = &PyBytes_Type;
    if (PyType_Ready(&ByteSub_Type) < 0) return -1;
    Meta_Type.tp_base = &PyType_Type;
    if (PyType_Ready(&Meta_Type) < 0) return -1;
    Py_SET_TYPE(&WithMeta_Type, &Meta_Type);
    if (PyType_Ready(&WithMeta_Type) < 0) return -1;
    if (PyModule_AddObjectRef(mod, "WithMeta", (PyObject *)&WithMeta_Type) < 0) return -1;
    if (PyType_Ready(&Dispatcher_Type) < 0 || PyType_Ready(&NdLike_Type) < 0
            || PyType_Ready(&OverLike_Type) < 0)
        return -1;
    if (PyModule_AddObjectRef(mod, "Dispatcher", (PyObject *)&Dispatcher_Type) < 0
            || PyModule_AddObjectRef(mod, "NdLike", (PyObject *)&NdLike_Type) < 0
            || PyModule_AddObjectRef(mod, "OverLike", (PyObject *)&OverLike_Type) < 0)
        return -1;
    if (PyType_Ready(&Cell_Type) < 0) return -1;
    if (PyModule_AddObjectRef(mod, "Cell", (PyObject *)&Cell_Type) < 0) return -1;
    if (PyType_Ready(&Marker_Type) < 0) return -1;
    Dual_Type.tp_base = &PyFloat_Type;
    Dual_Type.tp_bases = PyTuple_Pack(2, (PyObject *)&Marker_Type, (PyObject *)&PyFloat_Type);
    DualC_Type.tp_base = &PyComplex_Type;
    DualC_Type.tp_bases = PyTuple_Pack(2, (PyObject *)&Marker_Type, (PyObject *)&PyComplex_Type);
    if (Dual_Type.tp_bases == NULL || DualC_Type.tp_bases == NULL) return -1;
    if (PyType_Ready(&Dual_Type) < 0 || PyType_Ready(&DualC_Type) < 0 || PyType_Ready(&Buf_Type) < 0)
        return -1;
    Text_Type.tp_base = &PyUnicode_Type;
    if (PyType_Ready(&Text_Type) < 0 || PyModule_AddObjectRef(mod, "Text", (PyObject *)&Text_Type) < 0)
        return -1;
    GenericStr_Type.tp_base = &PyUnicode_Type;
    GenericStr_Type.tp_bases = PyTuple_Pack(2, (PyObject *)&PyUnicode_Type, (PyObject *)&Generic_Type);
    GenericBytes_Type.tp_base = &PyBytes_Type;
    GenericBytes_Type.tp_bases = PyTuple_Pack(2, (PyObject *)&PyBytes_Type, (PyObject *)&Generic_Type);
    if (GenericStr_Type.tp_bases == NULL || GenericBytes_Type.tp_bases == NULL) return -1;
    LoudStr_Type.tp_base = &PyUnicode_Type;
    if (PyType_Ready(&Generic_Type) < 0 || PyType_Ready(&GenericStr_Type) < 0
            || PyType_Ready(&GenericBytes_Type) < 0 || PyType_Ready(&LoudStr_Type) < 0)
        return -1;
    if (PyModule_AddObjectRef(mod, "Generic", (PyObject *)&Generic_Type) < 0
            || PyModule_AddObjectRef(mod, "GenericStr", (PyObject *)&GenericStr_Type) < 0
            || PyModule_AddObjectRef(mod, "GenericBytes", (PyObject *)&GenericBytes_Type) < 0
            || PyModule_AddObjectRef(mod, "LoudStr", (PyObject *)&LoudStr_Type) < 0)
        return -1;
    if (PyModule_AddObjectRef(mod, "Marker", (PyObject *)&Marker_Type) < 0
            || PyModule_AddObjectRef(mod, "Dual", (PyObject *)&Dual_Type) < 0
            || PyModule_AddObjectRef(mod, "DualC", (PyObject *)&DualC_Type) < 0
            || PyModule_AddObjectRef(mod, "Buf", (PyObject *)&Buf_Type) < 0)
        return -1;
    PlainError_Type.tp_base = (PyTypeObject *)PyExc_ValueError;
    if (PyType_Ready(&PlainError_Type) < 0
            || PyModule_AddObjectRef(mod, "PlainError", (PyObject *)&PlainError_Type) < 0)
        return -1;
    CodedError_Type.tp_base = (PyTypeObject *)PyExc_ValueError;
    if (PyType_Ready(&CodedError_Type) < 0
            || PyModule_AddObjectRef(mod, "CodedError", (PyObject *)&CodedError_Type) < 0)
        return -1;
    Cplx_Type.tp_base = &PyComplex_Type;
    Cplx_Type.tp_hash = PyComplex_Type.tp_hash;
    if (PyType_Ready(&Cplx_Type) < 0
            || PyModule_AddObjectRef(mod, "Cplx", (PyObject *)&Cplx_Type) < 0)
        return -1;
    if (PyType_Ready(&Grid_Type) < 0
            || PyModule_AddObjectRef(mod, "Grid", (PyObject *)&Grid_Type) < 0)
        return -1;
    if (PyType_Ready(&Guard_Type) < 0
            || PyModule_AddObjectRef(mod, "Guard", (PyObject *)&Guard_Type) < 0)
        return -1;
    if (PyType_Ready(&KwInit_Type) < 0
            || PyModule_AddObjectRef(mod, "KwInit", (PyObject *)&KwInit_Type) < 0)
        return -1;
    if (PyType_Ready(&Init_Type) < 0) return -1;
    if (PyModule_AddObjectRef(mod, "Init", (PyObject *)&Init_Type) < 0) return -1;
    if (PyType_Ready(&InitChild_Type) < 0
            || PyModule_AddObjectRef(mod, "InitChild", (PyObject *)&InitChild_Type) < 0)
        return -1;
    if (PyType_Ready(&InitPlain_Type) < 0
            || PyModule_AddObjectRef(mod, "InitPlain", (PyObject *)&InitPlain_Type) < 0)
        return -1;
    {
        PyObject *bases = PyTuple_Pack(1, (PyObject *)&Init_Type);
        PyObject *heap = bases ? PyType_FromSpecWithBases(&initheap_spec, bases) : NULL;
        Py_XDECREF(bases);
        if (heap == NULL || PyModule_Add(mod, "InitHeap", heap) < 0) return -1;
        bases = PyTuple_Pack(1, (PyObject *)&Init_Type);
        heap = bases ? PyType_FromSpecWithBases(&newheap_spec, bases) : NULL;
        Py_XDECREF(bases);
        if (heap == NULL || PyModule_Add(mod, "NewHeap", heap) < 0) return -1;
    }
    if (PyModule_Add(mod, "Plain", PyType_FromSpec(&plain_spec)) < 0) return -1;
    if (PyModule_Add(mod, "Sealed", PyType_FromSpec(&sealed_spec)) < 0) return -1;
    if (PyModule_Add(mod, "Descr", PyType_FromSpec(&descr_spec)) < 0) return -1;
    {
        PyObject *holder = PyType_FromSpec(&holder_spec);
        PyObject *make = holder ? PyDescr_NewClassMethod((PyTypeObject *)holder, &holder_make_def) : NULL;
        int rc = make ? PyDict_SetItemString(((PyTypeObject *)holder)->tp_dict, "make", make) : -1;
        Py_XDECREF(make);
        PyObject *echo = PyCFunction_New(&holder_echo_def, NULL);
        PyObject *fixed = echo ? PyStaticMethod_New(echo) : NULL;
        if (rc == 0) rc = fixed ? PyDict_SetItemString(((PyTypeObject *)holder)->tp_dict, "echo", fixed) : -1;
        Py_XDECREF(echo);
        Py_XDECREF(fixed);
        PyObject *item = holder ? PyDescr_NewClassMethod((PyTypeObject *)holder, &holder_item_def) : NULL;
        if (rc == 0)
            rc = item ? PyDict_SetItemString(((PyTypeObject *)holder)->tp_dict, "__class_getitem__", item) : -1;
        Py_XDECREF(item);
        if (rc < 0 || PyModule_Add(mod, "ClsHolder", holder) < 0) return -1;
    }
    {
        PyObject *managed = PyType_FromSpec(&managed_spec);
        PyObject *bases = managed ? PyTuple_Pack(1, managed) : NULL;
        PyObject *child = bases ? PyType_FromSpecWithBases(&managedchild_spec, bases) : NULL;
        Py_XDECREF(bases);
        if (PyModule_Add(mod, "Managed", managed) < 0
                || PyModule_Add(mod, "ManagedChild", child) < 0)
            return -1;
    }
    {
        PyObject *bases = PyTuple_Pack(1, (PyObject *)&PyBaseObject_Type);
        PyObject *vec = bases ? PyType_FromSpecWithBases(&vec_spec, bases) : NULL;
        Py_XDECREF(bases);
        if (vec == NULL || PyModule_Add(mod, "Vec", vec) < 0) return -1;
    }
    if (PyModule_Add(mod, "Pmap", PyType_FromSpec(&pmap_spec)) < 0) return -1;
    if (PyModule_Add(mod, "Row", PyType_FromSpec(&row_spec)) < 0) return -1;
    /* ``__all__'' as a PyO3 module builds it (pyo3_style_add above). */
    if (pyo3_style_add(mod, "Box", (PyObject *)&Box_Type) < 0
            || pyo3_style_add(mod, "Cell", (PyObject *)&Cell_Type) < 0
            || pyo3_style_add(mod, "Text", (PyObject *)&Text_Type) < 0)
        return -1;
#endif
    PyModule_AddIntConstant(mod, "DEMO_VERSION", 7);
    PyModule_AddStringConstant(mod, "DEMO_NAME", "grail-demo");
    return 0;
}

static PyModuleDef_Slot grail_demo_slots[] = {
    {Py_mod_exec, (void *)grail_demo_exec},
#ifndef GRAIL_SHIM
    {Py_mod_multiple_interpreters, Py_MOD_PER_INTERPRETER_GIL_SUPPORTED},
#endif
    {0, NULL}
};

static struct PyModuleDef _grail_demo_module = {
    PyModuleDef_HEAD_INIT,
    .m_name    = "_grail_demo",
    .m_doc     = "Demo module that runs on both CPython and Grail.",
    .m_size    = 0,
    .m_methods = grail_demo_methods,
    .m_slots   = grail_demo_slots,
};

PyMODINIT_FUNC
PyInit__grail_demo(void)
{
    return PyModuleDef_Init(&_grail_demo_module);
}
