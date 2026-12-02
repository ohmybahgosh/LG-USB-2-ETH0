#!/usr/bin/env python3
"""Check that a kernel image exports every symbol a module imports.

Usage: check-exports.py IMAGE|Module.symvers IMPORTS_FILE [EXTRA_EXPORTS [SOURCE_TREE]]

IMAGE is the decompressed kernel (as kernel-info.py saves it).  A symbol
counts as exported when its name is in the image as a NUL-terminated
string, as in __ksymtab_strings.  Without the TV's own image, a
Module.symvers from a full build of LG's source with the TV's config lists
the exports instead.  IMPORTS_FILE has one symbol per line (`nm -u
module.ko`).  EXTRA_EXPORTS, one symbol per line, lists exports of our own
modules loaded first (like usbnet.ko where the kernel leaves it out).
Exits 1 and lists the missing ones if any aren't there.

Newer toolchains merge string tails, so in a 6.x image `skb_put` can be the
end of `pskb_put` rather than a string of its own.  With SOURCE_TREE, a
name found only that way still counts when the source exports it
(EXPORT_SYMBOL or EXPORT_SYMBOL_GPL), and the result says how many.
"""
import os
import re
import sys


def source_exports(tree, names):
    want = set(names)
    found = set()
    # Plain exports, and the dev_info() family, which drivers/base/core.c
    # exports from inside a macro (define_dev_printk_level)
    pat = re.compile(r'(?:EXPORT_SYMBOL(?:_GPL)?|define_dev_printk_level)\((\w+)')
    for root, dirs, files in os.walk(tree):
        dirs[:] = [d for d in dirs if d not in ('tools', 'Documentation', '.git')]
        for f in files:
            if not f.endswith(('.c', '.S', '.h')):
                continue
            try:
                text = open(os.path.join(root, f), errors='replace').read()
            except OSError:
                continue
            if 'EXPORT_SYMBOL' not in text:
                continue
            found.update(n for n in pat.findall(text) if n in want)
            if found >= want:
                return found
    return found


def main(image, imports, extra=None, tree=None):
    names = [line.strip() for line in open(imports) if line.strip()]
    ours = set(line.strip() for line in open(extra) if line.strip()) if extra else set()
    names = [n for n in names if n not in ours]
    if image.endswith('Module.symvers'):
        have = set(line.split()[1] for line in open(image) if len(line.split()) > 1)
        missing = [n for n in names if n not in have]
    else:
        data = open(image, 'rb').read()
        missing = [n for n in names if b'\0' + n.encode() + b'\0' not in data]
        merged = [n for n in missing if n.encode() + b'\0' in data]
        if tree and merged:
            ok = source_exports(tree, merged)
            missing = [n for n in missing if n not in ok]
            merged = [n for n in merged if n in ok]
        else:
            merged = []
    if missing:
        print('missing exports: ' + ' '.join(missing))
        sys.exit(1)
    if image.endswith('Module.symvers') or not merged:
        print('%d imports, all exported' % len(names))
    else:
        print('%d imports, all exported (%d as merged strings, exported in the source)' % (len(names), len(merged)))


if __name__ == '__main__':
    main(*sys.argv[1:5])
