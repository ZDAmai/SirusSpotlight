import sqlite3
import unittest
from run_pipeline import pipeline

class PipelineTests(unittest.TestCase):
    def test_resume_and_skip(self):
        db=sqlite3.connect(":memory:")
        self.addCleanup(db.close)
        calls=[]
        def fetch(url):
            calls.append(url)
            if "details/item/" in url:
                entry=int(url.split("details/item/")[1].split("?")[0])
                return {"item":{"entry":entry},"tooltip":{"realm_id":22},"tabs":[]}
            page=2 if "page=2" in url else 1
            return {"data":[{"entry":page}],"meta":{"current_page":page,"last_page":2}}
        first=pipeline(db,fetch,1000,1,1)
        self.assertEqual(first["next_page"],2)
        self.assertEqual(first["source_changes"],1)
        second=pipeline(db,fetch,1001,1,1)
        self.assertEqual(second["next_page"],0)
        self.assertEqual(second["source_changes"],1)
        third=pipeline(db,fetch,1002,1,1)
        self.assertEqual(third["index_requests"],0)
        self.assertEqual(third["source_requests"],0)
        self.assertEqual(len(calls),4)
