"""Usage: check-coverage.py REPORT MINIMUM_PERCENT

Checks line coverage in a Cobertura XML report. Any language can produce this
format. The report comes from application code, so it is treated as untrusted.
"""

import sys
import xml.etree.ElementTree as ET
from pathlib import Path


def fail(message: str) -> None:
    print(f"::error::{message}")
    sys.exit(1)


def main() -> None:
    report, minimum = Path(sys.argv[1]), float(sys.argv[2])
    if report.is_symlink() or not report.is_file():
        fail("make test did not produce coverage.xml in the repository root.")
    try:
        lines = [int(line.get("hits", "0")) for line in ET.parse(report).iter("line")]
    except (ET.ParseError, ValueError):
        fail("coverage.xml is not a valid Cobertura report.")
    if not lines:
        fail("coverage.xml contains no measured lines.")
    percent = 100 * sum(hits > 0 for hits in lines) / len(lines)
    if percent < minimum:
        fail(f"Line coverage is {percent:.1f}%. The platform requires {minimum:.0f}%.")
    print(f"Line coverage is {percent:.1f}% (minimum {minimum:.0f}%).")


main()
