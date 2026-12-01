"""Validate a normalized Sirus export and generate a Lua catalog (offline, Python 3).
No website scraping or invented data. Usage: python build_catalog.py [catalog.json] [output.lua]
"""
from pathlib import Path
import sys, json, math, re
ROOT=Path(__file__).resolve().parent
CATEGORIES={'armor','weapons','mounts','pets','materials','recipes','other','consumables','gems'}
KINDS={'drop','dungeon','raid','craft','vendor','quest','achievement','fishing','gather','container','chest','reputation','event','currency','other'}
def require(cond,msg):
    if not cond: raise ValueError(msg)
def positive_int(v): return type(v) is int and v>0
def text_value(v): return isinstance(v,str) and bool(v.strip())
def coordinates(p):
    return isinstance(p,dict) and all(type(p.get(k)) in (int,float) and math.isfinite(p[k]) and 0<=p[k]<=100 for k in ('x','y'))
def zone_meta(zone,prefix):
    require(isinstance(zone,dict) and text_value(zone.get('name')),prefix+'invalid zone name')
    require('areaID' not in zone or positive_int(zone['areaID']),prefix+'invalid zone area ID')
    aliases=zone.get('aliases',[])
    require(isinstance(aliases,list) and all(text_value(a) for a in aliases),prefix+'invalid zone aliases')
def validate(doc):
    require(doc.get('realm') in {'x1','x3','x5'},'Unsupported realm')
    require(text_value(doc.get('date')),'Missing date')
    seen=set()
    for it in doc['items']:
        i=it.get('id'); prefix=f'Item {i}: '
        require(positive_int(i) and i not in seen,prefix+'invalid or duplicate ID')
        seen.add(i); require(text_value(it.get('name')),prefix+'name required')
        require(it.get('category') in CATEGORIES,prefix+'invalid category')
        require('quality' not in it or type(it['quality']) is int and 0<=it['quality']<=7,prefix+'invalid quality')
        for key in ('level','ilvl','spellID'):
            require(key not in it or positive_int(it[key]),prefix+'invalid '+key)
        require('indexHint' not in it or text_value(it['indexHint']),prefix+'invalid index hint')
        require(it.get('status') in {'indexed','partial','verified'},prefix+'status required')
        require(text_value(it.get('provenance')) and it['provenance'].startswith('https://sirus.org/base/'),prefix+'Sirus provenance required')
        source_keys=set()
        for src in it.get('sources',[]):
            require(src.get('kind') in KINDS and text_value(src.get('name')),prefix+'invalid source')
            require('chance' not in src or type(src['chance']) in (float,int) and math.isfinite(src['chance']) and 0<=src['chance']<=100,prefix+'invalid chance %')
            require('yield' not in src or positive_int(src['yield']),prefix+'invalid yield')
            require('availability' not in src or src['availability'] in {'unknown','announced-not-confirmed-live','confirmed','unavailable'},prefix+'invalid availability')
            require('availabilityProvenance' not in src or text_value(src['availabilityProvenance']) and src['availabilityProvenance'].startswith('https://forum.sirus.org/'),prefix+'invalid availability provenance')
            require('chanceScope' not in src or src['chanceScope']=='container' and src['kind'] in {'container','chest'} and 'chance' in src,prefix+'invalid chance scope')
            require('recipeIncomplete' not in src or type(src['recipeIncomplete']) is bool and src['kind']=='craft',prefix+'invalid recipe incomplete flag')
            for field in ('npcID','objectID','recipeID','displayID','questID','vendorID','eventID','currencyID','containerItemID','inputItemID'):
                require(field not in src or positive_int(src[field]),prefix+'invalid '+field)
            for field in ('recipeName','recipeSource','profession','currency','questChain','requirement'):
                require(field not in src or text_value(src[field]),prefix+'invalid '+field)
            require('skill' not in src or positive_int(src['skill']) or text_value(src['skill']),prefix+'invalid skill')
            require('cost' not in src or type(src['cost']) in (int,float) or text_value(src['cost']),prefix+'invalid cost')
            require('key' not in src or text_value(src['key']),prefix+'invalid source key')
            key=src.get('key') or '|'.join(str(v) for v in (src['kind'],src.get('npcID') or src.get('objectID') or src.get('recipeID') or src['name'],src.get('difficulty',''),src.get('location','')))
            require(key not in source_keys,prefix+'duplicate source key')
            source_keys.add(key)
            require('provenance' not in src or text_value(src['provenance']) and src['provenance'].startswith('https://sirus.org/base/'),prefix+'invalid source provenance')
            require('interior' not in src or coordinates(src['interior']) and positive_int(src['interior'].get('floor')),prefix+'invalid instance floor coordinates')
            zones=src.get('zones',[])
            require(isinstance(zones,list),prefix+'zones must be an array')
            zone_names=set()
            for zone in zones:
                zone_meta(zone,prefix)
                require(zone['name'].casefold() not in zone_names,prefix+'duplicate zone')
                zone_names.add(zone['name'].casefold())
                require('instance' not in zone or type(zone['instance']) is bool,prefix+'invalid instance flag')
                if 'outside' in zone:
                    require(zone.get('instance') is True,prefix+'exterior without instance')
                    zone_meta(zone['outside'],prefix)
                    require(not any(k in zone['outside'] for k in ('points','instance','outside')),prefix+'unexpected exterior geometry')
                points=zone.get('points',[])
                require(isinstance(points,list),prefix+'points must be an array')
                require(not zone.get('instance') or not points,prefix+'instance coordinates must not be world pins')
                if points:
                    require(text_value(zone.get('pointProvenance')) and zone['pointProvenance'].startswith('https://sirus.org/base/'),prefix+'point provenance required')
                    require(text_value(zone.get('pointDate')),prefix+'point date required')
                for p in points:
                    require(coordinates(p),prefix+'invalid map coordinates')
            for r in src.get('reagents',[]):
                require(positive_int(r.get('id')) and text_value(r.get('name')),prefix+'invalid reagent')
                require(positive_int(r.get('count')) or src.get('recipeIncomplete') is True and 'count' not in r,prefix+'invalid reagent count')
    return doc
