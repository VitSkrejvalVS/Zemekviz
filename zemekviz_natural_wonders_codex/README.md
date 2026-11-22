# Zeměkvíz Natural Wonders v2 — Codex handoff pack

This package implements the **catalog and instructions**, not changes to your existing Xcode repository. Supply it to Codex together with your current Zeměkvíz repo.

## What is inside

| File | Purpose |
|---|---|
| `CODEX_IMPLEMENTATION_PROMPT.md` | Detailed, copy/paste-ready instructions for Codex |
| `natural_wonders_catalog.json` | Complete 150-entry, six-continent seed with provisional map anchors |
| `natural_wonders_review.csv` | Human-readable 150-entry review catalog |
| `GEOGRAPHIC_VERIFICATION.md` | Geographic sources and anchor verification method |
| `geo_anchor_review.csv` | 150-row coordinate review/approval tracker |
| `PHOTO_SOURCING_AND_LICENSES.md` | Legal sourcing and in-app attribution requirements |
| `commons_photo_pipeline.py` | Optional Commons search + approval-gated downloader |
| `approved_photos.example.json` | Explicitly empty approval template |
| `validate_natural_wonders.py` | Dataset consistency and nearby-pin checks |

## How to use

1. Give Codex your current Zeměkvíz repository and this entire folder.
2. Ask it to follow `CODEX_IMPLEMENTATION_PROMPT.md` and implement the mode **without redesigning the existing app**.
3. Review the 150 content items and *provisional* pin coordinates, particularly close or overlapping features.
4. If Codex can access the internet, instruct it to run candidate photo discovery **then review licenses and image subjects**; do not bulk-import search results as approved photos.
5. Build the iOS/iPadOS app and inspect default zoom, selected-pin tap targets, photo credits, and offline functionality.

## Caveats

- The 150 locations and labels are design candidates, not a fully externally verified gazetteer.
- No image files are included, and no license permissions are asserted for any image.
- Coordinates represent one selectable anchor, **not** a feature's entire geometry or geographic centroid.
- The image workflow does not guarantee all 150 entries will have photos; the game must work when some or all are missing.
- This resource pack makes no assumptions about your current Swift data models or paths: Codex must inspect the actual repo first.
