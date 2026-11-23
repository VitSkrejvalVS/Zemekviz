"""Offline replay and fail-before-overwrite regression checks for marine data."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from prepare_sea_maps import ROOT, additions, source_json, venezuela_polygons

INPUTS=ROOT/'Documentation/SeaSources/inputs'

class SeaPreparationTests(unittest.TestCase):
    def command(self, output, manifest):
        return [sys.executable,str(ROOT/'Scripts/prepare_sea_maps.py'),str(INPUTS/'ne_50m_geography_marine_polys.geojson.gz'),str(INPUTS/'scotia.json.gz'),str(output),'--detailed-source',str(INPUTS/'ne_10m_geography_marine_polys.geojson.gz'),'--celtic',str(INPUTS/'celtic.json.gz'),'--argentine',str(INPUTS/'argentine.geojson.gz'),'--manifest',str(manifest)]
    def test_offline_rebuild_is_byte_identical(self):
        with tempfile.TemporaryDirectory() as directory:
            output=Path(directory)/'seas.json';manifest=Path(directory)/'manifest.json'
            subprocess.run(self.command(output,manifest),check=True,capture_output=True)
            self.assertEqual(output.read_bytes(),(ROOT/'GeographyQuiz/Resources/sea-maps.geojson').read_bytes())
            self.assertEqual(manifest.read_bytes(),(ROOT/'Documentation/SeaSources/manifest.json').read_bytes())
    def test_changed_source_does_not_overwrite_output(self):
        with tempfile.TemporaryDirectory() as directory:
            output=Path(directory)/'seas.json';output.write_text('preserve existing output')
            source=Path(directory)/'changed.json';source.write_text('{}')
            command=self.command(output,Path(directory)/'manifest.json');command[2]=str(source)
            result=subprocess.run(command,capture_output=True,text=True)
            self.assertNotEqual(result.returncode,0)
            self.assertIn('Source checksum changed',result.stderr)
            self.assertEqual(output.read_text(),'preserve existing output')
    def test_missing_canonical_geometry_and_changed_headlands_are_rejected(self):
        import csv
        with (ROOT/'Documentation/SeaSources/additions.csv').open(encoding='utf-8', newline='') as stream:
            rows=list(csv.DictReader(stream))
        with self.assertRaisesRegex(ValueError,'Missing licensed marine polygon'):
            additions({'50m':[],'10m':[]},rows)
        bad=[dict(row) for row in rows];bad[0]['regions']='invalid'
        with self.assertRaisesRegex(ValueError,'Invalid canonical sea metadata'):
            additions({'50m':[],'10m':[]},bad)
        features=source_json(INPUTS/'ne_10m_geography_marine_polys.geojson.gz')['features']
        feature=next(f for f in features if f['properties']['name']=='Caribbean Sea')
        feature['geometry']['coordinates'][0][116]=[0,0]
        with self.assertRaisesRegex(ValueError,'headland vertices changed'):
            venezuela_polygons(features)

if __name__=='__main__':unittest.main()
