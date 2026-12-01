"""Generate a reviewable Lua and JSON catalog from captured API responses.
No live traffic and no change to the stable addon catalog.
"""
import argparse
import json
from pathlib import Path
import sqlite3
from build_catalog import build
from entity_cache import store_entity,read_entities
from expand_capture import load_capture,expand
from export_index import export
from source_queue import store_source
from sirus_index import init,store_page

ROOT=Path(__file__).parent
def read(path):
    return json.loads(path.read_text(encoding="utf-8"))

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--output-dir",required=True,type=Path)
    a=p.parse_args()
    fixtures=ROOT/"fixtures"
    records=read(fixtures/"item_details_22.json")
    with sqlite3.connect(":memory:") as db:
        init(db)
        store_page(db,"items","captured",1,{"data":[{"entry":r["entry"],"name":r["item"]["name"]} for r in records],"meta":{"current_page":1,"last_page":1}})
        for r in records:
            store_source(db,r["entry"],r,1796144400)
        for f in ("creature_10440.json","object_103713.json"):
            store_entity(db,read(fixtures/f))
        doc=export(db,read(ROOT/"catalog_x3.json"),"2026-12-01")
        rows,relations=load_capture(fixtures)
        doc,review,summary=expand(doc,rows,relations,read_entities(db))
    a.output_dir.mkdir(parents=True,exist_ok=True)
    (a.output_dir/"catalog_x3.json").write_text(json.dumps(doc,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    build(doc,a.output_dir/"Catalog_x3.lua")
    for name,value in (("coverage.json",summary),("technical_review.json",review)):
        (a.output_dir/name).write_text(json.dumps(value,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(summary,ensure_ascii=False))
    print("Review-only preview; no game release or live API calls.")

if __name__=="__main__":
    main()
