"""Prints the weekly report from data/requests.csv and starts the new week."""
import csv
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "data" / "requests.csv"


def main():
    with DATA.open(newline="") as f:
        rows = list(csv.DictReader(f))
    busiest = max(rows, key=lambda row: int(row["requests"]))
    total = sum(int(row["requests"]) for row in rows)
    print(f"hours: {len(rows)}, requests: {total}")
    print(f"busiest hour: {busiest['hour']} with {busiest['requests']} requests")
    DATA.write_text("hour,requests\n")


if __name__ == "__main__":
    main()
