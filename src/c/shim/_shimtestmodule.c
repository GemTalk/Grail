/*
 * _shimtestmodule.c — Test module for the CPython C API stand-in.
 *
 * Each function exercises a specific API feature so we can verify
 * correctness mechanically without depending on real extension modules.
 *
 * All functions use METH_FASTCALL.
 */

#include "cpython.h"
#include <string.h>
#include <stdio.h>

/* ------------------------------------------------------------------ */
/* test_float(x) -> x * 2.0                                           */
/* Exercises: PyFloat_AsDouble, PyFloat_FromDouble                     */
/* ------------------------------------------------------------------ */

static PyObject *
test_float(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_float expected 1 arg, got %zd", nargs);
        return NULL;
    }
    double x = PyFloat_AsDouble(args[0]);
    return PyFloat_FromDouble(x * 2.0);
}

/* ------------------------------------------------------------------ */
/* test_int(n) -> n + 1                                                */
/* Exercises: PyLong_AsSsize_t, PyLong_FromSsize_t                     */
/* ------------------------------------------------------------------ */

static PyObject *
test_int(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_int expected 1 arg, got %zd", nargs);
        return NULL;
    }
    Py_ssize_t n = PyLong_AsSsize_t(args[0]);
    return PyLong_FromSsize_t(n + 1);
}

/* ------------------------------------------------------------------ */
/* test_string_len(s) -> len(s) as integer                             */
/* Exercises: PyUnicode_AsUTF8, PyLong_FromSsize_t                     */
/* ------------------------------------------------------------------ */

static PyObject *
test_string_len(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_string_len expected 1 arg, got %zd", nargs);
        return NULL;
    }
    const char *s = PyUnicode_AsUTF8(args[0]);
    if (!s) return NULL;
    return PyLong_FromSsize_t((Py_ssize_t)strlen(s));
}

/* ------------------------------------------------------------------ */
/* test_list_sum(n) -> sum of [1.0, 2.0, ..., n]                       */
/* Exercises: PyList_New, PyList_Append, PyList_Size, PyList_GetItem    */
/* ------------------------------------------------------------------ */

static PyObject *
test_list_sum(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_list_sum expected 1 arg, got %zd", nargs);
        return NULL;
    }
    Py_ssize_t n = PyLong_AsSsize_t(args[0]);

    PyObject *list = PyList_New(0);
    for (Py_ssize_t i = 1; i <= n; i++) {
        PyList_Append(list, PyFloat_FromDouble((double)i));
    }

    double sum = 0.0;
    Py_ssize_t size = PyList_Size(list);
    for (Py_ssize_t i = 0; i < size; i++) {
        sum += PyFloat_AsDouble(PyList_GetItem(list, i));
    }

    return PyFloat_FromDouble(sum);
}

/* ------------------------------------------------------------------ */
/* test_list_modify(list, val) -> new size after appending val          */
/* Exercises: PyList_Append, PyList_Size (with external list)           */
/* ------------------------------------------------------------------ */

static PyObject *
test_list_modify(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_list_modify expected 2 args, got %zd", nargs);
        return NULL;
    }
    PyList_Append(args[0], args[1]);
    return PyLong_FromSsize_t(PyList_Size(args[0]));
}

/* ------------------------------------------------------------------ */
/* test_bool_not(x) -> not x                                           */
/* Exercises: PyObject_IsTrue, Py_True, Py_False                       */
/* ------------------------------------------------------------------ */

static PyObject *
test_bool_not(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_bool_not expected 1 arg, got %zd", nargs);
        return NULL;
    }
    if (PyObject_IsTrue(args[0]))
        Py_RETURN_FALSE;
    else
        Py_RETURN_TRUE;
}

/* ------------------------------------------------------------------ */
/* test_none() -> None                                                 */
/* Exercises: Py_RETURN_NONE                                           */
/* ------------------------------------------------------------------ */

static PyObject *
test_none(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    Py_RETURN_NONE;
}

/* ------------------------------------------------------------------ */
/* test_error() -> raises ValueError("test error message")             */
/* Exercises: PyErr_SetString, error propagation                       */
/* ------------------------------------------------------------------ */

static PyObject *
test_error(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    PyErr_SetString(PyExc_ValueError, "test error message");
    return NULL;
}

/* ------------------------------------------------------------------ */
/* test_bytes_len(b) -> len(b) as integer                              */
/* Exercises: PyBytes_AsString, PyBytes_Size                           */
/* ------------------------------------------------------------------ */

static PyObject *
test_bytes_len(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_bytes_len expected 1 arg, got %zd", nargs);
        return NULL;
    }
    if (!PyBytes_Check(args[0])) {
        PyErr_SetString(PyExc_TypeError, "argument must be bytes");
        return NULL;
    }
    return PyLong_FromSsize_t(PyBytes_Size(args[0]));
}

/* ------------------------------------------------------------------ */
/* test_list_insert(list, idx, val) -> None (inserts val at idx)        */
/* Exercises: PyList_Insert                                            */
/* ------------------------------------------------------------------ */

static PyObject *
test_list_insert(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_list_insert expected 3 args, got %zd", nargs);
        return NULL;
    }
    Py_ssize_t idx = PyLong_AsSsize_t(args[1]);
    PyList_Insert(args[0], idx, args[2]);
    Py_RETURN_NONE;
}

/* ------------------------------------------------------------------ */
/* test_dict_roundtrip(key, value) -> sets key=value, gets it back      */
/* Exercises: PyDict_New, PyDict_SetItem, PyDict_GetItem, PyDict_Size   */
/* ------------------------------------------------------------------ */

static PyObject *
test_dict_roundtrip(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_dict_roundtrip expected 2 args, got %zd", nargs);
        return NULL;
    }

    PyObject *dict = PyDict_New();
    if (!dict) return NULL;

    if (PyDict_SetItem(dict, args[0], args[1]) < 0) return NULL;

    /* Verify size is 1 */
    if (PyDict_Size(dict) != 1) {
        PyErr_SetString(PyExc_RuntimeError, "dict size should be 1");
        return NULL;
    }

    PyObject *result = PyDict_GetItem(dict, args[0]);
    if (!result) {
        PyErr_SetString(PyExc_KeyError, "key not found after setting it");
        return NULL;
    }

    return result;
}

/* ------------------------------------------------------------------ */
/* test_dict_string_key(value) -> sets "mykey"=value, gets via string   */
/* Exercises: PyDict_SetItemString, PyDict_GetItemString                */
/* ------------------------------------------------------------------ */

static PyObject *
test_dict_string_key(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_dict_string_key expected 1 arg, got %zd", nargs);
        return NULL;
    }

    PyObject *dict = PyDict_New();
    if (!dict) return NULL;

    if (PyDict_SetItemString(dict, "mykey", args[0]) < 0) return NULL;

    PyObject *result = PyDict_GetItemString(dict, "mykey");
    if (!result) {
        PyErr_SetString(PyExc_KeyError, "string key not found");
        return NULL;
    }

    return result;
}

/* ------------------------------------------------------------------ */
/* test_dict_contains(key) -> creates dict with key, returns bool       */
/* Exercises: PyDict_Contains                                           */
/* ------------------------------------------------------------------ */

static PyObject *
test_dict_contains(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_dict_contains expected 1 arg, got %zd", nargs);
        return NULL;
    }

    PyObject *dict = PyDict_New();
    if (!dict) return NULL;

    /* Initially should not contain the key */
    if (PyDict_Contains(dict, args[0])) {
        PyErr_SetString(PyExc_RuntimeError, "empty dict should not contain key");
        return NULL;
    }

    /* Add the key */
    if (PyDict_SetItem(dict, args[0], Py_None) < 0) return NULL;

    /* Now it should contain the key */
    if (PyDict_Contains(dict, args[0]))
        Py_RETURN_TRUE;
    else
        Py_RETURN_FALSE;
}

/* ------------------------------------------------------------------ */
/* test_dict_del(key, value) -> sets key=value, deletes, returns size    */
/* Exercises: PyDict_DelItem                                            */
/* ------------------------------------------------------------------ */

static PyObject *
test_dict_del(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_dict_del expected 2 args, got %zd", nargs);
        return NULL;
    }

    PyObject *dict = PyDict_New();
    if (!dict) return NULL;

    if (PyDict_SetItem(dict, args[0], args[1]) < 0) return NULL;
    if (PyDict_DelItem(dict, args[0]) < 0) return NULL;

    return PyLong_FromSsize_t(PyDict_Size(dict));
}

/* ------------------------------------------------------------------ */
/* Error-propagation probes.  These exist to answer ONE question: when a  */
/* GciPerform's Smalltalk callback raises, does the Smalltalk caller ever */
/* find out?                                                             */
/*                                                                       */
/* Both call PyDict_DelItem, for two reasons: its GciPerform result is    */
/* DISCARDED (it unconditionally returns 0), and its Smalltalk callback   */
/* is `aDictionary removeKey: aKey`, which raises by itself on a missing  */
/* key -- no Python user code on the stack, so the raise is clean rather  */
/* than the recursion a raising __hash__ produces here.                  */
/*                                                                       */
/* The pair differs ONLY in what runs after the failing call, which is    */
/* exactly the variable that decides whether the exception survives.  See */
/* scripts/probe_shim_error_propagation.gs.                              */
/* ------------------------------------------------------------------ */

/* test_silent_raise(d, k) -> None.  NOTHING after the failing call touches
   GCI (Py_None is a static singleton and pyobj_oop short-circuits it), so
   the GCI error is still pending when the user action returns and a check
   at the boundary is enough to catch it. */
static PyObject *
test_silent_raise(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_silent_raise expected 2 args, got %zd", nargs);
        return NULL;
    }
    PyDict_DelItem(args[0], args[1]);
    Py_RETURN_NONE;
}

/* test_erased_raise(d, k) -> 42.  Identical, except one SUCCESSFUL
   GciPerform (PyLong_FromSsize_t) runs afterwards.  If a successful GCI
   call resets the error state, then no check at the boundary can see the
   earlier failure however carefully it looks -- only stopping at the FIRST
   error preserves it. */
static PyObject *
test_erased_raise(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_erased_raise expected 2 args, got %zd", nargs);
        return NULL;
    }
    PyDict_DelItem(args[0], args[1]);
    return PyLong_FromSsize_t(42);
}

/* test_unchecked_raise(d, k) -> None.  The one shape the two above can no
   longer reach: a perform that is UNCHECKED BY DESIGN.

   PyDict_GetItem is specified by CPython as error-suppressing, so the shim
   deliberately does not call check_gci_error() there -- and 44 other performs
   in cpython.cc are simply not instrumented yet.  For all of them the
   callback's exception is NOT consumed in C, so it propagates as a SMALLTALK
   exception while the user-action C frame is still live, and whichever handler
   outside matches it runs on top of that frame.  That is the case
   CPythonShim>>___shimUserAction:withArgs: used to match with `on: Error',
   and the reason it now matches only GrailShimError.

   The caller supplies a dict and a key that COLLIDES with an entry in it, so
   the lookup has to call __eq__ -- which raises.  Nothing here checks, and
   Py_None needs no GCI call, so the error is still pending at the boundary. */
static PyObject *
test_unchecked_raise(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError,
                     "test_unchecked_raise expected 2 args, got %zd", nargs);
        return NULL;
    }
    (void)PyDict_GetItem(args[0], args[1]);   /* deliberately unchecked */
    Py_RETURN_NONE;
}

