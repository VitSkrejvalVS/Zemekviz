#!/usr/bin/env python3
"""Cache Wikimedia identities, labels and coordinate cross-references at build time.
Matches are review evidence, never automatic geographic approval.
"""
import json
import time
import urllib.parse
import urllib.request
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
UA='ZemekvizNaturalWondersResearch/1.0 (https://github.com/VitSkrejvalVS/Zemekviz; contact via repository issues)'
TITLES={
 'europe-vatnajokull-glacier':'Vatnajökull','europe-santorini-caldera':'Santorini caldera',
 'north-america-monteverde-cloud-forest':'Monteverde Cloud Forest Reserve',
 'oceania-kakadu-wetlands':'Kakadu National Park','oceania-blue-mountains':'Blue Mountains (New South Wales)',
 'oceania-twelve-apostles':'The Twelve Apostles (Victoria)',
 'europe-icelandic-highlands':'Highlands of Iceland','europe-norwegian-fjords':'Geirangerfjord',
 'europe-north-european-plain':'North European Plain','europe-biaowieza-forest':'Białowieża Forest',
 'asia-west-siberian-plain':'West Siberian Plain','asia-siberian-taiga':'East Siberian taiga',
 'asia-mongolian-steppe':'Mongolian–Manchurian grassland','asia-borneo-rainforest':'Borneo lowland rain forests',
 'asia-sundarbans-mangrove-forest':'Sundarbans','asia-komodo-islands':'Komodo National Park',
 'asia-zhangjiajie-sandstone-pillars':'Wulingyuan','africa-congo-rainforest':'Congolian rainforests',
 'africa-serengeti-plains':'Serengeti','africa-madagascar-eastern-rainforests':'Madagascar lowland forests',
 'north-america-redwood-forests':'Redwood National and State Parks',
 'north-america-pitons-of-saint-lucia':'Pitons','south-america-cerrado-savanna':'Cerrado',
 'south-america-pantanal-wetlands':'Pantanal','south-america-altiplano-plateau':'Altiplano',
 'south-america-torres-del-paine':'Cordillera del Paine','oceania-australian-outback':'Outback',
 'oceania-uluru-ayers-rock':'Uluru','oceania-kata-tjuta-the-olgas':'Kata Tjuta',
 'oceania-kgari-fraser-island':"K'gari",'oceania-milford-sound-piopiotahi':'Milford Sound',
 'oceania-aoraki-mount-cook':'Aoraki / Mount Cook','oceania-rock-islands':'Rock Islands (Palau)',
 'oceania-to-sua-ocean-trench':'To Sua Ocean Trench','oceania-kilauea-volcano':'Kīlauea',
 'oceania-tongariro-volcanic-plateau':'North Island Volcanic Plateau',
 'oceania-new-caledonian-lagoons':'New Caledonia Barrier Reef','oceania-bora-bora-lagoon':'Bora Bora',
}
def request(host,params):
    url=host+'?'+urllib.parse.urlencode(dict(format='json',**params))
    req=urllib.request.Request(url,headers={'User-Agent':UA})
    with urllib.request.urlopen(req,timeout=40) as response:return json.load(response)
def main():
    entries=json.loads((ROOT/'zemekviz_natural_wonders_codex/natural_wonders_catalog.json').read_text())['entries']
    out=ROOT/'Documentation/NaturalWonders/wikimedia-geography.json'
    result={}
    for start in range(0,len(entries),25):
        batch=entries[start:start+25]
        titles={e['id']:TITLES.get(e['id'],e['name']) for e in batch}
        data=request('https://en.wikipedia.org/w/api.php',dict(action='query',titles='|'.join(titles.values()),prop='pageprops|coordinates',ppprop='wikibase_item',redirects=1))['query']
        redirects={x['from']:x['to'] for x in data.get('normalized',[])+data.get('redirects',[])}
        pages={p['title']:p for p in data['pages'].values()}
        for e in batch:
            title=titles[e['id']]
            seen=set()
            while title in redirects and title not in seen:seen.add(title);title=redirects[title]
            page=pages.get(title,{})
            result[e['id']]=dict(title=title,qid=page.get('pageprops',{}).get('wikibase_item'),
                wikipediaCoordinate=(page.get('coordinates') or [None])[0],
                sourceURL='https://en.wikipedia.org/wiki/'+urllib.parse.quote(title.replace(' ','_')),
                sourceScope='representative subregion' if e['id'] in TITLES and title!=e['name'] else 'named feature',
                retrieved='2026-11-22')
        out.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n');time.sleep(1)
    ids=sorted({r['qid'] for r in result.values() if r['qid']})
    entities={}
    for start in range(0,len(ids),40):
        entities.update(request('https://www.wikidata.org/w/api.php',dict(action='wbgetentities',ids='|'.join(ids[start:start+40]),props='labels|claims',languages='cs|en'))['entities'])
        time.sleep(1)
    for item in result.values():
        entity=entities.get(item['qid'],{})
        item['isDisambiguation']=any(c.get('mainsnak',{}).get('datavalue',{}).get('value',{}).get('id')=='Q4167410' for c in entity.get('claims',{}).get('P31',[]))
        item['nameCs']=entity.get('labels',{}).get('cs',{}).get('value')
        item['descriptionEn']=entity.get('labels',{}).get('en',{}).get('value')
        coordinates=[]
        for c in entity.get('claims',{}).get('P625',[]):
            v=c.get('mainsnak',{}).get('datavalue',{}).get('value',{})
            if c.get('rank')!='deprecated' and v.get('globe','').endswith('/Q2'):
                coordinates.append({k:v[k] for k in ['latitude','longitude','precision'] if k in v})
        item['wikidataCoordinates']=coordinates
        if item['qid']:item['wikidataURL']='https://www.wikidata.org/wiki/'+item['qid']
    out.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
    print('Entity identities:',sum(bool(x['qid']) for x in result.values()),'Czech labels:',sum(bool(x['nameCs']) for x in result.values()))
if __name__=='__main__':main()
