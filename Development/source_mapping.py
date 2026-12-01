"""Translate observed realm-22 acquisition tabs into the Spotlight schema.

Only acquisition-oriented tabs are consumed. Unknown tabs remain in the
SQLite detail cache, not guessed from their titles.
"""
from copy import deepcopy
import math
import re
from urllib.parse import quote

TAB_TYPES = {
    "dropped_by": ("creature", "drop", "npcID"),
    "sold_by": ("creature", "vendor", "vendorID"),
    "contained_in_item": ("item", "container", "containerItemID"),
    "contained_in_object": ("gameobject", "chest", "objectID"),
    "mined_from_object": ("gameobject", "gather", "objectID"),
    "gathered_from_object": ("gameobject", "gather", "objectID"),
    "fished_in_object": ("gameobject", "fishing", "objectID"),
    "created_by": ("spell", "craft", "recipeID"),
    "reward_from": ("quest", "quest", "questID"),
}
LOOT = {"drop", "dungeon", "raid"}

def integer(v):
    return type(v) is int and v > 0

def number(v, lo=0, hi=100):
    return type(v) in (int, float) and math.isfinite(v) and lo <= v <= hi

def label(v):
    return isinstance(v, str) and bool(v.strip())

def page_url(kind, entry, name):
    slug = quote(re.sub(r"\s+", "-", name.strip().lower()), safe="-")
    return f"https://sirus.org/base/{kind}/{entry}/x3/{slug}"

def source_key(src):
    return src.get("key") or "|".join(str(v) for v in (
        src["kind"], src.get("npcID") or src.get("objectID")
        or src.get("recipeID") or src["name"],
        src.get("difficulty",""), src.get("location","")))

def zones_of(row):
    result = []
    seen = set()
    for z in row.get("zones") or []:
        if not isinstance(z, dict) or not label(z.get("name")):
            continue
        name = z["name"]
        if name.casefold() in seen:
            continue
        seen.add(name.casefold())
        entry = z.get("id")
        result.append({"name": name, **({"areaID":entry} if integer(entry) else {})})
    return result

def stack_range(v):
    if (isinstance(v, list) and len(v) == 2 and
            all(integer(n) for n in v) and v[0] <= v[1]):
        return v
    return None

def add_note(src, note):
    src["notes"] = "; ".join(dict.fromkeys(filter(None, (src.get("notes"), note))))

def apply_craft(src, row, item_id):
    src["recipeName"] = row["name"]
    src["reagents"] = []
    incomplete = False
    outputs = [o for o in row.get("create_items") or []
               if o.get("entry") == item_id and o.get("realm_id",22) == 22]
    if len(outputs) != 1:
        incomplete = True
    else:
        stack = stack_range(outputs[0].get("stack"))
        if stack and stack[0] == stack[1]:
            src["yield"] = stack[0]
        else:
            incomplete = True
            if stack:
                add_note(src, f"Переменный выход: {stack[0]}–{stack[1]}")
    if not isinstance(row.get("reagents"), list) or not row["reagents"]:
        incomplete = True
    for r in row.get("reagents") or []:
        item = r.get("item") or {}
        if item.get("realm_id",22) != 22 or not integer(item.get("entry")) or not label(item.get("name")):
            incomplete = True
            continue
        reagent = {"id":item["entry"], "name":item["name"]}
        if integer(r.get("count")):
            reagent["count"] = r["count"]
        else:
            incomplete = True
        src["reagents"].append(reagent)
    if integer(row.get("required_skill")):
        src["skill"] = row["required_skill"]
    skill = row.get("skill")
    if isinstance(skill, dict) and label(skill.get("name")):
        src["profession"] = skill["name"]
    elif label(skill):
        src["profession"] = skill
    if incomplete:
        src["recipeIncomplete"] = True

