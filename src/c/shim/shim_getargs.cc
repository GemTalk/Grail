/* shim_getargs.cc — PyArg_Parse and its relatives.
 *
 * A port of CPython 3.14's Python/getargs.c: the same walk over the format
 * string, the same conversions, range checks and messages.  What stood in
 * cpython.cc before was two hand-written parsers, one for tuples and one for
 * keywords, that took fewer units, ignored a failed or out-of-range integer
 * conversion, and worded their errors on their own (#2699).
 *
 * Each converter answers NULL for success, or the text that says what the
 * argument must be.  That text goes to seterror(), which puts the function's
 * name and the argument's place before it; when an exception is already set,
 * seterror() leaves it alone, so a converter that raised answers any text.
 */
#include "cpython.h"
#include <limits.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern "C" {
/* Exported by the other shim files but not declared in cpython.h. */
typedef struct { double real, imag; } Py_complex;
Py_complex PyComplex_AsCComplex(PyObject *op);
PyObject *PyUnicode_AsEncodedString(PyObject *unicode, const char *encoding, const char *errors);
PyObject *PySequence_Tuple(PyObject *o);
int PyDict_GetItemStringRef(PyObject *dict, const char *key, PyObject **result);
int PyErr_WarnFormat(PyObject *category, Py_ssize_t stack_level, const char *format, ...);
int PyArg_VaParse(PyObject *args, const char *format, va_list va);
int PyArg_VaParseTupleAndKeywords(PyObject *args, PyObject *kwds, const char *format,
                                  char **kwlist, va_list va);
int PyArg_ParseTupleAndKeywords(PyObject *args, PyObject *kwds, const char *format,
                                char **kwlist, ...);
}

#define MSGBUF 256
#define MAX_LEVELS 32
#define END_OF_FORMAT(c) ((c) == '\0' || (c) == ';' || (c) == ':')

static const char *type_name(PyObject *o) {
    return o == Py_None ? "None"
        : o != NULL && Py_TYPE(o) != NULL && Py_TYPE(o)->tp_name != NULL ? Py_TYPE(o)->tp_name : "?";
}

/* ---- what to undo when a later argument fails ---- */

typedef int (*destr_t)(PyObject *, void *);
typedef struct { void *item; destr_t destructor; } cleanup_t;
typedef struct { cleanup_t *entries; int used, size; } cleanups_t;

static int cleanup_ptr(PyObject *self, void *ptr) {
    PyMem_Free(*(void **)ptr);
    *(void **)ptr = NULL;
    return 0;
}
static int cleanup_buffer(PyObject *self, void *ptr) {
    if (ptr != NULL) PyBuffer_Release((Py_buffer *)ptr);
    return 0;
}
static int add_cleanup(void *item, cleanups_t *c, destr_t destructor) {
    if (c->used == c->size) {
        int size = c->size ? c->size * 2 : 8;
        cleanup_t *more = (cleanup_t *)realloc(c->entries, (size_t)size * sizeof(cleanup_t));
        if (more == NULL) return -1;
        c->entries = more;
        c->size = size;
    }
    c->entries[c->used].item = item;
    c->entries[c->used].destructor = destructor;
    c->used++;
    return 0;
}
static int clean_return(int ok, cleanups_t *c) {
    if (!ok)
        for (int i = 0; i < c->used; i++) c->entries[i].destructor(NULL, c->entries[i].item);
    free(c->entries);
    return ok;
}

/* ---- errors ---- */

static void seterror(Py_ssize_t iarg, const char *msg, int *levels, const char *fname,
                     const char *message) {
    char buf[512];
    char *p = buf;
    if (PyErr_Occurred()) return;
    if (message == NULL) {
        if (fname != NULL) {
            snprintf(p, sizeof(buf), "%.200s() ", fname);
            p += strlen(p);
        }
        if (iarg != 0) {
            snprintf(p, sizeof(buf) - (size_t)(p - buf), "argument %zd", iarg);
            p += strlen(p);
            for (int i = 0; i < MAX_LEVELS && levels[i] > 0 && (int)(p - buf) < 220; i++) {
                snprintf(p, sizeof(buf) - (size_t)(p - buf), ", item %d", levels[i] - 1);
                p += strlen(p);
            }
        } else {
            snprintf(p, sizeof(buf) - (size_t)(p - buf), "argument");
            p += strlen(p);
        }
        snprintf(p, sizeof(buf) - (size_t)(p - buf), " %.256s", msg);
        message = buf;
    }
    PyErr_SetString(msg[0] == '(' ? PyExc_SystemError : PyExc_TypeError, message);
}

static const char *converterr(const char *expected, PyObject *arg, char *msgbuf) {
    if (expected[0] == '(')
        snprintf(msgbuf, MSGBUF, "%.100s", expected);
    else
        snprintf(msgbuf, MSGBUF, "must be %.50s, not %.50s", expected, type_name(arg));
    return msgbuf;
}

