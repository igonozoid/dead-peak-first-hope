#!/usr/bin/env python3
"""Extrai os textos do jogo e gera os arquivos de idioma gettext (.po).

O português (pt_BR) é o idioma-fonte: cada texto em português é a chave (msgid).
  i18n/pt_BR.po  -> msgstr = msgid
  i18n/en.po     -> inglês, a partir de tools/translations.json
  i18n/es.po     -> espanhol, a partir de tools/translations.json

Uso (na pasta app/):  python3 tools/i18n.py
Sai com código 1 se faltar tradução para algum texto.
"""
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TR = re.compile(r'tr\("((?:[^"\\]|\\.)*)"\)')
MSG = re.compile(r'_(?:fail|run_over)\("((?:[^"\\]|\\.)*)"\)')
DATA_FILES = {"game/phase_defs.gd", "core/upgrade_defs.gd", "core/ride_profiles.gd"}
DATA_VALUE = re.compile(r'(?:"(?:title|subtitle|hint|touch_hint|story)"|&"\w+"):\s*"((?:[^"\\]|\\.)*)"')
# Arquivos Soviéticos: ["id", "tipo", "título", "texto"]
ARCHIVE = re.compile(r'\["\d-\d", "((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)"\]')
LANGS = ["en", "es"]


def unescape(s):
    return s.replace('\\"', '"').replace("\\n", "\n")


def escape(s):
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def extract():
    found = []
    seen = set()
    for path in sorted(glob.glob(os.path.join(ROOT, "**", "*.gd"), recursive=True)):
        rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
        if rel.startswith("tests/") or rel.startswith("tools/"):
            continue
        src = open(path, encoding="utf-8").read()
        pats = [TR, MSG] + ([DATA_VALUE] if rel in DATA_FILES else [])
        if rel == "core/archives.gd":
            pats = pats + [ARCHIVE]
        for pat in pats:
            for m in pat.finditer(src):
                for g in m.groups():
                    s = unescape(g)
                    if s and s not in seen:
                        seen.add(s)
                        found.append(s)
    return found


def write_po(path, lang, pairs):
    with open(path, "w", encoding="utf-8") as f:
        f.write('msgid ""\nmsgstr ""\n"Content-Type: text/plain; charset=UTF-8\\n"\n"Language: %s\\n"\n\n' % lang)
        for k, v in pairs:
            f.write('msgid "%s"\nmsgstr "%s"\n\n' % (escape(k), escape(v)))


def main():
    keys = extract()
    tpath = os.path.join(ROOT, "tools", "translations.json")
    table = json.load(open(tpath, encoding="utf-8")) if os.path.exists(tpath) else {}
    missing = []
    write_po(os.path.join(ROOT, "i18n", "pt_BR.po"), "pt_BR", [(k, k) for k in keys])
    for lang in LANGS:
        pairs = []
        for k in keys:
            v = table.get(k, {}).get(lang, "")
            if not v:
                missing.append((lang, k))
            pairs.append((k, v))
        write_po(os.path.join(ROOT, "i18n", "%s.po" % lang), lang, pairs)
    # a tabela guarda só os textos que o código ainda usa (sem chaves órfãs)
    orphans = sorted(k for k in table if k not in set(keys))
    table = {k: table.get(k, {l: "" for l in LANGS}) for k in keys}
    json.dump(table, open(tpath, "w", encoding="utf-8"), ensure_ascii=False, indent=1, sort_keys=True)
    print("%d textos; %d traduções faltando; %d chaves órfãs removidas" % (len(keys), len(missing), len(orphans)))
    for k in orphans:
        print("  removida: %s" % k)
    for lang, k in missing:
        print("  falta [%s]: %s" % (lang, k))
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
