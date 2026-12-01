import sqlite3
import unittest
from sirus_index import init, store_page
from source_queue import pending, store_source, collect

def detail(entry):
    return {"item":{"entry":entry},"tooltip":{"realm_id":22},"tabs":[]}

class QueueTests(unittest.TestCase):
    def setUp(self):
        self.db=sqlite3.connect(":memory:")
        self.addCleanup(self.db.close)
        init(self.db)
        store_page(self.db,"items","all",1,{"data":[{"entry":1},{"entry":2}],
            "meta":{"current_page":1,"last_page":1}})
    def test_refresh(self):
        self.assertEqual(pending(self.db,1000),[1,2])
        self.assertTrue(store_source(self.db,1,detail(1),1000))
        self.assertEqual(pending(self.db,1001),[2])
        self.assertFalse(store_source(self.db,1,detail(1),1002))
        self.assertEqual(pending(self.db,2000,max_age=100),[2,1])
    def test_interruption(self):
        def fetch(path):
            if "/2?" in path:
                raise RuntimeError("network failure")
            return detail(1)
        with self.assertRaises(RuntimeError):
            collect(self.db,fetch,1000)
        self.assertEqual(pending(self.db,1001),[2])
    def test_wrong_item(self):
        with self.assertRaises(ValueError):
            store_source(self.db,1,detail(2),1000)
        self.assertEqual(pending(self.db,1001),[1,2])