static const char *convertcharerr(const char *expected, const char *what, Py_ssize_t size,
                                  char *msgbuf) {
    snprintf(msgbuf, MSGBUF, "must be %.50s, not %.50s of length %zd", expected, what, size);
    return msgbuf;
}

/* ---- one argument ---- */

/* The bytes of a read-only object, for the units that hand out a bare
   pointer ('y', 'y#', 's#').  What can be resized or released under the
   pointer is refused, as CPython refuses an exporter that has a
   bf_releasebuffer: a bytearray, a memoryview, an array.array. */
static Py_ssize_t convertbuffer(PyObject *arg, const void **p, const char **errmsg) {
    *p = NULL;
    if (PyBytes_Check(arg)) {
        *p = PyBytes_AsString(arg);
        return *p == NULL ? -1 : PyBytes_Size(arg);
    }
    PyBufferProcs *pb = PyByteArray_Check(arg) ? NULL : Py_TYPE(arg)->tp_as_buffer;
    Py_buffer view;
    if (PyObject_GetBuffer(arg, &view, PyBUF_SIMPLE) != 0) {
        PyErr_Clear();
        *errmsg = "bytes-like object";
        return -1;
    }
    if (pb == NULL || pb->bf_getbuffer == NULL || pb->bf_releasebuffer != NULL) {
        PyBuffer_Release(&view);
        *errmsg = "read-only bytes-like object";
        return -1;
    }
    Py_ssize_t count = view.len;
    *p = view.buf;
    PyBuffer_Release(&view);
    return count;
}

/* The one character of a one-character str, from its UTF-8; -1 if it has none. */
static int only_character(PyObject *str) {
    Py_ssize_t n = 0;
    const unsigned char *s = (const unsigned char *)PyUnicode_AsUTF8AndSize(str, &n);
    if (s == NULL || n < 1) return -1;
    if (s[0] < 0x80) return s[0];
    if (s[0] < 0xe0) return n < 2 ? -1 : ((s[0] & 0x1f) << 6) | (s[1] & 0x3f);
    if (s[0] < 0xf0) return n < 3 ? -1 : ((s[0] & 0x0f) << 12) | ((s[1] & 0x3f) << 6) | (s[2] & 0x3f);
    return n < 4 ? -1 : ((s[0] & 0x07) << 18) | ((s[1] & 0x3f) << 12) | ((s[2] & 0x3f) << 6) | (s[3] & 0x3f);
}

/* 'es', 'et', 'es#', 'et#': encoded into memory the caller frees, or into
   the caller's own.  *pformat is just past the 'e'. */
static const char *convertencoded(PyObject *arg, const char **pformat, va_list *va,
                                  char *msgbuf, cleanups_t *cleanups) {
    const char *format = *pformat;
    const char *encoding = va_arg(*va, const char *);
    if (encoding == NULL) encoding = "utf-8";
    if (*format != 's' && *format != 't')
        return converterr("(unknown parser marker combination)", arg, msgbuf);
    int recode = *format++ == 's';
    char **buffer = va_arg(*va, char **);
    if (buffer == NULL) return converterr("(buffer is NULL)", arg, msgbuf);

    PyObject *s;
    const char *ptr;
    Py_ssize_t size;
    if (!recode && (PyBytes_Check(arg) || PyByteArray_Check(arg))) {
        s = Py_NewRef(arg);
        ptr = PyBytes_Check(arg) ? PyBytes_AsString(s) : PyByteArray_AsString(s);
        size = PyBytes_Check(arg) ? PyBytes_Size(s) : PyByteArray_Size(s);
    } else if (PyUnicode_Check(arg)) {
        s = PyUnicode_AsEncodedString(arg, encoding, NULL);
        if (s == NULL) return converterr("(encoding failed)", arg, msgbuf);
        ptr = PyBytes_AsString(s);
        size = PyBytes_Size(s);
    } else {
        return converterr(recode ? "str" : "str, bytes or bytearray", arg, msgbuf);
    }
    if (ptr == NULL) ptr = "";

    Py_ssize_t *psize = NULL;
    if (*format == '#') {
        psize = va_arg(*va, Py_ssize_t *);
        format++;
        if (psize == NULL) {
            Py_DECREF(s);
            return converterr("(buffer_len is NULL)", arg, msgbuf);
        }
    } else if (memchr(ptr, 0, (size_t)size) != NULL) {
        Py_DECREF(s);
        return converterr("encoded string without null bytes", arg, msgbuf);
    }
    if (psize != NULL && *buffer != NULL) {
        if (size + 1 > *psize) {
            Py_DECREF(s);
            PyErr_Format(PyExc_ValueError, "encoded string too long (%zd, maximum length %zd)",
                         size, *psize - 1);
            return msgbuf;
        }
    } else {
        *buffer = (char *)PyMem_Malloc((size_t)size + 1);
        if (*buffer == NULL || add_cleanup(buffer, cleanups, cleanup_ptr)) {
            Py_DECREF(s);
            PyErr_NoMemory();
            return msgbuf;
        }
    }
    memcpy(*buffer, ptr, (size_t)size);
    (*buffer)[size] = '\0';
    if (psize != NULL) *psize = size;
    Py_DECREF(s);
    *pformat = format;
    return NULL;
}

