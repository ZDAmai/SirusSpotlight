"""Conservative classification: unknown is retained, never silently excluded."""
PLAYER_SOURCES = {"dropped_by", "created_by", "contained_in_item",
    "contained_in_object", "mined_from_object", "fished_in_object",
    "sold_by", "reward_from", "objective_of", "gathered_from_object"}

def classify(record, verified_npc_ids=()):
    tabs = record.get("tabs", [])
    evidence = [t["id"] for t in tabs
                if t.get("id") in PLAYER_SOURCES and t.get("items")]
    if evidence:
        return "player", evidence
    if record["entry"] in verified_npc_ids:
        return "npc_only", ["reviewed exclusion"]
    return "unknown", []

def include_in_catalog(record, verified_npc_ids=()):
    return classify(record, verified_npc_ids)[0] != "npc_only"
