#!/usr/bin/env python3

import os
import struct
import sys
import zipfile
from pathlib import Path

BT_BLOB = "BT_RAM_CODE_MT6639_2_1_hdr.bin"


def load_container_data(input_path: Path) -> bytes:
    if input_path.is_dir():
        preferred_names = {"mtkbt.dat", "mtkwlan.dat"}
        matches = sorted(
            candidate
            for candidate in input_path.rglob("*")
            if candidate.is_file() and candidate.name.lower() in preferred_names
        )
        if not matches:
            raise RuntimeError(f"no mtkbt.dat or mtkwlan.dat found under: {input_path}")

        matches.sort(key=lambda p: (p.name.lower() != "mtkbt.dat", str(p)))
        return matches[0].read_bytes()

    if zipfile.is_zipfile(input_path):
        with zipfile.ZipFile(input_path) as zf:
            candidates = sorted(
                name
                for name in zf.namelist()
                if Path(name).name.lower() in {"mtkbt.dat", "mtkwlan.dat"}
            )
            if not candidates:
                raise RuntimeError(f"no mtkbt.dat or mtkwlan.dat found inside archive: {input_path}")

            candidates.sort(key=lambda name: (Path(name).name.lower() != "mtkbt.dat", name))
            return zf.read(candidates[0])

    return input_path.read_bytes()


def extract_by_name(data: bytes, name: str, output_path: Path) -> None:
    name_bytes = name.encode("ascii")
    idx = data.find(name_bytes)
    if idx == -1:
        raise RuntimeError(f"firmware entry '{name}' not found in container")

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
            "usage: extract_mt7927_bluetooth_firmware.py <windows-driver-archive|mtkbt.dat|mtkwlan.dat|extracted-dir> <output-dir>",
            file=sys.stderr,
        )
        return 1

    input_path = Path(sys.argv[1]).expanduser().resolve()
    output_dir = Path(sys.argv[2]).expanduser().resolve()

    if not input_path.exists():
        print(f"input not found: {input_path}", file=sys.stderr)
        return 1

    data = load_container_data(input_path)
    output_dir.mkdir(parents=True, exist_ok=True)
    extract_by_name(data, BT_BLOB, output_dir / BT_BLOB)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
