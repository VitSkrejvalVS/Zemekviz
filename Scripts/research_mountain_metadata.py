#!/usr/bin/env python3
"""Refresh optional study facts from GMBA-linked Wikidata entities.
Requires a previously prepared mountain-ranges.json. Network is build-time only.
Caches entity JSON under --cache. Does not invent missing peaks/elevations.
"""
import argparse, concurrent.futures, json, time, urllib.request, urllib.error
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
AGENT='ZemekvizGeography/1.0 (offline educational mountain catalog preparation)'
def fetch(url):
    for attempt in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent':AGENT}),timeout=40) as response:return response.read()
        except Exception as exc:
            if isinstance(exc, urllib.error.HTTPError) and exc.code == 429: raise
            if attempt==2:raise
            time.sleep(1+attempt)
def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--offline',action='store_true');parser.add_argument('--cache',type=Path,default=Path('/tmp/zemekviz-mountain-evidence'));args=parser.parse_args();args.cache.mkdir(parents=True,exist_ok=True)
    catalog=json.loads((ROOT/'GeographyQuiz/Resources/mountain-ranges.json').read_text())
    def entity(q):
        path=args.cache/(q+'.json')
        if not path.exists() and args.offline: return {}
        if not path.exists():path.write_bytes(fetch('https://www.wikidata.org/wiki/Special:EntityData/'+q+'.json'))
        return json.loads(path.read_text())['entities'][q]
    def values(e,p):
        return [c['mainsnak']['datavalue']['value'] for c in e.get('claims',{}).get(p,[]) if c.get('rank')!='deprecated' and 'datavalue' in c.get('mainsnak',{})]
    def label(e):return e.get('labels',{}).get('cs',e.get('labels',{}).get('en',{})).get('value')
    def work(item):
        q=item.get('wikidataID')
        if not q:return item['id'],{}
        e=entity(q);out=dict(wikidataID=q,available=bool(e),nameCs=label(e),descriptionCs=e.get('descriptions',{}).get('cs',{}).get('value'),sources=['https://www.wikidata.org/wiki/'+q])
        peaks=values(e,'P610')
        if len(peaks)==1:
            peak=entity(peaks[0]['id']);out['highestPeak']=label(peak);out['sources'].append('https://www.wikidata.org/wiki/'+peaks[0]['id'])
            heights=[v for v in values(peak,'P2044') if v.get('unit')=='http://www.wikidata.org/entity/Q11573']
            if len(heights)==1:out['highestElevationMeters']=round(float(heights[0]['amount']))
        countries=[]
        for v in values(e,'P17'):
            c=entity(v['id']);name=label(c)
            if name:countries.append(name)
        if countries:out['countriesCs']=sorted(set(countries))
        return item['id'],out
    evidence={};errors={}
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        tasks={pool.submit(work,c):c['id'] for c in catalog}
        for future in concurrent.futures.as_completed(tasks):
            try:k,v=future.result();evidence[k]=v
            except Exception as exc:errors[tasks[future]]=str(exc)
    output=ROOT/'Documentation/MountainRanges/metadata-evidence.json'
    output.write_text(json.dumps(dict(sorted(evidence.items())),ensure_ascii=False,indent=2)+'\n')
    (ROOT/'Documentation/MountainRanges/metadata-errors.json').write_text(json.dumps(errors,indent=2)+'\n')
    print('Metadata:',len(evidence),'errors:',len(errors),flush=True)
if __name__=='__main__':main()