/* ------------------------------------------------------------------ */
/* test_tuple_roundtrip(a, b, c) -> creates tuple(a,b,c), returns b     */
/* Exercises: PyTuple_New, PyTuple_SetItem, PyTuple_GetItem, PyTuple_Size */
/* ------------------------------------------------------------------ */

static PyObject *
test_tuple_roundtrip(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_tuple_roundtrip expected 3 args, got %zd", nargs);
        return NULL;
    }

    PyObject *tuple = PyTuple_New(3);
    if (!tuple) return NULL;

    PyTuple_SetItem(tuple, 0, args[0]);
    PyTuple_SetItem(tuple, 1, args[1]);
    PyTuple_SetItem(tuple, 2, args[2]);

    /* Verify size */
    if (PyTuple_Size(tuple) != 3) {
        PyErr_SetString(PyExc_RuntimeError, "tuple size should be 3");
        return NULL;
    }

    /* Return element at index 1 */
    return PyTuple_GetItem(tuple, 1);
}

/* ------------------------------------------------------------------ */
/* test_tuple_size(n) -> creates tuple of size n, returns size           */
/* Exercises: PyTuple_New, PyTuple_Size                                 */
/* ------------------------------------------------------------------ */

static PyObject *
test_tuple_size(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_tuple_size expected 1 arg, got %zd", nargs);
        return NULL;
    }

    Py_ssize_t n = PyLong_AsSsize_t(args[0]);
    PyObject *tuple = PyTuple_New(n);
    if (!tuple) return NULL;

    return PyLong_FromSsize_t(PyTuple_Size(tuple));
}

/* ------------------------------------------------------------------ */
/* test_repr(obj) -> returns repr(obj) as string                        */
/* Exercises: PyObject_Repr                                             */
/* ------------------------------------------------------------------ */

static PyObject *
test_repr(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_repr expected 1 arg, got %zd", nargs);
        return NULL;
    }
    return PyObject_Repr(args[0]);
}

/* ------------------------------------------------------------------ */
/* test_str(obj) -> returns str(obj) as string                          */
/* Exercises: PyObject_Str                                              */
/* ------------------------------------------------------------------ */

static PyObject *
test_str(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_str expected 1 arg, got %zd", nargs);
        return NULL;
    }
    return PyObject_Str(args[0]);
}

/* ------------------------------------------------------------------ */
/* test_length(obj) -> returns len(obj) as integer                      */
/* Exercises: PyObject_Length                                            */
/* ------------------------------------------------------------------ */

static PyObject *
test_length(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_length expected 1 arg, got %zd", nargs);
        return NULL;
    }
    Py_ssize_t len = PyObject_Length(args[0]);
    if (len < 0) return NULL;
    return PyLong_FromSsize_t(len);
}

/* ------------------------------------------------------------------ */
/* test_getattr(obj, name) -> returns getattr(obj, name)                */
/* Exercises: PyObject_GetAttrString                                    */
/* ------------------------------------------------------------------ */

static PyObject *
test_getattr(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_getattr expected 2 args, got %zd", nargs);
        return NULL;
    }
    const char *name = PyUnicode_AsUTF8(args[1]);
    if (!name) return NULL;
    return PyObject_GetAttrString(args[0], name);
}

/* ------------------------------------------------------------------ */
/* test_hasattr(obj, name) -> returns hasattr(obj, name) as bool        */
/* Exercises: PyObject_HasAttrString                                    */
/* ------------------------------------------------------------------ */

static PyObject *
test_hasattr(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_hasattr expected 2 args, got %zd", nargs);
        return NULL;
    }
    const char *name = PyUnicode_AsUTF8(args[1]);
    if (!name) return NULL;
    if (PyObject_HasAttrString(args[0], name))
        Py_RETURN_TRUE;
    else
        Py_RETURN_FALSE;
}

/* ------------------------------------------------------------------ */
/* test_type_checks(obj) -> bitmask of type checks                     */
/* Exercises: PyFloat_Check, PyLong_Check, PyUnicode_Check,            */
/*            PyBytes_Check, PyList_Check, PyDict_Check, PyTuple_Check */
/* ------------------------------------------------------------------ */

static PyObject *
test_type_checks(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_type_checks expected 1 arg, got %zd", nargs);
        return NULL;
    }
    int mask = 0;
    if (PyFloat_Check(args[0]))   mask |= 1;
    if (PyLong_Check(args[0]))    mask |= 2;
    if (PyUnicode_Check(args[0])) mask |= 4;
    if (PyBytes_Check(args[0]))   mask |= 8;
    if (PyList_Check(args[0]))    mask |= 16;
    if (PyDict_Check(args[0]))    mask |= 32;
    if (PyTuple_Check(args[0]))   mask |= 64;
    return PyLong_FromSsize_t(mask);
}

/* ------------------------------------------------------------------ */
/* test_list_setitem(list, idx, val) -> returns list[idx] after set     */
/* Exercises: PyList_SetItem, PyList_GetItem                           */
/* ------------------------------------------------------------------ */

static PyObject *
test_list_setitem(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_list_setitem expected 3 args, got %zd", nargs);
        return NULL;
    }
    Py_ssize_t idx = PyLong_AsSsize_t(args[1]);
    PyList_SetItem(args[0], idx, args[2]);
    return PyList_GetItem(args[0], idx);
}

/* ------------------------------------------------------------------ */
/* test_string_roundtrip(s) -> creates new string from C, returns it   */
/* Exercises: PyUnicode_AsUTF8, PyUnicode_FromString                   */
/* ------------------------------------------------------------------ */

static PyObject *
test_string_roundtrip(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_string_roundtrip expected 1 arg, got %zd", nargs);
        return NULL;
    }
    const char *s = PyUnicode_AsUTF8(args[0]);
    if (!s) return NULL;
    return PyUnicode_FromString(s);
}

/* ------------------------------------------------------------------ */
/* test_bytes_roundtrip(b) -> creates bytes from C, returns size        */
/* Exercises: PyBytes_AsString, PyBytes_Size, PyBytes_FromStringAndSize */
/* ------------------------------------------------------------------ */

static PyObject *
test_bytes_roundtrip(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_bytes_roundtrip expected 1 arg, got %zd", nargs);
        return NULL;
    }
    if (!PyBytes_Check(args[0])) {
        PyErr_SetString(PyExc_TypeError, "argument must be bytes");
        return NULL;
    }
    char *data = PyBytes_AsString(args[0]);
    Py_ssize_t size = PyBytes_Size(args[0]);
    PyObject *copy = PyBytes_FromStringAndSize(data, size);
    if (!copy) return NULL;
    return PyLong_FromSsize_t(PyBytes_Size(copy));
}

/* ------------------------------------------------------------------ */
/* test_error_format(n) -> raises TypeError with formatted message      */
/* Exercises: PyErr_Format                                             */
/* ------------------------------------------------------------------ */

static PyObject *
test_error_format(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_error_format expected 1 arg, got %zd", nargs);
        return NULL;
    }
    Py_ssize_t n = PyLong_AsSsize_t(args[0]);
    PyErr_Format(PyExc_TypeError, "format error: %zd", n);
    return NULL;
}

/* ------------------------------------------------------------------ */
/* test_richcompare(a, b, op) -> RichCompareBool as bool               */
/* Exercises: PyObject_RichCompareBool                                 */
/* ------------------------------------------------------------------ */

static PyObject *
test_richcompare(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_richcompare expected 3 args, got %zd", nargs);
        return NULL;
    }
    int op = (int)PyLong_AsSsize_t(args[2]);
    int result = PyObject_RichCompareBool(args[0], args[1], op);
    if (result < 0) return NULL;
    if (result)
        Py_RETURN_TRUE;
    else
        Py_RETURN_FALSE;
}

/* ------------------------------------------------------------------ */
/* test_ob_type(obj) -> returns tp_name string of the object's type    */
/* Exercises: Py_TYPE, tp_name                                         */
/* ------------------------------------------------------------------ */

static PyObject *
test_ob_type(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_ob_type expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyTypeObject *type = Py_TYPE(args[0]);
    if (!type)
        return PyUnicode_FromString("NULL");
    return PyUnicode_FromString(type->tp_name);
}

/* ------------------------------------------------------------------ */
/* test_type_identity(obj) -> int identifying the type by pointer      */
/* 1=float, 2=int, 3=bool, 4=str, 5=bytes, 6=list, 7=dict, 8=tuple   */
/* Exercises: Py_TYPE, type object pointer comparison                   */
/* ------------------------------------------------------------------ */

static PyObject *
test_type_identity(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_type_identity expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyObject *obj = args[0];
    if (Py_TYPE(obj) == &PyFloat_Type)      return PyLong_FromSsize_t(1);
    if (Py_TYPE(obj) == &PyLong_Type)       return PyLong_FromSsize_t(2);
    if (Py_TYPE(obj) == &PyBool_Type)       return PyLong_FromSsize_t(3);
    if (Py_TYPE(obj) == &PyUnicode_Type)    return PyLong_FromSsize_t(4);
    if (Py_TYPE(obj) == &PyBytes_Type)      return PyLong_FromSsize_t(5);
    if (Py_TYPE(obj) == &PyList_Type)       return PyLong_FromSsize_t(6);
    if (Py_TYPE(obj) == &PyDict_Type)       return PyLong_FromSsize_t(7);
    if (Py_TYPE(obj) == &PyTuple_Type)      return PyLong_FromSsize_t(8);
    if (Py_TYPE(obj) == &PyBaseObject_Type) return PyLong_FromSsize_t(9);
    return PyLong_FromSsize_t(0);
}

/* ------------------------------------------------------------------ */
/* test_tp_flags(obj) -> returns tp_flags of the object's type         */
/* Exercises: Py_TYPE, tp_flags                                        */
/* ------------------------------------------------------------------ */

static PyObject *
test_tp_flags(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_tp_flags expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyTypeObject *type = Py_TYPE(args[0]);
    if (!type) return PyLong_FromSsize_t(0);
    return PyLong_FromSsize_t((Py_ssize_t)type->tp_flags);
}

/* ------------------------------------------------------------------ */
/* test_tp_base_name(obj) -> returns tp_name of the type's tp_base     */
/* Exercises: Py_TYPE, tp_base, tp_name                                */
/* ------------------------------------------------------------------ */

static PyObject *
test_tp_base_name(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_tp_base_name expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyTypeObject *type = Py_TYPE(args[0]);
    if (!type || !type->tp_base)
        return PyUnicode_FromString("NULL");
    return PyUnicode_FromString(type->tp_base->tp_name);
}

/* ------------------------------------------------------------------ */
/* test_type_ready() -> creates a type via PyType_Ready, checks READY  */
/* Exercises: PyType_Ready, Py_TPFLAGS_READY                          */
/* ------------------------------------------------------------------ */

static PyTypeObject TestDummyType;

static PyObject *
test_type_ready(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    /* Clear it, then call PyType_Ready */
    memset(&TestDummyType, 0, sizeof(PyTypeObject));
    TestDummyType.tp_name = "DummyType";
    TestDummyType.tp_basicsize = sizeof(PyObject);
    TestDummyType.tp_flags = Py_TPFLAGS_DEFAULT;

    int result = PyType_Ready(&TestDummyType);
    if (result < 0)
        return PyLong_FromSsize_t(-1);

    /* Check that READY flag was set and base was assigned */
    int flags_ok = (TestDummyType.tp_flags & Py_TPFLAGS_READY) ? 1 : 0;
    int base_ok = (TestDummyType.tp_base == &PyBaseObject_Type) ? 1 : 0;
    return PyLong_FromSsize_t(flags_ok + base_ok);  /* 2 = both ok */
}

