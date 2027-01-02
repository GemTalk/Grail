# libgrail_signal: how a signal sent to ./grail reaches the Python program (see
# grail_signal.c).  A plain shared library, loaded by CCallout; it needs no
# GemStone headers.
UNAME_S := $(shell uname -s)
ifeq ($(UNAME_S),Darwin)
  EXT = dylib
  SHARED = -dynamiclib
  LIBS =
else
  EXT = so
  SHARED = -shared
  LIBS = -ldl -lpthread
endif
LIB = libgrail_signal.$(EXT)

all: $(LIB)

$(LIB): grail_signal.c
	cc -std=c99 -D_GNU_SOURCE -D_DARWIN_C_SOURCE -Wall -Wextra -Wconversion -Wno-sign-conversion \
	    -fPIC -O2 $(SHARED) -o $(LIB) grail_signal.c $(LIBS)

clean:
	rm -f $(LIB)
