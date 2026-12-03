"""Fails when a key used as 'key'.tr in lib/ has no <string> in the XML files.

Usage: python tool/check_strings.py   (exit code 1 when keys are missing)
"""
import glob
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
LOCALES = tuple(sorted(d for d in os.listdir(os.path.join(ROOT, "lib", "xml_strings")) if d.startswith("values")))


def strings_of(locale):
    path = os.path.join(ROOT, "lib", "xml_strings", locale, "strings.xml")
    with open(path, encoding="utf8") as f:
        return dict(re.findall(r'<string\s+name="([^"]+)">(.*?)</string>', f.read(), re.S))


def keys_of(locale):
    return set(strings_of(locale))


def placeholders(text):
    return sorted(re.findall(r"%\d\$s|%s|%d", text))


used = set()
for f in glob.glob(os.path.join(ROOT, "lib", "**", "*.dart"), recursive=True):
    with open(f, encoding="utf8") as fh:
        s = fh.read()
    used |= {m.group(1) for m in re.finditer(r"'([a-z][a-z0-9_]*)'\.tr(Params)?\b", s)}
    # keys stored in enums/const lists and translated later (labelKey etc.)
    used |= {m.group(1) for m in re.finditer(r"(?:labelKey|titleKey|key)\s*[:=]\s*'([a-z][a-z0-9_]*)'", s)}

failed = False
base = strings_of("values")
for loc in LOCALES:
    cur = strings_of(loc)
    missing = sorted(k for k in used if k not in cur and "_" in k)
    # Mọi locale phải đủ key của bản gốc và khớp placeholder (%1$s...).
    absent = sorted(k for k in base if k not in cur)
    bad_ph = sorted(k for k in base if k in cur and placeholders(base[k]) != placeholders(cur[k]))
    print(f"{loc}: missing {missing} absent {len(absent)} placeholder-mismatch {bad_ph}")
    failed = failed or bool(missing) or bool(absent) or bool(bad_ph)
sys.exit(1 if failed else 0)
