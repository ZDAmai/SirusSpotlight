"""Offline verified object/creature detail imports, for source navigation."""
import json
from pathlib import Path
from sirus_index import canonical

def init_entities(db):
    db.execute("""CREATE TABLE IF NOT EXISTS entity_details (
        kind TEXT NOT NULL, entry INTEGER NOT NULL, payload TEXT NOT NULL,
        PRIMARY KEY(kind,entry))""")
    db.commit()

def parse_entity(response):
    kinds = [k for k in ("creature","object") if k in response]
    if len(kinds)!=1:
        raise ValueError("Expected one creature or game object")
    kind = kinds[0]
    data = response[kind]
    entry = data["entry"]
    if type(entry) is not int or entry<=0 or data.get("realm_id",22)!=22:
        raise ValueError("Wrong ID or realm")
    if not isinstance(data.get("locations"),list) or not isinstance(data.get("spawns"),list):
        raise ValueError("Invalid source geometry")
    return kind,entry,data

def store_entity(db,response):
    kind,entry,data = parse_entity(response)
    init_entities(db)
    with db:
        db.execute("""INSERT INTO entity_details VALUES (?,?,?)
            ON CONFLICT(kind,entry) DO UPDATE SET payload=excluded.payload
            WHERE entity_details.payload<>excluded.payload""",(kind,entry,canonical(data)))

def read_entities(db):
    if not db.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name='entity_details'").fetchone():
        return {}
    return {(kind,entry):json.loads(payload) for kind,entry,payload in
            db.execute("SELECT kind,entry,payload FROM entity_details")}

if __name__=="__main__":
    import argparse
    import sqlite3
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--db",required=True)
    p.add_argument("files",nargs="+",type=Path)
    a=p.parse_args()
    with sqlite3.connect(a.db) as db:
        for f in a.files:
            store_entity(db,json.loads(f.read_text(encoding="utf-8")))
