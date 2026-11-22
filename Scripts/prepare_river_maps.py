#!/usr/bin/env python3
"""Build offline rivers from pinned Natural Earth 5.0.0 cartographic mainstems.
Dependencies: requirements-rivers.txt. Unresolved candidates are never exported.
"""
import argparse
import csv
import hashlib
import io
import json
import math
import unicodedata
import urllib.request
import zipfile
from collections import Counter, defaultdict
from pathlib import Path

import shapefile
from pyproj import Geod

ROOT = Path(__file__).resolve().parents[1]
GEOD = Geod(ellps='WGS84')
SOURCES = ['ne_10m_rivers_lake_centerlines', 'ne_10m_rivers_europe',
           'ne_10m_rivers_north_america', 'ne_10m_rivers_australia']
EXPECTED_SHA256 = {'ne_10m_rivers_lake_centerlines': 'ded71b01870855ccfe19b51f2ec14c9bb48fae23c0e9f3c11974d426433b5c38', 'ne_10m_rivers_europe': 'c730ccb4cbe21c1f03d006de4032a0dc69ade342de941d10aa1facab59019dbf', 'ne_10m_rivers_north_america': '7fbe85a2acbf1f3ef4361a16bb39677ad1ea86f888be1689f7a4caeafc7529e8', 'ne_10m_rivers_australia': '725ad2c6b5db36dfb467b6e901699c9efe9774f934e8b735a84482da4dfefac7'}
WINDOWS = {'europe': (-27, 65, 33, 82), 'asia': (25, 180, -12, 83),
           'africa': (-26, 64, -36, 38), 'northAmerica': (-190, -45, 4, 84),
           'southAmerica': (-92, -32, -58, 14), 'oceania': (110, 218, -50, 31)}
ALIASES = {
 'river-danube': ['Donau', 'Dunav', 'Dunaj'], 'river-elbe': ['Labe'],
 'river-oder': ['Odra'], 'river-vistula': ['Wisla'], 'river-dnieper': ['Dnepr', 'Dnipro'],
 'river-tagus': ['Tejo', 'Tajo'], 'river-douro': ['Duero'], 'river-daugava': ['Western Dvina'],
 'river-neman': ['Nemunas', 'Niemen'], 'river-ohre': ['Eger'],
 'river-yangtze': ['Chang Jiang', 'Yangtze Kiang'], 'river-yellow-river': ['Huang He'],
 'river-yenisei': ['Yenisey'], 'river-red-river-vietnam': ['Hong', 'Red'],
 'river-pearl-river': ['Zhu Jiang', 'Pearl', 'Xi Jiang'], 'river-irtysh': ['Irtys'],
 'river-kaveri': ['Cauvery'], 'river-tapti': ['Tapi'], 'river-selenga': ['Selenge'],
 'river-kzlrmak': ['Kizilirmak'], 'river-han-river-korea': ['Han'],
 'river-ogooue': ['Ogooue'], 'river-ubangi': ['Oubangui'], 'river-juba': ['Jubba'],
 'river-save-zimbabwemozambique': ['Save', 'Sabi'], 'river-tana-kenya': ['Tana'],
 'river-st-lawrence': ['Saint Lawrence', 'St Lawrence'], 'river-red-river-of-the-north': ['Red'],
 'river-red-river-of-the-south': ['Red'], 'river-colorado-river': ['Colorado'],
 'river-green-river-colorado-tributary': ['Green'], 'river-saint-john-river': ['Saint John', 'St John'],
 'river-james-river-virginia': ['James'], 'river-flint-river-georgia': ['Flint'],
 'river-santiago-river-mexico': ['Santiago'], 'river-japura-caqueta': ['Japura', 'Caqueta'],
 'river-putumayo-ica': ['Putumayo', 'Ica'], 'river-rio-negro-amazon': ['Negro', 'Rio Negro'],
 'river-rio-negro-argentina': ['Negro', 'Rio Negro'], 'river-colorado-river-argentina': ['Colorado'],
 'river-santa-cruz-river-argentina': ['Santa Cruz'], 'river-clutha-mata-au': ['Clutha'],
 'river-fitzroy-river-queensland': ['Fitzroy'], 'river-snowy-river': ['Snowy'],
}
# Czech exonyms; other proper names retain their local Latin-script spelling.
CZECH = dict(zip('Danube|Rhine|Volga|Dnieper|Don|Elbe|Oder|Vistula|Seine|Thames|Loire|Rhône|Po|Ebro|Tiber|Tagus|Douro|Neva|Ural|Tisza|Meuse|Moselle|Scheldt|Saône|Drava|Sava|Neman|Daugava|Dniester|Western Bug|Southern Bug|Maritsa|Váh|Yangtze|Yellow River|Ganges|Brahmaputra|Tigris|Euphrates|Ob|Irtysh|Yenisei|Pearl River|Irrawaddy|Jordan|Amu Darya|Syr Darya|Songhua|Kolyma|Krishna|Nile|Congo|Zambezi|Orange|White Nile|Blue Nile|Amazon|Paraná|Uruguay|Paraguay|Orinoco|Murray'.split('|'),
'Dunaj|Rýn|Volha|Dněpr|Don|Labe|Odra|Visla|Seina|Temže|Loira|Rhôna|Pád|Ebro|Tibera|Tajo|Douro|Něva|Ural|Tisa|Máza|Mosela|Šelda|Saôna|Dráva|Sáva|Němen|Západní Dvina|Dněstr|Západní Bug|Jižní Bug|Marica|Váh|Jang-c’-ťiang|Chuang-che|Ganga|Brahmaputra|Tigris|Eufrat|Ob|Irtyš|Jenisej|Perlová řeka|Iravadí|Jordán|Amudarja|Syrdarja|Sungari|Kolyma|Krišna|Nil|Kongo|Zambezi|Oranžská řeka|Bílý Nil|Modrý Nil|Amazonka|Paraná|Uruguay|Paraguay|Orinoko|Murray'.split('|')))

