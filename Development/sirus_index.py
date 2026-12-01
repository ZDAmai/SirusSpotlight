"""Offline-testable index; network access requires explicit authorization."""
import json
import sqlite3
from urllib.parse import urlencode

BASE = "https://sirus.org/api/base/22/"
TOOLTIP_BASE = "https://api.sirus.org/api/base/22/"
def list_url(kind, page=1, category=None, rank=None):
    if kind not in {"items", "npcs", "objects", "zones"}:
        raise ValueError("Unknown catalog")
    params = {"lang": "ru", "page": page}
    if category is not None:
        if kind != "objects":
            raise ValueError("Category only verified for objects")
        params["category"] = category
    if rank is not None:
        if kind != "npcs":
            raise ValueError("Rank only verified for NPCs")
        params["rank"] = rank
    return BASE + kind + "?" + urlencode(params)

def tooltip_url(ids):
    ids = list(dict.fromkeys(ids))
    if not 1 <= len(ids) <= 4 or any(type(i) is not int or i <= 0 for i in ids):
        raise ValueError("Pilot batch: 1-4 positive IDs")
    return TOOLTIP_BASE + "tooltip/item/many?" + urlencode(
        [("lang", "ru")] + [("ids[]", i) for i in ids])

def init(db):
    db.executescript("""
    CREATE TABLE IF NOT EXISTS catalog (
        kind TEXT NOT NULL, entry INTEGER NOT NULL, payload TEXT NOT NULL,
        PRIMARY KEY(kind, entry));
    CREATE TABLE IF NOT EXISTS checkpoints (
        stream TEXT PRIMARY KEY, next_page INTEGER NOT NULL);
    CREATE TABLE IF NOT EXISTS tooltips (
        entry INTEGER PRIMARY KEY, payload TEXT NOT NULL);
    """)

def canonical(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))

def next_page(db, stream):
    row = db.execute("SELECT next_page FROM checkpoints WHERE stream=?", (stream,)).fetchone()
    return row[0] if row else 1

def store_page(db, kind, stream, page, response):
    if kind not in {"items", "npcs", "objects", "zones"}:
        raise ValueError("Unknown catalog")
    meta = response["meta"]
    rows = response["data"]
    if page != next_page(db, stream) or meta["current_page"] != page:
        raise ValueError("Unexpected page")
    last = meta["last_page"]
    if not isinstance(rows, list) or not 1 <= page <= last or (not rows and page < last):
        raise ValueError("Invalid page")
    changed = 0
    with db:
        for row in rows:
            entry = row["entry"]
            if type(entry) is not int or entry <= 0:
                raise ValueError("Invalid entry")
            payload = canonical(row)
            cursor = db.execute("""INSERT INTO catalog VALUES (?,?,?)
                ON CONFLICT(kind,entry) DO UPDATE SET payload=excluded.payload
                WHERE catalog.payload<>excluded.payload""", (kind, entry, payload))
            changed += cursor.rowcount
        db.execute("""INSERT INTO checkpoints VALUES (?,?)
            ON CONFLICT(stream) DO UPDATE SET next_page=excluded.next_page""",
            (stream, page+1 if page < last else 0))
    return changed

def store_tooltips(db, ids, response):
    rows = response["data"]
    expected = set(ids)
    if not isinstance(rows, list) or len(rows) != len(expected):
        raise ValueError("Incomplete batch")
    if {r["entry"] for r in rows} != expected or any(r["realm_id"] != 22 for r in rows):
        raise ValueError("Unexpected item or realm")
    with db:
        db.executemany("""INSERT INTO tooltips VALUES (?,?)
            ON CONFLICT(entry) DO UPDATE SET payload=excluded.payload
            WHERE tooltips.payload<>excluded.payload""",
            [(r["entry"], canonical(r)) for r in rows])