def lua(v):
    if v is None:return 'nil'
    if v is True:return 'true'
    if v is False:return 'false'
    if isinstance(v,(int,float)):return str(v)
    if isinstance(v,str):return '"'+v.replace('\\','\\\\').replace('"','\\"').replace('\n','\\n').replace('\r','\\r').replace('\t','\\t')+'"'
    if isinstance(v,list):return '{'+','.join(map(lua,v))+'}'
    if isinstance(v,dict):return '{'+','.join('['+lua(k)+']='+lua(val) for k,val in sorted(v.items()) if val is not None)+'}'
    raise TypeError(v)
def build(doc,out):
    validate(doc)
    items=doc['items']
    # A single registration call per chunk avoids Lua constant/function limits.
    lines=['-- Generated by Development/build_catalog.py; do not hand-edit.', 
           'local SP = SirusSpotlight',
           'SP.dataRealm = '+lua(doc['realm']),
           'SP.dataVersion = '+lua(doc['date']),
           'SP.dataCoverage = '+lua(doc.get('coverage','partial'))]
    for pos in range(0,len(items),300):
        lines.append('do local function chunk() SP:RegisterItems({')
        lines.extend('  '+lua(it)+',' for it in sorted(items[pos:pos+300],key=lambda x:x['id']))
        lines.append('}, true) end chunk() end')
    lines.append('SP:FinalizeCatalog()')
    out.write_text('\n'.join(lines)+'\n',encoding='utf-8')
    print(f'Generated {len(items)} items; {sum(bool(x.get("sources")) for x in items)} with sources.')
if __name__=='__main__':
    inp=Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'catalog_x3.json'
    out=Path(sys.argv[2]) if len(sys.argv)>2 else ROOT.parent/'Catalog_x3.lua'
    build(json.loads(inp.read_text(encoding='utf-8')),out)
