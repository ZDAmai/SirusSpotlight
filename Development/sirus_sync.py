"""Opt-in collector; no scheduled traffic. Python 3 standard library."""
import argparse
import json
import sqlite3
import time
from urllib.request import Request, urlopen
from urllib.error import HTTPError
from pathlib import Path
from classify_items import classify

BASE = "https://sirus.su/api/base/22/"
EXCLUDED = {"see_also", "shared_cooldown"}

def normalize(payload, entry):
    item, tooltip = payload["item"], payload["tooltip"]
    if item["entry"] != entry or tooltip["realm_id"] != 22:
        raise ValueError("Unexpected item or realm")
    tabs = payload["tabs"]
    if not isinstance(tabs, list):
        raise ValueError("Invalid tabs")
    return {"entry": entry, "item": item, "tooltip": tooltip,
            "tabs": [t for t in tabs if t["id"] not in EXCLUDED]}

def fetch(path, delay):
    time.sleep(delay)
    req = Request(BASE + path, headers={"Accept": "application/json",
                  "User-Agent": "SirusSpotlight-data-collector/0.1"})
    # Fail closed on any HTTP error, including 429 and 403.
    with urlopen(req, timeout=30) as response:
        return json.load(response)

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--db", default="sirus-cache.sqlite")
    p.add_argument("--output", default="sirus-sample.json")
    p.add_argument("--limit", type=int, default=10)
    p.add_argument("--delay", type=float, default=5)
    p.add_argument("--ids", type=int, nargs="+", help="Targeted item IDs instead of catalog scan")
    p.add_argument("--authorized", action="store_true")
    a = p.parse_args()
    if not a.authorized:
        p.error("Confirm permission and applicable rate limits before live requests")
    if not 1 <= a.limit <= 100 or not a.delay >= 5:
        p.error("Pilot only: 1-100 items, delay >= 5 seconds")
    with sqlite3.connect(a.db) as db:
        db.execute("CREATE TABLE IF NOT EXISTS items (entry INTEGER PRIMARY KEY, payload TEXT NOT NULL)")
        done = 0
        page = 1
        while done < a.limit:
            if a.ids:
                for entry in dict.fromkeys(a.ids):
                    if done >= a.limit:
                        break
                    if db.execute("SELECT 1 FROM items WHERE entry=?", (entry,)).fetchone():
                        continue
                    payload = normalize(fetch(f"details/item/{entry}?lang=ru", a.delay), entry)
                    db.execute("INSERT INTO items VALUES (?,?)", (entry, json.dumps(payload, ensure_ascii=False)))
                    db.commit()
                    done += 1
                break
            listing = fetch(f"items?lang=ru&page={page}", a.delay)
            for row in listing["data"]:
                entry = int(row["entry"])
                if db.execute("SELECT 1 FROM items WHERE entry=?", (entry,)).fetchone():
                    continue
                payload = normalize(fetch(f"details/item/{entry}?lang=ru", a.delay), entry)
                db.execute("INSERT INTO items VALUES (?,?)", (entry, json.dumps(payload, ensure_ascii=False)))
                db.commit()
                done += 1
                if done >= a.limit:
                    break
            if page >= int(listing["meta"]["last_page"]):
                break
            page += 1
        records = [json.loads(r[0]) for r in db.execute("SELECT payload FROM items ORDER BY entry")]
        for record in records:
            status, evidence = classify(record)
            record['classification'] = status
            record['classification_evidence'] = evidence
        target = Path(a.output)
        tmp = target.with_suffix(target.suffix + ".tmp")
        tmp.write_text(json.dumps(records, ensure_ascii=False), encoding="utf-8")
        tmp.replace(target)
        print(f"New: {done}; cached: {len(records)}")

if __name__ == "__main__":
    main()
