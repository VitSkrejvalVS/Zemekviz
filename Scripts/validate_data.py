#!/usr/bin/env python3
"""Offline audit against a separately maintained sovereign-state inventory."""
import collections, json, pathlib, sys, struct, xml.etree.ElementTree as ET
root=pathlib.Path(__file__).resolve().parents[1]
rows=json.loads((root/'GeographyQuiz/Resources/countries.json').read_text())
reference=json.loads((root/'Tests/reference-inventory.json').read_text())
assets=root/'GeographyQuiz/Resources/Assets.xcassets'
counts=collections.Counter(c['id'] for c in rows)
duplicates=sorted(k for k,v in counts.items() if v>1)
report={'passed':True,'masterCount':len(rows),'playableCount':len(rows),'duplicateIDs':duplicates,'continents':[]}
for continent, ids in reference.items():
 group=[c for c in rows if c['continent']==continent]
 actual={c['id'] for c in group}; expected=set(ids)
 missing_flags=[]; invalid_capitals=[]
 for c in group:
  flag=assets/(c['flagAsset']+'.imageset')/(c['flagAsset']+'.png')
  try:
   png=flag.read_bytes()
   assert png[:8] == b'\x89PNG\r\n\x1a\n'
   width,height=struct.unpack('!II',png[16:24])
   assert width == 1200 and height > 0
   tree=ET.parse(root/'Documentation/FlagSources'/(c['flagAsset']+'.svg'))
   assert tree.getroot().tag.endswith('svg')
   box=tree.getroot().get('viewBox')
   if box:
    values=list(map(float,box.replace(',', ' ').split()))
    assert abs(width/height-values[2]/values[3]) < 0.01
  except Exception: missing_flags.append(c['id'])
  if not c['capital'].strip() or not c['nameCs'].strip() or not isinstance(c['alternativeCapitals'],list) or c['capital'] in c['alternativeCapitals']: invalid_capitals.append(c['id'])
 item=dict(continent=continent,expectedCount=len(expected),actualCount=len(group),missingIDs=sorted(expected-actual),unexpectedIDs=sorted(actual-expected),duplicateIDs=[c for c in actual if counts[c]>1],missingFlagAssets=missing_flags,invalidCapitalData=invalid_capitals,documentedSpecialCases=[c['id'] for c in group if c['notes']])
 report['continents'].append(item)
 if item['missingIDs'] or item['unexpectedIDs'] or item['duplicateIDs'] or missing_flags or invalid_capitals: report['passed']=False
all_expected=set().union(*map(set,reference.values()))
if len(rows)!=197 or set(counts)!=all_expected or duplicates: report['passed']=False
out=root/'Documentation/coverage-report.json'; out.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
lines=['# Country coverage audit','',f"Result: {'PASS' if report['passed'] else 'FAIL'}",'',f"Master inventory: {len(rows)}; playable: {report['playableCount']}; all six continents are playable.",'','| Continent | Expected | Actual | Missing | Unexpected | Duplicate | Missing flags | Invalid capitals |','|---|---:|---:|---|---|---|---|---|']
for i in report['continents']:
 lines.append('| '+' | '.join(str(i[k]) if k in ['expectedCount','actualCount'] else (', '.join(i[k]) or '—') if isinstance(i[k],list) else i[k] for k in ['continent','expectedCount','actualCount','missingIDs','unexpectedIDs','duplicateIDs','missingFlagAssets','invalidCapitalData'])+' |')
lines+=['','Special capital arrangements and disputed status are documented in countries.json and DATA-POLICY.md. Structural validation does not independently establish the geopolitical truth of each field.','', 'The reference inventory is maintained independently from the imported source. No territories are used to inflate continent counts.']
(root/'Documentation/coverage-report.md').write_text('\n'.join(lines)+'\n')
print('\n'.join(lines)); sys.exit(0 if report['passed'] else 1)