/* A signed conversion of a C type narrower than long. */
static const char *ranged(PyObject *arg, long low, long high, const char *what, long *out,
                          char *msgbuf) {
    long v = PyLong_AsLong(arg);
    if (v == -1 && PyErr_Occurred()) return msgbuf;
    if (v < low || v > high) {
        PyErr_Format(PyExc_OverflowError, "%s is %s", what,
                     v < low ? "less than minimum" : "greater than maximum");
        return msgbuf;
    }
    *out = v;
    return NULL;
}

/* One unit that is not a "(...)".  *pformat is at the unit, and is left just
   past it and its modifier on success. */
static const char *convertsimple(PyObject *arg, const char **pformat, va_list *va,
                                 char *msgbuf, cleanups_t *cleanups) {
    const char *format = *pformat;
    char c = *format++;
    long v = 0;

    msgbuf[0] = '\0';
    switch (c) {
    case 'b': {     /* the only one of the small ones that is unsigned and checked */
        unsigned char *p = va_arg(*va, unsigned char *);
        if (ranged(arg, 0, UCHAR_MAX, "unsigned byte integer", &v, msgbuf)) return msgbuf;
        *p = (unsigned char)v;
        break;
    }
    case 'h': {
        short *p = va_arg(*va, short *);
        if (ranged(arg, SHRT_MIN, SHRT_MAX, "signed short integer", &v, msgbuf)) return msgbuf;
        *p = (short)v;
        break;
    }
    case 'i': {
        int *p = va_arg(*va, int *);
        if (ranged(arg, INT_MIN, INT_MAX, "signed integer", &v, msgbuf)) return msgbuf;
        *p = (int)v;
        break;
    }
    case 'l': {
        long *p = va_arg(*va, long *);
        if (ranged(arg, LONG_MIN, LONG_MAX, "", &v, msgbuf)) return msgbuf;
        *p = v;
        break;
    }
    case 'B': case 'H': case 'I': {     /* bit fields: any int, its low bits */
        void *p = va_arg(*va, void *);
        unsigned long bits = PyLong_AsUnsignedLongMask(arg);
        if (bits == (unsigned long)-1 && PyErr_Occurred()) return msgbuf;
        if (c == 'B') *(unsigned char *)p = (unsigned char)bits;
        else if (c == 'H') *(unsigned short *)p = (unsigned short)bits;
        else *(unsigned int *)p = (unsigned int)bits;
        break;
    }
    case 'k': {
        unsigned long *p = va_arg(*va, unsigned long *);
        if (!PyIndex_Check(arg)) return converterr("int", arg, msgbuf);
        unsigned long bits = PyLong_AsUnsignedLongMask(arg);
        if (bits == (unsigned long)-1 && PyErr_Occurred()) return msgbuf;
        *p = bits;
        break;
    }
    case 'K': {
        unsigned long long *p = va_arg(*va, unsigned long long *);
        if (!PyIndex_Check(arg)) return converterr("int", arg, msgbuf);
        unsigned long long bits = PyLong_AsUnsignedLongLongMask(arg);
        if (bits == (unsigned long long)-1 && PyErr_Occurred()) return msgbuf;
        *p = bits;
        break;
    }
    case 'L': {
        long long *p = va_arg(*va, long long *);
        long long n = PyLong_AsLongLong(arg);
        if (n == -1 && PyErr_Occurred()) return msgbuf;
        *p = n;
        break;
    }
    case 'n': {
        Py_ssize_t *p = va_arg(*va, Py_ssize_t *);
        Py_ssize_t n = -1;
        PyObject *index = PyNumber_Index(arg);
        if (index != NULL) {
            n = PyLong_AsSsize_t(index);
            Py_DECREF(index);
        }
        if (n == -1 && PyErr_Occurred()) return msgbuf;
        *p = n;
        break;
    }
    case 'f': case 'd': {
        void *p = va_arg(*va, void *);
        double d = PyFloat_AsDouble(arg);
        if (d == -1.0 && PyErr_Occurred()) return msgbuf;
        if (c == 'f') *(float *)p = (float)d;
        else *(double *)p = d;
        break;
    }
    case 'D': {
        Py_complex *p = va_arg(*va, Py_complex *);
        Py_complex z = PyComplex_AsCComplex(arg);
        if (PyErr_Occurred()) return msgbuf;
        *p = z;
        break;
    }
    case 'c': {
        char *p = va_arg(*va, char *);
        int array = PyByteArray_Check(arg);
        if (!array && !PyBytes_Check(arg))
            return converterr("a byte string of length 1", arg, msgbuf);
        Py_ssize_t n = array ? PyByteArray_Size(arg) : PyBytes_Size(arg);
        if (n != 1)
            return convertcharerr("a byte string of length 1",
                                  array ? "a bytearray object" : "a bytes object", n, msgbuf);
        const char *s = array ? PyByteArray_AsString(arg) : PyBytes_AsString(arg);
        if (s == NULL) return msgbuf;
        *p = s[0];
        break;
    }
    case 'C': {
        int *p = va_arg(*va, int *);
        if (!PyUnicode_Check(arg)) return converterr("a unicode character", arg, msgbuf);
        if (PyUnicode_GET_LENGTH(arg) != 1)
            return convertcharerr("a unicode character", "a string", PyUnicode_GET_LENGTH(arg), msgbuf);
        int ch = only_character(arg);
        if (ch < 0) return converterr("a unicode character", arg, msgbuf);
        *p = ch;
        break;
    }
    case 'p': {
        int *p = va_arg(*va, int *);
        int truth = PyObject_IsTrue(arg);
        if (truth < 0) return msgbuf;
        *p = truth > 0;
        break;
    }
    case 'y': case 's': case 'z': {
        int text = c != 'y', none = c == 'z' && arg == Py_None;
        if (*format == '*') {
            Py_buffer *p = va_arg(*va, Py_buffer *);
            if (none) {
                PyBuffer_FillInfo(p, NULL, NULL, 0, 1, 0);
            } else if (text && PyUnicode_Check(arg)) {
                Py_ssize_t len = 0;
                const char *s = PyUnicode_AsUTF8AndSize(arg, &len);
                if (s == NULL) return converterr("(unicode conversion error)", arg, msgbuf);
                PyBuffer_FillInfo(p, arg, (void *)s, len, 1, 0);
            } else if (PyObject_GetBuffer(arg, p, PyBUF_SIMPLE) != 0) {
                return converterr("bytes-like object", arg, msgbuf);
            }
            if (add_cleanup(p, cleanups, cleanup_buffer))
                return converterr("(cleanup problem)", arg, msgbuf);
            format++;
            break;
        }
        const char **p = va_arg(*va, const char **);
        int sized = *format == '#';
        Py_ssize_t *psize = sized ? va_arg(*va, Py_ssize_t *) : NULL;
        Py_ssize_t len = 0;
        if (sized) format++;
        if (none) {
            *p = NULL;
        } else if (text && PyUnicode_Check(arg)) {
            const char *s = PyUnicode_AsUTF8AndSize(arg, &len);
            if (s == NULL) return converterr("(unicode conversion error)", arg, msgbuf);
            if (!sized && strlen(s) != (size_t)len) {
                PyErr_SetString(PyExc_ValueError, "embedded null character");
                return msgbuf;
            }
            *p = s;
        } else if (text && !sized) {
            return converterr(c == 'z' ? "str or None" : "str", arg, msgbuf);
        } else {
            const char *expected = "bytes-like object";
            const void *data = NULL;
            len = convertbuffer(arg, &data, &expected);
            if (len < 0) return converterr(expected, arg, msgbuf);
            if (!sized && strlen((const char *)data) != (size_t)len) {
                PyErr_SetString(PyExc_ValueError, "embedded null byte");
                return msgbuf;
            }
            *p = (const char *)data;
        }
        if (sized) *psize = len;
        break;
    }
    case 'e': {
        const char *msg = convertencoded(arg, &format, va, msgbuf, cleanups);
        if (msg != NULL) return msg;
        break;
    }
    case 'S': case 'Y': case 'U': {
        PyObject **p = va_arg(*va, PyObject **);
        if (!(c == 'S' ? PyBytes_Check(arg) : c == 'Y' ? PyByteArray_Check(arg) : PyUnicode_Check(arg)))
            return converterr(c == 'S' ? "bytes" : c == 'Y' ? "bytearray" : "str", arg, msgbuf);
        *p = arg;
        break;
    }
    case 'O':
        if (*format == '!') {
            /* Any subtype, not only a direct one: numpy's __setstate__ takes
               "O!" &PyArrayDescr_Type, and a dtype is an instance of a DType
               class beneath it. */
            PyTypeObject *type = va_arg(*va, PyTypeObject *);
            PyObject **p = va_arg(*va, PyObject **);
            format++;
            if (Py_TYPE(arg) != type && !PyType_IsSubtype(Py_TYPE(arg), type))
                return converterr(type->tp_name, arg, msgbuf);
            *p = arg;
        } else if (*format == '&') {
            destr_t convert = va_arg(*va, destr_t);
            void *addr = va_arg(*va, void *);
            format++;
            int res = convert(arg, addr);
            if (!res) return converterr("(unspecified)", arg, msgbuf);
            if (res == 0x20000 /* Py_CLEANUP_SUPPORTED */ && add_cleanup(addr, cleanups, convert))
                return converterr("(cleanup problem)", arg, msgbuf);
        } else {
            *va_arg(*va, PyObject **) = arg;
        }
        break;
    case 'w': {
        Py_buffer *p = va_arg(*va, Py_buffer *);
        if (*format != '*')
            return converterr("(invalid use of 'w' format character)", arg, msgbuf);
        format++;
        if (PyObject_GetBuffer(arg, p, PyBUF_WRITABLE) < 0) {
            PyErr_Clear();
            return converterr("read-write bytes-like object", arg, msgbuf);
        }
        if (add_cleanup(p, cleanups, cleanup_buffer))
            return converterr("(cleanup problem)", arg, msgbuf);
        break;
    }
    default:
        return converterr("(impossible<bad format char>)", arg, msgbuf);
    }
    *pformat = format;
    return NULL;
}

