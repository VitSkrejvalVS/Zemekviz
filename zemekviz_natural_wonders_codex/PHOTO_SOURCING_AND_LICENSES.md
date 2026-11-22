# Natural Wonders — legal photo sourcing instructions

This guide is for Codex or a maintainer working with the `natural_wonders_catalog.json` seed. **No photographs have been selected, approved, or verified in the supplied pack.** A source being called 'free' does not remove the obligation to inspect its individual license.

## Recommended image sources (official links)

| Resource | URL | Purpose |
|---|---|---|
| Wikimedia Commons MediaSearch | https://commons.wikimedia.org/wiki/Special:MediaSearch?type=image | Find photographs with file pages and license info |
| Commons image API | https://commons.wikimedia.org/w/api.php | Search file metadata and get thumbnails |
| Commons reuse guidance | https://commons.wikimedia.org/wiki/Commons:Reusing_content_outside_Wikimedia | Understand reuse obligations |
| Commons licensing policy | https://commons.wikimedia.org/wiki/Commons:Licensing | Free-culture licensing standards |
| MediaWiki API: Imageinfo | https://www.mediawiki.org/wiki/API:Imageinfo | `imageinfo` image properties, including `extmetadata`, `thumburl` |
| Commons machine-readable data | https://commons.wikimedia.org/wiki/Commons:Machine-readable_data | License, credit, artist metadata caveats |
| Openverse | https://openverse.org/ | Secondary discovery, **not** legal verification |
| Openverse Terms | https://docs.openverse.org/terms_of_service | Discovery index does not guarantee rights accuracy |
| Creative Commons reuse guide | https://creativecommons.org/reusing-cc-licensed-content/ | TASL attribution and conditions |
| Wikimedia user-agent policy | https://foundation.wikimedia.org/wiki/Policy:Wikimedia_Foundation_User-Agent_Policy/en | Require identifiable User-Agent on automated requests |

## Photo eligibility (for a distributable iOS app, including paid use)

**Preferred:** CC0 1.0, correctly documented public-domain material, CC BY 4.0 or compatible earlier CC BY versions. **May use with manual review:** CC BY-SA 4.0 or earlier where required ShareAlike/adaptation obligations are understood and satisfied. **Reject:** CC BY-NC, CC BY-ND (for any foreseeable adaptation), CC BY-NC-SA, CC BY-NC-ND, 'all rights reserved', personal/educational use only, editorial-use only, watermarked commercial previews, and files with unclear or contradictory licensing.

Avoid copyright status assumptions such as 'photo from Wikipedia = public domain' or 'government site = public domain'. A Commons file may have multiple licensing statements, third-party restrictions or caveats. The user of the image is responsible for compliance. For CC BY-SA, cropping or other adaptation may require sharing the modified image under the appropriate license; if this is not operationally acceptable, select another image.

## Per-image approval checklist

- Is the photograph of **this actual named natural feature**, and not a similarly named place, AI rendering, painting, satellite diagram, map, montage or stock preview?
- For a broad region (Pampas, Taiga, Brazilian Highlands, Andes, etc.), is the image **geographically within that region** and reasonably representative?
- Is the source a real file description page and not just a search thumbnail?
- Are the image author/rights holder, exact license name and version, source file URL, and license URL all known?
- Are the rights suitable for redistribution **inside an app**, including a paid app, and for any crop/resizing performed?
- Do any third-party, privacy, trademark, artwork or protected-content notices warrant rejection?
- Is the file at suitable resolution and without intrusive text or watermarks?
- Have the **visual subject** and **license page** both been explicitly reviewed?

Only when all relevant checks pass, add the entry to `approved_photos.json` with `subjectReviewed: true`, `licenseReviewed: true`, and the actual file title as displayed on Commons (`File:...`). Never fabricate file titles, credits or license information. For a public-domain image without a standard LicenseUrl, provide a reviewed `rightsEvidenceUrl` and `publicDomainStatusReviewed: true`.

## TASL-based attribution

For each bundled file, record its:

- **T — Title** (if supplied), including source file title.
- **A — Author** or specified attribution party.
- **S — Source** link to original file description page.
- **L — License** name, version and link.
- **Changes** such as crop, resize, color adjustments (and applicable adaptation/ShareAlike obligations).

Display attribution in a discoverable photo-credits view, including actual linked sources/licenses when online. Also keep the complete record in the shipped assets so it is available offline. Copying the CC license name alone is not a sufficient substitute for attribution. For public-domain items, keep provenance even when legal attribution is not required.

## Suggested workflow

1. `python3 validate_natural_wonders.py natural_wonders_catalog.json`
2. `export ZEMEKVIZ_USER_AGENT='ZemekvizNaturalWondersResearch/1.0 (contact: YOUR_REAL_CONTACT)'` — replace with a real valid contact. Do not use the placeholder literally.
3. `python3 commons_photo_pipeline.py discover --catalog natural_wonders_catalog.json --out photo_candidates.json --max-items 5` to test the workflow. Remove `--max-items` to search all 150 entries. Queries are throttled and the script checkpoints progress.
4. Inspect candidates in a browser and manually choose only eligible results. Create `approved_photos.json` based on `approved_photos.example.json` (it intentionally contains no selections).
5. `python3 commons_photo_pipeline.py download --catalog natural_wonders_catalog.json --approved approved_photos.json --out-dir sourced_photos`
6. Inspect downloaded thumbnails and their `photo_attributions.json` output. Verify final asset appearance and correctness.
7. Integrate *only* approved assets and the attribution file into the app. If all photos remain pending, the quiz must still work without them.

## Technical reminders

- API endpoint: `https://commons.wikimedia.org/w/api.php`; use `action=query&generator=search&gsrnamespace=6&prop=imageinfo&iiprop=url|extmetadata|mime&iiurlwidth=960&format=json` with proper URL encoding.
- Check the returned `LicenseShortName`, `LicenseUrl`, `Artist`, `Credit`, `ObjectName`, and file page. Some Commons metadata is missing or malformed; **do not infer a license on a null field**.
- A license matching script is only an early safety filter; human check is mandatory.
- Use a meaningful User-Agent containing actual contact information, respect rate limits, server errors, and robots/usage policies; avoid mass concurrent scraping.
- Save ~960 px thumbnails for offline use when valid, not huge source originals. Downloaded media can require a different format when build tooling does not support it.
- Keep the photo download workflow as **development tooling**, not an API dependency inside the shipped app.
- If no web access or no legal candidate is found for a feature, set its photo to `null` and continue.

This is implementation guidance, not legal advice. For disputed or complicated files, choose a clearer alternative or omit the image.

## Approval record format (example only — NOT an approved photograph)

```json
{
  "schemaVersion": 1,
  "approvals": {
    "europe-alps": {
      "fileTitle": "File:REPLACE_WITH_A_REAL_REVIEWED_COMMONS_FILE.jpg",
      "subjectReviewed": true,
      "licenseReviewed": true,
      "reviewedBy": "Your reviewer name",
      "additionalChanges": "none"
    }
  }
}
```

The above title is deliberately **not real**. It is a format illustration, not permission to download. For CC BY-SA files also set `shareAlikeReviewed: true` *after* checking the requirements. For public-domain material set `publicDomainStatusReviewed: true`, and supply `rightsEvidenceUrl` when needed.
