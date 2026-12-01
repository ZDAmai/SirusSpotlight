import sqlite3
import unittest
from sirus_index import init, next_page, store_page, store_tooltips, tooltip_url
from run_index import run

def response(page, rows, last=2):
    return {"meta":{"current_page":page,"last_page":last},"data":rows}

class IndexTests(unittest.TestCase):
    def setUp(self):
        self.db = sqlite3.connect(":memory:")
        init(self.db)
        self.addCleanup(self.db.close)
    def test_resume(self):
        calls = []
        def fetch(url):
            calls.append(url)
            page = len(calls)
            return response(page,[{"entry":page}])
        self.assertEqual(run(self.db,"objects",-4,None,1,fetch),(1,1,2))
        self.assertEqual(run(self.db,"objects",-4,None,1,fetch),(1,1,0))
        self.assertIn("category=-4",calls[0])
        self.assertIn("page=2",calls[1])
        self.assertEqual(run(self.db,"objects",-4,None,1,fetch),(0,0,0))
    def test_rollback(self):
        with self.assertRaises(ValueError):
            store_page(self.db,"items","s",1,response(1,[{"entry":1},{"entry":-1}]))
        self.assertEqual(next_page(self.db,"s"),1)
        self.assertEqual(self.db.execute("SELECT COUNT(*) FROM catalog").fetchone()[0],0)
    def test_unchanged(self):
        r=response(1,[{"entry":1,"name":"ore"}],1)
        self.assertEqual(store_page(self.db,"items","a",1,r),1)
        self.assertEqual(store_page(self.db,"items","b",1,r),0)
    def test_batch(self):
        store_tooltips(self.db,[1],{"data":[{"entry":1,"realm_id":22}]})
        with self.assertRaises(ValueError):
            store_tooltips(self.db,[2],{"data":[{"entry":2,"realm_id":23}]})
        self.assertEqual(self.db.execute("SELECT COUNT(*) FROM tooltips").fetchone()[0],1)
    def test_url(self):
        self.assertIn("ids%5B%5D=2770",tooltip_url([2770,2840]))
        with self.assertRaises(ValueError):
            tooltip_url([1,2,3,4,5])
if __name__ == "__main__":
    unittest.main()
