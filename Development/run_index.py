"""Bounded opt-in index importer. Reuse the same SQLite file to resume."""
import argparse
import json
import sqlite3
import time
from urllib.request import Request, urlopen
from sirus_index import init, list_url, next_page, store_page, tooltip_url, store_tooltips

def run(db, kind, category, rank, budget, fetch):
    init(db)
    stream = f"{kind}:{category}:{rank}"
    changed = requests = 0
    while requests < budget:
        page = next_page(db, stream)
        if page == 0:
            break
        response = fetch(list_url(kind, page, category, rank))
        changed += store_page(db, kind, stream, page, response)
        requests += 1
    return requests, changed, next_page(db, stream)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--db", default="sirus-index.sqlite")
    p.add_argument("--kind", choices=["items","npcs","objects","zones"], default="items")
    p.add_argument("--category", type=int)
    p.add_argument("--rank", type=int)
    p.add_argument("--pages", type=int, default=2)
    p.add_argument("--delay", type=float, default=10)
    p.add_argument("--authorized", action="store_true")
    p.add_argument("--tooltip-ids", nargs="+", type=int)
    a = p.parse_args()
    if not a.authorized or not 1 <= a.pages <= 10 or not a.delay >= 10:
        p.error("Requires confirmed API permission; pilot limited to 10 pages, 10s delay")
    def fetch(url):
        time.sleep(a.delay)
        with urlopen(Request(url, headers={"Accept":"application/json",
            "User-Agent":"SirusSpotlight-data-collector/0.1"}), timeout=30) as reply:
            return json.load(reply)
    with sqlite3.connect(a.db) as db:
        init(db)
        if a.tooltip_ids:
            store_tooltips(db, a.tooltip_ids, fetch(tooltip_url(a.tooltip_ids)))
            print("Batch stored.")
        else:
            print("Requests, changed records, next page:", run(
                db, a.kind, a.category, a.rank, a.pages, fetch))
if __name__ == "__main__":
    main()