static const char *convertitem(PyObject *arg, const char **pformat, va_list *va, int *levels,
                               char *msgbuf, cleanups_t *cleanups);

/* "(units)": a sequence of exactly as many items, each converted by its own
   unit.  *pformat is just past the '(', and is left at the ')'.  A sequence
   that is not a tuple is deprecated where a unit hands out a pointer into
   its item, which only a tuple keeps alive. */
static const char *converttuple(PyObject *arg, const char **pformat, va_list *va, int *levels,
                                char *msgbuf, cleanups_t *cleanups) {
    int istuple = PyTuple_Check(arg), mustbetuple = istuple;
    int n = 0, level = 0;
    const char *format = *pformat;
    for (;;) {
        char c = *format++;
        if (c == '(') {
            if (level == 0) n++;
            level++;
        } else if (c == ')') {
            if (level == 0) break;
            level--;
        } else if (END_OF_FORMAT(c)) {
            break;
        } else {
            if (level == 0 && Py_ISALPHA(c)) n++;
            if (c == 'e' && (*format == 's' || *format == 't')) { format++; continue; }
            if (((c == 'y' || c == 's' || c == 'z') && *format != '*') ||
                c == 'S' || c == 'Y' || c == 'U' || (c == 'O' && *format != '&'))
                mustbetuple = 1;
        }
    }
    levels[0] = 0;
    PyObject *tuple;
    if (istuple) {
        tuple = Py_NewRef(arg);
    } else if (!PySequence_Check(arg) || PyUnicode_Check(arg) || PyBytes_Check(arg) ||
               PyByteArray_Check(arg)) {
        snprintf(msgbuf, MSGBUF, "must be %d-item tuple, not %.50s", n, type_name(arg));
        return msgbuf;
    } else {
        msgbuf[0] = '\0';
        if (mustbetuple && PyErr_WarnFormat(PyExc_DeprecationWarning, 0,
                                            "argument must be %d-item tuple, not %s", n,
                                            type_name(arg)))
            return msgbuf;
        Py_ssize_t len = PySequence_Size(arg);
        if (len != n) {
            snprintf(msgbuf, MSGBUF, "must be %s of length %d, not %zd",
                     mustbetuple ? "tuple" : "sequence", n, len);
            return msgbuf;
        }
        tuple = PySequence_Tuple(arg);
        if (tuple == NULL) return msgbuf;
    }
    const char *msg = NULL;
    Py_ssize_t len = PyTuple_Size(tuple);
    if (len != n) {
        snprintf(msgbuf, MSGBUF, "must be tuple of length %d, not %zd", n, len);
        msg = msgbuf;
    }
    format = *pformat;
    for (int i = 0; i < n && msg == NULL; i++) {
        msg = convertitem(PyTuple_GetItem(tuple, i), &format, va, levels + 1, msgbuf, cleanups);
        if (msg != NULL) levels[0] = i + 1;
    }
    Py_DECREF(tuple);
    if (msg == NULL) *pformat = format;
    return msg;
}

