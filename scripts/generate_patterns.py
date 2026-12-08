"""Generate/check CSV vectors from the shared LFSR+Fisher-Yates reference.

Usage: python scripts/generate_patterns.py [--check]
No longer generates a 64-row Verilog ROM; RTL generates these sequences live.
"""
import argparse
import csv
import io
from pathlib import Path
from sequence_model import FIXED_SEEDS, generate
ROOT = Path(__file__).resolve().parents[1]


def make_csv():
    out = io.StringIO()
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow(["seed_index", "seed_hex", "level"] + [f"color{i}" for i in range(1, 9)])
    rows = []
    for index, seed in enumerate(FIXED_SEEDS):
        for level in range(8):
            colors = generate(seed, level)
            writer.writerow([index, f"{seed:04X}", level + 1, *colors])
            rows.append(colors)
    if len(set(rows)) != 64:
        raise ValueError("Fixed-seed patterns must all be different")
    return out.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    opts = parser.parse_args()
    target = ROOT / "data" / "fixed_sequences.csv"
    contents = make_csv()
    if opts.check:
        if not target.exists() or target.read_text(encoding="utf-8") != contents:
            parser.error("data/fixed_sequences.csv is out of date; rerun without --check")
        print("Verified 64 unique LFSR-generated fixed patterns")
    else:
        target.write_text(contents, encoding="utf-8", newline="\n")
        print("Generated data/fixed_sequences.csv")

if __name__ == "__main__":
    main()