/* ------------------------------------------------------------------ */
/* test_sizeof_type() -> returns sizeof(PyTypeObject)                   */
/* Exercises: struct size                                               */
/* ------------------------------------------------------------------ */

static PyObject *
test_sizeof_type(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    return PyLong_FromSsize_t((Py_ssize_t)sizeof(PyTypeObject));
}

/* ------------------------------------------------------------------ */
/* test_call_one(callable, arg) -> callable(arg)                       */
/* Exercises: PyObject_CallOneArg -> PyObject_Call -> server           */
/* ------------------------------------------------------------------ */

static PyObject *
test_call_one(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_call_one expected 2 args, got %zd", nargs);
        return NULL;
    }
    return PyObject_CallOneArg(args[0], args[1]);
}

/* ------------------------------------------------------------------ */
/* test_exception_beside_other_memory(exc) -> a list of str(exc)       */
/* A Grail exception's 32-byte wrapper, copied in front of what can    */
/* lie after one: another Grail object's tag, then a freed token's.    */
/* ------------------------------------------------------------------ */

static PyObject *
test_exception_beside_other_memory(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_SetString(PyExc_TypeError, "test_exception_beside_other_memory expected 1 arg");
        return NULL;
    }
    static const uint32_t after[][2] = {    /* the words at offsets 64 and 68 */
        {0x4C505831u, 0x47524149u},         /* "GRAILPX1", an int's or str's tag */
        {0x4C575031u, 0x47524149u},         /* "GRAILWP1", a wrapper's */
        {0, 0x54454b4eu},                   /* GRAIL_RAISED_MAGIC (shim_pyo3.cc) */
    };
    PyObject *out = PyList_New(0);
    for (size_t i = 0; out != NULL && i < sizeof(after) / sizeof(after[0]); i++) {
        union { PyObject ob; uint32_t w[32]; } block;
        memset(&block, 0, sizeof(block));
        memcpy(&block, args[0], 32);
        memcpy(&block.w[16], after[i], sizeof(after[i]));
        block.w[20] = 1;                    /* offset 80: a neighbour's count */
        PyObject *text = PyObject_Str(&block.ob);
        if (text == NULL || PyList_Append(out, text) < 0) Py_CLEAR(out);
        Py_XDECREF(text);
    }
    return out;
}

/* ------------------------------------------------------------------ */
/* test_call_noargs(callable) -> callable()                            */
/* ------------------------------------------------------------------ */

static PyObject *
test_call_noargs(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_call_noargs expected 1 arg, got %zd", nargs);
        return NULL;
    }
    return PyObject_CallNoArgs(args[0]);
}

/* ------------------------------------------------------------------ */
/* test_obj_getitem(obj, key) -> obj[key]                              */
/* test_obj_setitem(obj, key, value) -> None                           */
/* Exercises: PyObject_GetItem / PyObject_SetItem                      */
/* ------------------------------------------------------------------ */

static PyObject *
test_obj_getitem(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_obj_getitem expected 2 args, got %zd", nargs);
        return NULL;
    }
    return PyObject_GetItem(args[0], args[1]);
}

static PyObject *
test_obj_setitem(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_obj_setitem expected 3 args, got %zd", nargs);
        return NULL;
    }
    if (PyObject_SetItem(args[0], args[1], args[2]) < 0)
        return NULL;
    Py_RETURN_NONE;
}

/* ------------------------------------------------------------------ */
/* test_setattr(obj, name, value) -> None                              */
/* Exercises: PyObject_SetAttrString                                   */
/* ------------------------------------------------------------------ */

static PyObject *
test_setattr(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_setattr expected 3 args, got %zd", nargs);
        return NULL;
    }
    const char *name = PyUnicode_AsUTF8(args[1]);
    if (!name) return NULL;
    if (PyObject_SetAttrString(args[0], name, args[2]) < 0)
        return NULL;
    Py_RETURN_NONE;
}

/* ------------------------------------------------------------------ */
/* test_richcompare_obj(a, b, op) -> a <op> b as object                */
/* Exercises: PyObject_RichCompare (object-returning variant)          */
/* ------------------------------------------------------------------ */

static PyObject *
test_richcompare_obj(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_richcompare_obj expected 3 args, got %zd", nargs);
        return NULL;
    }
    int op = (int)PyLong_AsLong(args[2]);
    return PyObject_RichCompare(args[0], args[1], op);
}

/* ------------------------------------------------------------------ */
/* test_seq_getitem(seq, i) -> seq[i] via PySequence_GetItem           */
/* (pass a str to exercise the server fallback path)                   */
/* ------------------------------------------------------------------ */

static PyObject *
test_seq_getitem(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_seq_getitem expected 2 args, got %zd", nargs);
        return NULL;
    }
    return PySequence_GetItem(args[0], PyLong_AsSsize_t(args[1]));
}

/* ------------------------------------------------------------------ */
/* test_import_attr(modname, attrname) -> module.attr                  */
/* Exercises: _PyImport_GetModuleAttrString -> server importGetAttr    */
/* ------------------------------------------------------------------ */

static PyObject *
test_import_attr(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_import_attr expected 2 args, got %zd", nargs);
        return NULL;
    }
    const char *mod = PyUnicode_AsUTF8(args[0]);
    const char *attr = PyUnicode_AsUTF8(args[1]);
    if (!mod || !attr) return NULL;
    return _PyImport_GetModuleAttrString(mod, attr);
}

/* ------------------------------------------------------------------ */
/* test_iter_sum(iterable) -> sum of int items                         */
/* Exercises: PyObject_GetIter, PyIter_Next                            */
/* ------------------------------------------------------------------ */

static PyObject *
test_iter_sum(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_iter_sum expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyObject *iter = PyObject_GetIter(args[0]);
    if (!iter) return NULL;
    Py_ssize_t sum = 0;
    PyObject *item;
    while ((item = PyIter_Next(iter)) != NULL) {
        sum += PyLong_AsSsize_t(item);
    }
    if (PyErr_Occurred()) return NULL;
    return PyLong_FromSsize_t(sum);
}

/* ------------------------------------------------------------------ */
/* test_is_true(obj) -> int truthiness                                 */
/* test_long_check(obj) -> PyLong_Check (1 for bool too)               */
/* ------------------------------------------------------------------ */

static PyObject *
test_is_true(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_is_true expected 1 arg, got %zd", nargs);
        return NULL;
    }
    return PyLong_FromSsize_t(PyObject_IsTrue(args[0]));
}

static PyObject *
test_long_check(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_long_check expected 1 arg, got %zd", nargs);
        return NULL;
    }
    return PyLong_FromSsize_t(PyLong_Check(args[0]));
}

/* ------------------------------------------------------------------ */
/* test_slice_adjust(length, start, stop, step) -> [count,start,stop]  */
/* Exercises: PySlice_AdjustIndices                                    */
/* ------------------------------------------------------------------ */

static PyObject *
test_slice_adjust(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 4) {
        PyErr_Format(PyExc_TypeError, "test_slice_adjust expected 4 args, got %zd", nargs);
        return NULL;
    }
    Py_ssize_t length = PyLong_AsSsize_t(args[0]);
    Py_ssize_t start = PyLong_AsSsize_t(args[1]);
    Py_ssize_t stop = PyLong_AsSsize_t(args[2]);
    Py_ssize_t step = PyLong_AsSsize_t(args[3]);
    Py_ssize_t count = PySlice_AdjustIndices(length, &start, &stop, step);
    PyObject *list = PyList_New(0);
    PyList_Append(list, PyLong_FromSsize_t(count));
    PyList_Append(list, PyLong_FromSsize_t(start));
    PyList_Append(list, PyLong_FromSsize_t(stop));
    return list;
}

/* ------------------------------------------------------------------ */
/* test_generic_new() -> 1 if PyType_GenericNew allocates correctly    */
/* ------------------------------------------------------------------ */

static PyTypeObject GenericNewDummy;

static PyObject *
test_generic_new(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    memset(&GenericNewDummy, 0, sizeof(PyTypeObject));
    GenericNewDummy.tp_name = "GenericNewDummy";
    GenericNewDummy.tp_basicsize = sizeof(PyObject) + 64;
    PyType_Ready(&GenericNewDummy);
    PyObject *obj = PyType_GenericNew(&GenericNewDummy, NULL, NULL);
    if (!obj) return PyLong_FromSsize_t(0);
    int ok = (Py_TYPE(obj) == &GenericNewDummy) && (obj->ob_refcnt == 1);
    PyObject_GC_Del(obj);
    return PyLong_FromSsize_t(ok);
}

/* ------------------------------------------------------------------ */
/* test_parse_tuple(s, n, d) -> strlen(s) + n + d as float             */
/* Exercises: PyArg_ParseTuple "snd"                                   */
/* ------------------------------------------------------------------ */

static PyObject *
test_parse_tuple(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    PyObject *tuple = PyTuple_New(nargs);
    if (!tuple) return NULL;
    for (Py_ssize_t i = 0; i < nargs; i++)
        PyTuple_SetItem(tuple, i, args[i]);
    const char *s = NULL;
    Py_ssize_t n = 0;
    double d = 0.0;
    if (!PyArg_ParseTuple(tuple, "snd:test_parse_tuple", &s, &n, &d))
        return NULL;
    return PyFloat_FromDouble((double)strlen(s) + (double)n + d);
}

/* ------------------------------------------------------------------ */
/* test_build_value(n, s) -> (n+1, s, [n, n]) via Py_BuildValue        */
/* ------------------------------------------------------------------ */

static PyObject *
test_build_value(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_build_value expected 2 args, got %zd", nargs);
        return NULL;
    }
    Py_ssize_t n = PyLong_AsSsize_t(args[0]);
    const char *s = PyUnicode_AsUTF8(args[1]);
    if (!s) return NULL;
    return Py_BuildValue("(ns[nn])", n + 1, s, n, n);
}

/* ------------------------------------------------------------------ */
/* test_getattr_obj(obj, name) -> getattr via PyObject_GetAttr         */
/* ------------------------------------------------------------------ */

static PyObject *
test_getattr_obj(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_getattr_obj expected 2 args, got %zd", nargs);
        return NULL;
    }
    return PyObject_GetAttr(args[0], args[1]);
}

/* ------------------------------------------------------------------ */
/* test_long64(n) -> PyLong_AsLongLong(n) * 2 via FromLongLong         */
/* ------------------------------------------------------------------ */

static PyObject *
test_long64(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_long64 expected 1 arg, got %zd", nargs);
        return NULL;
    }
    long long v = PyLong_AsLongLong(args[0]);
    return PyLong_FromLongLong(v * 2);
}

/* ------------------------------------------------------------------ */
/* test_utf8_size(s) -> byte length via PyUnicode_AsUTF8AndSize        */
/* ------------------------------------------------------------------ */

static PyObject *
test_utf8_size(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_utf8_size expected 1 arg, got %zd", nargs);
        return NULL;
    }
    Py_ssize_t size = -1;
    const char *s = PyUnicode_AsUTF8AndSize(args[0], &size);
    if (!s) return NULL;
    return PyLong_FromSsize_t(size);
}

/* ------------------------------------------------------------------ */
/* test_unicode_concat(a, b) -> a + b                                  */
/* ------------------------------------------------------------------ */

static PyObject *
test_unicode_concat(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_unicode_concat expected 2 args, got %zd", nargs);
        return NULL;
    }
    return PyUnicode_Concat(args[0], args[1]);
}

/* ------------------------------------------------------------------ */
/* Dict API additions                                                  */
/* ------------------------------------------------------------------ */

