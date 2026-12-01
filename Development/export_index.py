"""Export cached realm-22 items, acquisition sources and verified locations."""
import argparse
from copy import deepcopy
import json
import sqlite3
from pathlib import Path
from build_catalog import build, validate
from classify_items import include_in_catalog
from entity_cache import read_entities
from source_mapping import map_sources, merge_sources, page_url, integer, label

CATEGORIES = {0:"consumables",2:"weapons",3:"gems",4:"armor",
              5:"materials",7:"materials",9:"recipes"}
SLOTS = {1:"Голова",2:"Шея",3:"Плечи",4:"Рубашка",5:"Грудь",6:"Пояс",
         7:"Ноги",8:"Ступни",9:"Запястья",10:"Кисти рук",11:"Палец",
         12:"Аксессуар",13:"Одноручное",14:"Левая рука",15:"Дальний бой",
         16:"Спина",17:"Двуручное",18:"Сумка",19:"Гербовая накидка",
         20:"Грудь",21:"Правая рука",22:"Левая рука",23:"Левая рука",
         24:"Боеприпасы",25:"Метательное",26:"Дальний бой",28:"Реликвия"}

def convert(row, detail=None, tooltip=None, entities=None, date=None):
    entry = row["entry"]
    if detail and not include_in_catalog(detail):
        return None
    item = detail["item"] if detail else {}
    tooltip = detail["tooltip"] if detail else (tooltip or {})
    cls = item.get("class", tooltip.get("class",row.get("class")))
    sub = item.get("subclass", tooltip.get("subclass",row.get("subclass")))
    category = CATEGORIES.get(cls, "other")
    if cls == 15:
        category = {2:"pets",5:"mounts"}.get(sub,"other")
    name = item.get("name") or row["name"]
    sources = map_sources(detail,entities,date)
    result = {"id":entry,"name":name,"category":category,
              "status":"partial" if sources else "indexed","sources":sources,
              "provenance":page_url("item",entry,name)}
    for target, key, alt in (("level","requiredLevel","required_level"),
                             ("ilvl","itemLevel","item_level")):
        v = tooltip.get(alt,row.get(key))
        if integer(v):
            result[target] = v
    q = tooltip.get("quality",row.get("quality"))
    if type(q) is int and 0 <= q <= 7:
        result["quality"] = q
    subtype = tooltip.get("type") or row.get("type")
    if label(subtype):
        result["subtype"] = subtype
    slot = tooltip.get("inventory_type",row.get("slot"))
    if slot in SLOTS:
        result["slot"] = SLOTS[slot]
    if category in ("mounts","pets") and detail:
        teaches=[r["entry"] for t in detail.get("tabs",[]) if t.get("id")=="teaches"
                 and t.get("type")=="spell" for r in t.get("items",[])
                 if integer(r.get("entry"))]
        if len(set(teaches)) == 1:
            result["spellID"] = teaches[0]
    return result

def exists(db, name):
    return db.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name=?",(name,)).fetchone() is not None

def export(db, seed, date):
    if seed.get("realm")!="x3":
        raise ValueError("Expected Neverest x3 seed")
    items = {it["id"]:deepcopy(it) for it in seed["items"]}
    entities = read_entities(db)
    # LEFT JOIN includes list-only records; the index may contain items before
    # their detail requests. A missing optional cache is not an error.
    d = "LEFT JOIN item_sources s ON s.entry=c.entry" if exists(db,"item_sources") else ""
    t = "LEFT JOIN tooltips t ON t.entry=c.entry" if exists(db,"tooltips") else ""
    query = "SELECT c.entry,c.payload,"+("s.payload" if d else "NULL")+","+("t.payload" if t else "NULL")+" FROM catalog c "+d+" "+t+" WHERE c.kind='items' ORDER BY c.entry"
    for entry, payload, detail, tooltip in db.execute(query):
        item = convert(json.loads(payload),json.loads(detail) if detail else None,
                       json.loads(tooltip) if tooltip else None,entities,date)
        if not item:
            continue
        if entry not in items:
            items[entry] = item
        else:
            old=items[entry]
            old["sources"]=merge_sources(old.get("sources",[]),item["sources"])
            for key in ("quality","level","ilvl","slot","subtype","spellID"):
                if key in item:
                    old.setdefault(key,item[key])
            if old["status"]=="indexed" and old["sources"]:
                old["status"]="partial"
    return validate({"realm":"x3","date":date,"coverage":"partial",
                     "items":[items[k] for k in sorted(items)]})

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--db",required=True)
    p.add_argument("--seed",default="Development/catalog_x3.json")
    p.add_argument("--date",required=True)
    p.add_argument("--output",required=True)
    p.add_argument("--json-output")
    a=p.parse_args()
    with sqlite3.connect(Path(a.db).resolve().as_uri()+"?mode=ro",uri=True) as db:
        doc=export(db,json.loads(Path(a.seed).read_text(encoding="utf-8")),a.date)
    build(doc,Path(a.output))
    if a.json_output:
        Path(a.json_output).write_text(json.dumps(doc,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
if __name__=="__main__":
    main()
