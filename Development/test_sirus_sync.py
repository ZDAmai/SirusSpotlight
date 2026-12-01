import unittest
from sirus_sync import normalize

class CollectorTests(unittest.TestCase):
    def payload(self):
        return {"item":{"entry":155919},"tooltip":{"realm_id":22},
                "tabs":[{"id":"fished_in_object","items":[{"entry":192057,"percent":0.2}]},
                        {"id":"see_also"},{"id":"shared_cooldown"},
                        {"id":"future_source","items":[]}]}
    def test_sources(self):
        result=normalize(self.payload(),155919)
        self.assertEqual([t["id"] for t in result["tabs"]],["fished_in_object","future_source"])
        self.assertEqual(result["tabs"][0]["items"][0]["percent"],0.2)
    def test_wrong_entry(self):
        with self.assertRaises(ValueError):
            normalize(self.payload(),1)
    def test_wrong_realm(self):
        p=self.payload()
        p["tooltip"]["realm_id"]=1
        with self.assertRaises(ValueError):
            normalize(p,155919)
    def test_invalid_tabs(self):
        p=self.payload()
        p["tabs"]=None
        with self.assertRaises(ValueError):
            normalize(p,155919)
    def test_empty_sources(self):
        p=self.payload()
        p["tabs"]=[]
        self.assertEqual(normalize(p,155919)["tabs"],[])

if __name__=="__main__":
    unittest.main()