static const char *convertitem(PyObject *arg, const char **pformat, va_list *va, int *levels,
                               char *msgbuf, cleanups_t *cleanups) {
    const char *format = *pformat, *msg;
    if (*format == '(') {
        format++;
        msg = converttuple(arg, &format, va, levels, msgbuf, cleanups);
        if (msg == NULL) format++;
    } else {
        msg = convertsimple(arg, &format, va, msgbuf, cleanups);
        if (msg != NULL) levels[0] = 0;
    }
    if (msg == NULL) *pformat = format;
    return msg;
}

/* Pass over one unit and the pointers it takes from the caller, for an
   argument that was not given.  Answers NULL, or what is wrong with it. */
static const char *skipitem(const char **pformat, va_list *va) {
    const char *format = *pformat;
    char c = *format++;
    switch (c) {
    case 'b': case 'B': case 'h': case 'H': case 'i': case 'I': case 'l': case 'k': case 'L':
    case 'K': case 'n': case 'f': case 'd': case 'D': case 'c': case 'C': case 'p': case 'S':
    case 'Y': case 'U':
        (void)va_arg(*va, void *);
        break;
    case 'e':
        (void)va_arg(*va, const char *);
        if (*format != 's' && *format != 't') return "impossible<bad format char>";
        format++;
        /* fall through */
    case 's': case 'z': case 'y': case 'w':
        (void)va_arg(*va, void *);
        if (c == 'w' && *format != '*') return "impossible<bad format char>";
        if (*format == '#') {
            (void)va_arg(*va, Py_ssize_t *);
            format++;
        } else if (c != 'e' && *format == '*') {
            format++;
        }
        break;
    case 'O':
        (void)va_arg(*va, void *);
        if (*format == '!' || *format == '&') {
            (void)va_arg(*va, void *);
            format++;
        }
        break;
    case '(':
        while (*format != ')') {
            if (END_OF_FORMAT(*format)) return "Unmatched left paren in format string";
            const char *msg = skipitem(&format, va);
            if (msg != NULL) return msg;
        }
        format++;
        break;
    case ')':
        return "Unmatched right paren in format string";
    default:
        return "impossible<bad format char>";
    }
    *pformat = format;
    return NULL;
}

