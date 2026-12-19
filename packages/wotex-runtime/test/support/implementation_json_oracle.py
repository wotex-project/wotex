#!/usr/bin/env python3
"""Compute the ordered digest of the integer-only canonical JSON test corpus."""

import argparse
import hashlib
import json
from pathlib import Path


PARTS = (
    "", "🧭", "U\u2028", "é", "x", "/", "\\", "\n",
    '"', "漢", "\U00010000", "\ufffd", "\ue001", "z" * 90, "αα", "🙂z\tሴ",
)
SAFE = 2**53 - 1


def ordered(obj):
    return {name: obj[name] for name in sorted(obj, key=lambda s: s.encode("utf-16be"))}


def corpus():
    for index in range(4096):
        head = PARTS[index % 16]
        tail = PARTS[(index // 16) % 16]
        control = index // 256
        name = head + chr(control) + chr(31 - control) + tail
        obj = ordered({
            name: [tail, SAFE, -SAFE, None, False, index, True, name[::-1]],
            "\ue001": "\\u000B",
            "\U00010000": "A",
            "A": ordered({name: head, '"': tail}),
        })
        yield json.dumps(obj, ensure_ascii=False, separators=(",", ":")).encode("utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    digest = hashlib.sha256()
    for data in corpus():
        digest.update(data + b"\n")
    receipt = digest.hexdigest() + "\n"
    if args.check:
        expected = Path(__file__).with_name("implementation_json_vectors.sha256")
        if expected.read_bytes() != receipt.encode("ascii"):
            raise SystemExit("Canonical JSON corpus digest differs")
    print(receipt, end="")


if __name__ == "__main__":
    main()
