#!/usr/bin/env python3
"""Commons photo research with approval-gated downloads for Zeměkvíz.

Only a preliminary machine-readable license screen: file-page/subject human review required.
Requires ZEMEKVIZ_USER_AGENT with project name and real contact before network use.
Never automatically approves any candidate.
"""
import argparse
import datetime as dt
import hashlib
import html
from html.parser import HTMLParser
import json
import mimetypes
import os
from pathlib import Path
import time
import urllib.error
import urllib.parse
import urllib.request

API = 'https://commons.wikimedia.org/w/api.php'
LICENSES = {
    'https://creativecommons.org/licenses/by/1.0': ('CC BY 1.0', 'preferred'),
    'https://creativecommons.org/publicdomain/zero/1.0': ('CC0 1.0', 'preferred'),
    'https://creativecommons.org/licenses/by/4.0': ('CC BY 4.0', 'preferred'),
    'https://creativecommons.org/licenses/by/3.0': ('CC BY 3.0', 'preferred'),
    'https://creativecommons.org/licenses/by/2.5': ('CC BY 2.5', 'preferred'),
    'https://creativecommons.org/licenses/by/2.0': ('CC BY 2.0', 'preferred'),
    'https://creativecommons.org/licenses/by-sa/4.0': ('CC BY-SA 4.0', 'review-conditions'),
    'https://creativecommons.org/licenses/by-sa/3.0': ('CC BY-SA 3.0', 'review-conditions'),
    'https://creativecommons.org/licenses/by-sa/2.0': ('CC BY-SA 2.0', 'review-conditions'),
}

class StripHTML(HTMLParser):
    def __init__(self):
        super().__init__();self.parts=[]
    def handle_data(self,data):self.parts.append(data)

def clean(value):
    if isinstance(value, dict): value = value.get('value', '')
    p=StripHTML(); p.feed(str(value or ''))
    return html.unescape(''.join(p.parts)).strip()

def agent():
    ua = os.environ.get('ZEMEKVIZ_USER_AGENT', '').strip()
    if not ua or 'YOUR_REAL_CONTACT' in ua or 'example.com' in ua or '(' not in ua or ')' not in ua:
        raise RuntimeError('Set ZEMEKVIZ_USER_AGENT with a descriptive project identifier and YOUR REAL contact before accessing Commons.')
    return ua

def get_bytes(url):
    request = urllib.request.Request(url, headers={
        'User-Agent': agent(), 'Accept': 'application/json,image/*;q=0.9,*/*;q=0.5'
    })
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=40) as resp:
                return resp.read(7_000_001)  # safety cap, for thumbnails only
        except urllib.error.HTTPError as e:
            if e.code not in (429, 500, 502, 503, 504) or attempt == 3:
                raise
            time.sleep(2 ** (attempt + 1))
        except urllib.error.URLError:
            if attempt == 3: raise
            time.sleep(2 ** (attempt + 1))
    raise RuntimeError('Request failed')

def api_request(params):
    params={'format':'json','formatversion':'2', **params}
    url=f'{API}?{urllib.parse.urlencode(params)}'
    return json.loads(get_bytes(url).decode('utf-8'))

def canonical_license_url(value):
    raw = clean(value).rstrip('/')
    parsed = urllib.parse.urlsplit(raw)
    if parsed.hostname == 'creativecommons.org' and parsed.scheme in ('http', 'https'):
        path = parsed.path.rstrip('/')
        for url in LICENSES:
            base = urllib.parse.urlsplit(url).path
            if path == base or path.startswith(base + '/deed.') or path in (base + '/legalcode', base + '/legalcode.en'):
                return url
    return raw

def license_type(meta):
    raw = canonical_license_url(meta.get('LicenseUrl'))
    if raw in LICENSES: return LICENSES[raw]
    name = clean(meta.get('LicenseShortName')).lower()
    if name in ('public domain','pd','public domain mark','pdm'):
        return ('Public domain — verify jurisdiction and file page', 'manual-pd')
    return (clean(meta.get('LicenseShortName')) or 'Unknown', 'reject')

def page_url(title):
    return 'https://commons.wikimedia.org/wiki/' + urllib.parse.quote(title.replace(' ','_'),safe=':/()')

