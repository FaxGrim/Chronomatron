#!/usr/bin/env python3
"""Persistent Chronomatron UART result logger (CSV + Excel XLSX).

On the Nexys A7 USB-JTAG/UART bridge, select the extra serial COM port at
115200, 8-N-1. Requires 'pyserial' for COM port mode. Requires 'openpyxl'
for optional .xlsx output. Examples:

  python -m pip install pyserial openpyxl
  python scripts/scoreboard_logger.py --port COM5
  python scripts/scoreboard_logger.py --stdin --csv scoreboard/attempts.csv

Wire frame (ASCII): SSSS,M,L,R,TTTTT,EE\\n
  SSSS: captured seed (four HEX digits)
  M: F fixed, R random
  L: 1..8
  R: P pass, W wrong, T timeout
  TTTTT: answer duration in hexadecimal milliseconds (legacy 4-digit times also accepted)
  EE: error mask HEX (bit 0 is position 1)
"""
from __future__ import annotations
import argparse
import csv
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path
import re
import sys

VALID = re.compile(r"^([0-9A-F]{4}),([FR]),([1-8]),([PWT]),([0-9A-F]{4,5}),([0-9A-F]{2})$")
COLUMNS = ("timestamp", "seed_hex", "mode", "level", "result", "answer_time_ms", "wrong_positions")
LEVELS = ("Beginner", "Intermediate", "High", "Grand", "Supreme", "Transcendent", "Metaphysic", "Ultrasequencer")


@dataclass(frozen=True)
class Attempt:
    seed_hex: str
    mode: str
    level: int
    result: str
    answer_time_ms: int
    wrong_positions: str

    def record(self) -> dict:
        return {
            "timestamp": datetime.now().astimezone().isoformat(timespec="seconds"),
            "seed_hex": self.seed_hex,
            "mode": "Fixed" if self.mode == "F" else "Random",
            "level": self.level,
            "result": {"P": "PASS", "W": "WRONG", "T": "TIMEOUT"}[self.result],
            "answer_time_ms": self.answer_time_ms,
            "wrong_positions": self.wrong_positions,
        }


def parse_frame(line: str) -> Attempt | None:
    match = VALID.fullmatch(line.strip().upper())
    if not match:
        return None
    seed_hex, mode, level, result, elapsed, error_mask = match.groups()
    if int(elapsed, 16) > 0x1FFFF:
        return None
    err = int(error_mask, 16)
    if result == "P" and err != 0:
        return None
    if result == "T" and err != 0:
        return None
    positions = ", ".join(str(i + 1) for i in range(8) if err & (1 << i))
    return Attempt(seed_hex, mode, int(level), result, int(elapsed, 16), positions)


def write_excel(csv_file: Path, xlsx_file: Path) -> None:
    try:
        from openpyxl import Workbook
        from openpyxl.styles import Font, PatternFill
        from openpyxl.utils import get_column_letter
    except ImportError as error:
        raise SystemExit("Install Excel support: python -m pip install openpyxl") from error
    with csv_file.open(newline="", encoding="utf-8") as handle:
        history = list(csv.DictReader(handle))
    wb = Workbook()
    ws = wb.active
    ws.title = "History"
    ws.append(COLUMNS)
    best: dict[tuple[str, int], dict] = {}
    for row in history:
        row["level"] = int(row["level"])
        row["answer_time_ms"] = int(row["answer_time_ms"])
        ws.append(tuple(row[col] for col in COLUMNS))
        if row["result"] == "PASS":
            key = (row["seed_hex"], row["level"])
            if key not in best or row["answer_time_ms"] < best[key]["answer_time_ms"]:
                best[key] = row
    ws.freeze_panes = "A2"
    ws.auto_filter.ref = ws.dimensions
    top = wb.create_sheet("Best Times")
    top.append(["Seed (hex)", "Level", "Difficulty", "Best time (ms)", "Mode", "Timestamp"])
    for key, row in sorted(best.items(), key=lambda pair: (pair[0][0], pair[0][1])):
        top.append([row["seed_hex"], row["level"], LEVELS[row["level"]-1],
                    row["answer_time_ms"], row["mode"], row["timestamp"]])
    for sheet in (ws, top):
        sheet.freeze_panes = "A2"
        sheet.auto_filter.ref = sheet.dimensions
        for cell in sheet[1]:
            cell.font = Font(bold=True, color="FFFFFF")
            cell.fill = PatternFill("solid", fgColor="1D3156")
        for index, width in enumerate((27, 14, 15, 18, 17, 20, 28)[:sheet.max_column], 1):
            sheet.column_dimensions[get_column_letter(index)].width = width
    xlsx_file.parent.mkdir(parents=True, exist_ok=True)
    # Write to temporary file to avoid losing a previous workbook on interruption.
    temp = xlsx_file.with_name(xlsx_file.stem + ".temp.xlsx")
    wb.save(temp)
    temp.replace(xlsx_file)


def append_frame(frame: str, csv_file: Path, xlsx_file: Path | None = None) -> bool:
    attempt = parse_frame(frame)
    if not attempt:
        print(f"Ignored invalid UART frame: {frame.rstrip()!r}", file=sys.stderr)
        return False
    csv_file.parent.mkdir(parents=True, exist_ok=True)
    write_header = not csv_file.exists() or csv_file.stat().st_size == 0
    with csv_file.open("a", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=COLUMNS)
        if write_header:
            writer.writeheader()
        writer.writerow(attempt.record())
        handle.flush()
    if xlsx_file:
        try:
            write_excel(csv_file, xlsx_file)
        except PermissionError:
            # Excel commonly locks an open workbook on Windows. CSV is safely
            # appended already and the workbook can rebuild on the next event.
            print(f"Excel workbook locked: {xlsx_file}. CSV history is safe; close Excel.", file=sys.stderr)
    print(f"Logged {attempt.mode} seed {attempt.seed_hex}, level {attempt.level}, "
          f"{attempt.result}, {attempt.answer_time_ms} ms, errors {attempt.wrong_positions or '-'}", flush=True)
    return True


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--port", help="Windows COM port, e.g. COM5, or /dev/ttyUSB1")
    group.add_argument("--stdin", action="store_true", help="Read UART-formatted records from standard input")
    parser.add_argument("--baud", type=int, default=115200)
    parser.add_argument("--csv", type=Path, default=Path("scoreboard/attempts.csv"))
    parser.add_argument("--xlsx", type=Path, default=Path("scoreboard/scoreboard.xlsx"))
    args = parser.parse_args()
    if args.stdin:
        for line in sys.stdin:
            append_frame(line, args.csv, args.xlsx)
    else:
        try:
            import serial
        except ImportError as error:
            raise SystemExit("Install UART support: python -m pip install pyserial") from error
        try:
            with serial.Serial(args.port, args.baud, timeout=1) as port:
                print(f"Listening on {port.port} at {args.baud} baud. Ctrl+C to stop.")
                while True:
                    raw = port.readline()
                    if raw:
                        append_frame(raw.decode("ascii", errors="replace"), args.csv, args.xlsx)
        except KeyboardInterrupt:
            print("Stopped. Previous scores remain in the files.")

if __name__ == "__main__":
    main()
