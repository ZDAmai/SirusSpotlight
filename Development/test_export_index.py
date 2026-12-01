"""Offline regression tests based on user-captured realm 22 response samples."""
import json
from pathlib import Path
import sqlite3
import tempfile
import unittest
from build_catalog import build
from entity_cache import store_entity,read_entities
from export_index import convert,export
from source_mapping import map_sources,source_key,merge_sources
from source_queue import store_source
from sirus_index import init,store_page,store_tooltips

ROOT=Path(__file__).parent
FIX=ROOT/"fixtures"
DATE="2026-12-01"
def read(path):
    return json.loads(path.read_text(encoding="utf-8"))

class ExportTests(unittest.TestCase):
    def setUp(self):
        self.db=sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        init(self.db)
        self.records={r["entry"]:r for r in read(FIX/"item_details_22.json")}
        listing=[{"entry":i,"name":r["item"]["name"]} for i,r in self.records.items()]
        listing.append({"entry":999999,"name":"Unknown item"})
        store_page(self.db,"items","all",1,{"data":listing,"meta":{"current_page":1,"last_page":1}})
        for r in self.records.values():
            store_source(self.db,r["entry"],r,1000)
        for f in ("creature_10440.json","object_103713.json"):
            store_entity(self.db,read(FIX/f))

    def test_api_examples(self):
        result=export(self.db,{"realm":"x3","items":[]},DATE)
        items={i["id"]:i for i in result["items"]}
        ore=items[2770]
        self.assertEqual(ore["category"],"materials")
        self.assertEqual(len(ore["sources"]),38)
        self.assertEqual(sum(s["kind"]=="drop" for s in ore["sources"]),13)
        self.assertEqual(sum(s["kind"]=="gather" for s in ore["sources"]),5)
        vendor=next(s for s in ore["sources"] if s["kind"]=="vendor")
        self.assertEqual((vendor["vendorID"],vendor["cost"],vendor["currency"]),(16224,20,"медных монет"))
        vein=next(s for s in ore["sources"] if s.get("objectID")==103713)
        self.assertEqual(vein["chance"],100)
        self.assertEqual(vein["requirement"],"Горное дело (1)")
        self.assertEqual(vein["zones"][0]["points"][0],{"x":48.6,"y":85.2})
        self.assertEqual(len(vein["zones"][0]["points"]),3)
        bar=items[2840]
        self.assertEqual(len(bar["sources"]),2)
        recipe=next(s for s in bar["sources"] if s["kind"]=="craft")
        self.assertEqual((recipe["recipeID"],recipe["yield"]),(2657,1))
        self.assertEqual(recipe["reagents"],[{"id":2770,"name":"Медная руда","count":1}])
        self.assertNotIn("profession",recipe)
        chest=next(s for s in bar["sources"] if s["kind"]=="container")
        self.assertEqual(chest["chanceScope"],"container")
        self.assertEqual(chest["chance"],21.3)
        sword=items[13505]
        self.assertEqual((sword["category"],sword["slot"],sword["quality"],sword["level"]),("weapons","Двуручное",4,58))
        self.assertEqual(len(sword["sources"]),1)
        boss=sword["sources"][0]
        self.assertEqual((boss["kind"],boss["npcID"],boss["chance"]),("dungeon",10440,1))
        self.assertTrue(boss["zones"][0]["instance"])
        self.assertNotIn("points",boss["zones"][0])
        self.assertEqual(boss["interior"],{"floor":2,"x":38.6612,"y":20.082})
        mount=items[155919]
        self.assertEqual((mount["category"],mount["spellID"]),("mounts",307396))
        self.assertEqual(len(mount["sources"]),1)
        self.assertEqual(mount["sources"][0]["chance"],0.2)
        self.assertIn("не для любого заброса",mount["sources"][0]["notes"])
        self.assertEqual(items[999999]["status"],"indexed")

    def test_merge_and_lua(self):
        seed=read(ROOT/"catalog_x3.json")
        old={i["id"]:i for i in seed["items"]}
        result=export(self.db,seed,DATE)
        items={i["id"]:i for i in result["items"]}
        self.assertEqual(len(items),len(old)+2)
        self.assertEqual(len(items[2770]["sources"]),38)
        orig=next(s for s in old[155919]["sources"] if s["kind"]=="fishing")
        new=next(s for s in items[155919]["sources"] if s["kind"]=="fishing")
        self.assertEqual(source_key(orig),source_key(new))
        self.assertEqual(orig["zones"][0]["points"],new["zones"][0]["points"])
        recipe=next(s for s in items[2840]["sources"] if s["kind"]=="craft")
        self.assertEqual(recipe["profession"],"Горное дело")
        self.assertEqual(recipe["recipeID"],2657)
        self.assertEqual(len(items[2840]["sources"]),2)
        self.assertEqual(result,export(self.db,seed,DATE))
        self.assertEqual(seed,read(ROOT/"catalog_x3.json"))
        with tempfile.TemporaryDirectory() as td:
            out=Path(td)/"Catalog_x3.lua"
            build(result,out)
            self.assertIn("SP:FinalizeCatalog()",out.read_text(encoding="utf-8"))

    def test_uncertain_and_conflicting(self):
        def fake(tab,typ,rows):
            return {"entry":1,"tabs":[{"id":tab,"type":typ,"items":rows}]}
        npc={"entry":2,"name":"NPC","percent":8}
        sources=map_sources(fake("dropped_by","creature",[npc,{**npc,"percent":20}]))
        self.assertEqual(len(sources),1)
        self.assertNotIn("chance",sources[0])
        self.assertEqual(map_sources(fake("dropped_by","item",[npc])),[])
        self.assertEqual(map_sources(fake("dropped_by","creature",[{**npc,"realm_id":23}])),[])
        self.assertNotIn("chance",map_sources(fake("dropped_by","creature",[{**npc,"percent":101}]))[0])
        self.assertEqual(map_sources(fake("objective_of","quest",[npc])),[])
        self.assertEqual(map_sources(fake("reward_from","quest",[npc])),[])
        recipe={"entry":5,"name":"Recipe","create_items":[{"entry":1,"stack":[1,3]}],
                "reagents":[{"item":{"entry":2,"name":"Ore"}}]}
        src=map_sources(fake("created_by","spell",[recipe]))[0]
        self.assertTrue(src["recipeIncomplete"])
        self.assertNotIn("yield",src)
        self.assertNotIn("count",src["reagents"][0])

    def test_reviewed_chance_conflict(self):
        old={"kind":"drop","name":"Mob","npcID":42,"chance":2}
        new={"kind":"drop","name":"Mob","npcID":42,"chance":3}
        merged=merge_sources([old],[new])[0]
        self.assertNotIn("chance",merged)
        self.assertIn("ранее 2%",merged["notes"])
        self.assertEqual(source_key(merged),source_key(old))
        self.assertEqual(old["chance"],2)

    def test_verified_quest_reward_only(self):
        row={"entry":42,"name":"Quest","rewards":{"reward":[{"entry":1}]}}
        src=map_sources({"entry":1,"tabs":[{"id":"reward_from","type":"quest","items":[row]}]})[0]
        self.assertEqual((src["kind"],src["questID"]),("quest",42))

    def test_list_only_batch(self):
        db=sqlite3.connect(":memory:")
        self.addCleanup(db.close)
        init(db)
        store_page(db,"items","all",1,{"data":[{"entry":1,"name":"Mount"}],"meta":{"current_page":1,"last_page":1}})
        store_tooltips(db,[1],{"data":[{"entry":1,"realm_id":22,"class":15,"subclass":5,"quality":4}]})
        result=export(db,{"realm":"x3","items":[]},DATE)
        self.assertEqual(result["items"][0]["category"],"mounts")
        self.assertEqual(result["items"][0]["status"],"indexed")

if __name__=="__main__":
    unittest.main()