/* ---- positional arguments ---- */

/* single: PyArg_Parse, whose args is the one argument itself. */
static int vgetargs(PyObject *args, const char *format, va_list *va, int single) {
    const char *fname = NULL, *message = NULL, *f;
    int min = -1, max = 0, level = 0;
    for (f = format; !END_OF_FORMAT(*f); f++) {
        if (*f == '(') {
            if (level++ == 0) max++;
        } else if (*f == ')') {
            if (level-- == 0) break;
        } else if (level == 0) {
            if (*f == '|') min = max;
            else if (Py_ISALPHA(*f) && *f != 'e') max++;    /* 'es' is one unit */
        }
    }
    if (*f == ':') fname = f + 1;
    else if (*f == ';') message = f + 1;
    if (level != 0) {       /* CPython aborts the process; a gem has a transaction to keep */
        PyErr_Format(PyExc_SystemError, "%s ')' in getargs format", level < 0 ? "excess" : "missing");
        return 0;
    }
    if (min < 0) min = max;
    const char *fn = fname ? fname : "function", *fp = fname ? "()" : "";

    char msgbuf[MSGBUF];
    int levels[MAX_LEVELS] = {0};
    cleanups_t cleanups = {NULL, 0, 0};
    f = format;
    if (single) {
        if (max == 0) {
            if (args == NULL) return 1;
            PyErr_Format(PyExc_TypeError, "%.200s%s takes no arguments", fn, fp);
            return 0;
        }
        if (min != 1 || max != 1) {
            PyErr_SetString(PyExc_SystemError, "old style getargs format uses new features");
            return 0;
        }
        if (args == NULL) {
            PyErr_Format(PyExc_TypeError, "%.200s%s takes at least one argument", fn, fp);
            return 0;
        }
        const char *msg = convertitem(args, &f, va, levels, msgbuf, &cleanups);
        if (msg != NULL) seterror(levels[0], msg, levels + 1, fname, message);
        return clean_return(msg == NULL, &cleanups);
    }

    if (args == NULL || !PyTuple_Check(args)) {
        PyErr_SetString(PyExc_SystemError, "new style getargs format but argument is not a tuple");
        return 0;
    }
    Py_ssize_t nargs = PyTuple_Size(args);
    if (nargs < min || max < nargs) {
        int bound = nargs < min ? min : max;
        if (message != NULL)
            PyErr_SetString(PyExc_TypeError, message);
        else
            PyErr_Format(PyExc_TypeError, "%.150s%s takes %s %d argument%s (%zd given)", fn, fp,
                         min == max ? "exactly" : nargs < min ? "at least" : "at most", bound,
                         bound == 1 ? "" : "s", nargs);
        return 0;
    }
    for (Py_ssize_t i = 0; i < nargs; i++) {
        if (*f == '|') f++;
        const char *msg = convertitem(PyTuple_GetItem(args, i), &f, va, levels, msgbuf, &cleanups);
        if (msg != NULL) {
            seterror(i + 1, msg, levels, fname, message);
            return clean_return(0, &cleanups);
        }
    }
    if (!END_OF_FORMAT(*f) && !Py_ISALPHA(*f) && *f != '(' && *f != '|') {
        PyErr_Format(PyExc_SystemError, "bad format string: %.200s", format);
        return clean_return(0, &cleanups);
    }
    return clean_return(1, &cleanups);
}

extern "C" int PyArg_Parse(PyObject *arg, const char *format, ...) {
    va_list va;
    va_start(va, format);
    int r = vgetargs(arg, format, &va, 1);
    va_end(va);
    return r;
}

extern "C" int PyArg_ParseTuple(PyObject *args, const char *format, ...) {
    va_list va;
    va_start(va, format);
    int r = vgetargs(args, format, &va, 0);
    va_end(va);
    return r;
}

extern "C" int PyArg_VaParse(PyObject *args, const char *format, va_list va) {
    va_list copy;
    va_copy(copy, va);
    int r = vgetargs(args, format, &copy, 0);
    va_end(copy);
    return r;
}

/* ---- positional and keyword arguments ---- */

/* The keyword closest to `key' among kwlist[pos..len), as a TypeError's "Did
   you mean" names it, or NULL: CPython's _Py_CalculateSuggestions (Python/
   suggestions.c), over C strings. */
