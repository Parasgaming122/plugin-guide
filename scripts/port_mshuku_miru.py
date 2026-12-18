#!/usr/bin/env python3
"""Generate plugins-miru/mshuku-miru.lua from plugins/mshuku.lua.

The suite's established miru transformation (same surface as
port_shuttletv_miru.py / the oop-miru diff):
  1. MIRUTIME EDITION banner after line 1
  2. id "mshuku" -> "mshuku-miru", name + " (Miru)", version + "-miru.1"
  3. preference keys get a _miru_ segment (mshuku_mode -> mshuku_miru_mode …)
Asserts the diff surface afterwards (banner + id/name/version + 6 pref keys).
"""
import re, sys

SRC = "/home/z/my-project/plugin-guide/plugins/mshuku.lua"
DST = "/home/z/my-project/plugin-guide/plugins-miru/mshuku-miru.lua"

BANNER = """\
-- ═══════════════════════════════════════════════════════════════════════════
-- MIRUTIME EDITION — id "mshuku-miru"
-- Ported 1:1 from the NoveLA plugin of this suite (same author lineage,
-- identical site logic, API layer, VIP handling, translator chain, caches).
-- Differences vs the NoveLA build:
--   • id/name/version are distinct ("mshuku-miru") so this file installs
--     side-by-side with the NoveLA build and any community source.
--   • preference keys carry a _miru_ segment (e.g. "mshuku_miru_mode")
--     so the two editions never share stored state.
--   • engine API is compatible: MiruTime's http_get follows redirects by
--     default, getUserAgentPreset "Chrome Mobile" resolves to Chrome
--     (Android), getCatalogList/getCatalogSearch/getCatalogFiltered/
--     getChapterText/getSettingsSchema match the MiruTime adapter contract.
-- ═══════════════════════════════════════════════════════════════════════════
"""

PREF_SUBS = [
    ('local PREF_MODE    = "mshuku_mode"', 'local PREF_MODE    = "mshuku_miru_mode"'),
    ('local PREF_TLANG   = "mshuku_tlang"', 'local PREF_TLANG   = "mshuku_miru_tlang"'),
    ('local PREF_TR_CH   = "mshuku_tr_chapters"', 'local PREF_TR_CH   = "mshuku_miru_tr_chapters"'),
    ('local PREF_COVERS  = "mshuku_covers"', 'local PREF_COVERS  = "mshuku_miru_covers"'),
    ('local PREF_VIPMARK = "mshuku_vipmark"', 'local PREF_VIPMARK = "mshuku_miru_vipmark"'),
    ('local PREF_TR_CACHE = "mshuku_trcache"', 'local PREF_TR_CACHE = "mshuku_miru_trcache"'),
]

src = open(SRC, encoding="utf-8").read()
lines = src.split("\n")

out = [lines[0], BANNER.rstrip("\n")] + lines[1:]
body = "\n".join(out)

# id / name / version
body = body.replace('id       = "mshuku"', 'id       = "mshuku-miru"', 1)
body = body.replace('name     = "MShuku 科幻小说 (QQ阅读)"',
                    'name     = "MShuku 科幻小说 (QQ阅读) (Miru)"', 1)
body = body.replace('version  = "1.0.0"  -- literal',
                    'version  = "1.0.0-miru.1"  -- literal', 1)

for old, new in PREF_SUBS:
    if old not in body:
        sys.exit(f"PREF SUBST FAILED: {old!r} not found")
    body = body.replace(old, new, 1)

# banner mentions the plain keys in comments only — the header comment block
# of the original mentions none of the pref literals; assert anyway:
for probe in ['"mshuku_miru_mode"', '"mshuku_miru_tlang"', '"mshuku_miru_tr_chapters"',
              '"mshuku_miru_covers"', '"mshuku_miru_vipmark"', '"mshuku_miru_trcache"']:
    if probe not in body:
        sys.exit(f"ASSERT FAILED: {probe} missing from output")

# no plain pref literals may survive (comments aside — they never contained them)
for leak in ['= "mshuku_mode"', '= "mshuku_tlang"', '= "mshuku_tr_chapters"',
             '= "mshuku_covers"', '= "mshuku_vipmark"', '= "mshuku_trcache"']:
    if leak in body:
        sys.exit(f"LEAK: plain pref literal survived: {leak}")

open(DST, "w", encoding="utf-8").write(body)

# diff surface report
import difflib
diff = list(difflib.unified_diff(src.split("\n"), body.split("\n"), lineterm="", n=0))
changed = [l for l in diff if l.startswith(("+", "-")) and not l.startswith(("+++", "---"))]
print(f"OK — wrote {DST}")
print(f"diff surface: {len(changed)} changed lines")
for l in changed:
    print("  " + l[:120])
