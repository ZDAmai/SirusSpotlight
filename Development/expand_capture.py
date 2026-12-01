"""Expand the pilot with factual rows and reverse acquisition links in captures.

Items with no confirmed acquisition remain indexed. Apparent development
placeholders are retained in a separate review queue, not deleted or declared
NPC-only. No network traffic, no original-WotLK substitution.
"""
from collections import Counter, defaultdict
from copy import deepcopy
import json
from pathlib import Path
from build_catalog import validate
from export_index import convert
from source_mapping import (map_sources, merge_sources, number, stack_range,
                            page_url, integer, label, add_note)

def load_capture(root):
    files=sorted(root.glob("captured_items_22_*.json"))
    if not files:
        raise ValueError("Missing captured item pages")
    rows={}
    for path in files:
        doc=json.loads(path.read_text(encoding="utf-8"))
        if doc["realm"]!=22:
            raise ValueError("Wrong realm")
        for r in doc["items"]:
            if r["entry"] in rows or not integer(r["entry"]):
                raise ValueError("Duplicate or invalid captured ID")
            rows[r["entry"]]=r
    doc=json.loads((root/"captured_relations_22.json").read_text(encoding="utf-8"))
    if doc["realm"]!=22:
        raise ValueError("Wrong relation realm")
    return rows,doc["relations"]

def inverse_source(obs, entity_map, date):
    target=obs["target"]
    rel=obs["relation"]
    if rel in ("drops","contains"):
        e=obs["entity"]
        entity=entity_map.get((e["kind"],e["entry"]))
        if not entity:
            raise ValueError("Missing captured entity geometry")
        zones=[{"id":z["entry"],"name":z["name"]} for z in entity["locations"]
               if integer(z.get("entry")) and label(z.get("name"))]
        if rel=="drops" and e["kind"]=="creature":
            tab,typ="dropped_by","creature"
        elif rel=="contains" and e["kind"]=="object":
            tab,typ=("mined_from_object" if entity.get("category")==-4 else "contained_in_object"),"gameobject"
        else:
            raise ValueError("Incorrect inverse source type")
        row={"entry":e["entry"],"name":e["name"],"realm_id":22,
             "zones":zones,"percent":obs.get("percent"),"stack":obs.get("stack"),
             "quest":obs.get("quest")}
        src=map_sources({"entry":target,"tabs":[{"id":tab,"type":typ,"items":[row]}]},
                        entity_map,date)[0]
        if obs.get("conditional"):
            add_note(src,"В API есть дополнительное условие выпадения; оно не расшифровано")
        if obs.get("mode") not in (None,"1",1):
            add_note(src,"Код режима лута по API: "+str(obs["mode"]))
        return src
    if rel=="quest_reward":
        q=obs["quest"]
        if not integer(q["entry"]) or not label(q["name"]):
            raise ValueError("Invalid quest")
        return {"kind":"quest","name":q["name"],"questID":q["entry"],
                "key":f"api:reward_from:{q['entry']}:","availability":"unknown",
                "notes":"Одна из наград на выбор" if obs.get("choice") else "Награда за задание",
                "provenance":page_url("quest",q["entry"],q["name"])}
    if rel in ("prospecting","disenchanting"):
        inp=obs["input"]
        process={"prospecting":"Просеивание","disenchanting":"Распыление"}[rel]
        src={"kind":"other","name":process+": "+inp["name"],"inputItemID":inp["entry"],
             "key":f"api:{rel}:{inp['entry']}","availability":"unknown",
             "provenance":page_url("item",inp["entry"],inp["name"]),
             "notes":"Шанс по базе для указанной операции; необходимое количество исходного предмета не подтверждено"}
        if number(obs.get("percent")):
            src["chance"]=obs["percent"]
        stack=stack_range(obs.get("stack"))
        if stack:
            add_note(src,f"Количество при получении: {stack[0]}–{stack[1]}")
        if obs.get("conditional"):
            add_note(src,"Есть дополнительное условие")
        return src
    raise ValueError("Unknown captured relation")

def expand(doc, rows, relations, entities):
    validate(doc)
    if doc["realm"]!="x3":
        raise ValueError("Expected Neverest x3")
    result={i["id"]:deepcopy(i) for i in doc["items"]}
    confirmed=defaultdict(list)
    for obs in relations:
        if obs["target"] not in rows:
            raise ValueError("Missing target card")
        confirmed[obs["target"]].append(inverse_source(obs,entities,doc["date"]))
    review=[]
    for entry,row in sorted(rows.items()):
        if row.get("technicalReview") and entry not in result and entry not in confirmed:
            review.append({"id":entry,"name":row["name"],"reason":"Служебное/устаревшее название, пригодность игроку не подтверждена","record":deepcopy(row)})
            continue
        fresh=convert(row)
        if entry not in result:
            result[entry]=fresh
        it=result[entry]
        for field in ("quality","level","ilvl","slot","subtype","spellID"):
            if field in fresh:
                it.setdefault(field,fresh[field])
        if row.get("indexHint") and not it.get("sources"):
            it["indexHint"]=row["indexHint"]
        if confirmed[entry]:
            it["sources"]=merge_sources(it.get("sources",[]),confirmed[entry])
            if it.get("status")=="indexed":
                it["status"]="partial"
    # Preserve seed and source keys; do not make an incomplete DB appear complete.
    new=validate({**doc,"items":[result[i] for i in sorted(result)]})
    summary={"realm":"x3","date":doc["date"],"items":len(result),
             "withSources":sum(bool(i.get("sources")) for i in result.values()),
             "sourceRecords":sum(len(i.get("sources",[])) for i in result.values()),
             "technicalReview":len(review),"categories":dict(Counter(i["category"] for i in result.values())),
             "indexedOnly":sum(not i.get("sources") for i in result.values()),
             "sourceRelationRecords":len(relations)}
    return new,review,summary
