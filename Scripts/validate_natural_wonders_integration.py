#!/usr/bin/env python3
"""Audit the bundled catalog against the supplied inventory and photo approvals, offline."""
import hashlib
import csv
import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACK = ROOT / 'zemekviz_natural_wonders_codex'

def main():
    seed = json.loads((PACK / 'natural_wonders_catalog.json').read_text())['entries']
    entries = json.loads((ROOT / 'GeographyQuiz/Resources/natural-wonders.json').read_text())
    assert len(entries) == len(seed) == 150
    assert {e['id'] for e in seed} == {e['id'] for e in entries}
    assert len({e['id'] for e in entries}) == len({e['nameCs'] for e in entries}) == 150
    assert sorted(Counter(e['continent'] for e in entries).values()) == [25] * 6
    original = {e['id']: e for e in seed}
    corrections = {e['id']: e for e in json.loads((ROOT / 'Documentation/NaturalWonders/anchor-corrections.json').read_text())}
    evidence = json.loads((ROOT / 'Documentation/NaturalWonders/geo-evidence.json').read_text())
    approved = json.loads((PACK / 'approved_photos.json').read_text())['approvals']
    attributions = json.loads((PACK / 'sourced_photos/photo_attributions.json').read_text())['photos']
    reviews = json.loads((ROOT / 'Documentation/NaturalWonders/PhotoSources/review-evidence.json').read_text())['images']
    assert set(reviews) == set(approved)
    image_root = ROOT / 'GeographyQuiz/Resources/Assets.xcassets'
    assets, byte_count = set(), 0
    for e in entries:
        ident = e['id']; anchor = e['anchor']
        assert e['featureType'] != 'river'
        assert -90 <= anchor['latitude'] <= 90 and -180 <= anchor['longitude'] <= 180
        if anchor != original[ident]['anchor']:
            assert corrections[ident]['original'] == original[ident]['anchor']
            assert corrections[ident]['corrected'] == anchor
        assert e['geoReview'] == evidence[ident]['review']
        if e['geoReview']['status'] != 'pending':
            assert e['geoReview']['sources'] and e['geoReview']['notes']
        photo = e['photo']
        if photo is None: continue
        approval = approved[ident]
        assert approval['subjectReviewed'] and approval['licenseReviewed']
        assert approval['reviewedSha256'] == photo['sha256'] == reviews[ident]['reviewImageSHA256']
        assert reviews[ident]['fileTitle'] == approval['fileTitle']
        attribution = attributions[ident]
        assert approval['fileTitle'] == attribution['fileTitle']
        for field in ('workTitle', 'author', 'sourcePage', 'licenseName', 'sha256', 'attribution'):
            assert photo[field] == attribution[field], (ident, field)
        assert photo['licenseUrl'].rstrip('/') == attribution['licenseUrl'].rstrip('/')
        allowed = {f'https://creativecommons.org/licenses/{kind}/{version}/' for kind, versions in [('by', ['1.0','2.0','2.5','3.0','4.0']), ('by-sa', ['2.0','3.0','4.0'])] for version in versions}
        allowed.update(['https://creativecommons.org/publicdomain/zero/1.0/', 'https://www.nasa.gov/nasa-brand-center/images-and-media/'])
        assert photo['licenseUrl'] in allowed
        if '/by-sa/' in photo['licenseUrl']: assert approval['shareAlikeReviewed']
        if photo['licenseUrl'].startswith('https://www.nasa.gov/'):
            assert approval['publicDomainStatusReviewed'] and approval['rightsEvidenceUrl'] == photo['licenseUrl']

        assert photo['localAsset'] == 'wonder-photo-' + ident
        image_set = image_root / (photo['localAsset'] + '.imageset')
        contents = json.loads((image_set / 'Contents.json').read_text())
        filename = contents['images'][0]['filename']
        assert Path(filename).name == filename
        data = (image_set / filename).read_bytes()
        assert hashlib.sha256(data).hexdigest() == photo['sha256']
        assert data == (PACK / 'sourced_photos' / attribution['localAsset']).read_bytes()
        assert data[:3] == b'\xff\xd8\xff' or data.startswith(b'\x89PNG\r\n\x1a\n')
        assets.add(image_set.name); byte_count += len(data)
    assert assets == {p.name for p in image_root.glob('wonder-photo-*.imageset')}
    assert set(attributions) == {e['id'] for e in entries if e['photo']}
    assert set(approved) == set(attributions), 'An approved image is missing its downloaded file/attribution.'
    with (PACK / 'natural_wonders_review.csv').open(encoding='utf-8-sig') as source:
        rows = list(csv.DictReader(source))
    assert {r['id'] for r in rows if r['photoStatus'] == 'approved'} == set(attributions)
    assert byte_count < 35_000_000
    print('PASS: 150 stable questions, six regions × 25; approvals, image hashes and corrections match.')
    print('Geography:', dict(Counter(e['geoReview']['status'] for e in entries)))
    print(f'Photos: {len(assets)} approved, {150-len(assets)} pending; {byte_count:,} bytes bundled.')

if __name__ == '__main__':
    main()