static PyObject *
test_dict_keys(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_dict_keys expected 1 arg, got %zd", nargs);
        return NULL;
    }
    return PyDict_Keys(args[0]);
}

static PyObject *
test_dict_items_count(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_dict_items_count expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyObject *items = PyDict_Items(args[0]);
    if (!items) return NULL;
    return PyLong_FromSsize_t(PyList_Size(items));
}

static PyObject *
test_dict_setdefault(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_dict_setdefault expected 3 args, got %zd", nargs);
        return NULL;
    }
    return PyDict_SetDefault(args[0], args[1], args[2]);
}

static PyObject *
test_dict_merge(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_dict_merge expected 3 args, got %zd", nargs);
        return NULL;
    }
    int override = PyObject_IsTrue(args[2]);
    if (PyDict_Merge(args[0], args[1], override) < 0)
        return NULL;
    Py_RETURN_NONE;
}

static PyObject *
test_dict_clear(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_dict_clear expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyDict_Clear(args[0]);
    return PyLong_FromSsize_t(PyDict_Size(args[0]));
}

/* ------------------------------------------------------------------ */
/* List / tuple API additions                                          */
/* ------------------------------------------------------------------ */

static PyObject *
test_list_slice(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_list_slice expected 3 args, got %zd", nargs);
        return NULL;
    }
    return PyList_GetSlice(args[0], PyLong_AsSsize_t(args[1]),
                           PyLong_AsSsize_t(args[2]));
}

static PyObject *
test_list_sort(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_list_sort expected 1 arg, got %zd", nargs);
        return NULL;
    }
    if (PyList_Sort(args[0]) < 0) return NULL;
    Py_RETURN_NONE;
}

static PyObject *
test_list_reverse(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_list_reverse expected 1 arg, got %zd", nargs);
        return NULL;
    }
    if (PyList_Reverse(args[0]) < 0) return NULL;
    Py_RETURN_NONE;
}

static PyObject *
test_list_astuple(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_list_astuple expected 1 arg, got %zd", nargs);
        return NULL;
    }
    return PyList_AsTuple(args[0]);
}

static PyObject *
test_tuple_slice(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_tuple_slice expected 3 args, got %zd", nargs);
        return NULL;
    }
    return PyTuple_GetSlice(args[0], PyLong_AsSsize_t(args[1]),
                            PyLong_AsSsize_t(args[2]));
}

static PyObject *
test_seq_contains(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_seq_contains expected 2 args, got %zd", nargs);
        return NULL;
    }
    int r = PySequence_Contains(args[0], args[1]);
    if (r < 0) return NULL;
    return PyLong_FromSsize_t(r);
}

/* ------------------------------------------------------------------ */
/* test_capsule_roundtrip() -> 1 when capsule semantics hold           */
/* ------------------------------------------------------------------ */

static PyObject *
test_capsule_roundtrip(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    static int payload = 42;
    PyObject *cap = PyCapsule_New(&payload, "shimtest.payload", NULL);
    if (!cap) return NULL;
    int ok = PyCapsule_IsValid(cap, "shimtest.payload");
    ok = ok && (PyCapsule_GetPointer(cap, "shimtest.payload") == &payload);
    ok = ok && (PyCapsule_GetPointer(cap, "wrong.name") == NULL);
    PyErr_Clear();  /* the wrong-name probe sets ValueError */
    ok = ok && (strcmp(PyCapsule_GetName(cap), "shimtest.payload") == 0);
    return PyLong_FromSsize_t(ok);
}

/* ------------------------------------------------------------------ */
/* test_new_exception() -> raises a dynamically created exception      */
/* ------------------------------------------------------------------ */

static PyObject *
test_new_exception(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    PyObject *exc = PyErr_NewException("_shimtest.CustomError", PyExc_ValueError, NULL);
    PyErr_SetString(exc, "custom failure");
    return NULL;
}

/* ------------------------------------------------------------------ */
/* test_exc_matches() -> 1 if KeyError matches LookupError             */
/* ------------------------------------------------------------------ */

static PyObject *
test_exc_matches(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    PyErr_SetString(PyExc_KeyError, "probe");
    int direct = PyErr_ExceptionMatches(PyExc_KeyError);
    int parent = PyErr_ExceptionMatches(PyExc_LookupError);
    int base = PyErr_ExceptionMatches(PyExc_Exception);
    int wrong = PyErr_ExceptionMatches(PyExc_TypeError);
    PyErr_Clear();
    return PyLong_FromSsize_t(direct && parent && base && !wrong);
}

/* ------------------------------------------------------------------ */
/* test_kwargs(*args, x=?, y=?) — METH_FASTCALL|METH_KEYWORDS          */
/* returns sum(args) + 100*x + 10000*y                                 */
/* ------------------------------------------------------------------ */

static PyObject *
test_kwargs(PyObject *module, PyObject *const *args, Py_ssize_t nargs,
            PyObject *kwnames) {
    (void)module;
    Py_ssize_t sum = 0;
    for (Py_ssize_t i = 0; i < nargs; i++)
        sum += PyLong_AsSsize_t(args[i]);
    if (kwnames) {
        Py_ssize_t nkw = PyTuple_Size(kwnames);
        for (Py_ssize_t i = 0; i < nkw; i++) {
            const char *name = PyUnicode_AsUTF8(PyTuple_GetItem(kwnames, i));
            PyObject *val = args[nargs + i];
            if (name && strcmp(name, "x") == 0)
                sum += 100 * PyLong_AsSsize_t(val);
            else if (name && strcmp(name, "y") == 0)
                sum += 10000 * PyLong_AsSsize_t(val);
        }
    }
    return PyLong_FromSsize_t(sum);
}

/* ------------------------------------------------------------------ */
/* test_kwargs_dict(**kw) — METH_VARARGS|METH_KEYWORDS                 */
/* returns kw["key"] or None                                           */
/* ------------------------------------------------------------------ */

static PyObject *
test_kwargs_dict(PyObject *module, PyObject *args, PyObject *kwargs) {
    (void)module; (void)args;
    if (!kwargs) Py_RETURN_NONE;
    PyObject *v = PyDict_GetItemString(kwargs, "key");
    if (!v) Py_RETURN_NONE;
    return Py_NewRef(v);
}

/* ------------------------------------------------------------------ */
/* Counter — heap type exercising tp_getset (get AND set), tp_methods, */
/* and the buffer protocol via PyType_FromModuleAndSpec.               */
/* ------------------------------------------------------------------ */

typedef struct {
    PyObject_HEAD
    Py_ssize_t value;
    char text[16];
} CounterObject;

static PyObject *
Counter_incr(PyObject *self, PyObject *ignored) {
    (void)ignored;
    CounterObject *c = (CounterObject *)self;
    c->value++;
    return PyLong_FromSsize_t(c->value);
}

static PyObject *
Counter_get_value(PyObject *self, void *closure) {
    (void)closure;
    return PyLong_FromSsize_t(((CounterObject *)self)->value);
}

static int
Counter_set_value(PyObject *self, PyObject *v, void *closure) {
    (void)closure;
    Py_ssize_t n = PyLong_AsSsize_t(v);
    if (n == -1 && PyErr_Occurred()) return -1;
    ((CounterObject *)self)->value = n;
    return 0;
}

static int
Counter_getbuffer(PyObject *self, Py_buffer *view, int flags) {
    (void)flags;
    CounterObject *c = (CounterObject *)self;
    memset(view, 0, sizeof(Py_buffer));
    /* The exporter's reference, as CPython requires: PyBuffer_Release drops it. */
    Py_INCREF(self);
    view->obj = self;
    view->buf = c->text;
    view->len = (Py_ssize_t)strlen(c->text);
    view->itemsize = 1;
    view->readonly = 1;
    return 0;
}

/* Counter is its own iterator: next() counts its value up to 3 and stops.
   A wheel's own iterator type -- pydantic_core's ValidatorIterator is one --
   is iterated through these slots, by C (PyObject_GetIter / PyIter_Next) and
   by Grail (ShimForeignObject >> __iter__ / __next__). */
static PyObject *
Counter_iter(PyObject *self) {
    Py_INCREF(self);
    return self;
}

static PyObject *
Counter_iternext(PyObject *self) {
    CounterObject *c = (CounterObject *)self;
    if (c->value >= 3) return NULL;     /* exhausted: NULL, no error */
    c->value++;
    return PyLong_FromSsize_t(c->value);
}

static PyObject *CounterType;  /* created in shimtest_exec; defined below */

/* test_iterate_counter() -> [1, 2, 3], iterating a fresh Counter through
   PyObject_GetIter / PyIter_Next, as a Rust serialiser does. */
static PyObject *
test_iterate_counter(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    PyObject *obj = PyType_GenericNew((PyTypeObject *)CounterType, NULL, NULL);
    if (!obj) return NULL;
    PyObject *it = PyObject_GetIter(obj);
    if (!it) return NULL;
    PyObject *out = PyList_New(0);
    PyObject *x;
    while ((x = PyIter_Next(it)) != NULL)
        if (PyList_Append(out, x) < 0) return NULL;
    if (PyErr_Occurred()) return NULL;
    return out;
}

/* Counter.__reversed__() -> [value + 2, value + 1, value], a list, so a test
   can tell reversed(c) called it (CPython answers what __reversed__ answers)
   from the generic reversed object.  An ordinary method-table entry, as a
   PyO3 #[pymethods] __reversed__ is: rpds-py's List has one (#2300). */
static PyObject *
Counter_reversed(PyObject *self, PyObject *ignored) {
    (void)ignored;
    Py_ssize_t v = ((CounterObject *)self)->value;
    return Py_BuildValue("[nnn]", v + 2, v + 1, v);
}

static PyMethodDef Counter_methods[] = {
    {"incr", (PyCFunction)Counter_incr, METH_NOARGS, "increment, return value"},
    {"__reversed__", (PyCFunction)Counter_reversed, METH_NOARGS, "Return a reverse iterator."},
    {NULL, NULL, 0, NULL}
};

static PyGetSetDef Counter_getset[] = {
    {"value", Counter_get_value, Counter_set_value, "counter value", NULL},
    {NULL, NULL, NULL, NULL, NULL}
};

static PyType_Slot Counter_slots[] = {
    {Py_tp_methods, Counter_methods},
    {Py_tp_getset, Counter_getset},
    {Py_bf_getbuffer, (void *)Counter_getbuffer},
    {Py_tp_iter, (void *)Counter_iter},
    {Py_tp_iternext, (void *)Counter_iternext},
    {0, NULL}
};

static PyType_Spec Counter_spec = {
    "_shimtest.Counter",
    sizeof(CounterObject),
    0,
    Py_TPFLAGS_DEFAULT,
    Counter_slots
};

static PyObject *CounterType;  /* created in shimtest_exec */

static PyObject *
test_make_counter(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    if (!CounterType) {
        PyErr_SetString(PyExc_RuntimeError, "Counter type not initialized");
        return NULL;
    }
    PyObject *obj = PyType_GenericNew((PyTypeObject *)CounterType, NULL, NULL);
    if (!obj) return NULL;
    strcpy(((CounterObject *)obj)->text, "counter!");
    return obj;
}

static PyObject *
test_counter_text(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_counter_text expected 1 arg, got %zd", nargs);
        return NULL;
    }
    /* arg is the counter's C address as an int */
    PyObject *obj = (PyObject *)(intptr_t)PyLong_AsSsize_t(args[0]);
    Py_buffer view;
    if (PyObject_GetBuffer(obj, &view, PyBUF_SIMPLE) < 0)
        return NULL;
    PyObject *result = PyUnicode_FromStringAndSize((const char *)view.buf, view.len);
    PyBuffer_Release(&view);
    return result;
}

