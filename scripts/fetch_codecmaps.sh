#!/bin/bash
# Fetch the character mapping tables that test.test_codecmaps_{cn,hk,jp,kr,tw}
# read, into src/python/stdlib/test/data (or the directory given).
#
#   scripts/fetch_codecmaps.sh [DIR]
#
# Each of those tests compares a CJK codec with a published mapping table, one
# character at a time.  CPython doesn't ship the 14 tables (5 MB): its tests
# download them when run with ``-u urlfetch''.  Grail doesn't enable that
# resource, so without the tables all 42 tests SKIP.  A table that is already in
# test/data is used from there, whatever resources are enabled
# (test.support.open_urlresource), so running this once is enough:
#
#   scripts/fetch_codecmaps.sh
#   ./scripts/run_cpython_suite.sh test.test_codecmaps_jp
#
# CI runs it in cpython-conformance.yml and caches the result.  The tables are
# in .gitignore; don't commit them.
#
# WHERE THEY COME FROM.  The CPython project's own copy, over https at a fixed
# commit of github.com/python/pythontestdotnet, then the site that repository
# publishes and CPython's tests download from, www.pythontest.net.  That site is
# http only, which proves nothing, so every file is checked against the SHA-256
# below, and a file that doesn't match is deleted.  The sums were computed on
# 2026-12-31 from the site's files; those are the same bytes as the
# repository's, which haven't changed since they were added in 2014.
#
# Exit status: 0 when every table is there and checked, 1 when one is missing.
set -u

DIR=${1:-$(cd "$(dirname "$0")/.." && pwd)/src/python/stdlib/test/data}
SOURCES=(
  https://raw.githubusercontent.com/python/pythontestdotnet/a226968296ab3054903aa4d0b453714310ebf3e7/www/unicode
  http://www.pythontest.net/unicode
)
TABLES='
f7f83d802c624a73d01b9c68d97b2a178a7608fde52f4f7d4bf2bb668c0a86d2  BIG5.TXT
ccb6fe7b243fe72fa76fc58e7e79c860f066cccc7de9ee5f08338407f48a0b77  BIG5HKSCS-2004.TXT
c9bc0b0cd42e0fbcb82a09635bb5abed86afbdd4abc9e76fa5716638217cb59f  CP932.TXT
b86f601c575e9ab457380b6f7abef03c75499cc6075bdc8b4b27f3f2de74bf6a  CP936.TXT
f57e6fef9d1ed44f445e319a8e1b879ce6b6064520ab571c341e47b892e32abc  CP949.TXT
ed403857b05e07ecd5667c7eff6b25898cb1fefe2d06cfe718d82d631e6058b6  CP950.TXT
dfbe6f9676f0c6336cbb3e0fdbfa513f1c0dd54de7ffa694731b1e8650a1acd5  EUC-CN.TXT
73a52d41ef6afb044bdebf1970a97ebb4872a8719eba3c550ad4049a18012efb  EUC-JISX0213.TXT
3570b41a22b542be3f8bd9e3624ce8df9460d1396f17ec8ba4c43615d32f5e15  EUC-JP.TXT
5868184f682d9d61fb7a61385d187d248c19e2b48c9054da63a4e98c95aadbf8  EUC-KR.TXT
298fcd7c904af23eb7e7f1c8e4b48080a4b4081e5d4ed2eac969a2d7492620b7  JOHAB.TXT
55d52f4e81e827582cc3f05184516b1f57342d5885e8e6c73db890f15372b65b  SHIFTJIS.TXT
45d5d4ba821925e72740f4ae23130f17e6bbf5be6de1d501709a64a8a75a5c78  SHIFT_JISX0213.TXT
a0eccd5460cff9d5ea32194369971286c11af80fb1b09c4d9d77ff046e22b5cc  gb-18030-2000.xml
'

sha256() { # FILE: its sum, by whichever tool this machine has
  if command -v sha256sum > /dev/null; then sha256sum < "$1"; else shasum -a 256 < "$1"; fi | cut -d' ' -f1
}

mkdir -p "$DIR" || exit 1
fetched=0 kept=0 missing=0
source=0 # the first source that hasn't failed; one that has isn't asked again
while read -r sum name; do
  [ -n "$name" ] || continue
  file=$DIR/$name
  if [ -f "$file" ] && [ "$(sha256 "$file")" = "$sum" ]; then
    kept=$((kept + 1)); continue
  fi
  rm -f "$file"
  part=$file.partial
  while [ "$source" -lt ${#SOURCES[@]} ]; do
    url=${SOURCES[$source]}/$name
    rm -f "$part"
    curl -fsSL --connect-timeout 10 --max-time 60 \
      --retry 3 --retry-delay 2 --retry-connrefused -o "$part" "$url"
    # Judged by the file, not by curl's status: with --retry, curl 8.14.1 exits
    # 0 after an error it doesn't retry, a 404 among them.
    if [ ! -s "$part" ]; then
      echo "fetch_codecmaps: $url: not downloaded" >&2
    elif [ "$(sha256 "$part")" != "$sum" ]; then
      echo "fetch_codecmaps: $url: SHA-256 does not match, discarded" >&2
    else
      mv "$part" "$file"; break
    fi
    rm -f "$part"
    source=$((source + 1))
  done
  if [ -f "$file" ]; then fetched=$((fetched + 1)); else missing=$((missing + 1)); fi
done <<< "$TABLES"

echo "fetch_codecmaps: $fetched fetched, $kept already there, $missing missing (in $DIR)"
[ "$missing" -eq 0 ]
