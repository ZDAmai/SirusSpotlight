"""Persistent source queue, independent of list pagination."""
import json
from sirus_sync import normalize
from sirus_index import canonical

def init_sources(db):
    db.execute("""CREATE TABLE IF NOT EXISTS item_sources (
        entry INTEGER PRIMARY KEY, payload TEXT NOT NULL,
        checked_at INTEGER NOT NULL)""")
    db.commit()

def pending(db, now, limit=10, max_age=604800):
    if not 1 <= limit <= 100 or max_age <= 0:
        raise ValueError("Invalid queue limits")
    init_sources(db)
    return [r[0] for r in db.execute("""
        SELECT c.entry FROM catalog c
        LEFT JOIN item_sources s ON s.entry=c.entry
        WHERE c.kind='items' AND (s.entry IS NULL OR s.checked_at<=?)
        ORDER BY CASE WHEN s.entry IS NULL THEN 0 ELSE 1 END,
                 s.checked_at, c.entry LIMIT ?
        """, (now-max_age, limit))]

def store_source(db, entry, response, now):
    payload = canonical(normalize(response, entry))
    init_sources(db)
    with db:
        old = db.execute("SELECT payload FROM item_sources WHERE entry=?", (entry,)).fetchone()
        db.execute("""INSERT INTO item_sources VALUES (?,?,?)
            ON CONFLICT(entry) DO UPDATE SET payload=excluded.payload,
            checked_at=excluded.checked_at""", (entry,payload,now))
    return old is None or old[0] != payload

def collect(db, fetch, now, limit=10, max_age=604800):
    ids = pending(db, now, limit, max_age)
    changed = 0
    for entry in ids:
        response = fetch(f"details/item/{entry}?lang=ru")
        changed += store_source(db, entry, response, now)
    return len(ids), changed
