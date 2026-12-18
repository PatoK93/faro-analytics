"""Small command line for CI and for running a step by hand: python -m faro_analytics.cli load-fixtures. / Línea de comandos chica para CI y para correr un paso a mano."""

import os
import sys
from pathlib import Path

import psycopg

from faro_analytics.ingest import load_rows, read_fixtures

FIXTURES = Path(__file__).resolve().parents[2] / "fixtures" / "events.jsonl"


def main(argv: list[str]) -> int:
    if argv != ["load-fixtures"]:
        print("usage: python -m faro_analytics.cli load-fixtures")
        return 2
    rows = read_fixtures(FIXTURES, "analytics.events")
    with psycopg.connect(os.environ["WAREHOUSE_DSN"]) as connection:
        inserted = load_rows(connection, rows)
    print(f"read {len(rows)}, inserted {inserted}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
