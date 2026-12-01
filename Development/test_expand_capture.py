"""Regression for offline realm 22 capture expansion and portable packaging."""
import json
from pathlib import Path
import tempfile
import unittest
import subprocess
import sys
from expand_capture import load_capture
from package_pilot import prepare

ROOT=Path(__file__).parent
FIX=ROOT/'fixtures'
def read(p):
    return json.loads(p.read_text(encoding='utf-8'))

class ExpandTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp=tempfile.TemporaryDirectory()
        cls.output=Path(cls.tmp.name)
        subprocess.run([sys.executable,str(ROOT/'build_pilot_catalog.py'),'--output-dir',str(cls.output)],check=True,capture_output=True)
        cls.doc=read(cls.output/'catalog_x3.json')
        cls.items={r['id']:r for r in cls.doc['items']}
        cls.cover=read(cls.output/'coverage.json')
    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_coverage(self):
        self.assertEqual(len(self.items),863)
        self.assertEqual(self.cover['withSources'],127)
        self.assertEqual(self.cover['sourceRecords'],211)
        self.assertEqual(self.cover['indexedOnly'],736)
        self.assertEqual(self.cover['technicalReview'],239)
        self.assertEqual(sum(self.cover['categories'].values()),863)
        self.assertEqual(self.cover['categories']['pets'],300)
        review=read(self.output/'technical_review.json')
        self.assertIn(1895,{x['id'] for x in review})
        self.assertNotIn(1895,self.items)
        self.assertFalse(set(self.items)&{x['id'] for x in review})
    def test_provenance(self):
        rows,relations=load_capture(FIX)
        self.assertEqual(len(relations),45)
        for path in FIX.glob('captured_items_22_*.json'):
            d=read(path)
            for row in d['items']:
                for i in row['capturedFrom']:
                    self.assertIn('/base/22/',d['refs'][i])
        self.assertEqual(rows[157648]['name'],'Детеныш крылатого стража')
        self.assertEqual(self.items[157648]['category'],'pets')
        self.assertEqual(self.items[157648]['sources'],[])
        self.assertEqual(self.items[97398]['quality'],3)
        self.assertFalse(self.items[155522].get('sources',[]))
        self.assertIn('NPC 98001',self.items[155522]['indexHint'])

    def test_inverse_relations(self):
        horse=self.items[13335]['sources'][0]
        self.assertEqual((horse['npcID'],horse['kind'],horse['chance']),(10440,'dungeon',1))
        self.assertEqual(horse['interior']['floor'],2)
        self.assertNotIn('points',horse['zones'][0])
        self.assertIn('условие',self.items[12843]['sources'][0]['notes'])
        gem={s['kind']:s for s in self.items[774]['sources']}
        self.assertEqual((gem['other']['inputItemID'],gem['other']['chance']),(2770,50))
        self.assertEqual((gem['gather']['objectID'],gem['gather']['chance']),(103713,5))
        self.assertEqual({s['questID'] for s in self.items[21436]['sources']},{8492,8493})
        self.assertEqual(len(self.items[2770]['sources']),38)
    def test_repeat_and_package(self):
        with tempfile.TemporaryDirectory() as td:
            out=Path(td)
            subprocess.run([sys.executable,str(ROOT/'build_pilot_catalog.py'),'--output-dir',str(out)],check=True,capture_output=True)
            for name in ('catalog_x3.json','Catalog_x3.lua','coverage.json','technical_review.json'):
                self.assertEqual((out/name).read_bytes(),(self.output/name).read_bytes())
            addon=prepare(out/'Catalog_x3.lua',out/'install')
            toc=(addon/'SirusSpotlight.toc').read_text(encoding='utf-8')
            self.assertIn('-pilot4',toc)
            self.assertNotIn('X-Sirus-Update',toc)
            self.assertIn('863 предметов', (addon/'PILOT_README.txt').read_text(encoding='utf-8'))

if __name__=='__main__':
    unittest.main()