/* ------------------------------------------------------------------ */
/* test_asutf8_at(addr) -> PyUnicode_AsUTF8 on a RAW address           */
/*                                                                     */
/* Deliberately unsafe, and test-only: it is the seam a Smalltalk test  */
/* needs to hand PyUnicode_AsUTF8 a pointer that is NOT a live Grail    */
/* wrapper.  Every ordinary route through the shim wraps its argument   */
/* first, so there is no other way to reach the guard that refuses a    */
/* dead wrapper -- the condition the nightly CPython run hits in        */
/* test.test_re (SHIM-BADPTR / "a UndefinedObject does not understand   */
/* #'encodeAsUTF8'") and that no arm64 Darwin run reproduces.  Same     */
/* shape as test_counter_text above, which also takes a C address.     */
/* ------------------------------------------------------------------ */

static PyObject *
test_asutf8_at(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_asutf8_at expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyObject *obj = (PyObject *)(intptr_t)PyLong_AsSsize_t(args[0]);
    const char *s = PyUnicode_AsUTF8(obj);
    if (!s) return NULL;
    return PyUnicode_FromString(s);
}

/* ------------------------------------------------------------------ */
/* test_list_append_refcount(obj) -> the refcount DELTA PyList_Append   */
/* produced on obj.                                                     */
/*                                                                      */
/* PyList_New answers a REAL-LAYOUT ShimListObject whose ob_item holds   */
/* raw PyObject*.  For a Grail-backed item that raw pointer is the only  */
/* thing the C side has, and CPythonShim>>sweep drops the Smalltalk map  */
/* entry -- the wrapper's only strong reference -- as soon as the        */
/* refcount reaches 0.  Callers append and then release their own        */
/* reference (sre.c's pattern_subx does exactly that), so the append     */
/* MUST take one of its own or every element of the list sits at         */
/* refcount 0 while the list still points at it.  Answering 1 is the     */
/* regression test for ReTests.test_large_subn.                          */
/* ------------------------------------------------------------------ */

static PyObject *
test_list_append_refcount(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError,
                     "test_list_append_refcount expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyObject *list = PyList_New(0);
    if (!list) return NULL;
    Py_ssize_t before = args[0]->ob_refcnt;
    if (PyList_Append(list, args[0]) < 0) return NULL;
    Py_ssize_t after = args[0]->ob_refcnt;
    /* Read it back too: the pointer the list hands out must be the one that
       went in, which is what makes the refcount the thing keeping it alive. */
    if (PyList_GetItem(list, 0) != args[0]) {
        PyErr_SetString(PyExc_RuntimeError,
                        "PyList_GetItem did not answer the appended pointer");
        return NULL;
    }
    return PyLong_FromSsize_t(after - before);
}

/* ------------------------------------------------------------------ */
/* test_heap_type_base() — FromSpecWithBases(spec, PyLong_Type):       */
/* instance must pass PyLong_Check via inherited subclass flag.        */
/* ------------------------------------------------------------------ */

static PyObject *
test_heap_type_base(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    static PyType_Slot IntLike_slots[] = { {0, NULL} };
    static PyType_Spec IntLike_spec = {
        "_shimtest.IntLike", sizeof(PyObject), 0, Py_TPFLAGS_DEFAULT,
        IntLike_slots
    };
    PyObject *type = PyType_FromSpecWithBases(&IntLike_spec,
                                              (PyObject *)&PyLong_Type);
    if (!type) return NULL;
    PyObject *inst = PyType_GenericNew((PyTypeObject *)type, NULL, NULL);
    if (!inst) return NULL;
    int ok = PyLong_Check(inst) &&
             (((PyTypeObject *)type)->tp_base == &PyLong_Type);
    PyObject_GC_Del(inst);
    return PyLong_FromSsize_t(ok);
}

/* ------------------------------------------------------------------ */
/* test_slice_roundtrip(start, stop, step) -> [start, stop, step]      */
/* via PySlice_New + PySlice_Unpack                                    */
/* ------------------------------------------------------------------ */

static PyObject *
test_slice_roundtrip(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_slice_roundtrip expected 3 args, got %zd", nargs);
        return NULL;
    }
    PyObject *sl = PySlice_New(args[0], args[1], args[2]);
    if (!sl) return NULL;
    Py_ssize_t start, stop, step;
    if (PySlice_Unpack(sl, &start, &stop, &step) < 0)
        return NULL;
    PyObject *list = PyList_New(0);
    PyList_Append(list, PyLong_FromSsize_t(start));
    PyList_Append(list, PyLong_FromSsize_t(stop));
    PyList_Append(list, PyLong_FromSsize_t(step));
    return list;
}

/* ------------------------------------------------------------------ */
/* test_slice_defaults() -> 1 when slice(None,None,None) unpacks to    */
/* CPython defaults (0, PY_SSIZE_T_MAX, 1)                             */
/* ------------------------------------------------------------------ */

static PyObject *
test_slice_defaults(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    PyObject *sl = PySlice_New(NULL, NULL, NULL);
    if (!sl) return NULL;
    Py_ssize_t start, stop, step;
    if (PySlice_Unpack(sl, &start, &stop, &step) < 0)
        return NULL;
    int ok = (start == 0) && (stop == PY_SSIZE_T_MAX) && (step == 1);
    return PyLong_FromSsize_t(ok);
}

/* ------------------------------------------------------------------ */
/* test_set_roundtrip(item) -> the set, after New/Add/Contains checks  */
/* ------------------------------------------------------------------ */

static PyObject *
test_set_roundtrip(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_set_roundtrip expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyObject *set = PySet_New(NULL);
    if (!set) return NULL;
    if (PySet_Add(set, args[0]) < 0) return NULL;
    if (PySet_Add(set, args[0]) < 0) return NULL;  /* dup is a no-op */
    if (PySet_Contains(set, args[0]) != 1) {
        PyErr_SetString(PyExc_RuntimeError, "PySet_Contains failed");
        return NULL;
    }
    if (PySet_Size(set) != 1) {
        PyErr_SetString(PyExc_RuntimeError, "PySet_Size != 1");
        return NULL;
    }
    if (!PySet_Check(set)) {
        PyErr_SetString(PyExc_RuntimeError, "PySet_Check failed");
        return NULL;
    }
    return set;
}

/* ------------------------------------------------------------------ */
/* test_bytearray(b) -> bytearray copy of the bytes argument           */
/* ------------------------------------------------------------------ */

static PyObject *
test_bytearray(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_bytearray expected 1 arg, got %zd", nargs);
        return NULL;
    }
    char *data = PyBytes_AsString(args[0]);
    Py_ssize_t len = PyBytes_Size(args[0]);
    PyObject *ba = PyByteArray_FromStringAndSize(data, len);
    if (!ba) return NULL;
    if (!PyByteArray_Check(ba)) {
        PyErr_SetString(PyExc_RuntimeError, "PyByteArray_Check failed");
        return NULL;
    }
    return ba;
}

/* ------------------------------------------------------------------ */
/* test_from_format(obj) -> "repr=<%R> str=<%S> n=42"                  */
/* ------------------------------------------------------------------ */

static PyObject *
test_from_format(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_from_format expected 1 arg, got %zd", nargs);
        return NULL;
    }
    return PyUnicode_FromFormat("repr=<%R> str=<%S> n=%d", args[0], args[0], 42);
}

/* ------------------------------------------------------------------ */
/* Module definition                                                   */
/* ------------------------------------------------------------------ */

/* ------------------------------------------------------------------ */
/* Phase 6 (docs/Support_Pydantic.md): API a PyO3 wheel reaches that  */
/* the shim answered wrongly.                                          */
/* ------------------------------------------------------------------ */

/* test_vectorcall_method(obj, name, arg) -> obj.name(arg), through
   PyObject_VectorcallMethod -- a stub answering NULL with no error set,
   until pydantic_core called a model's model_post_init through it. */
static PyObject *
test_vectorcall_method(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_vectorcall_method expected 3 args, got %zd", nargs);
        return NULL;
    }
    PyObject *vargs[2] = { args[0], args[2] };
    return PyObject_VectorcallMethod(args[1], vargs, 2, NULL);
}

/* test_set_type(obj) -> 1 set, 2 frozenset, 0 neither -- the INLINE
   compare pyo3-ffi makes for PySet_Check / PyFrozenSet_Check. */
static PyObject *
test_set_type(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_set_type expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyTypeObject *t = Py_TYPE(args[0]);
    if (t == &PySet_Type || PyType_IsSubtype(t, &PySet_Type)) return PyLong_FromSsize_t(1);
    if (t == &PyFrozenSet_Type || PyType_IsSubtype(t, &PyFrozenSet_Type)) return PyLong_FromSsize_t(2);
    return PyLong_FromSsize_t(0);
}

/* test_as_long(obj) -> PyLong_AsLong(obj), or the string "TypeError" when
   that raised TypeError, as CPython's does for a str. */
static PyObject *
test_as_long(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_as_long expected 1 arg, got %zd", nargs);
        return NULL;
    }
    long v = PyLong_AsLong(args[0]);
    if (v == -1 && PyErr_Occurred()) {
        if (!PyErr_ExceptionMatches(PyExc_TypeError)) return NULL;
        PyErr_Clear();
        return PyUnicode_FromString("TypeError");
    }
    return PyLong_FromLong(v);
}

/* test_counter_type() -> the C-defined _shimtest.Counter TYPE itself, which
   reaches Grail as a foreign proxy -- for isinstance / issubclass / type()
   against a wheel's own class (FastAPI Phase 3: pydantic_core's
   PydanticUndefinedType). */
static PyObject *
test_counter_type(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    if (!CounterType) {
        PyErr_SetString(PyExc_RuntimeError, "Counter type not initialized");
        return NULL;
    }
    Py_INCREF(CounterType);
    return CounterType;
}

/* test_as_double(obj) -> PyFloat_AsDouble(obj), or the name of the exception
   it raised ("TypeError" / "OverflowError").  pydantic_core asks for a float
   from every member of a union it tries -- a dict, a bool, an int beyond 64
   bits -- and expects CPython's answers. */
static PyObject *
test_as_double(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_as_double expected 1 arg, got %zd", nargs);
        return NULL;
    }
    double v = PyFloat_AsDouble(args[0]);
    if (v == -1.0 && PyErr_Occurred()) {
        const char *name = PyErr_ExceptionMatches(PyExc_OverflowError) ? "OverflowError"
                         : PyErr_ExceptionMatches(PyExc_TypeError) ? "TypeError" : NULL;
        if (name == NULL) return NULL;
        PyErr_Clear();
        return PyUnicode_FromString(name);
    }
    return PyFloat_FromDouble(v);
}

/* test_dict_copy_del(d, key) -> a PyDict_Copy of d with key deleted from
   the copy by PyDict_DelItem.  On an instance's __dict__ view both used to
   fail: the copy was a second view of the same instance, and the view had
   no removeKey:. */
static PyObject *
test_dict_copy_del(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_dict_copy_del expected 2 args, got %zd", nargs);
        return NULL;
    }
    PyObject *copy = PyDict_Copy(args[0]);
    if (copy == NULL) return NULL;
    if (PyDict_DelItem(copy, args[1]) < 0) return NULL;
    return copy;
}

/* test_type_check(obj, type) -> PyObject_TypeCheck(obj, type), the inline
   ``Py_TYPE(o) == t || PyType_IsSubtype(Py_TYPE(o), t)'' a wheel makes. */
