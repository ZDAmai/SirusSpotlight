"""Bounded pipeline. No network traffic without explicit permission."""
import argparse
import json
import sqlite3
import time
from urllib.request import Request, urlopen
from run_index import run
from source_queue import collect
from sirus_index import BASE

def pipeline(db, fetch, now, pages=2, details=4):
    indexed = run(db, "items", None, None, pages, fetch)
    sources = collect(db, lambda path: fetch(BASE + path), now, details)
    return {"index_requests":indexed[0], "index_changes":indexed[1],
            "next_page":indexed[2], "source_requests":sources[0],
            "source_changes":sources[1]}

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--db", default="DataCache/sirus-index.sqlite")
    p.add_argument("--pages", type=int, default=2)
    p.add_argument("--details", type=int, default=4)
    p.add_argument("--delay", type=float, default=10)
    p.add_argument("--authorized", action="store_true")
    a = p.parse_args()
    if not a.authorized or not 1 <= a.pages <= 10 or not 1 <= a.details <= 10 or not a.delay >= 10:
        p.error("Confirmed permission required; pilot only")
    def fetch(url):
        time.sleep(a.delay)
        with urlopen(Request(url, headers={"Accept":"application/json",
            "User-Agent":"SirusSpotlight-data-collector/0.1"}), timeout=30) as reply:
            return json.load(reply)
    with sqlite3.connect(a.db) as db:
        print(json.dumps(pipeline(db, fetch, int(time.time()), a.pages, a.details)))
if __name__ == "__main__":
    main()