def enrich(src, entities, date):
    """Add only positions from matching entity details. Floor pins are never world pins."""
    kind = "creature" if src.get("npcID") or src.get("vendorID") else "object"
    entry = src.get("npcID") or src.get("vendorID") or src.get("objectID")
    entity = entities.get((kind, entry))
    if not entity:
        return
    if kind == "object":
        req, skill = entity.get("requires"), entity.get("requiredSkill")
        if label(req):
            src["requirement"] = req + (f" ({skill})" if integer(skill) else "")
            add_note(src, src["requirement"])
    inst = entity.get("instance")
    if kind == "creature" and isinstance(inst, dict) and label(inst.get("name")):
        for z in src.get("zones", []):
            if z["name"] == inst["name"]:
                z["instance"] = True
        if src["kind"] == "drop" and entity.get("mapType") == 1:
            src["kind"] = "dungeon"
        for encounter in inst.get("encounters", []):
            if (encounter.get("npc") or {}).get("entry") != entry:
                continue
            coord = encounter.get("coord")
            if (isinstance(coord, list) and len(coord) == 2
                    and all(number(v,0,1) for v in coord) and integer(encounter.get("floor"))):
                src["interior"] = {"x":round(coord[0]*100,4),
                    "y":round(coord[1]*100,4),"floor":encounter["floor"]}
                break
    locations = {z.get("entry"):z for z in entity.get("locations") or []}
    for zone in src.get("zones", []):
        loc = locations.get(zone.get("areaID"))
        if not loc:
            continue
        if zone.get("instance") or loc.get("floors") or (kind == "creature" and entity.get("mapType") != 0) or (kind == "object" and loc.get("map") not in {0,1,530,571}):
            if loc.get("floors"):
                zone["instance"] = True
            continue
        points = []
        for p in entity.get("spawns") or []:
            if (p.get("areaId") != zone.get("areaID") or p.get("floor") != 0
                    or not number(p.get("posX")) or not number(p.get("posY"))):
                continue
            point = {"x":p["posX"],"y":p["posY"]}
            if point not in points:
                points.append(point)
        if points:
            zone.update(points=points, pointProvenance=src["provenance"], pointDate=date)

def map_sources(detail, entities=None, date=None):
    if not detail:
        return []
    entities = entities or {}
    result = {}
    for tab in detail.get("tabs") or []:
        tab_id = tab.get("id")
        spec = TAB_TYPES.get(tab_id)
        if not spec or tab.get("type") != spec[0]:
            continue
        _, kind, idfield = spec
        for row in tab.get("items") or []:
            if (row.get("realm_id",22) != 22 or not integer(row.get("entry"))
                    or not label(row.get("name"))):
                continue
            entry = row["entry"]
            if kind == "quest":
                # Only a target actually present in a reward list is a reward.
                rewards = row.get("rewards") or {}
                if not any(r.get("entry") == detail["entry"]
                           for field in ("reward","choice") for r in rewards.get(field) or []):
                    continue
            if kind == "craft" and not any(
                o.get("entry") == detail["entry"] and o.get("realm_id",22) == 22
                for o in row.get("create_items") or []):
                continue
            # Keep source identity independent of locations and chance.
            mode = row.get("difficulty")
            mode = str(mode) if label(mode) or type(mode) is int else ""
            key = f"api:{tab_id}:{entry}:{mode}"
            src = {"key":key, "kind":kind, "name":row["name"],
                   idfield:entry, "availability":"unknown"}
            route = {"creature":"npc","gameobject":"object","item":"item","spell":"spell","quest":"quest"}[spec[0]]
            src["provenance"] = (page_url("item",detail["entry"],detail.get("item",{}).get("name") or row["name"])
                                 if route in {"spell","quest"} else page_url(route, entry, row["name"]))
            if mode:
                src["difficulty"] = mode
            zones = zones_of(row)
            if zones:
                src["zones"] = zones
                src["location"] = ", ".join(z["name"] for z in zones)
            if kind in LOOT | {"container","chest","gather","fishing"}:
                if number(row.get("percent")):
                    src["chance"] = row["percent"]
                    if kind in {"container","chest"}:
                        src["chanceScope"] = "container"
                if kind == "fishing":
                    add_note(src, "Шанс лута в указанной точке рыбалки, не для любого заброса")
                if kind == "gather":
                    add_note(src, "Шанс лута при сборе указанного объекта")
                if row.get("quest") in (1, True):
                    add_note(src, "Лут связан с заданием")
                stack = stack_range(row.get("stack"))
                if stack:
                    add_note(src, f"Количество при выпадении: {stack[0]}–{stack[1]}")
            elif kind == "vendor":
                if row.get("cost") == [] and number(row.get("buyprice"),0,10**12):
                    src["cost"] = row["buyprice"]
                    src["currency"] = "медных монет"
                    if integer(row.get("stack")):
                        add_note(src, f"Цена по базе, размер пачки: {row['stack']}")
                elif row.get("cost"):
                    add_note(src, "Требуется особая валюта или предметы; точный обмен не разобран")
                if integer(row.get("stock")):
                    add_note(src, f"Запас по базе: {row['stock']}")
            elif kind == "craft":
                apply_craft(src, row, detail["entry"])
            if date:
                enrich(src, entities, date)
            previous = result.get(key)
            if previous is not None:
                # Conflicting same-source chances are conditional/ambiguous:
                # keep one source, but never silently choose one percentage.
                if previous.get("chance") != src.get("chance"):
                    previous.pop("chance",None)
                    previous.pop("chanceScope",None)
                    add_note(previous,"Несколько записей с разными шансами; требуется проверка")
                continue
            result[key] = src
    return list(result.values())