static PyObject *
test_type_check(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_type_check expected 2 args, got %zd", nargs);
        return NULL;
    }
    PyTypeObject *t = (PyTypeObject *)args[1];
    if (Py_TYPE(args[0]) == t || PyType_IsSubtype(Py_TYPE(args[0]), t)) Py_RETURN_TRUE;
    Py_RETURN_FALSE;
}

/* test_dict_next(a, b) -> [ka1, va1, kb1, vb1, ka2, ...]: both dicts walked
   with PyDict_Next IN LOCKSTEP, which the shim's snapshot of a walk (one
   fetch at pos 0, then served from C) has to keep apart. */
static PyObject *
test_dict_next(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_dict_next expected 2 args, got %zd", nargs);
        return NULL;
    }
    PyObject *out = PyList_New(0);
    if (out == NULL) return NULL;
    Py_ssize_t pa = 0, pb = 0;
    PyObject *k, *v;
    int more_a = 1, more_b = 1;
    while (more_a || more_b) {
        if (more_a && (more_a = PyDict_Next(args[0], &pa, &k, &v))) {
            PyList_Append(out, k);
            PyList_Append(out, v);
        }
        if (more_b && (more_b = PyDict_Next(args[1], &pb, &k, &v))) {
            PyList_Append(out, k);
            PyList_Append(out, v);
        }
    }
    return out;
}

/* test_import_refcount(name, n): import `name` n times the way PyO3 does --
   PyImport_ImportModule for a NEW reference, Py_DECREF when done -- and
   answer the module's refcount afterwards.  The shim's import cache used to
   hand out its pointer uncounted and hold none itself, so this fell to zero
   and below; CPythonShim>>sweep then freed the module's wrapper while the
   cache still pointed at it (docs/Support_FastAPI.md, Phase 5). */
PyObject *PyImport_ImportModule(const char *name);   /* the shim's; not in cpython.h */

static PyObject *
test_import_refcount(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_import_refcount expected 2 args, got %zd", nargs);
        return NULL;
    }
    const char *name = PyUnicode_AsUTF8(args[0]);
    if (name == NULL) return NULL;
    long n = PyLong_AsLong(args[1]);
    if (n == -1 && PyErr_Occurred()) return NULL;
    PyObject *m = NULL;
    for (long i = 0; i < n; i++) {
        m = PyImport_ImportModule(name);
        if (m == NULL) return NULL;
        Py_DECREF(m);
    }
    return PyLong_FromSsize_t(m == NULL ? 0 : m->ob_refcnt);
}

/* test_heap_exception_matches() -> "ValueError:1 Exception:1 TypeError:0".
   A wheel's own exception type -- built as PyO3 builds pydantic_core's
   ValidationError, a heap type over ValueError -- must match its bases in
   PyErr_GivenExceptionMatches.  It matched nothing, so convert_err took a
   ValidationError a wrap validator let through for an internal error, and a
   union did not try its next member (docs/Support_FastAPI.md, Phase 6). */
static PyObject *
test_heap_exception_matches(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    static PyType_Slot Err_slots[] = { {0, NULL} };
    static PyType_Spec Err_spec = {
        "_shimtest.HeapValueError", 0, 0, Py_TPFLAGS_DEFAULT | Py_TPFLAGS_BASETYPE,
        Err_slots
    };
    PyObject *type = PyType_FromSpecWithBases(&Err_spec, PyExc_ValueError);
    if (!type) return NULL;
    char out[128];
    snprintf(out, sizeof out, "ValueError:%d Exception:%d TypeError:%d",
             PyErr_GivenExceptionMatches(type, PyExc_ValueError),
             PyErr_GivenExceptionMatches(type, PyExc_Exception),
             PyErr_GivenExceptionMatches(type, PyExc_TypeError));
    return PyUnicode_FromString(out);
}

/* test_dict_unhashable(d, bad, good) -> a report of each dict lookup on an
   UNHASHABLE key `bad', then one on a present key `good'.  pydantic_core's
   Literal validator looks every input up in a dict and takes the TypeError
   as a miss.  PyDict_GetItem left that error PENDING rather than dropping
   it, PyDict_GetItemRef answered "absent" on top of it, and the next
   unrelated call reported the stale TypeError: PyO3 unwound mid-validation
   into a Rust ``capacity overflow'' panic (docs/Support_FastAPI.md,
   Phase 6).  CPython's answer is
   "GetItem:NULL+none Ref:-1+TypeError WithError:NULL+TypeError
    Contains:-1+TypeError Preserved:yes Good:1+none". */
int PyDict_GetItemRef(PyObject *mp, PyObject *key, PyObject **result);  /* the shim's */

static const char *err_name(void) {
    if (!PyErr_Occurred()) return "none";
    const char *n = PyErr_ExceptionMatches(PyExc_TypeError) ? "TypeError" : "other";
    PyErr_Clear();
    return n;
}

static PyObject *
test_dict_unhashable(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_dict_unhashable expected 3 args, got %zd", nargs);
        return NULL;
    }
    PyObject *d = args[0], *bad = args[1], *good = args[2], *r = NULL;
    char out[512];
    const char *e1, *e2, *e3, *e4, *e6;
    PyObject *v1 = PyDict_GetItem(d, bad);
    e1 = err_name();
    int r2 = PyDict_GetItemRef(d, bad, &r);
    e2 = err_name();
    PyObject *v3 = PyDict_GetItemWithError(d, bad);
    e3 = err_name();
    int r4 = PyDict_Contains(d, bad);
    e4 = err_name();
    /* An error already set survives the suppressing lookup. */
    PyErr_SetString(PyExc_ValueError, "kept");
    (void)PyDict_GetItem(d, bad);
    int kept = PyErr_ExceptionMatches(PyExc_ValueError);
    PyErr_Clear();
    int r6 = PyDict_GetItemRef(d, good, &r);
    e6 = err_name();
    if (r6 > 0) Py_DECREF(r);
    snprintf(out, sizeof out,
             "GetItem:%s+%s Ref:%d+%s WithError:%s+%s Contains:%d+%s Preserved:%s Good:%d+%s",
             v1 ? "found" : "NULL", e1, r2, e2, v3 ? "found" : "NULL", e3,
             r4, e4, kept ? "yes" : "no", r6, e6);
    return PyUnicode_FromString(out);
}

/* test_u128(n) -> n, taken apart and rebuilt as PyO3's abi3 build does
   for a 128-bit int: PyLong_AsUnsignedLongLongMask for the low half,
   PyNumber_Rshift + PyLong_AsUnsignedLongLong for the high half, then
   PyLong_FromUnsignedLongLong / PyNumber_Lshift / PyNumber_Or to rebuild. */
static PyObject *
test_u128(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_u128 expected 1 arg, got %zd", nargs);
        return NULL;
    }
    unsigned long long lo = PyLong_AsUnsignedLongLongMask(args[0]);
    if (lo == (unsigned long long)-1 && PyErr_Occurred()) return NULL;
    PyObject *sixty4 = PyLong_FromSsize_t(64);
    PyObject *shifted = PyNumber_Rshift(args[0], sixty4);
    if (shifted == NULL) return NULL;
    unsigned long long hi = PyLong_AsUnsignedLongLong(shifted);
    if (hi == (unsigned long long)-1 && PyErr_Occurred()) return NULL;
    PyObject *hi_o = PyLong_FromUnsignedLongLong(hi);
    PyObject *lo_o = PyLong_FromUnsignedLongLong(lo);
    if (hi_o == NULL || lo_o == NULL) return NULL;
    PyObject *up = PyNumber_Lshift(hi_o, sixty4);
    if (up == NULL) return NULL;
    return PyNumber_Or(up, lo_o);
}

/* ---- numpy stage 1 (docs/Shim_NumPy.md): one check per shim fix ---- */

extern PyObject *PyComplex_FromDoubles(double real, double imag);
extern double PyComplex_RealAsDouble(PyObject *op);
extern double PyComplex_ImagAsDouble(PyObject *op);
extern PyObject *PyUnicode_AsUTF8String(PyObject *unicode);
extern int PyCapsule_CheckExact(PyObject *op);
extern PyTypeObject PyCapsule_Type;
extern PyTypeObject PyMethodDescr_Type;

/* The name of the pending error, cleared -- or NULL to propagate it. */
static PyObject *
pending_error_name(void) {
    const char *name = PyErr_ExceptionMatches(PyExc_TypeError) ? "TypeError"
                     : PyErr_ExceptionMatches(PyExc_AttributeError) ? "AttributeError"
                     : NULL;
    if (name == NULL) return NULL;
    PyErr_Clear();
    return PyUnicode_FromString(name);
}

/* test_bytes_as_string(obj) -> len(obj) for bytes, 'TypeError' otherwise.
   numpy depends on the refusal (string_to_long_double). */
static PyObject *
test_bytes_as_string(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_bytes_as_string expected 1 arg, got %zd", nargs);
        return NULL;
    }
    char *s = PyBytes_AsString(args[0]);
    if (s == NULL) return pending_error_name();
    return PyLong_FromSsize_t(PyBytes_Size(args[0]));
}

/* test_build_value_separators() -> Py_BuildValue("{s, [(i), (i, i)]}") --
   ", " between a dict's key and value, as numpy's init writes it. */
static PyObject *
test_build_value_separators(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    return Py_BuildValue("{s, [(i), (i, i)]}", "k", 1, 2, 3);
}

/* test_capsule_exact() -> 1 when a capsule the shim made passes BOTH the
   function and a wheel's inlined check (ob_type == &PyCapsule_Type). */
static PyObject *
test_capsule_exact(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    static int payload = 3;
    PyObject *cap = PyCapsule_New(&payload, "shimtest.exact", NULL);
    if (cap == NULL) return NULL;
    return PyLong_FromLong(PyCapsule_CheckExact(cap) && Py_TYPE(cap) == &PyCapsule_Type);
}

/* test_unicode_from_object(obj) -> obj for a str, 'TypeError' otherwise. */
static PyObject *
test_unicode_from_object(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_unicode_from_object expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyObject *r = PyUnicode_FromObject(args[0]);
    return r ? r : pending_error_name();
}

/* test_dict_setdefault_ref(d, key, default) -> (code, value now in d). */
static PyObject *
test_dict_setdefault_ref(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 3) {
        PyErr_Format(PyExc_TypeError, "test_dict_setdefault_ref expected 3 args, got %zd", nargs);
        return NULL;
    }
    PyObject *value = NULL;
    int code = PyDict_SetDefaultRef(args[0], args[1], args[2], &value);
    if (code < 0) return NULL;
    return Py_BuildValue("(iO)", code, value);
}

/* test_complex_parts(re, im) -> (real, imag) of PyComplex_FromDoubles(re, im),
   read back with PyComplex_RealAsDouble / ImagAsDouble. */
static PyObject *
test_complex_parts(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 2) {
        PyErr_Format(PyExc_TypeError, "test_complex_parts expected 2 args, got %zd", nargs);
        return NULL;
    }
    PyObject *z = PyComplex_FromDoubles(PyFloat_AsDouble(args[0]), PyFloat_AsDouble(args[1]));
    if (z == NULL) return NULL;
    double re = PyComplex_RealAsDouble(z);
    double im = PyComplex_ImagAsDouble(z);
    if (PyErr_Occurred()) return NULL;
    return Py_BuildValue("(dd)", re, im);
}

/* test_utf8_string(s) -> PyUnicode_AsUTF8String(s), bytes. */
static PyObject *
test_utf8_string(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_utf8_string expected 1 arg, got %zd", nargs);
        return NULL;
    }
    return PyUnicode_AsUTF8String(args[0]);
}

