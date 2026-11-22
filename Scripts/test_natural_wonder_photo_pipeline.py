"""Offline regression checks for license URL normalization and review evidence."""
import importlib.util
import unittest
import json
import tempfile
from types import SimpleNamespace
from unittest.mock import patch
from pathlib import Path

spec = importlib.util.spec_from_file_location('pipeline', Path(__file__).resolve().parents[1] / 'zemekviz_natural_wonders_codex/commons_photo_pipeline.py')
pipeline = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pipeline)

class PhotoPipelineTests(unittest.TestCase):
    def test_license_urls(self):
        for url, expected in [
            ('http://creativecommons.org/publicdomain/zero/1.0/deed.en', 'https://creativecommons.org/publicdomain/zero/1.0'),
            ('http://creativecommons.org/licenses/by-sa/3.0/', 'https://creativecommons.org/licenses/by-sa/3.0'),
            ('https://creativecommons.org/licenses/by/2.5/legalcode', 'https://creativecommons.org/licenses/by/2.5')
        ]:
            self.assertEqual(pipeline.canonical_license_url(url), expected)
            self.assertNotEqual(pipeline.license_type({'LicenseUrl': {'value': url}})[1], 'reject')
        for url in ['https://creativecommons.org.evil.example/licenses/by/4.0/', 'https://creativecommons.org/licenses/by-nc/4.0/', 'https://creativecommons.org/licenses/by-nd/4.0/']:
            self.assertEqual(pipeline.license_type({'LicenseUrl': {'value': url}})[1], 'reject')

    def test_preserves_required_attribution(self):
        page = {'title': 'File:Example.jpg', 'imageinfo': [{'extmetadata': {
            'Artist': {'value': '<a>Photographer</a>'},
            'Attribution': {'value': '© Photographer, photographer.test'},
            'LicenseUrl': {'value': 'http://creativecommons.org/licenses/by/4.0/'}
        }}]}
        result = pipeline.parse_page(page)
        self.assertEqual(result['artist'], 'Photographer')
        self.assertEqual(result['attribution'], '© Photographer, photographer.test')
        self.assertEqual(result['licenseUrl'], 'https://creativecommons.org/licenses/by/4.0')

    def test_changed_thumbnail_never_reaches_the_download_folder(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            catalog = root / 'catalog.json'; approved = root / 'approved.json'
            catalog.write_text(json.dumps({'entries': [{'id': 'test-place'}]}))
            approved.write_text(json.dumps({'approvals': {'test-place': {
                'fileTitle': 'File:Example.jpg', 'subjectReviewed': True,
                'licenseReviewed': True, 'reviewedSha256': '0' * 64
            }}}))
            metadata = dict(licenseCategory='preferred', filePage='https://commons.wikimedia.org/wiki/File:Example.jpg',
                licenseName='CC BY 4.0', thumbnailUrl='https://upload.wikimedia.org/test.jpg',
                artist='Photographer', credit='', attribution='', mime='image/jpeg')
            with patch.object(pipeline, 'metadata_for_title', return_value=metadata), patch.object(pipeline, 'get_bytes', return_value=b'changed-photo'), patch.object(pipeline.time, 'sleep'):
                pipeline.download(SimpleNamespace(catalog=catalog, approved=approved, out_dir=root / 'out', delay=0))
            self.assertEqual(list((root / 'out/images').iterdir()), [])
            self.assertEqual(json.loads((root / 'out/photo_attributions.json').read_text())['photos'], {})

if __name__ == '__main__': unittest.main()
