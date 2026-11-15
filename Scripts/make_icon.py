#!/usr/bin/env python3
"""Prepare the user-approved Zeměkvíz icon for the iOS asset catalog."""
import json
import pathlib
import subprocess

root = pathlib.Path(__file__).resolve().parents[1]
source = root / 'Documentation/Branding/Zemekviz-icon-master.png'
folder = root / 'GeographyQuiz/Resources/Assets.xcassets/AppIcon.appiconset'
folder.mkdir(parents=True, exist_ok=True)
# Only resize the approved artwork; do not redraw or change its composition.
subprocess.run(['sips', '--resampleHeightWidth', '1024', '1024', str(source),
                '--out', str(folder / 'AppIcon.png')], check=True)
(folder / 'Contents.json').write_text(json.dumps({
    'images': [{'filename': 'AppIcon.png', 'idiom': 'universal',
                'platform': 'ios', 'size': '1024x1024'}],
    'info': {'author': 'xcode', 'version': 1}
}, indent=2) + '\n')
