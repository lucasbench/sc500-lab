"""
Compare an ai-readiness scan of the scan target with expected-findings.json.

    <ai-readiness>\\.venv\\Scripts\\python.exe scan-target\\check_scan.py ^
        --aiready C:\\path\\to\\ai-readiness-scan --snapshot C:\\path\\to\\snapshots\\2026-12-08.json

It re-evaluates the saved snapshot with ai-readiness's own rules (read-only, no
network) and prints PASS / FAIL per expected finding. Exit code 1 if any 'must'
finding is missing or a negative control was named.
"""

import argparse
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def check(findings, expected):
    rg = expected["resource_group"].lower() + "/"
    by_id = {}
    for f in findings:
        by_id.setdefault(f.id, []).extend(str(i).lower() for i in (f.items or f.evidence))

    def seen(fid, word):
        return any(i.startswith(rg) and word.lower() in i for i in by_id.get(fid, []))

    rows, failed = [], False
    for fid, word in expected["must"].items():
        ok = seen(fid, word)
        failed |= not ok
        rows.append(("PASS" if ok else "FAIL", fid, word))
    for fid, word in expected["may"].items():
        rows.append(("seen" if seen(fid, word) else "not seen", fid, word))
    for word in expected["never"]:
        hits = sorted({f.id for f in findings if f.severity != "info"
                       and any(str(i).lower().startswith(rg) and word.lower() in str(i).lower()
                               for i in (f.items or f.evidence))})
        failed |= bool(hits)
        rows.append(("FAIL" if hits else "PASS", "never" + (f" ({', '.join(hits)})" if hits else ""), word))
    return rows, failed


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--aiready", required=True, help="path to the ai-readiness-scan repo")
    p.add_argument("--snapshot", required=True, help="snapshot JSON from 'aiready scan --azure'")
    p.add_argument("--expected", default=str(HERE / "expected-findings.json"))
    args = p.parse_args(argv)

    sys.path.insert(0, str(Path(args.aiready).resolve()))
    from aiready import rules                    # the scanner's own rules: what the report shows

    snapshot = json.loads(Path(args.snapshot).read_text(encoding="utf-8"))
    if "azure" not in snapshot:
        sys.exit("This snapshot has no Azure section: run the scan with --azure.")
    expected = json.loads(Path(args.expected).read_text(encoding="utf-8"))
    rows, failed = check(rules.evaluate(snapshot), expected)
    width = max(len(r[1]) for r in rows)
    for status, fid, word in rows:
        print(f"{status:9} {fid:{width}}  {word}")
    print("\nFAILED" if failed else "\nAll expected findings found; negative controls clean.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
