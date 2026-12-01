"""Export indexed items without inventing acquisition data."""
import argparse
import json
import sqlite3
from pathlib import Path
from build_catalog import build, validate
from classify_items import include_in_catalog

CATEGORIES = {0:"consumables",2:"weapons",3:"gems",4:"armor",
              5:"materials",7:"materials",9:"recipes"}
def convert(row, detail=None):
    entry = row["entry"]
    if detail and not include_in_catalog(detail):
        return None
    item = detail["item"] if detail else {}
    tooltip = detail["tooltip"] if detail else {}
    cls = item.get("class", tooltip.get("class"))
    sub = item.get("subclass", tooltip.get("subclass"))
    category = CATEGORIES.get(cls, "other")
    if cls == 15:
        category = {2:"pets",5:"mounts"}.get(sub,"other")
    result = {"id":entry,"name":row["name"],"category":category,
              "status":"indexed","sources":[],
              "provenance":f"https://sirus.org/base/items/{entry}"}
    for target, key in (("level","requiredLevel"),("ilvl","itemLevel")):
        v = row.get(key)
        if type(v) is int and v > 0:
            result[target] = v
    q = row.get("quality")
    if type(q) is int and 0 <= q <= 7:
        result["quality"] = q
    return result

def export(db, seed, date):
    # Preserve curated source records until API mappings are validated.
    items = {it["id"]:it for it in seed["items"]}
    for entry, payload in db.execute("SELECT entry,payload FROM catalog WHERE kind='items' ORDER BY entry"):
        if entry in items:
            continue
        detail = db.execute("SELECT payload FROM item_sources WHERE entry=?", (entry,)).fetchone()
        item = convert(json.loads(payload),json.loads(detail[0]) if detail else None)
        if item:
            items[entry] = item
    return validate({"realm":"x3","date":date,"coverage":"partial",
                     "items":[items[k] for k in sorted(items)]})

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--db",required=True)
    p.add_argument("--seed",default="Development/catalog_x3.json")
    p.add_argument("--date",required=True)
    p.add_argument("--output",required=True)
    a=p.parse_args()
    with sqlite3.connect(Path(a.db).resolve().as_uri()+"?mode=ro",uri=True) as db:
        doc=export(db,json.loads(Path(a.seed).read_text(encoding="utf-8")),a.date)
    build(doc,Path(a.output))
if __name__=="__main__":
    main()
