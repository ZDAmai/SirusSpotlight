import unittest
from classify_items import classify, include_in_catalog

class ClassificationTests(unittest.TestCase):
    def test_sources(self):
        for source in ("objective_of","dropped_by","created_by","mined_from_object",
                       "fished_in_object","sold_by","contained_in_object","gathered_from_object"):
            with self.subTest(source=source):
                self.assertEqual(classify({"entry":1,"tabs":[{"id":source,"items":[{}]}]})[0],"player")
    def test_unknown_retained(self):
        self.assertTrue(include_in_catalog({"entry":2,"tabs":[],"item":{"quality":0}}))
    def test_verified_npc_excluded(self):
        self.assertFalse(include_in_catalog({"entry":3,"tabs":[]}, {3}))
    def test_player_evidence_overrides_exclusion(self):
        self.assertTrue(include_in_catalog({"entry":3,"tabs":[{"id":"objective_of","items":[{}]}]}, {3}))
