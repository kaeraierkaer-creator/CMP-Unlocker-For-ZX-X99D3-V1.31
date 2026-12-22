# SPDX-License-Identifier: MIT
"""Compare the embedded FULL EFI with a fresh build from the pinned Rust toolchain."""
import argparse
import hashlib
from pathlib import Path


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("built", type=Path)
    parser.add_argument("embedded", type=Path)
    args = parser.parse_args()
    try:
        built = args.built.read_bytes()
        embedded = args.embedded.read_bytes()
        if built != embedded:
            print(f"built FULL EFI: {len(built)} bytes, SHA-256 {hashlib.sha256(built).hexdigest()}")
            print(f"embedded EFI:   {len(embedded)} bytes, SHA-256 {hashlib.sha256(embedded).hexdigest()}")
            if len(built) == len(embedded):
                diffs = [(i, x, y) for i, (x, y) in enumerate(zip(built, embedded)) if x != y]
                print(f"differing bytes: {len(diffs)}")
                for i, x, y in diffs[:64]:
                    print(f"  0x{i:X}: built={x:02X} embedded={y:02X}")
            else:
                print("sizes differ")
            parser.exit(1, "Embedded EFI differs from the Rust FULL build.\n")
    except OSError as error:
        parser.exit(1, f"{error}\n")