static size_t kw_edit_cost(char a, char b) {
    if ((a & 31) != (b & 31)) return 2;     /* not the same, not a case flip */
    if (a == b) return 0;
    if (a >= 'A' && a <= 'Z') a += 'a' - 'A';
    if (b >= 'A' && b <= 'Z') b += 'a' - 'A';
    return a == b ? 1 : 2;
}
static size_t kw_distance(const char *a, size_t na, const char *b, size_t nb, size_t max) {
    size_t row[40];
    while (na && nb && a[0] == b[0]) { a++; na--; b++; nb--; }
    while (na && nb && a[na - 1] == b[nb - 1]) { na--; nb--; }
    if (na == 0 || nb == 0) return (na + nb) * 2;
    if (na > 40 || nb > 40) return max + 1;
    if (nb < na) { const char *t = a; a = b; b = t; size_t n = na; na = nb; nb = n; }
    if ((nb - na) * 2 > max) return max + 1;
    for (size_t i = 0; i < na; i++) row[i] = (i + 1) * 2;
    size_t result = 0;
    for (size_t j = 0; j < nb; j++) {
        size_t distance = result = j * 2, minimum = (size_t)-1;
        for (size_t i = 0; i < na; i++) {
            size_t substitute = distance + kw_edit_cost(b[j], a[i]);
            distance = row[i];
            size_t insert_delete = (result < distance ? result : distance) + 2;
            result = insert_delete < substitute ? insert_delete : substitute;
            row[i] = result;
            if (result < minimum) minimum = result;
        }
        if (minimum > max) return max + 1;
    }
    return result;
}
static const char *kw_suggestion(const char *key, char **kwlist, int pos, int len) {
    const char *best = NULL;
    size_t best_distance = (size_t)-1, nkey = strlen(key);
    for (int i = pos; i < len; i++) {
        size_t n = strlen(kwlist[i]);
        size_t max = (nkey + n + 3) * 2 / 6;
        if (best_distance - 1 < max) max = best_distance - 1;
        size_t d = kw_distance(key, nkey, kwlist[i], n, max);
        if (d <= max && (best == NULL || d < best_distance)) { best = kwlist[i]; best_distance = d; }
    }
    return best;
}

/* PyArg_ParseTupleAndKeywords: CPython's vgetargskeywords, its checks and its
   messages.  Leading "" names in kwlist are positional-only, and '$' starts
   the keyword-only ones. */
