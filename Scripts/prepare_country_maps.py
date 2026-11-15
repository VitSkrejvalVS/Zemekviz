#!/usr/bin/env python3
"""Reproducibly strip Natural Earth 1:50m metadata, retaining every polygon and hole.
Usage: python3 Scripts/prepare_country_maps.py [path/to/original.geojson]
No third-party Python packages required. The app never downloads map data.
"""
import collections, hashlib, json, pathlib, sys, urllib.request
ROOT=pathlib.Path(__file__).resolve().parents[1]
REVISION='9380cca83db5f9aef52d5e762765100745f84b27'
URL=f'https://raw.githubusercontent.com/nvkelso/natural-earth-vector/{REVISION}/geojson/ne_50m_admin_0_countries.geojson'
source=pathlib.Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'Scripts/source-cache/ne_50m_admin_0_countries.geojson'
if not source.exists():
 source.parent.mkdir(parents=True,exist_ok=True)
 urllib.request.urlretrieve(URL,source)
raw=source.read_bytes()
expected_sha256='3e458fc036ad0a66411f2c1e6cac49c5d7bfb81cb1123bc513b22511a2b7fdeb'
if hashlib.sha256(raw).hexdigest()!=expected_sha256:
 raise ValueError('Source SHA-256 does not match the pinned Natural Earth file')
data=json.loads(raw)
countries=json.loads((ROOT/'GeographyQuiz/Resources/countries.json').read_text())
metadata={c['id']:c for c in countries}
regions={'Europe':'europe','Asia':'asia','Africa':'africa','North America':'northAmerica','South America':'southAmerica','Oceania':'oceania'}
# Natural Earth has three AU ISO_A2_EH values: only AUS is the playable sovereign
# feature; Ashmore/Cartier and Indian Ocean Territories remain neutral context.
exceptions={'AU':'AUS','XK':'KOS','FR':'FRA','NO':'NOR'}
features=[]; mapped=[]; mappings={}; vertices=0

def compact_coordinates(value):
 global vertices
 if isinstance(value[0],(float,int)):
  vertices+=1
  return [round(value[0],5),round(value[1],5)]
 return [compact_coordinates(x) for x in value]

for f in data['features']:
 p=f['properties']; iso=p.get('ISO_A2_EH'); adm=p['ADM0_A3']
 playable=iso in metadata and (iso not in exceptions or adm==exceptions[iso])
 id=iso if playable else 'context_'+adm
 region=metadata[iso]['continent'] if playable else regions.get(p.get('CONTINENT'))
 geometry=f['geometry']
 assert geometry['type'] in ['Polygon','MultiPolygon'], (adm,geometry['type'])
 features.append({'type':'Feature','properties':{'id':id,'region':region,'playable':playable},'geometry':{'type':geometry['type'],'coordinates':compact_coordinates(geometry['coordinates'])}})
 if playable:
  mapped.append(iso); mappings[iso]={'naturalEarthADM0_A3':adm,'sourceISO_A2':p.get('ISO_A2'),'sourceISO_A2_EH':iso,'polygonCount':1 if geometry['type']=='Polygon' else len(geometry['coordinates'])}
expected={id for ids in json.loads((ROOT/'Tests/reference-inventory.json').read_text()).values() for id in ids}
counts=collections.Counter(mapped)
missing=sorted(expected-set(mapped)); extra=sorted(set(mapped)-expected); duplicates=sorted(k for k,v in counts.items() if v>1)
assert not missing and not extra and not duplicates, (missing,extra,duplicates)
result={'type':'FeatureCollection','source':{'name':'Natural Earth Admin 0 Countries 1:50m','revision':REVISION,'sha256':hashlib.sha256(raw).hexdigest(),'license':'Public domain'},'features':features}
out=ROOT/'GeographyQuiz/Resources/country-maps.geojson'
out.write_text(json.dumps(result,separators=(',',':'))+'\n')
report={'passed':True,'sourceRevision':REVISION,'sourceURL':URL,'sourceSHA256':hashlib.sha256(raw).hexdigest(),'processedSHA256':hashlib.sha256(out.read_bytes()).hexdigest(),'sourceFeatureCount':len(features),'playableCountries':len(mapped),'contextFeatures':len(features)-len(mapped),'coordinateCount':vertices,'missingIDs':missing,'unexpectedIDs':extra,'duplicateIDs':duplicates,'regions':{r:sum(c['continent']==r for c in countries) for r in regions.values()},'mappingExceptions':exceptions,'mappings':mappings,'precision':'5 decimal degrees; no polygon/ring removal or artificial enlargement','bytes':out.stat().st_size}
(ROOT/'Documentation/map-coverage-report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
print(json.dumps({k:v for k,v in report.items() if k!='mappings'},indent=2))