def normalize(name):
    return ''.join(c for c in unicodedata.normalize('NFKD', name.lower().replace('river', '')) if c.isalnum() and not unicodedata.combining(c))

def distance(a, b):
    return GEOD.inv(*a, *b)[2]

def midpoint(points, fraction=0.5):
    lengths = [distance(a, b) for a, b in zip(points, points[1:])]
    total = sum(lengths)
    if not total > 0:
        raise ValueError('zero length')
    target = fraction * total
    for a, b, length in zip(points, points[1:], lengths):
        if target <= length:
            azimuth = GEOD.inv(*a, *b)[0]
            lon, lat, _ = GEOD.fwd(*a, azimuth, target)
            return [lon, lat], total
        target -= length
    return list(points[-1]), total

def inside(point, region):
    west, east, south, north = WINDOWS[region]
    lon, lat = point
    center = (west + east) / 2
    lon = center + (lon - center + 180) % 360 - 180
    return west <= lon <= east and south <= lat <= north

def read_sources(directory, fetch):
    features, manifest = [], []
    for stem in SOURCES:
        path = directory / (stem + '.zip')
        url = 'https://naturalearth.s3.amazonaws.com/10m_physical/' + path.name
        if fetch and not path.exists():
            urllib.request.urlretrieve(url, path)
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        if digest != EXPECTED_SHA256[stem]:
            raise ValueError('Source checksum changed; review and version the content before rebuilding: '+stem)
        with zipfile.ZipFile(path) as archive:
            version=archive.read(stem+'.VERSION.txt').decode().strip()
            manifest.append(dict(id=stem, version=version, url=url, sha256=digest, license='Public domain'))
            reader = shapefile.Reader(shp=io.BytesIO(archive.read(stem+'.shp')),
                                      dbf=io.BytesIO(archive.read(stem+'.dbf')), encoding='utf-8')
            for item in reader.iterShapeRecords():
                record = item.record.as_dict()
                if 'River' not in record['featurecla'] and record['featurecla'] != 'Lake Centerline':
                    continue
                ends = list(item.shape.parts) + [len(item.shape.points)]
                paths = [list(item.shape.points[a:b]) for a,b in zip(ends, ends[1:])]
                features.append(dict(record=record, paths=paths, source=stem))
    return features, manifest

