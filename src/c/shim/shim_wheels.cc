/* shim_wheels.cc — C API functions that popular PyPI wheels import and the
 * rest of the shim did not have (#4139).
 *
 * An extension module is opened with RTLD_NOW, so one missing name keeps the
 * whole module from loading.  Nearly every function here is the C spelling of
 * something the object does in Python, and is written that way: a method call,
 * or an operation the shim already has.  Each follows CPython 3.14's
 * documented result and error, and testWheelApi... in CPythonShimTestCase
 * compares them with CPython's own answers.
 */
#include "cpython.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include <ctype.h>
#include <wchar.h>
#include <pthread.h>

/* Functions in CPython as well as macros or inline functions in a header. */
#undef Py_IncRef
#undef Py_DecRef

extern "C" {

PyObject *PyObject_CallMethod(PyObject *, const char *, const char *, ...);
PyObject *PyUnicode_AsEncodedString(PyObject *, const char *, const char *);
PyObject *PyUnicode_FromKindAndData(int, const void *, Py_ssize_t);
Py_UCS4 *PyUnicode_AsUCS4(PyObject *, Py_UCS4 *, Py_ssize_t, int);
Py_UCS4 *PyUnicode_AsUCS4Copy(PyObject *);
Py_ssize_t PyUnicode_GetLength(PyObject *);
int PyUnicode_EqualToUTF8AndSize(PyObject *, const char *, Py_ssize_t);
PyObject *PyUnicode_FromOrdinal(int);
int PyObject_GetOptionalAttr(PyObject *, PyObject *, PyObject **);
int PyObject_HasAttrWithError(PyObject *, PyObject *);
int PyObject_SetAttr(PyObject *, PyObject *, PyObject *);
int PyObject_SetItem(PyObject *, PyObject *, PyObject *);
int PyObject_DelItem(PyObject *, PyObject *);
PyObject *PySlice_New(PyObject *, PyObject *, PyObject *);
int PyObject_HasAttrStringWithError(PyObject *, const char *);
PyObject *PyMemoryView_FromObject(PyObject *);
PyObject *PyNumber_Index(PyObject *);
PyObject *PyNumber_Add(PyObject *, PyObject *);
PyObject *PySequence_List(PyObject *);
Py_ssize_t PyObject_Size(PyObject *);
void PyErr_WriteUnraisable(PyObject *);
PyObject *PyException_GetTraceback(PyObject *);
PyObject *PySys_GetObject(const char *);
PyObject *PyMapping_GetItemString(PyObject *, const char *);
PyObject *PyImport_AddModuleRef(const char *);
PyObject *PyImport_ImportModuleLevelObject(PyObject *, PyObject *, PyObject *, PyObject *, int);
PyObject *PyCMethod_New(PyMethodDef *, PyObject *, PyObject *, PyTypeObject *);
int PyArg_VaParse(PyObject *, const char *, va_list);
int PyArg_VaParseTupleAndKeywords(PyObject *, PyObject *, const char *, const char *const *, va_list);
PyObject *Py_VaBuildValue(const char *, va_list);
void _PyErr_BadInternalCall(const char *, int);
char *_grail_tstate_bytes(void);                                   /* shim_numpy.cc */

#define GRAIL_TSTATE_EXC_INFO_OFFSET 120                           /* shim_numpy.cc */

#define BAD_CALL() _PyErr_BadInternalCall(__FILE__, __LINE__)

/* A module's function called with the given arguments. */
static PyObject *call_in(const char *module, const char *name, const char *fmt, ...) {
    PyObject *m = PyImport_ImportModule(module);
    if (m == NULL) return NULL;
    PyObject *f = PyObject_GetAttrString(m, name);
    Py_DECREF(m);
    if (f == NULL) return NULL;
    va_list va;
    va_start(va, fmt);
    PyObject *args = Py_VaBuildValue(fmt, va);
    va_end(va);
    PyObject *r = args != NULL ? PyObject_CallObject(f, args) : NULL;
    Py_XDECREF(args);
    Py_DECREF(f);
    return r;
}

/* ==== Text ============================================================ */

static PyObject *decode_bytes(const char *s, Py_ssize_t size, const char *encoding, const char *errors) {
    PyObject *b = PyBytes_FromStringAndSize(size > 0 ? s : "", size);
    if (b == NULL) return NULL;
    PyObject *r = PyObject_CallMethod(b, "decode", "ss", encoding, errors == NULL ? "strict" : errors);
    Py_DECREF(b);
    return r;
}

PyObject *PyUnicode_Decode(const char *s, Py_ssize_t size, const char *encoding, const char *errors) {
    return decode_bytes(s, size, encoding == NULL ? "utf-8" : encoding, errors);
}
PyObject *PyUnicode_DecodeASCII(const char *s, Py_ssize_t size, const char *errors) {
    return decode_bytes(s, size, "ascii", errors);
}
PyObject *PyUnicode_DecodeUTF7(const char *s, Py_ssize_t size, const char *errors) {
    return decode_bytes(s, size, "utf-7", errors);
}
PyObject *PyUnicode_DecodeUnicodeEscape(const char *s, Py_ssize_t size, const char *errors) {
    return decode_bytes(s, size, "unicode-escape", errors);
}
PyObject *PyUnicode_DecodeRawUnicodeEscape(const char *s, Py_ssize_t size, const char *errors) {
    return decode_bytes(s, size, "raw-unicode-escape", errors);
}

/* *byteorder: -1 little, 1 big, 0 (or NULL) a byte order mark decides, and
   without one the machine's.  A mark that decides is skipped, and *byteorder
   then says which it was. */
static PyObject *decode_utf(const char *s, Py_ssize_t size, const char *errors, int *byteorder, int width) {
    int order = byteorder != NULL ? *byteorder : 0;
    if (order == 0 && size >= width) {
        const unsigned char *q = (const unsigned char *)s;
        if (q[0] == 0xFF && q[1] == 0xFE && (width == 2 || (q[2] == 0 && q[3] == 0))) order = -1;
        else if (width == 2 ? (q[0] == 0xFE && q[1] == 0xFF)
                            : (q[0] == 0 && q[1] == 0 && q[2] == 0xFE && q[3] == 0xFF)) order = 1;
        if (order != 0) { s += width; size -= width; }
    }
    if (byteorder != NULL) *byteorder = order;
    const char *enc = width == 2 ? (order == 1 ? "utf-16-be" : "utf-16-le")
                                 : (order == 1 ? "utf-32-be" : "utf-32-le");
    return decode_bytes(s, size, enc, errors);
}
PyObject *PyUnicode_DecodeUTF16(const char *s, Py_ssize_t size, const char *errors, int *byteorder) {
    return decode_utf(s, size, errors, byteorder, 2);
}
PyObject *PyUnicode_DecodeUTF32(const char *s, Py_ssize_t size, const char *errors, int *byteorder) {
    return decode_utf(s, size, errors, byteorder, 4);
}

PyObject *PyUnicode_AsUTF16String(PyObject *u) { return PyUnicode_AsEncodedString(u, "utf-16", NULL); }
PyObject *PyUnicode_AsUTF32String(PyObject *u) { return PyUnicode_AsEncodedString(u, "utf-32", NULL); }
PyObject *PyUnicode_AsUnicodeEscapeString(PyObject *u) {
    return PyUnicode_AsEncodedString(u, "unicode-escape", NULL);
}
PyObject *PyUnicode_AsRawUnicodeEscapeString(PyObject *u) {
    return PyUnicode_AsEncodedString(u, "raw-unicode-escape", NULL);
}
const char *PyUnicode_GetDefaultEncoding(void) { return "utf-8"; }

/* The filesystem encoding is UTF-8 with surrogateescape, as on every system
   Grail runs on, and the locale's is taken to be the same. */
PyObject *PyUnicode_EncodeFSDefault(PyObject *u) {
    return PyUnicode_AsEncodedString(u, "utf-8", "surrogateescape");
}
PyObject *PyUnicode_DecodeFSDefaultAndSize(const char *s, Py_ssize_t size) {
    return decode_bytes(s, size, "utf-8", "surrogateescape");
}
PyObject *PyUnicode_DecodeFSDefault(const char *s) {
    return PyUnicode_DecodeFSDefaultAndSize(s, (Py_ssize_t)strlen(s));
}
PyObject *PyUnicode_EncodeLocale(PyObject *u, const char *errors) {
    return PyUnicode_AsEncodedString(u, "utf-8", errors);
}
PyObject *PyUnicode_DecodeLocaleAndSize(const char *s, Py_ssize_t size, const char *errors) {
    return decode_bytes(s, size, "utf-8", errors);
}
PyObject *PyUnicode_DecodeLocale(const char *s, const char *errors) {
    return PyUnicode_DecodeLocaleAndSize(s, (Py_ssize_t)strlen(s), errors);
}

PyObject *PyOS_FSPath(PyObject *path) { return call_in("os", "fspath", "(O)", path); }

/* The "O&" converters for a path: a new bytes (FSConverter) or str
   (FSDecoder) at *addr, and with a NULL arg the cleanup of one. */
#define GRAIL_CLEANUP_SUPPORTED 0x20000
static int path_converter(PyObject *arg, void *addr, int to_bytes) {
    PyObject **out = (PyObject **)addr;
    if (arg == NULL) {
        Py_XDECREF(*out);
        *out = NULL;
        return 1;
    }
    PyObject *path = PyOS_FSPath(arg);
    if (path == NULL) return 0;
    if (to_bytes ? !PyBytes_Check(path) : !PyUnicode_Check(path)) {
        PyObject *other = to_bytes ? PyUnicode_EncodeFSDefault(path)
            : PyUnicode_DecodeFSDefaultAndSize(PyBytes_AsString(path), PyBytes_Size(path));
        Py_DECREF(path);
        if (other == NULL) return 0;
        path = other;
    }
    Py_ssize_t n = 0;
    const char *s = to_bytes ? PyBytes_AsString(path) : PyUnicode_AsUTF8AndSize(path, &n);
    if (to_bytes) n = PyBytes_Size(path);
    if (s == NULL && PyErr_Occurred()) {
        if (to_bytes) { Py_DECREF(path); return 0; }
        PyErr_Clear();                  /* a lone surrogate: no UTF-8 to look in */
    }
    if (s != NULL && memchr(s, 0, (size_t)n) != NULL) {
        PyErr_SetString(PyExc_ValueError, to_bytes ? "embedded null byte" : "embedded null character");
        Py_DECREF(path);
        return 0;
    }
    *out = path;
    return GRAIL_CLEANUP_SUPPORTED;
}
int PyUnicode_FSConverter(PyObject *arg, void *addr) { return path_converter(arg, addr, 1); }
int PyUnicode_FSDecoder(PyObject *arg, void *addr) { return path_converter(arg, addr, 0); }

PyObject *PyUnicode_FromWideChar(const wchar_t *w, Py_ssize_t size) {
    if (w == NULL && size != 0) { BAD_CALL(); return NULL; }
    if (size == -1) size = (Py_ssize_t)wcslen(w);
    return PyUnicode_FromKindAndData(4, w, size);
}
/* wchar_t is 4 bytes wherever Grail runs, so it holds a code point. */
Py_ssize_t PyUnicode_AsWideChar(PyObject *u, wchar_t *w, Py_ssize_t size) {
    if (u == NULL) { BAD_CALL(); return -1; }
    Py_ssize_t n = PyUnicode_GetLength(u);
    if (n < 0) return -1;
    if (w == NULL) return n + 1;
    Py_UCS4 *all = PyUnicode_AsUCS4Copy(u);
    if (all == NULL) return -1;
    Py_ssize_t copied = size > n ? n + 1 : size;       /* the null too when it fits */
    memcpy(w, all, (size_t)copied * sizeof(wchar_t));
    PyMem_Free(all);
    return size > n ? n : size;
}
wchar_t *PyUnicode_AsWideCharString(PyObject *u, Py_ssize_t *size) {
    if (u == NULL) { BAD_CALL(); return NULL; }
    Py_ssize_t n = PyUnicode_GetLength(u);
    Py_UCS4 *all = n < 0 ? NULL : PyUnicode_AsUCS4Copy(u);
    if (all == NULL) return NULL;
    if (size != NULL) *size = n;
    else if ((Py_ssize_t)wcslen((wchar_t *)all) != n) {
        PyMem_Free(all);
        PyErr_SetString(PyExc_ValueError, "embedded null character");
        return NULL;
    }
    return (wchar_t *)all;
}

/* The text functions below take str alone, and say so in these words. */
static int is_text(PyObject *o) {
    if (o != NULL && PyUnicode_Check(o)) return 1;
    PyErr_Format(PyExc_TypeError, "must be str, not %.100s", o != NULL ? Py_TYPE(o)->tp_name : "NULL");
    return 0;
}
PyObject *PyUnicode_Split(PyObject *s, PyObject *sep, Py_ssize_t maxsplit) {
    if (!is_text(s) || (sep != NULL && !is_text(sep))) return NULL;
    return PyObject_CallMethod(s, "split", "On", sep != NULL ? sep : Py_None, maxsplit);
}
PyObject *PyUnicode_RSplit(PyObject *s, PyObject *sep, Py_ssize_t maxsplit) {
    if (!is_text(s) || (sep != NULL && !is_text(sep))) return NULL;
    return PyObject_CallMethod(s, "rsplit", "On", sep != NULL ? sep : Py_None, maxsplit);
}
PyObject *PyUnicode_Splitlines(PyObject *s, int keepends) {
    if (!is_text(s)) return NULL;
    return PyObject_CallMethod(s, "splitlines", "O", keepends ? Py_True : Py_False);
}
PyObject *PyUnicode_Partition(PyObject *s, PyObject *sep) {
    if (!is_text(s) || !is_text(sep)) return NULL;
    return PyObject_CallMethod(s, "partition", "O", sep);
}
PyObject *PyUnicode_RPartition(PyObject *s, PyObject *sep) {
    if (!is_text(s) || !is_text(sep)) return NULL;
    return PyObject_CallMethod(s, "rpartition", "O", sep);
}
PyObject *PyUnicode_Translate(PyObject *s, PyObject *table, const char *errors) {
    (void)errors;
    return PyObject_CallMethod(s, "translate", "(O)", table);
}
/* -1 when sub is not there, -2 on error. */
Py_ssize_t PyUnicode_Find(PyObject *s, PyObject *sub, Py_ssize_t start, Py_ssize_t end, int direction) {
    if (!is_text(s) || !is_text(sub)) return -2;
    PyObject *r = PyObject_CallMethod(s, direction > 0 ? "find" : "rfind", "Onn", sub, start, end);
    if (r == NULL) return -2;
    Py_ssize_t i = PyLong_AsSsize_t(r);
    Py_DECREF(r);
    return i;
}
Py_ssize_t PyUnicode_Count(PyObject *s, PyObject *sub, Py_ssize_t start, Py_ssize_t end) {
    if (!is_text(s) || !is_text(sub)) return -1;
    PyObject *r = PyObject_CallMethod(s, "count", "Onn", sub, start, end);
    if (r == NULL) return -1;
    Py_ssize_t n = PyLong_AsSsize_t(r);
    Py_DECREF(r);
    return n;
}
Py_UCS4 PyUnicode_ReadChar(PyObject *u, Py_ssize_t index) {
    if (!PyUnicode_Check(u)) { PyErr_SetString(PyExc_TypeError, "bad argument type for built-in operation"); return (Py_UCS4)-1; }
    Py_ssize_t n = PyUnicode_GetLength(u);
    if (index < 0 || index >= n) {
        PyErr_SetString(PyExc_IndexError, "string index out of range");
        return (Py_UCS4)-1;
    }
    Py_UCS4 *all = PyUnicode_AsUCS4Copy(u);
    if (all == NULL) return (Py_UCS4)-1;
    Py_UCS4 c = all[index];
    PyMem_Free(all);
    return c;
}
/* *left becomes left + right; NULL, with the error, when that fails. */
void PyUnicode_Append(PyObject **left, PyObject *right) {
    if (left == NULL) { if (!PyErr_Occurred()) BAD_CALL(); return; }
    PyObject *l = *left;
    if (l == NULL) return;
    PyObject *r = NULL;
    if (right == NULL || !PyUnicode_Check(l) || !PyUnicode_Check(right)) {
        if (!PyErr_Occurred()) BAD_CALL();
    } else r = PyUnicode_Concat(l, right);
    *left = r;
    Py_DECREF(l);
}
void PyUnicode_AppendAndDel(PyObject **left, PyObject *right) {
    PyUnicode_Append(left, right);
    Py_XDECREF(right);
}
int PyUnicode_EqualToUTF8(PyObject *u, const char *s) {
    return PyUnicode_EqualToUTF8AndSize(u, s, (Py_ssize_t)strlen(s));
}
int PyUnicode_IsIdentifier(PyObject *u) {
    PyObject *r = PyObject_CallMethod(u, "isidentifier", NULL);
    if (r == NULL) return -1;
    int t = PyObject_IsTrue(r);
    Py_DECREF(r);
    return t;
}
PyObject *PyUnicode_RichCompare(PyObject *a, PyObject *b, int op) {
    if (!PyUnicode_Check(a) || !PyUnicode_Check(b)) return Py_NewRef(Py_NotImplemented);
    return PyObject_RichCompare(a, b, op);
}
PyObject *PyObject_ASCII(PyObject *o) {
    if (o == NULL) return PyUnicode_FromString("<NULL>");
    return call_in("builtins", "ascii", "(O)", o);
}

/* ==== Numbers as text, and as bytes =================================== */

#define GRAIL_DTSF_SIGN      1
#define GRAIL_DTSF_ADD_DOT_0 2
#define GRAIL_DTSF_ALT       4
#define GRAIL_DTSF_NO_NEG_0  8

/* 'g' keeps one digit fewer for itself when ".0" is to be added: a number
   whose digits would fill the precision has an exponent instead, 1e+02 for
   "%.3g" of 100.  printf has no such rule.  The digits with trailing zeros
   and a last point cut, as 'g' has them, unless ALT keeps both. */
static int g_needs_exponent(double v, int precision) {
    char e[400];
    snprintf(e, sizeof e, "%.*e", precision - 1 < 300 ? precision - 1 : 300, v);
    const char *x = strchr(e, 'e');
    return x != NULL && atoi(x + 1) + 1 == precision;
}
static void cut_zeros(char *digits) {
    char *x = strpbrk(digits, "eE"), *dot = strchr(digits, '.');
    if (dot == NULL || (x != NULL && dot > x)) return;
    char *end = x != NULL ? x : digits + strlen(digits), *cut = end;
    while (cut > dot + 1 && cut[-1] == '0') cut--;
    if (cut == dot + 1) cut = dot;
    memmove(cut, end, strlen(end) + 1);
}
/* A float in one of printf's formats, or 'r' for repr's shortest digits.
   C's printf rounds correctly on both systems the shim is built for, so what
   is left to do here is the signs, nan and inf, the point and ".0". */
char *PyOS_double_to_string(double v, char code, int precision, int flags, int *type) {
    int upper = code == 'E' || code == 'F' || code == 'G';
    char lower = upper ? (char)tolower(code) : code;
    if (lower != 'e' && lower != 'f' && lower != 'g' && lower != 'r') { BAD_CALL(); return NULL; }
    if (lower == 'r' && precision != 0) { BAD_CALL(); return NULL; }
    if (lower == 'g' && precision == 0) precision = 1;
    const char *sign = (flags & GRAIL_DTSF_SIGN) ? "+" : "";
    if (type != NULL) *type = v != v ? 2 : (v - v != 0 ? 1 : 0);
    if (v != v || v - v != 0) {
        char *r = (char *)PyMem_Malloc(5);
        if (r == NULL) { PyErr_NoMemory(); return NULL; }
        snprintf(r, 5, "%s%s", v != v ? sign : (v < 0 ? "-" : sign),
                 v != v ? (upper ? "NAN" : "nan") : (upper ? "INF" : "inf"));
        return r;
    }
    char *digits;
    if (lower == 'r') {
        PyObject *f = PyFloat_FromDouble(v);
        PyObject *text = f != NULL ? PyObject_Repr(f) : NULL;
        const char *s = text != NULL ? PyUnicode_AsUTF8(text) : NULL;
        digits = s != NULL ? (char *)malloc(strlen(s) + 2) : NULL;
        if (digits != NULL) strcpy(digits, s);
        Py_XDECREF(f);
        Py_XDECREF(text);
        if (digits == NULL) { if (!PyErr_Occurred()) PyErr_NoMemory(); return NULL; }
        size_t n = strlen(digits);
        if (n > 2 && strcmp(digits + n - 2, ".0") == 0) digits[n - 2] = 0;
        if ((flags & GRAIL_DTSF_ALT) && strchr(digits, '.') == NULL) {
            char *at = digits + strcspn(digits, "e");
            memmove(at + 1, at, strlen(at) + 1);
            *at = '.';
        }
    } else {
        char fmt[8];
        int as_e = lower == 'g' && (flags & GRAIL_DTSF_ADD_DOT_0) && g_needs_exponent(v, precision);
        if (as_e) { code = upper ? 'E' : 'e'; precision--; }
        snprintf(fmt, sizeof fmt, "%%%s.*%c", (flags & GRAIL_DTSF_ALT) ? "#" : "", code);
        int n = snprintf(NULL, 0, fmt, precision, v);
        digits = n >= 0 ? (char *)malloc((size_t)n + 1) : NULL;
        if (digits == NULL) { PyErr_NoMemory(); return NULL; }
        snprintf(digits, (size_t)n + 1, fmt, precision, v);
        if (as_e && !(flags & GRAIL_DTSF_ALT)) cut_zeros(digits);
    }
    const char *body = digits;
    int negative = body[0] == '-';
    if (negative) body++;
    if (negative && (flags & GRAIL_DTSF_NO_NEG_0) && strpbrk(body, "123456789") == NULL) negative = 0;
    const char *dot0 = !(flags & GRAIL_DTSF_ADD_DOT_0) ? ""
        : strpbrk(body, ".eE") == NULL ? ".0" : body[strlen(body) - 1] == '.' ? "0" : "";
    size_t n = strlen(body) + 4;
    char *r = (char *)PyMem_Malloc(n);
    if (r == NULL) PyErr_NoMemory();
    else snprintf(r, n, "%s%s%s", negative ? "-" : sign, body, dot0);
    free(digits);
    return r;
}

static int little_endian_machine(void) { const int one = 1; return *(const char *)&one; }
static void copy_ordered(void *to, const void *from, int n, int little) {
    const char *f = (const char *)from;
    char *t = (char *)to;
    for (int i = 0; i < n; i++) t[i] = little == little_endian_machine() ? f[i] : f[n - 1 - i];
}
int PyFloat_Pack4(double x, char *p, int le) {
    float f = (float)x;
    if (f - f != 0 && x - x == 0) {
        PyErr_SetString(PyExc_OverflowError, "float too large to pack with f format");
        return -1;
    }
    copy_ordered(p, &f, 4, le != 0);
    return 0;
}
int PyFloat_Pack8(double x, char *p, int le) {
    copy_ordered(p, &x, 8, le != 0);
    return 0;
}
double PyFloat_Unpack4(const char *p, int le) {
    float f;
    copy_ordered(&f, p, 4, le != 0);
    return (double)f;
}
double PyFloat_Unpack8(const char *p, int le) {
    double d;
    copy_ordered(&d, p, 8, le != 0);
    return d;
}

PyObject *PyNumber_ToBase(PyObject *n, int base) {
    if (base != 2 && base != 8 && base != 10 && base != 16) {
        PyErr_SetString(PyExc_SystemError, "PyNumber_ToBase: base must be 2, 8, 10 or 16");
        return NULL;
    }
    PyObject *i = PyNumber_Index(n);
    if (i == NULL) return NULL;
    if (PyBool_Check(i)) {                      /* its digits, not its name */
        long truth = PyLong_AsLong(i);
        Py_DECREF(i);
        i = PyLong_FromLong(truth);
    }
    PyObject *r = base == 10 ? PyObject_Str(i)
        : call_in("builtins", base == 2 ? "bin" : base == 8 ? "oct" : "hex", "(O)", i);
    Py_DECREF(i);
    return r;
}

/* ==== Bytes =========================================================== */

/* %c %d %i %u %x %s %p, and l and z before an integer's, are printf's.
   CPython reads a width and ignores it; a precision counts for %s alone. */
PyObject *PyBytes_FromFormatV(const char *format, va_list va) {
    char *fmt = (char *)malloc(strlen(format) + 1), *to = fmt;
    if (fmt == NULL) return PyErr_NoMemory();
    for (const char *f = format; *f; ) {
        if ((*to++ = *f++) != '%') continue;
        while (isdigit((unsigned char)*f)) f++;
        const char *digits = f;
        if (*f == '.') for (f++; isdigit((unsigned char)*f); ) f++;
        if (*f == 's') { memcpy(to, digits, (size_t)(f - digits)); to += f - digits; }
        if (*f) *to++ = *f++;                   /* a length, a conversion or a % */
    }
    *to = 0;
    va_list again;
    va_copy(again, va);
    int n = vsnprintf(NULL, 0, fmt, again);
    va_end(again);
    char *buf = n >= 0 ? (char *)malloc((size_t)n + 1) : NULL;
    if (buf != NULL) vsnprintf(buf, (size_t)n + 1, fmt, va);
    free(fmt);
    if (buf == NULL) return PyErr_NoMemory();
    PyObject *r = PyBytes_FromStringAndSize(buf, n);
    free(buf);
    return r;
}
PyObject *PyBytes_FromFormat(const char *format, ...) {
    va_list va;
    va_start(va, format);
    PyObject *r = PyBytes_FromFormatV(format, va);
    va_end(va);
    return r;
}
/* *b is a bytes its caller is still filling in.  The new one is, too: made
   with no data, so C owns its storage (PyBytes_FromStringAndSize). */
int _PyBytes_Resize(PyObject **b, Py_ssize_t size) {
    PyObject *old = *b;
    if (old == NULL || !PyBytes_Check(old) || size < 0) {
        *b = NULL;
        Py_XDECREF(old);
        BAD_CALL();
        return -1;
    }
    Py_ssize_t had = PyBytes_Size(old);
    if (had == size) return 0;
    PyObject *made = PyBytes_FromStringAndSize(NULL, size);
    if (made != NULL && had > 0 && size > 0)
        memcpy(PyBytes_AsString(made), PyBytes_AsString(old), (size_t)(had < size ? had : size));
    *b = made;
    Py_DECREF(old);
    return made != NULL ? 0 : -1;
}
void PyBytes_Concat(PyObject **b, PyObject *w) {
    PyObject *old = *b;
    if (old == NULL) return;
    *b = w != NULL ? PyNumber_Add(old, w) : NULL;
    Py_DECREF(old);
}
void PyBytes_ConcatAndDel(PyObject **b, PyObject *w) {
    PyBytes_Concat(b, w);
    Py_XDECREF(w);
}

/* ==== Sequences, mappings and attributes ============================== */

static PyObject *slice_from(Py_ssize_t i, Py_ssize_t j) {
    PyObject *a = PyLong_FromSsize_t(i), *b = PyLong_FromSsize_t(j);
    PyObject *s = a != NULL && b != NULL ? PySlice_New(a, b, NULL) : NULL;
    Py_XDECREF(a);
    Py_XDECREF(b);
    return s;
}
/* Whether o's type has the method an operation needs; else CPython's words. */
static int type_has(PyObject *o, const char *method, const char *words) {
    if (o == NULL) { if (!PyErr_Occurred()) BAD_CALL(); return 0; }
    int has = PyObject_HasAttrStringWithError((PyObject *)Py_TYPE(o), method);
    if (has == 0) PyErr_Format(PyExc_TypeError, words, Py_TYPE(o)->tp_name);
    return has > 0;
}
PyObject *PySequence_GetSlice(PyObject *o, Py_ssize_t i, Py_ssize_t j) {
    if (!type_has(o, "__getitem__", "'%.200s' object is unsliceable")) return NULL;
    PyObject *s = slice_from(i, j);
    if (s == NULL) return NULL;
    PyObject *r = PyObject_GetItem(o, s);
    Py_DECREF(s);
    return r;
}
int PySequence_SetSlice(PyObject *o, Py_ssize_t i, Py_ssize_t j, PyObject *v) {
    if (!type_has(o, v != NULL ? "__setitem__" : "__delitem__",
                  v != NULL ? "'%.200s' object doesn't support slice assignment"
                            : "'%.200s' object doesn't support slice deletion")) return -1;
    PyObject *s = slice_from(i, j);
    if (s == NULL) return -1;
    int r = v != NULL ? PyObject_SetItem(o, s, v) : PyObject_DelItem(o, s);
    Py_DECREF(s);
    return r;
}
int PySequence_DelSlice(PyObject *o, Py_ssize_t i, Py_ssize_t j) { return PySequence_SetSlice(o, i, j, NULL); }
int PySequence_DelItem(PyObject *o, Py_ssize_t i) {
    if (!type_has(o, "__delitem__", "'%.200s' object doesn't support item deletion")) return -1;
    PyObject *n = PyLong_FromSsize_t(i);
    if (n == NULL) return -1;
    int r = PyObject_DelItem(o, n);
    Py_DECREF(n);
    return r;
}
/* How many items equal x (index false), or the position of the first. */
static Py_ssize_t sequence_search(PyObject *o, PyObject *x, int index) {
    PyObject *it = PyObject_GetIter(o);
    if (it == NULL) {
        if (PyErr_ExceptionMatches(PyExc_TypeError))
            PyErr_Format(PyExc_TypeError, "argument of type '%.200s' is not iterable", Py_TYPE(o)->tp_name);
        return -1;
    }
    Py_ssize_t n = 0, at = 0;
    for (PyObject *v; (v = PyIter_Next(it)) != NULL; at++) {
        int same = PyObject_RichCompareBool(v, x, Py_EQ);
        Py_DECREF(v);
        if (same < 0) { Py_DECREF(it); return -1; }
        if (same && index) { Py_DECREF(it); return at; }
        n += same;
    }
    Py_DECREF(it);
    if (PyErr_Occurred()) return -1;
    if (!index) return n;
    PyErr_SetString(PyExc_ValueError, "sequence.index(x): x not in sequence");
    return -1;
}
Py_ssize_t PySequence_Count(PyObject *o, PyObject *x) { return sequence_search(o, x, 0); }
Py_ssize_t PySequence_Index(PyObject *o, PyObject *x) { return sequence_search(o, x, 1); }

/* The result of a method called for what it does: 0, or -1. */
static int done(PyObject *r) {
    Py_XDECREF(r);
    return r != NULL ? 0 : -1;
}
int PyList_Extend(PyObject *list, PyObject *items) {
    if (!PyList_Check(list)) { BAD_CALL(); return -1; }
    return done(PyObject_CallMethod(list, "extend", "(O)", items));
}
int PyList_Clear(PyObject *list) {
    if (!PyList_Check(list)) { BAD_CALL(); return -1; }
    return done(PyObject_CallMethod(list, "clear", NULL));
}
PyObject *PySet_Pop(PyObject *set) { return PyObject_CallMethod(set, "pop", NULL); }

static PyObject *mapping_list(PyObject *o, const char *method) {
    PyObject *v = PyObject_CallMethod(o, method, NULL);
    if (v == NULL || PyList_CheckExact(v)) return v;
    PyObject *l = PySequence_List(v);
    Py_DECREF(v);
    return l;
}
PyObject *PyMapping_Keys(PyObject *o) { return mapping_list(o, "keys"); }
PyObject *PyMapping_Values(PyObject *o) { return mapping_list(o, "values"); }
Py_ssize_t PyMapping_Size(PyObject *o) { return PyObject_Size(o); }
Py_ssize_t PyMapping_Length(PyObject *o) { return PyObject_Size(o); }
int PyMapping_SetItemString(PyObject *o, const char *key, PyObject *v) {
    PyObject *k = PyUnicode_FromString(key);
    if (k == NULL) return -1;
    int r = PyObject_SetItem(o, k, v);
    Py_DECREF(k);
    return r;
}
/* 1 and the value, 0 and NULL for a KeyError, -1 and NULL for any other. */
int PyMapping_GetOptionalItem(PyObject *o, PyObject *key, PyObject **result) {
    *result = PyObject_GetItem(o, key);
    if (*result != NULL) return 1;
    if (!PyErr_ExceptionMatches(PyExc_KeyError)) return -1;
    PyErr_Clear();
    return 0;
}
int PyMapping_GetOptionalItemString(PyObject *o, const char *key, PyObject **result) {
    PyObject *k = PyUnicode_FromString(key);
    if (k == NULL) { *result = NULL; return -1; }
    int r = PyMapping_GetOptionalItem(o, k, result);
    Py_DECREF(k);
    return r;
}
int PyMapping_HasKeyWithError(PyObject *o, PyObject *key) {
    PyObject *v;
    int r = PyMapping_GetOptionalItem(o, key, &v);
    Py_XDECREF(v);
    return r;
}
int PyMapping_HasKeyStringWithError(PyObject *o, const char *key) {
    PyObject *v;
    int r = PyMapping_GetOptionalItemString(o, key, &v);
    Py_XDECREF(v);
    return r;
}
/* These two have no way to report an error: CPython prints it. */
int PyMapping_HasKey(PyObject *o, PyObject *key) {
    int r = PyMapping_HasKeyWithError(o, key);
    if (r < 0) PyErr_WriteUnraisable(o);
    return r > 0;
}
int PyMapping_HasKeyString(PyObject *o, const char *key) {
    int r = PyMapping_HasKeyStringWithError(o, key);
    if (r < 0) PyErr_WriteUnraisable(o);
    return r > 0;
}

int PyObject_DelAttr(PyObject *o, PyObject *name) { return PyObject_SetAttr(o, name, NULL); }
int PyObject_DelAttrString(PyObject *o, const char *name) { return PyObject_SetAttrString(o, name, NULL); }
int PyObject_DelItemString(PyObject *o, const char *key) {
    PyObject *k = PyUnicode_FromString(key);
    if (k == NULL) return -1;
    int r = PyObject_DelItem(o, k);
    Py_DECREF(k);
    return r;
}
int PyObject_GetOptionalAttrString(PyObject *o, const char *name, PyObject **result) {
    PyObject *n = PyUnicode_FromString(name);
    if (n == NULL) { *result = NULL; return -1; }
    int r = PyObject_GetOptionalAttr(o, n, result);
    Py_DECREF(n);
    return r;
}
int PyObject_HasAttrStringWithError(PyObject *o, const char *name) {
    PyObject *v;
    int r = PyObject_GetOptionalAttrString(o, name, &v);
    Py_XDECREF(v);
    return r;
}

PyObject *PyClassMethod_New(PyObject *f) { return call_in("builtins", "classmethod", "(O)", f); }
PyObject *PyStaticMethod_New(PyObject *f) { return call_in("builtins", "staticmethod", "(O)", f); }

/* obj itself when its data are contiguous in the order asked for ('C', 'F',
   or 'A' for either), and otherwise a view of a copy that is; there is no
   copy to write into. */
PyObject *PyMemoryView_GetContiguous(PyObject *obj, int buffertype, char order) {
    PyObject *view = PyMemoryView_FromObject(obj);
    if (view == NULL) return NULL;
    PyObject *c = PyObject_GetAttrString(view, order == 'F' ? "f_contiguous"
                                               : order == 'C' ? "c_contiguous" : "contiguous");
    int is = c != NULL ? PyObject_IsTrue(c) : -1;
    Py_XDECREF(c);
    if (is == 1) return view;
    PyObject *r = NULL;
    if (is == 0 && buffertype == PyBUF_WRITE) {
        PyObject *ro = PyObject_GetAttrString(view, "readonly");
        int readonly = ro != NULL ? PyObject_IsTrue(ro) : -1;
        Py_XDECREF(ro);
        if (readonly >= 0)
            PyErr_SetString(PyExc_BufferError, readonly ? "underlying buffer is not writable"
                                                        : "underlying buffer is not contiguous");
    } else if (is == 0 && order == 'F') {
        /* More than one dimension, and a memoryview here has no strides to
           say that they run the other way. */
        PyErr_SetString(PyExc_BufferError, "Grail has no Fortran-contiguous memoryview of more than one dimension");
    } else if (is == 0) {
        char o[2] = { order, 0 };
        PyObject *b = PyObject_CallMethod(view, "tobytes", "s", o);
        r = b != NULL ? PyMemoryView_FromObject(b) : NULL;
        Py_XDECREF(b);
    }
    Py_DECREF(view);
    return r;
}

/* ==== Modules ========================================================= */

/* A borrowed reference: sys.modules keeps the module. */
PyObject *PyImport_AddModule(const char *name) {
    PyObject *m = PyImport_AddModuleRef(name);
    Py_XDECREF(m);
    return m;
}
PyObject *PyImport_ImportModuleLevel(const char *name, PyObject *globals, PyObject *locals,
                                     PyObject *fromlist, int level) {
    PyObject *n = PyUnicode_FromString(name);
    if (n == NULL) return NULL;
    PyObject *m = PyImport_ImportModuleLevelObject(n, globals, locals, fromlist, level);
    Py_DECREF(n);
    return m;
}
PyObject *PyModule_GetFilenameObject(PyObject *m) {
    PyObject *f = PyObject_GetAttrString(m, "__file__");
    if (f != NULL && PyUnicode_Check(f)) return f;
    Py_XDECREF(f);
    PyErr_Clear();
    PyErr_SetString(PyExc_SystemError, "module filename missing");
    return NULL;
}
PyObject *PyCFunction_NewEx(PyMethodDef *ml, PyObject *self, PyObject *module) {
    return PyCMethod_New(ml, self, module, NULL);
}
PyObject *PyCFunction_New(PyMethodDef *ml, PyObject *self) { return PyCMethod_New(ml, self, NULL, NULL); }

/* ==== The handled exception, and context variables ===================== */

/* What a C ``except'' is handling is in the thread state, where Cython keeps
   it inline; with nothing there, it is what Python code around the call is
   handling. */
static PyObject **handled_slot(void) {
    return *(PyObject ***)(_grail_tstate_bytes() + GRAIL_TSTATE_EXC_INFO_OFFSET);
}
PyObject *PyErr_GetHandledException(void) {
    PyObject *exc = *handled_slot();
    if (exc != NULL && exc != Py_None) return Py_NewRef(exc);
    PyObject *t, *v, *tb;
    PyErr_Fetch(&t, &v, &tb);
    exc = call_in("sys", "exception", "()");
    if (exc == NULL) PyErr_Clear();
    else if (exc == Py_None) { Py_DECREF(exc); exc = NULL; }
    PyErr_Restore(t, v, tb);
    return exc;
}
void PyErr_SetHandledException(PyObject *exc) {
    /* The one Grail is handling itself needs no place here, and would stay
       in it when Grail's handler ends: C puts back what it found. */
    PyObject **slot = handled_slot(), *old = *slot;
    if (exc != NULL && old != exc) {
        *slot = NULL;
        PyObject *now = PyErr_GetHandledException();
        *slot = old;
        Py_XDECREF(now);
        if (now == exc) exc = NULL;
    }
    Py_XINCREF(exc);
    *slot = exc;
    Py_XDECREF(old);
}
void PyErr_GetExcInfo(PyObject **type, PyObject **value, PyObject **traceback) {
    PyObject *exc = PyErr_GetHandledException();
    *value = exc;
    *type = exc != NULL ? Py_NewRef((PyObject *)Py_TYPE(exc)) : NULL;
    *traceback = exc != NULL ? PyException_GetTraceback(exc) : NULL;
}
/* Takes the references; the type and traceback are the value's. */
void PyErr_SetExcInfo(PyObject *type, PyObject *value, PyObject *traceback) {
    PyErr_SetHandledException(value);
    Py_XDECREF(type);
    Py_XDECREF(value);
    Py_XDECREF(traceback);
}
int PyContextVar_Reset(PyObject *var, PyObject *token) {
    return done(PyObject_CallMethod(var, "reset", "O", token));
}

/* ==== Threads ========================================================= */

typedef struct { int _is_initialized; pthread_key_t _key; } Py_tss_t;
Py_tss_t *PyThread_tss_alloc(void) { return (Py_tss_t *)calloc(1, sizeof(Py_tss_t)); }
int PyThread_tss_is_created(Py_tss_t *key) { return key->_is_initialized; }
int PyThread_tss_create(Py_tss_t *key) {
    if (key->_is_initialized) return 0;
    if (pthread_key_create(&key->_key, NULL) != 0) return -1;
    key->_is_initialized = 1;
    return 0;
}
void PyThread_tss_delete(Py_tss_t *key) {
    if (!key->_is_initialized) return;
    pthread_key_delete(key->_key);
    key->_is_initialized = 0;
}
void PyThread_tss_free(Py_tss_t *key) {
    if (key == NULL) return;
    PyThread_tss_delete(key);
    free(key);
}
int PyThread_tss_set(Py_tss_t *key, void *value) { return pthread_setspecific(key->_key, value) ? -1 : 0; }
void *PyThread_tss_get(Py_tss_t *key) { return pthread_getspecific(key->_key); }

/* threading.get_ident(): Grail's threads share one of the system's. */
unsigned long PyThread_get_thread_ident(void) {
    PyObject *r = call_in("_thread", "get_ident", "()");
    unsigned long n = r != NULL ? PyLong_AsUnsignedLong(r) : 0;
    Py_XDECREF(r);
    return n;
}
int PyGILState_Check(void) { return 1; }

/* The C function a callable offers for a vectorcall, or NULL. */
typedef PyObject *(*grail_vectorcall)(PyObject *, PyObject *const *, size_t, PyObject *);
grail_vectorcall PyVectorcall_Function(PyObject *callable) {
    PyTypeObject *t = callable != NULL ? Py_TYPE(callable) : NULL;
    if (t == NULL || !(t->tp_flags & Py_TPFLAGS_HAVE_VECTORCALL) || t->tp_vectorcall_offset <= 0) return NULL;
    return *(grail_vectorcall *)((char *)callable + t->tp_vectorcall_offset);
}
Py_ssize_t PyVectorcall_NARGS(size_t nargsf) { return (Py_ssize_t)(nargsf & ~((size_t)1 << 63)); }

/* ==== The interpreter ================================================= */

void Py_IncRef(PyObject *o) { Py_XINCREF(o); }
void Py_DecRef(PyObject *o) { Py_XDECREF(o); }

const char *Py_GetVersion(void) {
    static char version[250];
    if (version[0] == 0) {
        PyObject *v = PySys_GetObject("version");
        const char *s = v != NULL ? PyUnicode_AsUTF8(v) : NULL;
        if (s == NULL) { PyErr_Clear(); return "3.14.0"; }
        snprintf(version, sizeof version, "%s", s);
    }
    return version;
}
int Py_GetRecursionLimit(void) {
    PyObject *r = call_in("sys", "getrecursionlimit", "()");
    long n = r != NULL ? PyLong_AsLong(r) : 1000;
    Py_XDECREF(r);
    return (int)n;
}

/* The objects whose repr is running, so that one holding itself can print
   "..." -- CPython keeps the list in the thread state's dict. */
static PyObject **g_in_repr = NULL;
static size_t g_in_repr_count = 0, g_in_repr_room = 0;
int Py_ReprEnter(PyObject *o) {
    for (size_t i = 0; i < g_in_repr_count; i++)
        if (g_in_repr[i] == o) return 1;
    if (g_in_repr_count == g_in_repr_room) {
        size_t room = g_in_repr_room ? g_in_repr_room * 2 : 16;
        PyObject **more = (PyObject **)realloc(g_in_repr, room * sizeof(*more));
        if (more == NULL) { PyErr_NoMemory(); return -1; }
        g_in_repr = more;
        g_in_repr_room = room;
    }
    g_in_repr[g_in_repr_count++] = o;
    return 0;
}
void Py_ReprLeave(PyObject *o) {
    for (size_t i = g_in_repr_count; i-- > 0; )
        if (g_in_repr[i] == o) {
            g_in_repr[i] = g_in_repr[--g_in_repr_count];
            return;
        }
}

/* ==== The names PY_SSIZE_T_CLEAN gives the argument functions ========= */

int _PyArg_ParseTuple_SizeT(PyObject *args, const char *format, ...) {
    va_list va;
    va_start(va, format);
    int r = PyArg_VaParse(args, format, va);
    va_end(va);
    return r;
}
int _PyArg_ParseTupleAndKeywords_SizeT(PyObject *args, PyObject *kwargs, const char *format,
                                       const char *const *kwlist, ...) {
    va_list va;
    va_start(va, kwlist);
    int r = PyArg_VaParseTupleAndKeywords(args, kwargs, format, kwlist, va);
    va_end(va);
    return r;
}
PyObject *_Py_BuildValue_SizeT(const char *format, ...) {
    va_list va;
    va_start(va, format);
    PyObject *r = Py_VaBuildValue(format, va);
    va_end(va);
    return r;
}

}   /* extern "C" */
