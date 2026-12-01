from pathlib import Path
import importlib.util, json, copy, tempfile
spec=importlib.util.spec_from_file_location('build_catalog',Path(__file__).with_name('build_catalog.py'))
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
doc=json.loads(Path(__file__).with_name('catalog_x3.json').read_text(encoding='utf-8'))
m.validate(doc)
def rejects(edit):
    v=copy.deepcopy(doc);edit(v)
    try:m.validate(v)
    except ValueError:return
    raise AssertionError('Invalid import was accepted')
rejects(lambda v:v['items'].append(copy.deepcopy(v['items'][0])))
rejects(lambda v:v['items'][0].update(quality=9))
rejects(lambda v:v['items'][0].update(sources=[{'kind':'drop','name':'test','chance':101}]))
rejects(lambda v:v['items'][0].update(sources=[{'kind':'craft','name':'test','reagents':[{'id':1,'name':'test','count':0}]}]))
rejects(lambda v:v.update(realm='wrong'))
rejects(lambda v:v['items'][0].update(provenance='https://example.test/'))
def invalid_zone(v,zone):
    v['items'][0]['sources']=[{'kind':'drop','name':'test','zones':[zone]}]
rejects(lambda v:invalid_zone(v,{'name':'','areaID':1}))
rejects(lambda v:invalid_zone(v,{'name':'Test','areaID':-1}))
rejects(lambda v:invalid_zone(v,{'name':'Test','aliases':'not an array'}))
rejects(lambda v:invalid_zone(v,{'name':'Test','points':[{'x':40,'y':50}]}))
rejects(lambda v:invalid_zone(v,{'name':'Test','pointProvenance':'https://sirus.org/base/test','pointDate':'2026-11-30','points':[{'x':101,'y':50}]}))
rejects(lambda v:invalid_zone(v,{'name':'Test','pointProvenance':'https://sirus.org/base/test','pointDate':'2026-11-30','points':[{'x':True,'y':50}]}))
def invalid_source(v,source):
    v['items'][0]['sources']=[source]
rejects(lambda v:invalid_source(v,{'kind':'drop','name':'test','key':''}))
rejects(lambda v:invalid_source(v,{'kind':'drop','name':'test','provenance':'https://example.test/'}))
rejects(lambda v:invalid_source(v,{'kind':'drop','name':'test','interior':{'floor':0,'x':50,'y':50}}))
rejects(lambda v:invalid_source(v,{'kind':'drop','name':'test','interior':{'floor':1,'x':-1,'y':50}}))
rejects(lambda v:invalid_zone(v,{'name':'Test','instance':'yes'}))
rejects(lambda v:invalid_zone(v,{'name':'Test','outside':{'name':'Exterior'}}))
rejects(lambda v:invalid_zone(v,{'name':'Test','instance':True,'outside':{'name':'Exterior','areaID':0}}))
rejects(lambda v:invalid_zone(v,{'name':'Test','instance':True,'pointProvenance':'https://sirus.org/base/test','pointDate':'2026-11-30','points':[{'x':50,'y':50}]}))
rejects(lambda v:v['items'][0].update(sources=[{'kind':'drop','name':'test','key':'same'},{'kind':'dungeon','name':'two','key':'same'}]))
# New source fields must not make previously invalid counts legal.
rejects(lambda v:invalid_source(v,{'kind':'craft','name':'test','reagents':[{'id':1,'name':'test'}]}))
rejects(lambda v:invalid_source(v,{'kind':'craft','name':'test','recipeIncomplete':True,'reagents':[{'id':1,'name':'test','count':0}]}))
rejects(lambda v:invalid_source(v,{'kind':'drop','name':'test','recipeIncomplete':True}))
rejects(lambda v:invalid_source(v,{'kind':'container','name':'test','chance':100,'chanceScope':'boss'}))
rejects(lambda v:invalid_source(v,{'kind':'drop','name':'test','chance':100,'chanceScope':'container'}))
rejects(lambda v:invalid_source(v,{'kind':'vendor','name':'test','availability':'definitely-fake'}))
rejects(lambda v:invalid_source(v,{'kind':'vendor','name':'test','currencyID':0}))
rejects(lambda v:invalid_source(v,{'kind':'vendor','name':'test','availabilityProvenance':'https://example.test/'}))
items={it['id']:it for it in doc['items']}
assert len(items)==152 and sum(bool(it.get('sources')) for it in items.values())==91
new=[it for it in items.values() if it.get('observedAt')=='2026-12-01']
assert len(new)==21 and sum(len(it.get('sources',[])) for it in new)==45
assert all('/x5/' not in s.get('provenance','') for it in new for s in it.get('sources',[]))
assert all(not zone.get('points') for it in new for s in it.get('sources',[]) for zone in s.get('zones',[]))
assert len(items[37663]['sources'][0]['reagents'])==4 and items[37663]['sources'][0]['reagents'][0]['count']==3
assert all('count' not in r for r in items[37663]['sources'][0]['reagents'][1:])
assert items[50818]['sources'][0]['chanceScope']=='container'
assert sum(s.get('availability')=='announced-not-confirmed-live' for s in items[49908]['sources'])==2
with tempfile.TemporaryDirectory() as td:
    dst=Path(td)/'Catalog.lua';m.build(doc,dst)
    assert dst.read_bytes()==Path(__file__).parent.parent.joinpath('Catalog_x3.lua').read_bytes()
print('PASS: 29 invalid imports rejected, deterministic build verified')