def stitch(paths):
    """Accept only a single chain. No longest-branch guesses or invented gap fillers."""
    paths = [[point for i, point in enumerate(path) if i == 0 or point != path[i-1]] for path in paths]
    paths = [p for p in paths if len(p) > 1]
    unique = {}
    for p in paths:
        key = tuple(p)
        unique[min(key, tuple(reversed(key)))] = p
    paths = list(unique.values())
    if not paths:
        raise ValueError('no centerline')
    nodes = []
    def node(point):
        for i, existing in enumerate(nodes):
            if distance(point, existing) < 1:
                return i
        nodes.append(point)
        return len(nodes)-1
    edges = [(node(p[0]), node(p[-1]), p) for p in paths]
    graph = defaultdict(list)
    for i,(a,b,_) in enumerate(edges):
        graph[a].append(i); graph[b].append(i)
    if any(len(v)>2 for v in graph.values()):
        raise ValueError('branching named network requires editorial mainstem selection')
    ends = [n for n, v in graph.items() if len(v)==1]
    if len(ends)!=2:
        raise ValueError('disconnected reaches or loop require editorial reconciliation')
    current, used, result, forward = ends[0], set(), [], 0
    while True:
        choices = [i for i in graph[current] if i not in used]
        if not choices:
            break
        index = choices[0]; used.add(index)
        a,b,path = edges[index]
        if a!=current:
            path=list(reversed(path)); forward-=sum(distance(x,y) for x,y in zip(path,path[1:]))
        else:
            forward+=sum(distance(x,y) for x,y in zip(path,path[1:]))
        if result and distance(result[-1],path[0]) >= 1:
            raise ValueError('disconnected join')
        result.extend(path if not result else path[1:])
        current = b if a==current else a
    if len(used)!=len(edges):
        raise ValueError('separate components require editorial reconciliation')
    if forward < 0:
        result.reverse()
    return result

def amazon_mainstem(features):
    """Editorial selection: the two short parallel reaches are not mainstem gaps."""
    if {str(f['record']['ne_id']) for f in features} != {'1159116629', '1159116655'}:
        raise ValueError('Amazon source features changed; review editorial selection')
    river = next(f for f in features if str(f['record']['ne_id']) == '1159116655')
    paths = [p for p in river['paths'] if len(p) == 675]
    if len(paths) != 1 or distance(paths[0][0], (-73.48862304687499, -4.444854425005886)) > 1 or distance(paths[0][-1], (-52.71176757812499, -1.5838192687558887)) > 1:
        raise ValueError('Amazon mainstem changed; review editorial selection')
    return stitch(paths)