def parse_page(page):
    ii = (page.get('imageinfo') or [{}])[0]
    m = ii.get('extmetadata') or {}
    lic, status=license_type(m)
    return {
        'fileTitle':page.get('title', ''),
        'filePage':page_url(page.get('title', '')),
        'thumbnailUrl':ii.get('thumburl') or ii.get('url'),
        'mime':ii.get('thumbmime') or ii.get('mime'),
        'licenseName':lic,
        'licenseUrl':canonical_license_url(m.get('LicenseUrl')),
        'attribution':clean(m.get('Attribution')),
        'licenseCategory':status,
        'artist':clean(m.get('Artist')),
        'credit':clean(m.get('Credit')),
        'workTitle':clean(m.get('ObjectName')),
        'rightsNotice':clean(m.get('AttributionRequired')),
    }

def discover(args):
    catalog=json.loads(Path(args.catalog).read_text(encoding='utf-8'))
    all_entries=catalog['entries']
    if args.region: all_entries=[e for e in all_entries if e['continent']==args.region]
    if args.max_items: all_entries=all_entries[:args.max_items]
    output=Path(args.out)
    prior=json.loads(output.read_text(encoding='utf-8')) if output.exists() else {'schemaVersion':1,'candidates':{}}
    candidates=prior.setdefault('candidates',{})
    done=0
    for entry in all_entries:
        if entry['id'] in candidates:
            print('Cached:',entry['id']);continue
        try:
            # Search file namespace. Results are candidates only, never auto-approved.
            results=api_request({
                'action':'query','generator':'search','gsrsearch':entry['name'],
                'gsrnamespace':6,'gsrlimit':args.candidates,'prop':'imageinfo',
                'iiprop':'url|extmetadata|mime','iiurlwidth':960
            })
            pages=results.get('query',{}).get('pages',[])
            records=[parse_page(page) for page in pages if page.get('imageinfo')]
            records.sort(key=lambda x: {'preferred':0,'review-conditions':1,'manual-pd':2,'reject':3}[x['licenseCategory']])
            candidates[entry['id']]={'name':entry['name'],'searchTerm':entry['name'], 'results':records,'reviewed':False}
            output.parent.mkdir(parents=True,exist_ok=True)
            output.write_text(json.dumps(prior,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
            print(f'Searched: {entry["name"]} — {len(records)} candidate(s)')
            done+=1
        except Exception as e:
            print(f'ERROR searching {entry["id"]}: {e} (will be retried on a subsequent run)')
        time.sleep(args.delay)
    print(f'Discovery complete: {done} newly searched. File: {output}')
    print('HUMAN REVIEW REQUIRED: Select files only after inspecting the photo and Commons file licensing page.')

def metadata_for_title(title):
    result=api_request({'action':'query','titles':title,'prop':'imageinfo',
                        'iiprop':'url|extmetadata|mime','iiurlwidth':960})
    pages=result.get('query',{}).get('pages',[])
    if len(pages)!=1 or not pages[0].get('imageinfo'):
        raise ValueError(f'No downloadable Commons file metadata: {title}')
    return parse_page(pages[0])

def download(args):
    catalog=json.loads(Path(args.catalog).read_text(encoding='utf-8'))
    items={e['id']:e for e in catalog['entries']}
    approvals=json.loads(Path(args.approved).read_text(encoding='utf-8')).get('approvals',{})
    target=Path(args.out_dir); image_dir=target/'images'
    image_dir.mkdir(parents=True,exist_ok=True)
    attributions={}
    for ident,chosen in approvals.items():
        if ident not in items:
            print('SKIP unknown catalog ID:',ident);continue
        if chosen.get('subjectReviewed') is not True or chosen.get('licenseReviewed') is not True:
            print('SKIP not explicitly approved:',ident);continue
        title=chosen.get('fileTitle','')
        if not title.startswith('File:'):
            print('SKIP missing Commons File: title:',ident);continue
        try:
            data=metadata_for_title(title)
            if data['licenseCategory']=='reject':
                raise ValueError(f'Unsupported or unknown license {data["licenseName"]}')
            if data['licenseCategory']=='review-conditions' and chosen.get('shareAlikeReviewed') is not True:
                raise ValueError('CC BY-SA requires shareAlikeReviewed=true and compliance with conditions')
            if data['licenseCategory']=='manual-pd':
                if chosen.get('publicDomainStatusReviewed') is not True:
                    raise ValueError('Public domain status requires jurisdiction-specific manual review')
                if not data['licenseUrl']:
                    evidence=chosen.get('rightsEvidenceUrl', '')
                    if not evidence.startswith('https://'):
                        raise ValueError('A public-domain image without a license URL requires a verified HTTPS rightsEvidenceUrl')
                    data['licenseUrl']=evidence
                data['licenseName']=chosen.get('publicDomainLabel','Public domain')
            if not data['filePage'] or not data['licenseName'] or not data['thumbnailUrl']:
                raise ValueError('Missing image license or file URL')
            if not (data['artist'] or data['credit'] or chosen.get('authorVerified')):
                raise ValueError('Missing verified author/credit')
            if not data['thumbnailUrl'].startswith('https://'):
                raise ValueError('Non-HTTPS thumbnail')
            # An image/photo for the app, not an animated GIF/SVG or PDF.
            mime=data['mime'] or ''
            ext={'image/jpeg':'.jpg','image/png':'.png','image/webp':'.webp'}.get(mime)
            if not ext:
                raise ValueError(f'Unsupported image format: {mime}')
            imagebytes=get_bytes(data['thumbnailUrl'])
            if len(imagebytes)>7_000_000:
                raise ValueError('Image too large for asset pipeline')
            digest=hashlib.sha256(imagebytes).hexdigest()
            if chosen.get('reviewedSha256') and digest != chosen['reviewedSha256']:
                raise ValueError('Thumbnail changed since visual review; review the new bytes before approval')
            filename=f'{ident}{ext}'
            path=image_dir/filename
            path.write_bytes(imagebytes)
            record={
                'entryId':ident,'localAsset':f'images/{filename}',
                'fileTitle':data['fileTitle'],'workTitle':data['workTitle'],
                'author':data['artist'] or chosen.get('authorVerified') or data['credit'],
                'attribution':' · '.join(filter(None,[data['attribution'],chosen.get('additionalCredit','')])),
                'credit':data['credit'],'sourcePage':data['filePage'],
                'licenseName':data['licenseName'],
                'licenseUrl':data['licenseUrl'],
                'changes':'Thumbnail resized by Wikimedia; no additional modifications by downloader',
                'additionalChanges':chosen.get('additionalChanges','none'),
                'sha256':digest,
                'downloadedAtUtc':dt.datetime.now(dt.timezone.utc).isoformat(),
                'reviewedBy':chosen.get('reviewedBy','not recorded'),
            }
            attributions[ident]=record
            items[ident]['photo']={k:record[k] for k in ('localAsset','sourcePage','licenseName','licenseUrl','author','changes')}
            print(f'DOWNLOADED: {ident} -> {filename} ({len(imagebytes)} bytes)')
        except Exception as e:
            print(f'SKIP {ident}: {e}')
        time.sleep(args.delay)
    (target/'photo_attributions.json').write_text(json.dumps({'schemaVersion':1,'photos':attributions},indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
    (target/'catalog_with_photos.json').write_text(json.dumps(catalog,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
    print(f'Approved images written: {len(attributions)}. No unapproved files are downloaded.')
    print('IMPORTANT: Visually inspect the final files and verify credit/license metadata before shipping.')

def main():
    p=argparse.ArgumentParser(description=__doc__)
    sub=p.add_subparsers(dest='command',required=True)
    d=sub.add_parser('discover',help='Find candidate Commons file pages. No automatic approval.')
    d.add_argument('--catalog',default='natural_wonders_catalog.json')
    d.add_argument('--out',default='photo_candidates.json')
    d.add_argument('--max-items',type=int,default=0,help='Test with only first N selected features')
    d.add_argument('--region',choices=('europe','asia','africa','north-america','south-america','oceania'))
    d.add_argument('--candidates',type=int,default=8)
    d.add_argument('--delay',type=float,default=1.4)
    v=sub.add_parser('download',help='Download only manually approved Commons file titles')
    v.add_argument('--catalog',default='natural_wonders_catalog.json')
    v.add_argument('--approved',default='approved_photos.json')
    v.add_argument('--out-dir',default='sourced_photos')
    v.add_argument('--delay',type=float,default=1.4)
    args=p.parse_args()
    if args.command=='discover':discover(args)
    else:download(args)

if __name__=='__main__':main()
