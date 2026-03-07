#!/usr/bin/env python3

import os
import struct
import sys
import zipfile
from pathlib import Path

WIFI_BLOBS = [
    "WIFI_MT6639_PATCH_MCU_2_1_hdr.bin",
    "WIFI_RAM_CODE_MT6639_2_1.bin",
]


def find_mtkwlan_dat(input_path: Path) -> bytes:
    if input_path.is_dir():
        matches = sorted(
            candidate
            for candidate in input_path.rglob("*")
            if candidate.is_file() and candidate.name.lower() == "mtkwlan.dat"
        )
        if not matches:
            raise RuntimeError(f"no mtkwlan.dat found under directory: {input_path}")

        return matches[0].read_bytes()

    if zipfile.is_zipfile(input_path):
        with zipfile.ZipFile(input_path) as zf:
            candidates = sorted(
                name for name in zf.namelist() if Path(name).name.lower() == "mtkwlan.dat"
            )
            if not candidates:
                raise RuntimeError(f"no mtkwlan.dat found inside archive: {input_path}")

            return zf.read(candidates[0])

    return input_path.read_bytes()


def extract_by_name(data: bytes, name: str, output_path: Path) -> None:
    name_bytes = name.encode("ascii")
    idx = data.find(name_bytes)
    if idx == -1:
        raise RuntimeError(f"firmware entry '{name}' not found in mtkwlan.dat")

    entry_pos = idx + len(name_bytes)

    while entry_pos < len(data) and data[entry_pos] == 0x00:
        entry_pos += 1

    if all(48 <= b <= 57 for b in data[entry_pos : entry_pos + 14]):
        entry_pos += 14

    entry_pos = (entry_pos + 3) & ~3

    data_offset = struct.unpack_from("<I", data, entry_pos)[0]
    data_size = struct.unpack_from("<I", data, entry_pos + 4)[0]

    blob = data[data_offset : data_offset + data_size]
    if len(blob) != data_size:
        raise RuntimeError(
            f"size mismatch for '{name}': expected {data_size}, got {len(blob)}"
        )

    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_bytes(blob)
    print(f"Extracted {name}: {len(blob)} bytes -> {output_path}")


def main() -> int:
    if len(sys.argv) != 3:
        print(
            "usage: extract_mt7927_firmware.py <windows-driver-archive|mtkwlan.dat|extracted-dir> <output-dir>",
            file=sys.stderr,
        )
        return 1

    input_path = Path(sys.argv[1]).expanduser().resolve()
    output_dir = Path(sys.argv[2]).expanduser().resolve()

    if not input_path.exists():
        print(f"input not found: {input_path}", file=sys.stderr)
        return 1

    data = find_mtkwlan_dat(input_path)
    output_dir.mkdir(parents=True, exist_ok=True)

    for blob_name in WIFI_BLOBS:
        extract_by_name(data, blob_name, output_dir / blob_name)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