def editorial_mainstem(features, recipe):
    """Replay reviewed paths only; never guess a branch or accept a new source gap."""
    points, selected = [], []
    for reach in recipe['paths']:
        matches=[]
        for feature in features:
            if feature['source']!=reach['source'] or str(feature['record']['ne_id'])!=reach['featureID']:
                continue
            if not 0 <= reach['pathIndex'] < len(feature['paths']):
                continue
            path=feature['paths'][reach['pathIndex']]
            digest=hashlib.sha256(json.dumps(path,separators=(',',':')).encode()).hexdigest()
            if digest==reach['sha256']:
                matches.append((feature,path))
        if len(matches)!=1:
            raise ValueError('editorial source path missing, changed or ambiguous')
        feature,path=matches[0]
        if not 0 <= reach['startIndex'] < reach['endIndex'] < len(path):
            raise ValueError('invalid editorial path extent')
        path=path[reach['startIndex']:reach['endIndex']+1]
        if reach['reverse']:path=list(reversed(path))
        gap=distance(points[-1],path[0]) if points else 0
        if not 0 <= reach['maxJoinMeters'] <= 2200 or gap>reach['maxJoinMeters']:
            raise ValueError('editorial join exceeds its reviewed limit')
        # shortcut: joins approximate missing centerlines; replace with permitted mapped geometry when available.
        points.extend(path[1:] if points and gap<1 else path)
        if feature not in selected:selected.append(feature)
    if len(points)<2:
        raise ValueError('empty editorial mainstem')
    return points,selected

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-dir',type=Path,required=True)
    parser.add_argument('--fetch',action='store_true')
    args=parser.parse_args(); args.source_dir.mkdir(parents=True,exist_ok=True)
    features,manifest=read_sources(args.source_dir,args.fetch)
    candidates=list(csv.DictReader((ROOT/'Documentation/RiverSources/candidates.csv').open()))
    labels=json.loads((ROOT/'Documentation/RiverSources/czech-labels.json').read_text())
    editorial_path=ROOT/'Documentation/RiverSources/editorial-mainstems.json'
    editorial=json.loads(editorial_path.read_text())
    catalog,geometries,rejected=[],[],[]
    for candidate in candidates:
        names={normalize(n) for n in [candidate['nameEn']]+ALIASES.get(candidate['id'],[])}
        matches=[f for f in features if any(normalize(f['record'].get(k,'') or '') in names for k in ['name','name_en','label'])
                 and any(inside(p[len(p)//2],candidate['continent']) for p in f['paths'])]
        qids={f['record'].get('wikidataid') for f in matches if f['record'].get('wikidataid')}
        try:
            recipe=editorial.get(candidate['id'])
            if recipe and recipe['continent']!=candidate['continent']:
                raise ValueError('editorial region mismatch')
            if not recipe and len(qids)!=1:
                raise ValueError('missing or ambiguous river identity: '+','.join(sorted(qids)))
            qid=recipe['sourceID'] if recipe else next(iter(qids))
            if recipe:
                points,selected=editorial_mainstem(features,recipe)
            else:
                selected=[f for f in features if f['record'].get('wikidataid')==qid]
                points=amazon_mainstem(selected) if candidate['id']=='river-amazon' else stitch([p for f in selected for p in f['paths']])
            if any(not (math.isfinite(x) and math.isfinite(y) and -180<=x<=180 and -90<=y<=90) for x,y in points):
                raise ValueError('invalid coordinate')
            pin,length=midpoint(points)
            if not inside(pin,candidate['continent']):
                raise ValueError('midpoint outside assigned regional map')
            if any(distance(a,b)>100000 for a,b in zip(points,points[1:])):
                raise ValueError('unreviewed jump over 100 km')
            record=dict(id=candidate['id'],nameCs=labels.get(qid,CZECH.get(candidate['nameEn'],candidate['nameEn'].replace(' River',''))),
                nameSource='Wikidata Czech labels (CC0), cached in RiverSources/czech-labels.json; authored exonym/local proper-name fallback',
                nameEn=candidate['nameEn'],aliases=sorted({f['record']['name'] for f in selected}),
                continent=candidate['continent'],tier=candidate['difficulty'],geometryID=candidate['id'],
                dataVersion=1,sourceID=qid,sourceFeatures=sorted({str(f['record']['ne_id']) for f in selected}),
                sources=sorted({f['source'] for f in selected}),license='Public domain',
                mainstemLengthMeters=length,pin=dict(coordinate=pin,fractionAlongMainstem=0.5,
                    manuallyAdjusted=False,overrideReason=None),
                notes='Complete connected named Natural Earth cartographic chain; mapped headwaters, not surveyed hydrological source. Flow orientation follows length-weighted source reach direction. No simplification.')
            catalog.append(record)
            if recipe:record['notes']=recipe['notes']
            if candidate['id']=='river-amazon':
                record['sourceFeatures']=['1159116655']
                record['notes']='Editorial mainstem selection: 675-vertex continuous Amazonas path from Natural Earth feature 1159116655. Excludes its 26-vertex parallel reach and feature 1159116629 (16-vertex lake centerline). No gap fillers or simplification. Mapped extent only: omits Andean headwaters and the Atlantic estuary; length and midpoint describe this mapped course, not the full hydrological river.'
            geometries.append(dict(type='Feature',properties=dict(id=candidate['id']),geometry=dict(type='LineString',coordinates=points)))
        except ValueError as error:
            rejected.append(dict(**candidate,reason=str(error)))
    # Same-name candidates must never export the same physical feature twice.
    ids=Counter(r['sourceID'] for r in catalog)
    duplicates={r['id'] for r in catalog if ids[r['sourceID']]>1}
    for r in catalog:
        if r['id'] in duplicates:
            rejected.append(dict(id=r['id'],continent=r['continent'],difficulty=r['tier'],nameEn=r['nameEn'],reason='same geographic identity matched multiple candidates'))
    catalog=[r for r in catalog if r['id'] not in duplicates]
    geometries=[f for f in geometries if f['properties']['id'] not in duplicates]
    def save(path,value):
        (ROOT/path).write_text(json.dumps(value,ensure_ascii=False,separators=(',',':'))+'\n')
    save('GeographyQuiz/Resources/rivers.json',catalog)
    save('GeographyQuiz/Resources/river-maps.geojson',dict(type='FeatureCollection',features=geometries))
    save('Documentation/RiverSources/manifest.json',dict(sources=manifest,
        editorialMainstems=dict(path='editorial-mainstems.json',sha256=hashlib.sha256(editorial_path.read_bytes()).hexdigest(),ids=sorted(editorial)),
        nameSource=dict(url='https://www.wikidata.org/w/api.php?action=wbgetentities&props=labels&languages=cs',license='CC0',
                        snapshotDate='2026-11-22',sha256=hashlib.sha256((ROOT/'Documentation/RiverSources/czech-labels.json').read_bytes()).hexdigest()),
        rejected=rejected))
    print('Connected geometry candidates:',len(catalog),'unresolved:',len(rejected))
    print(Counter((r['continent'],r['tier']) for r in catalog))

if __name__=='__main__':
    main()
