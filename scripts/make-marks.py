#!/usr/bin/env python3
"""Writes Sources/UnibrowNotchUI/MarkData.swift from the drawings in marks/*.json. With --check: fails if it is old.

A drawing is a square of characters per frame: `.` is empty, `a`, `b`, … are the entries of `alphas`.
The first mark of a state in ORDER is its default.
"""
import base64, json, pathlib, sys, zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
TARGET = ROOT / "Sources/UnibrowNotchUI/MarkData.swift"
ORDER = {
    "needsYou": ("needs-you", ["question", "message", "bell", "prompt", "beacon"]),
    "failed": ("failed", ["cracked", "meteor", "flatline", "bug", "cross"]),
    "working": ("working", ["globe", "dot-globe", "orbits", "ring", "asterisk"]),
    "finished": ("finished", ["check", "flag", "laurel", "trophy", "tree"]),
}
CELLS = ".abcdefghijklmnopqrstuvwxyz"

lines = [
    "// Written by scripts/make-marks.py from marks/*.json. Do not edit.",
    "",
    "extension NotchMark {",
    "    /// Every mark, per state in the menu's order; the first is the state's default.",
    "    static let drawings: [Drawing] = [",
]
for state, (prefix, names) in ORDER.items():
    for name in names:
        mark = json.loads((ROOT / f"marks/{prefix}-{name}.json").read_text())
        side = len(mark["frames"][0])
        cells = bytearray()
        for frame in mark["frames"]:
            assert len(frame) == side and all(len(row) == side for row in frame), name
            for row in frame:
                cells += bytes(round(mark["alphas"][CELLS.index(cell)] * 255) for cell in row)
        assert max(mark["order"]) < len(mark["frames"]) and mark["still"] < len(mark["order"]), name
        deflate = zlib.compressobj(9, zlib.DEFLATED, -15)
        packed = base64.b64encode(deflate.compress(bytes(cells)) + deflate.flush()).decode()
        lines += [
            "        Drawing(",
            f'            mark: NotchMark(status: .{state}, name: "{name}", title: "{mark["title"]}"),',
            f'            color: 0x{mark["color"][1:].upper()}, side: {side}, milliseconds: {mark["millisecondsPerFrame"]},'
            f' repeats: {str(mark["repeats"]).lower()}, still: {mark["still"]},',
            f'            order: {mark["order"]},',
            f'            packed: "{packed}"),',
        ]
text = "\n".join(lines + ["    ]", "}", ""])
if "--check" in sys.argv:
    sys.exit(0 if TARGET.read_text() == text else "MarkData.swift is old: run scripts/make-marks.py")
TARGET.write_text(text)