static int vparse_kw(PyObject *args, PyObject *kwds, const char *format,
                     char **kwlist, va_list *va) {
    if (format == NULL || kwlist == NULL) {
        PyErr_SetString(PyExc_SystemError, "bad argument to internal function");
        return 0;
    }
    const char *named = strchr(format, ':'), *message = NULL;
    if (named != NULL) named++;
    else if ((message = strchr(format, ';')) != NULL) message++;
    /* Messages of its own, as CPython words them: "f()", else "function". */
    const char *fn = named ? named : "function", *fp = named ? "()" : "";
    const char *tfn = named ? named : "this function";

    int pos, len, i;
    for (pos = 0; kwlist[pos] && !*kwlist[pos]; pos++) {}
    for (len = pos; kwlist[len]; len++)
        if (!*kwlist[len]) {
            PyErr_SetString(PyExc_SystemError, "Empty keyword parameter name");
            return 0;
        }
    Py_ssize_t nargs = args ? PyTuple_Size(args) : 0;
    Py_ssize_t nkwargs = kwds ? PyDict_Size(kwds) : 0;
    if (nkwargs < 0) return 0;
    if (nargs + nkwargs > len) {
        PyErr_Format(PyExc_TypeError, "%.200s%s takes at most %d %sargument%s (%zd given)",
                     fn, fp, len, nargs == 0 ? "keyword " : "", len == 1 ? "" : "s",
                     nargs + nkwargs);
        return 0;
    }
    char msgbuf[MSGBUF];
    int levels[MAX_LEVELS] = {0};
    cleanups_t cleanups = {NULL, 0, 0};
    const char *f = format;
    int min = INT_MAX, max = INT_MAX, skip = 0;
    for (i = 0; i < len; i++) {
        if (*f == '|') {
            if (min != INT_MAX || max != INT_MAX) {
                PyErr_SetString(PyExc_SystemError,
                                min != INT_MAX ? "Invalid format string (| specified twice)"
                                               : "Invalid format string ($ before |)");
                return clean_return(0, &cleanups);
            }
            min = i;
            f++;
        }
        if (*f == '$') {
            if (max != INT_MAX || i < pos) {
                PyErr_SetString(PyExc_SystemError,
                                max != INT_MAX ? "Invalid format string ($ specified twice)"
                                               : "Empty parameter name after $");
                return clean_return(0, &cleanups);
            }
            max = i;
            f++;
            if (skip) break;    /* the message below knows the bounds now */
            if (max < nargs) {
                if (max == 0)
                    PyErr_Format(PyExc_TypeError, "%.200s%s takes no positional arguments", fn, fp);
                else
                    PyErr_Format(PyExc_TypeError,
                                 "%.200s%s takes %s %d positional argument%s (%zd given)",
                                 fn, fp, min != INT_MAX ? "at most" : "exactly", max,
                                 max == 1 ? "" : "s", nargs);
                return clean_return(0, &cleanups);
            }
        }
        if (END_OF_FORMAT(*f)) {
            PyErr_Format(PyExc_SystemError,
                         "More keyword list entries (%d) than format specifiers (%d)", len, i);
            return clean_return(0, &cleanups);
        }
        if (!skip) {
            PyObject *item = NULL;
            if (i < nargs) {
                item = PyTuple_GetItem(args, i);
                Py_XINCREF(item);
            } else if (nkwargs && i >= pos) {
                if (PyDict_GetItemStringRef(kwds, kwlist[i], &item) < 0) return clean_return(0, &cleanups);
                if (item != NULL) nkwargs--;
            }
            if (item != NULL) {
                const char *msg = convertitem(item, &f, va, levels, msgbuf, &cleanups);
                Py_DECREF(item);
                if (msg != NULL) {
                    seterror(i + 1, msg, levels, named, message);
                    return clean_return(0, &cleanups);
                }
                continue;
            }
            if (i < min) {
                if (i < pos) {
                    skip = 1;   /* a positional-only one is missing: say how many */
                } else {
                    PyErr_Format(PyExc_TypeError, "%.200s%s missing required argument '%s' (pos %d)",
                                 fn, fp, kwlist[i], i + 1);
                    return clean_return(0, &cleanups);
                }
            }
            if (!nkwargs && !skip) return clean_return(1, &cleanups);
        }
        const char *bad = skipitem(&f, va);
        if (bad != NULL) {
            PyErr_Format(PyExc_SystemError, "%s: '%s'", bad, f);
            return clean_return(0, &cleanups);
        }
    }
    if (skip) {
        int least = pos < min ? pos : min;
        PyErr_Format(PyExc_TypeError, "%.200s%s takes %s %d positional argument%s (%zd given)",
                     fn, fp, least < i ? "at least" : "exactly", least, least == 1 ? "" : "s",
                     nargs);
        return clean_return(0, &cleanups);
    }
    if (!END_OF_FORMAT(*f) && *f != '|' && *f != '$') {
        PyErr_Format(PyExc_SystemError,
                     "more argument specifiers than keyword list entries (remaining format:'%s')", f);
        return clean_return(0, &cleanups);
    }
    if (nkwargs > 0) {
        /* Given by name and by position. */
        for (i = pos; i < nargs; i++) {
            PyObject *both = NULL;
            if (PyDict_GetItemStringRef(kwds, kwlist[i], &both) < 0) return clean_return(0, &cleanups);
            if (both != NULL) {
                Py_DECREF(both);
                PyErr_Format(PyExc_TypeError,
                             "argument for %.200s%s given by name ('%s') and position (%d)",
                             fn, fp, kwlist[i], i + 1);
                return clean_return(0, &cleanups);
            }
        }
        /* A name it does not take. */
        Py_ssize_t j = 0;
        PyObject *key;
        while (PyDict_Next(kwds, &j, &key, NULL)) {
            if (!PyUnicode_Check(key)) {
                PyErr_SetString(PyExc_TypeError, "keywords must be strings");
                return clean_return(0, &cleanups);
            }
            const char *name = PyUnicode_AsUTF8(key);
            if (name == NULL) return clean_return(0, &cleanups);
            int match = 0;
            for (i = pos; i < len && !match; i++) match = strcmp(name, kwlist[i]) == 0;
            if (match) continue;
            const char *near = kw_suggestion(name, kwlist, pos, len);
            if (near != NULL)
                PyErr_Format(PyExc_TypeError,
                             "%.200s%s got an unexpected keyword argument '%s'. Did you mean '%s'?",
                             tfn, fp, name, near);
            else
                PyErr_Format(PyExc_TypeError, "%.200s%s got an unexpected keyword argument '%s'",
                             tfn, fp, name);
            return clean_return(0, &cleanups);
        }
        PyErr_Format(PyExc_TypeError, "invalid keyword argument for %.200s%s", tfn, fp);
        return clean_return(0, &cleanups);
    }
    return clean_return(1, &cleanups);
}

extern "C" int PyArg_VaParseTupleAndKeywords(PyObject *args, PyObject *kwds, const char *format,
                                             char **kwlist, va_list va) {
    va_list copy;
    va_copy(copy, va);
    int r = vparse_kw(args, kwds, format, kwlist, &copy);
    va_end(copy);
    return r;
}

extern "C" int PyArg_ParseTupleAndKeywords(PyObject *args, PyObject *kwds, const char *format,
                                           char **kwlist, ...) {
    va_list va;
    va_start(va, kwlist);
    int r = vparse_kw(args, kwds, format, kwlist, &va);
    va_end(va);
    return r;
}