/* test_module_dict_attr() -> getattr(_shimtest, 'DICT_ONLY'), a name the exec
   slot stored ONLY in PyModule_GetDict -- as numpy stores its ufuncs. */
static PyObject *
test_module_dict_attr(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)args; (void)nargs;
    return PyObject_GetAttrString(module, "DICT_ONLY");
}

/* test_real_tuple_roundtrip(d) -> 1 when a tuple stored in d comes back as
   the SAME object, readable with an inlined PyTuple_GET_ITEM (ob_item at
   offset 32 in 3.14).  numpy keeps its ufunc loop infos this way. */
static PyObject *
test_real_tuple_roundtrip(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module;
    if (nargs != 1) {
        PyErr_Format(PyExc_TypeError, "test_real_tuple_roundtrip expected 1 arg, got %zd", nargs);
        return NULL;
    }
    PyObject *t = PyTuple_New(2);
    if (t == NULL) return NULL;
    PyTuple_SetItem(t, 0, PyLong_FromLong(10));
    PyTuple_SetItem(t, 1, PyLong_FromLong(20));
    if (PyDict_SetItemString(args[0], "info", t) < 0) return NULL;
    PyObject *back = PyDict_GetItemString(args[0], "info");
    if (back == NULL) return PyLong_FromLong(0);
    PyObject *second = ((PyObject **)((char *)back + 32))[1];
    return PyLong_FromLong(back == t && second != NULL && PyLong_AsLong(second) == 20);
}

/* A static type, readied by the shim but not created by it: what a prebuilt
   wheel's own types look like (numpy's PyArray_Type). */
static PyObject *descrprobe_meth(PyObject *self, PyObject *unused) {
    (void)self; (void)unused;
    return PyLong_FromLong(5);
}
static PyObject *descrprobe_get(PyObject *self, void *closure) {
    (void)self; (void)closure;
    return PyLong_FromLong(6);
}
static PyMethodDef descrprobe_methods[] = {
    {"meth", descrprobe_meth, METH_NOARGS, NULL},
    {NULL, NULL, 0, NULL}
};
static PyGetSetDef descrprobe_getset[] = {
    {"prop", descrprobe_get, NULL, NULL, NULL},
    {NULL, NULL, NULL, NULL, NULL}
};
static PyTypeObject DescrProbe_Type;

/* test_type_descriptors() -> a bitmask: 1 the method read off the TYPE is an
   object, 2 a second read is the same object, 4 it is a method_descriptor,
   8 the property read off the type is an object, 16 PyCallable_Check says
   the descriptor is callable. */
static PyObject *
test_type_descriptors(PyObject *module, PyObject *const *args, Py_ssize_t nargs) {
    (void)module; (void)args; (void)nargs;
    if (DescrProbe_Type.tp_name == NULL) {
        DescrProbe_Type.tp_name = "_shimtest.DescrProbe";
        DescrProbe_Type.tp_basicsize = sizeof(PyObject);
        DescrProbe_Type.tp_flags = Py_TPFLAGS_DEFAULT;
        DescrProbe_Type.tp_methods = descrprobe_methods;
        DescrProbe_Type.tp_getset = descrprobe_getset;
        if (PyType_Ready(&DescrProbe_Type) < 0) return NULL;
    }
    long bits = 0;
    PyObject *m1 = PyObject_GetAttrString((PyObject *)&DescrProbe_Type, "meth");
    if (m1 == NULL) return NULL;
    PyObject *m2 = PyObject_GetAttrString((PyObject *)&DescrProbe_Type, "meth");
    if (m2 == NULL) return NULL;
    PyObject *p = PyObject_GetAttrString((PyObject *)&DescrProbe_Type, "prop");
    if (p == NULL) return NULL;
    bits |= 1;
    if (m1 == m2) bits |= 2;
    if (Py_TYPE(m1) == &PyMethodDescr_Type) bits |= 4;
    bits |= 8;
    if (PyCallable_Check(m1)) bits |= 16;
    return PyLong_FromLong(bits);
}

