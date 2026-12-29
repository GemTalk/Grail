"""Write phase of tests/scripts/run_grail_upgrade_test.sh, run under Grail n:

    grail write_phase.py <expected.json>

Imports the app inside the transaction that commits it (so the app module is
deployed, as a real app's would be), stores upgrade_app.build() under
gemdb.root['upgrade'], and writes what an app observes about it to
<expected.json>, for the verify phase to compare against under Grail m.
"""
import sys

import gemdb

with gemdb.transaction():
    import upgrade_app
    gemdb.root['upgrade'] = upgrade_app.build()

# json after the transaction, as in verify_phase: json is CPython's package,
# so its first import on a fresh database is a build, which leaves the session
# dirty and gemdb.transaction() refuses to begin.
import json  # noqa: E402

stored = gemdb.root['upgrade']
# ensure_ascii=False: before json was CPython's package, Grail's json wrote a
# character past U+FFFF as one \u escape of five hex digits (\u1f600), which
# a correct reader takes as two characters.  Written as itself, in UTF-8, the
# text reads back the same under any Grail.
with open(sys.argv[1], 'w', encoding='utf-8') as f:
    json.dump(upgrade_app.describe(stored), f, indent=1, sort_keys=True,
              ensure_ascii=False)
print('write phase: stored %d values' % len(stored))