def identity(src):
    family = "drop" if src["kind"] in LOOT else "vendor" if src["kind"] == "vendor" else src["kind"]
    entry = src.get("npcID") or src.get("vendorID") or src.get("objectID") or src.get("containerItemID") or src.get("recipeID") or src.get("questID")
    return family, entry, src.get("difficulty","")

def reagent_signature(source):
    return sorted((r["id"],r.get("count")) for r in source.get("reagents",[]) if integer(r.get("count")))

def merge_sources(curated, incoming):
    """Keep vetted records, map points and saved goal keys; add API evidence."""
    result = deepcopy(curated)
    for src in incoming:
        family, entry, difficulty = identity(src)
        matches = [s for s in result if entry and identity(s) == (family,entry,difficulty)]
        # For a legacy hand-entered recipe without ID, require a unique
        # exact reagent signature and a single recipe in both inputs.
        if not matches and family == "craft" and sum(s["kind"]=="craft" for s in incoming)==1:
            recipes = [s for s in result if s["kind"]=="craft"]
            if (len(recipes)==1 and not recipes[0].get("recipeID")
                    and reagent_signature(src) and not src.get("recipeIncomplete")
                    and reagent_signature(recipes[0]) == reagent_signature(src)):
                matches = recipes
        if len(matches) != 1:
            if not any(source_key(s)==source_key(src) for s in result):
                result.append(deepcopy(src))
            continue
        old = matches[0]
        old["key"] = source_key(old)
        # Preserve reviewed values and navigation. Fill missing fields only;
        # differing probability is recorded rather than silently overwritten.
        if "chance" in old and "chance" in src and old["chance"] != src["chance"]:
            add_note(old, f"Шансы расходятся: ранее {old['chance']}%, новый ответ API {src['chance']}%; требуется сверка")
            old.pop("chance",None)
            old.pop("chanceScope",None)
            src = {k:v for k,v in src.items() if k not in ("chance","chanceScope")}
        for k,v in src.items():
            if k not in ("key","zones","notes","kind","location"):
                old.setdefault(k,deepcopy(v))
        if src.get("notes"):
            add_note(old,src["notes"])
        known = old.setdefault("zones",[]) if src.get("zones") else old.get("zones",[])
        for zone in src.get("zones",[]):
            match = next((z for z in known if (zone.get("areaID") and zone.get("areaID")==z.get("areaID")) or z["name"].casefold()==zone["name"].casefold()),None)
            if match:
                for k,v in zone.items():
                    if k=="points" and match.get("instance"):
                        continue
                    if k=="instance" and match.get("points"):
                        continue
                    match.setdefault(k,deepcopy(v))
            else:
                known.append(deepcopy(zone))
        if known and not old.get("location"):
            old["location"] = ", ".join(z["name"] for z in known)
    return result