static PyMethodDef shimtest_methods[] = {
    {"test_kwargs", (PyCFunction)(void *)test_kwargs,
     METH_FASTCALL | METH_KEYWORDS, "test_kwargs(*a, x=0, y=0) -> sum"},
    {"test_kwargs_dict", (PyCFunction)(void *)test_kwargs_dict,
     METH_VARARGS | METH_KEYWORDS, "test_kwargs_dict(**kw) -> kw['key']"},
    {"test_make_counter", (PyCFunction)(void *)test_make_counter,
     METH_FASTCALL, "test_make_counter() -> new Counter (C ptr)"},
    {"test_counter_text", (PyCFunction)(void *)test_counter_text,
     METH_FASTCALL, "test_counter_text(addr) -> buffer contents"},
    {"test_asutf8_at", (PyCFunction)(void *)test_asutf8_at,
     METH_FASTCALL, "test_asutf8_at(addr) -> PyUnicode_AsUTF8 on a raw address"},
    {"test_list_append_refcount", (PyCFunction)(void *)test_list_append_refcount,
     METH_FASTCALL, "test_list_append_refcount(obj) -> refcount delta (must be 1)"},
    {"test_heap_type_base", (PyCFunction)(void *)test_heap_type_base,
     METH_FASTCALL, "test_heap_type_base() -> 1 if ok"},
    {"test_slice_roundtrip", (PyCFunction)(void *)test_slice_roundtrip,
     METH_FASTCALL, "test_slice_roundtrip(a, b, c) -> [start, stop, step]"},
    {"test_slice_defaults", (PyCFunction)(void *)test_slice_defaults,
     METH_FASTCALL, "test_slice_defaults() -> 1 if ok"},
    {"test_set_roundtrip", (PyCFunction)(void *)test_set_roundtrip,
     METH_FASTCALL, "test_set_roundtrip(item) -> set"},
    {"test_bytearray", (PyCFunction)(void *)test_bytearray,
     METH_FASTCALL, "test_bytearray(b) -> bytearray"},
    {"test_from_format", (PyCFunction)(void *)test_from_format,
     METH_FASTCALL, "test_from_format(obj) -> formatted string"},
    {"test_call_one", (PyCFunction)(void *)test_call_one,
     METH_FASTCALL, "test_call_one(f, x) -> f(x)"},
    {"test_call_noargs", (PyCFunction)(void *)test_call_noargs,
     METH_FASTCALL, "test_call_noargs(f) -> f()"},
    {"test_obj_getitem", (PyCFunction)(void *)test_obj_getitem,
     METH_FASTCALL, "test_obj_getitem(obj, key) -> obj[key]"},
    {"test_obj_setitem", (PyCFunction)(void *)test_obj_setitem,
     METH_FASTCALL, "test_obj_setitem(obj, key, value) -> None"},
    {"test_setattr", (PyCFunction)(void *)test_setattr,
     METH_FASTCALL, "test_setattr(obj, name, value) -> None"},
    {"test_richcompare_obj", (PyCFunction)(void *)test_richcompare_obj,
     METH_FASTCALL, "test_richcompare_obj(a, b, op) -> object"},
    {"test_seq_getitem", (PyCFunction)(void *)test_seq_getitem,
     METH_FASTCALL, "test_seq_getitem(seq, i) -> seq[i]"},
    {"test_import_attr", (PyCFunction)(void *)test_import_attr,
     METH_FASTCALL, "test_import_attr(mod, attr) -> value"},
    {"test_iter_sum", (PyCFunction)(void *)test_iter_sum,
     METH_FASTCALL, "test_iter_sum(iterable) -> sum"},
    {"test_is_true", (PyCFunction)(void *)test_is_true,
     METH_FASTCALL, "test_is_true(obj) -> 0/1"},
    {"test_long_check", (PyCFunction)(void *)test_long_check,
     METH_FASTCALL, "test_long_check(obj) -> 0/1"},
    {"test_slice_adjust", (PyCFunction)(void *)test_slice_adjust,
     METH_FASTCALL, "test_slice_adjust(len, start, stop, step) -> [count, start, stop]"},
    {"test_generic_new", (PyCFunction)(void *)test_generic_new,
     METH_FASTCALL, "test_generic_new() -> 1 if ok"},
    {"test_parse_tuple", (PyCFunction)(void *)test_parse_tuple,
     METH_FASTCALL, "test_parse_tuple(s, n, d) -> len(s)+n+d"},
    {"test_build_value", (PyCFunction)(void *)test_build_value,
     METH_FASTCALL, "test_build_value(n, s) -> (n+1, s, [n, n])"},
    {"test_getattr_obj", (PyCFunction)(void *)test_getattr_obj,
     METH_FASTCALL, "test_getattr_obj(obj, name) -> attr"},
    {"test_long64", (PyCFunction)(void *)test_long64,
     METH_FASTCALL, "test_long64(n) -> n*2 via long long"},
    {"test_utf8_size", (PyCFunction)(void *)test_utf8_size,
     METH_FASTCALL, "test_utf8_size(s) -> UTF-8 byte length"},
    {"test_unicode_concat", (PyCFunction)(void *)test_unicode_concat,
     METH_FASTCALL, "test_unicode_concat(a, b) -> a + b"},
    {"test_dict_keys", (PyCFunction)(void *)test_dict_keys,
     METH_FASTCALL, "test_dict_keys(d) -> list of keys"},
    {"test_dict_items_count", (PyCFunction)(void *)test_dict_items_count,
     METH_FASTCALL, "test_dict_items_count(d) -> len(d.items())"},
    {"test_dict_setdefault", (PyCFunction)(void *)test_dict_setdefault,
     METH_FASTCALL, "test_dict_setdefault(d, k, v) -> value"},
    {"test_dict_merge", (PyCFunction)(void *)test_dict_merge,
     METH_FASTCALL, "test_dict_merge(a, b, override) -> None"},
    {"test_dict_clear", (PyCFunction)(void *)test_dict_clear,
     METH_FASTCALL, "test_dict_clear(d) -> 0"},
    {"test_list_slice", (PyCFunction)(void *)test_list_slice,
     METH_FASTCALL, "test_list_slice(list, lo, hi) -> list[lo:hi]"},
    {"test_list_sort", (PyCFunction)(void *)test_list_sort,
     METH_FASTCALL, "test_list_sort(list) -> None (in place)"},
    {"test_list_reverse", (PyCFunction)(void *)test_list_reverse,
     METH_FASTCALL, "test_list_reverse(list) -> None (in place)"},
    {"test_list_astuple", (PyCFunction)(void *)test_list_astuple,
     METH_FASTCALL, "test_list_astuple(list) -> tuple"},
    {"test_tuple_slice", (PyCFunction)(void *)test_tuple_slice,
     METH_FASTCALL, "test_tuple_slice(t, lo, hi) -> t[lo:hi]"},
    {"test_seq_contains", (PyCFunction)(void *)test_seq_contains,
     METH_FASTCALL, "test_seq_contains(seq, item) -> 0/1"},
    {"test_capsule_roundtrip", (PyCFunction)(void *)test_capsule_roundtrip,
     METH_FASTCALL, "test_capsule_roundtrip() -> 1 if ok"},
    {"test_new_exception", (PyCFunction)(void *)test_new_exception,
     METH_FASTCALL, "test_new_exception() -> raises CustomError"},
    {"test_exc_matches", (PyCFunction)(void *)test_exc_matches,
     METH_FASTCALL, "test_exc_matches() -> 1 if hierarchy matching works"},
    {"test_float", (PyCFunction)(void *)test_float,
     METH_FASTCALL, "test_float(x) -> x * 2.0"},
    {"test_int", (PyCFunction)(void *)test_int,
     METH_FASTCALL, "test_int(n) -> n + 1"},
    {"test_string_len", (PyCFunction)(void *)test_string_len,
     METH_FASTCALL, "test_string_len(s) -> len(s)"},
    {"test_list_sum", (PyCFunction)(void *)test_list_sum,
     METH_FASTCALL, "test_list_sum(n) -> sum of [1..n]"},
    {"test_list_modify", (PyCFunction)(void *)test_list_modify,
     METH_FASTCALL, "test_list_modify(list, val) -> new size"},
    {"test_bool_not", (PyCFunction)(void *)test_bool_not,
     METH_FASTCALL, "test_bool_not(x) -> not x"},
    {"test_none", (PyCFunction)(void *)test_none,
     METH_FASTCALL, "test_none() -> None"},
    {"test_error", (PyCFunction)(void *)test_error,
     METH_FASTCALL, "test_error() -> raises ValueError"},
    {"test_bytes_len", (PyCFunction)(void *)test_bytes_len,
     METH_FASTCALL, "test_bytes_len(b) -> len(b)"},
    {"test_list_insert", (PyCFunction)(void *)test_list_insert,
     METH_FASTCALL, "test_list_insert(list, idx, val) -> None"},
    {"test_dict_roundtrip", (PyCFunction)(void *)test_dict_roundtrip,
     METH_FASTCALL, "test_dict_roundtrip(key, value) -> value"},
    {"test_dict_string_key", (PyCFunction)(void *)test_dict_string_key,
     METH_FASTCALL, "test_dict_string_key(value) -> value"},
    {"test_dict_contains", (PyCFunction)(void *)test_dict_contains,
     METH_FASTCALL, "test_dict_contains(key) -> True"},
    {"test_dict_del", (PyCFunction)(void *)test_dict_del,
     METH_FASTCALL, "test_dict_del(key, value) -> 0"},
    {"test_silent_raise", (PyCFunction)(void *)test_silent_raise,
     METH_FASTCALL, "test_silent_raise(d, k) -> None (no GCI call after)"},
    {"test_erased_raise", (PyCFunction)(void *)test_erased_raise,
     METH_FASTCALL, "test_erased_raise(d, k) -> 42 (one GCI call after)"},
    {"test_unchecked_raise", (PyCFunction)(void *)test_unchecked_raise,
     METH_FASTCALL, "test_unchecked_raise(d, k) -> None (perform not checked)"},
    {"test_tuple_roundtrip", (PyCFunction)(void *)test_tuple_roundtrip,
     METH_FASTCALL, "test_tuple_roundtrip(a, b, c) -> b"},
    {"test_tuple_size", (PyCFunction)(void *)test_tuple_size,
     METH_FASTCALL, "test_tuple_size(n) -> n"},
    {"test_repr", (PyCFunction)(void *)test_repr,
     METH_FASTCALL, "test_repr(obj) -> repr(obj)"},
    {"test_str", (PyCFunction)(void *)test_str,
     METH_FASTCALL, "test_str(obj) -> str(obj)"},
    {"test_length", (PyCFunction)(void *)test_length,
     METH_FASTCALL, "test_length(obj) -> len(obj)"},
    {"test_getattr", (PyCFunction)(void *)test_getattr,
     METH_FASTCALL, "test_getattr(obj, name) -> getattr(obj, name)"},
    {"test_hasattr", (PyCFunction)(void *)test_hasattr,
     METH_FASTCALL, "test_hasattr(obj, name) -> hasattr(obj, name)"},
    {"test_type_checks", (PyCFunction)(void *)test_type_checks,
     METH_FASTCALL, "test_type_checks(obj) -> bitmask"},
    {"test_list_setitem", (PyCFunction)(void *)test_list_setitem,
     METH_FASTCALL, "test_list_setitem(list, idx, val) -> list[idx]"},
    {"test_string_roundtrip", (PyCFunction)(void *)test_string_roundtrip,
     METH_FASTCALL, "test_string_roundtrip(s) -> s"},
    {"test_bytes_roundtrip", (PyCFunction)(void *)test_bytes_roundtrip,
     METH_FASTCALL, "test_bytes_roundtrip(b) -> size"},
    {"test_error_format", (PyCFunction)(void *)test_error_format,
     METH_FASTCALL, "test_error_format(n) -> raises TypeError"},
    {"test_richcompare", (PyCFunction)(void *)test_richcompare,
     METH_FASTCALL, "test_richcompare(a, b, op) -> bool"},
    {"test_ob_type", (PyCFunction)(void *)test_ob_type,
     METH_FASTCALL, "test_ob_type(obj) -> tp_name string"},
    {"test_type_identity", (PyCFunction)(void *)test_type_identity,
     METH_FASTCALL, "test_type_identity(obj) -> int code"},
    {"test_tp_flags", (PyCFunction)(void *)test_tp_flags,
     METH_FASTCALL, "test_tp_flags(obj) -> tp_flags"},
    {"test_tp_base_name", (PyCFunction)(void *)test_tp_base_name,
     METH_FASTCALL, "test_tp_base_name(obj) -> base type name"},
    {"test_type_ready", (PyCFunction)(void *)test_type_ready,
     METH_FASTCALL, "test_type_ready() -> 2 if ok"},
    {"test_sizeof_type", (PyCFunction)(void *)test_sizeof_type,
     METH_FASTCALL, "test_sizeof_type() -> sizeof(PyTypeObject)"},
    {"test_vectorcall_method", (PyCFunction)(void *)test_vectorcall_method,
     METH_FASTCALL, "test_vectorcall_method(obj, name, arg) -> obj.name(arg)"},
    {"test_set_type", (PyCFunction)(void *)test_set_type,
     METH_FASTCALL, "test_set_type(obj) -> 1 set, 2 frozenset, 0 other"},
    {"test_as_long", (PyCFunction)(void *)test_as_long,
     METH_FASTCALL, "test_as_long(obj) -> PyLong_AsLong(obj) or 'TypeError'"},
    {"test_counter_type", (PyCFunction)(void *)test_counter_type,
     METH_FASTCALL, "test_counter_type() -> the _shimtest.Counter type"},
    {"test_as_double", (PyCFunction)(void *)test_as_double,
     METH_FASTCALL, "test_as_double(obj) -> PyFloat_AsDouble(obj) or the error name"},
    {"test_dict_copy_del", (PyCFunction)(void *)test_dict_copy_del,
     METH_FASTCALL, "test_dict_copy_del(d, key) -> copy of d without key"},
    {"test_type_check", (PyCFunction)(void *)test_type_check,
     METH_FASTCALL, "test_type_check(obj, type) -> PyObject_TypeCheck"},
    {"test_dict_next", (PyCFunction)(void *)test_dict_next,
     METH_FASTCALL, "test_dict_next(a, b) -> both walked in lockstep"},
    {"test_u128", (PyCFunction)(void *)test_u128,
     METH_FASTCALL, "test_u128(n) -> n via PyO3's abi3 128-bit path"},
    {"test_bytes_as_string", (PyCFunction)(void *)test_bytes_as_string,
     METH_FASTCALL, "test_bytes_as_string(obj) -> len or 'TypeError'"},
    {"test_build_value_separators", (PyCFunction)(void *)test_build_value_separators,
     METH_FASTCALL, "test_build_value_separators() -> {'k': [1, (2, 3)]}"},
    {"test_capsule_exact", (PyCFunction)(void *)test_capsule_exact,
     METH_FASTCALL, "test_capsule_exact() -> 1"},
    {"test_unicode_from_object", (PyCFunction)(void *)test_unicode_from_object,
     METH_FASTCALL, "test_unicode_from_object(obj) -> str or 'TypeError'"},
    {"test_dict_setdefault_ref", (PyCFunction)(void *)test_dict_setdefault_ref,
     METH_FASTCALL, "test_dict_setdefault_ref(d, k, v) -> (code, value)"},
    {"test_complex_parts", (PyCFunction)(void *)test_complex_parts,
     METH_FASTCALL, "test_complex_parts(re, im) -> (re, im)"},
    {"test_utf8_string", (PyCFunction)(void *)test_utf8_string,
     METH_FASTCALL, "test_utf8_string(s) -> bytes"},
    {"test_module_dict_attr", (PyCFunction)(void *)test_module_dict_attr,
     METH_FASTCALL, "test_module_dict_attr() -> 7"},
    {"test_real_tuple_roundtrip", (PyCFunction)(void *)test_real_tuple_roundtrip,
     METH_FASTCALL, "test_real_tuple_roundtrip(d) -> 1"},
    {"test_exception_beside_other_memory", (PyCFunction)(void *)test_exception_beside_other_memory,
     METH_FASTCALL, "test_exception_beside_other_memory(exc) -> str(exc), once for each thing beside it"},
    {"test_type_descriptors", (PyCFunction)(void *)test_type_descriptors,
     METH_FASTCALL, "test_type_descriptors() -> 31"},
    {"test_dict_unhashable", (PyCFunction)(void *)test_dict_unhashable,
     METH_FASTCALL, "test_dict_unhashable(d, bad, good) -> a report of lookups on an unhashable key"},
    {"test_iterate_counter", (PyCFunction)(void *)test_iterate_counter,
     METH_FASTCALL, "test_iterate_counter() -> a fresh Counter iterated from C"},
    {"test_heap_exception_matches", (PyCFunction)(void *)test_heap_exception_matches,
     METH_FASTCALL, "test_heap_exception_matches() -> a heap exception type matched against its bases"},
    {"test_import_refcount", (PyCFunction)(void *)test_import_refcount,
     METH_FASTCALL, "test_import_refcount(name, n) -> the module's refcount after n import/decref cycles"},
    {NULL, NULL, 0, NULL}
};

PyDoc_STRVAR(module_doc,
    "Test module for the CPython C API stand-in.");

/* Multi-phase init: register module-level constants so shimModuleAttrs
   export can be tested. The capsule is deliberately non-exportable (a
   C-only object) and must be skipped by the export. */
static int
shimtest_exec(PyObject *mod) {
    static int capsule_payload = 7;
    PyModule_AddIntConstant(mod, "MAGIC_INT", 42);
    PyModule_AddStringConstant(mod, "MAGIC_STR", "grail");
    PyModule_AddObjectRef(mod, "MAGIC_FLOAT", PyFloat_FromDouble(2.5));
    PyModule_AddObjectRef(mod, "SKIPPED_CAPSULE",
        PyCapsule_New(&capsule_payload, "shimtest.skipped", NULL));
    /* A name in the module __dict__ only, as numpy publishes its ufuncs. */
    PyDict_SetItemString(PyModule_GetDict(mod), "DICT_ONLY", PyLong_FromLong(7));
    /* Heap type for the typed-object tests (registered against this
       module so shimCallTyped finds it by short name "Counter"). */
    CounterType = PyType_FromModuleAndSpec(mod, &Counter_spec, NULL);
    if (!CounterType) return -1;
    return 0;
}

static PyModuleDef_Slot shimtest_slots[] = {
    {Py_mod_exec, (void *)shimtest_exec},
    {0, NULL}
};

static struct PyModuleDef _shimtestmodule = {
    PyModuleDef_HEAD_INIT,
    .m_name    = "_shimtest",
    .m_doc     = module_doc,
    .m_size    = -1,
    .m_methods = shimtest_methods,
    .m_slots   = shimtest_slots,
    .m_traverse = NULL,
    .m_clear    = NULL,
    .m_free     = NULL,
};

PyMODINIT_FUNC
PyInit__shimtest(void) {
    return PyModuleDef_Init(&_shimtestmodule);
}
