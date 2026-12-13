#!/usr/bin/env python3
"""Decode a Path of Building / poe.ninja build code to XML, or encode XML back to a code.

  python3 tools/decode.py CODE_FILE            > build.xml
  python3 tools/decode.py --encode build.xml   > code.txt
  echo CODE | python3 tools/decode.py -        > build.xml

A code is base64url (- and _ instead of + and /, padding optional) of zlib-deflated XML.
"""
import base64, sys, zlib


def decode(code: str) -> str:
    s = "".join(code.split())
    if "pobb.in/" in s or "poe.ninja/" in s:
        sys.exit("That is a link, not a code. Open it and copy the export code instead.")
    s = s.replace("-", "+").replace("_", "/")
    s += "=" * (-len(s) % 4)
    return zlib.decompress(base64.b64decode(s)).decode("utf-8")


def encode(xml: str) -> str:
    return base64.urlsafe_b64encode(zlib.compress(xml.encode("utf-8"), 9)).decode("ascii")


def main(argv):
    if len(argv) >= 2 and argv[0] == "--encode":
        sys.stdout.write(encode(open(argv[1], encoding="utf-8").read()))
        return
    if len(argv) != 1:
        sys.exit(__doc__)
    data = sys.stdin.read() if argv[0] == "-" else open(argv[0], encoding="utf-8").read()
    if data.lstrip().startswith("<"):
        sys.stdout.write(data)  # already XML
    else:
        sys.stdout.write(decode(data))


if __name__ == "__main__":
    main(sys.argv[1:])
