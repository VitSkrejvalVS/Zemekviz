# Rivers data policy

This is a **partial Rivers implementation on dev**, not the finished 380-river release. The immutable editorial inventory contains all 380 supplied candidate IDs with their original region/tier assignments. The app bundles 241 connected cartographic mainstems; 139 Medium/Hard candidates remain nonplayable. All 105 original Easy-tier candidates are playable. There are no substitutions or counts padded with candidates; reviewed short gap approximations are explicitly recorded. Every filter counts only bundled records.

## Source and redistribution

Natural Earth 1:10m Rivers + Lake Centerlines, Europe supplement, North America supplement and Australia supplement. Base/Europe/North America archives report version 5.0.0; the Australia archive reports 5.0.0-pre9 (despite the download page’s 5.0.0 label). Download URLs, SHA-256 archive hashes and per-record feature IDs are retained in `RiverSources/manifest.json` and `rivers.json`. The preparation tool rejects archive checksum changes; adopting a new upstream archive requires an explicit review/version change.

- Source: https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-rivers-lake-centerlines/
- Terms: https://www.naturalearthdata.com/about/terms-of-use/

Natural Earth states that its data and these supplements are public domain. The Europe supplement is Natural Earth's permitted, generalized derivative of CCM; it is **not** the separate noncommercial original CCM database. The North America supplement is Natural Earth's generalized CEC derivative. The Australia supplement is Tom Patterson's original cartographic research. All four are shipped under Natural Earth's public-domain statement. No OSM, HydroRIVERS, online tiles or runtime network services are used. No ODbL river data is blended into this catalog; the existing country metadata licensing remains unchanged.

## Identity and mainstems

Candidate names and explicitly listed aliases are reconciled to a single source Wikidata identity **within their geographic map region**, independently of country political classifications. All source river/lake-centerline features with that identity are considered by automatic matching. Duplicate physical identities, unresolved same-name rivers, unnamed candidates, branching networks, disconnected components, loops, jumps over 100 km and invisible midpoint pins are rejected, not replaced with the longest convenient reach.

For automatic matching, reach endpoints must agree within 1 m. Traversal must consume every reach in a single unbranched chain. Only consecutive identical vertices and exact duplicate reaches are removed. No new connecting vertices, fabricated source/mouth points or smoothing/simplification are added. Automatic traversal orientation follows the length-weighted direction of the contributing source reaches; pin placement at 50% is invariant under reversing the chain. Source and mouth refer to the **mapped named cartographic chain**. Natural Earth intentionally generalizes and may truncate headwaters; this implementation does not certify surveyed physical headwaters or fix Natural Earth's documented positional issues. Additional hydrological/editorial review is still required for a release claiming complete real-world source-to-mouth coverage.

Amazonka was the first explicit editorial exception to consuming every same-identity reach: source feature `1159116655` already contains a continuous 675-vertex, approximately 3,050 km main channel. Its 26-vertex parallel reach and the 16-vertex lake centerline `1159116629` are excluded. No connections or coordinates are invented. The selected mapped extent runs from (-73.488623, -4.444854) to (-52.711768, -1.583819), omitting the Andean headwaters and Atlantic estuary. `amazon_mainstem` pins the source feature IDs, vertex count and endpoints and rejects changed input; the catalog notes retain this decision. The pin is the geodesic midpoint of this selected extent. Automatic acceptance remains strict. The additional user-approved Easy-tier decisions below are replayed explicitly.

The 75 records from the original Easy-tier audit now have explicit, user-approved recipes in `RiverSources/editorial-mainstems.json`. Every source path is identified by archive, feature ID, part index and full-coordinate SHA-256 hash; vertex slices, order, reversal and the maximum allowed join are persisted. Rebuild rejects changed/missing/ambiguous paths, invalid slices, and joins exceeding either their per-join limit or 2.2 km. Delta side channels and duplicate/incorrectly tagged reaches are excluded. Interior joins in Niger and Paraná, and mapped centerlines filed under Lualaba, Araguaia, Snake, Huang or no identity, avoid inventing long gap fillers. The canonical river identity is explicitly corrected where the source tag is wrong. See [Easy-tier implementation](RIVERS-EASY-IMPLEMENTATION.md) for all selected extents and measured joins.

Remaining Medium/Hard candidates with conflicting identities or unresolved topology stay excluded. Automatic matching still cannot choose between same-name rivers; their exact rejection reasons remain in the manifest. Missing/ambiguous candidates need further permitted geometry or manual reconciliation of existing source reaches; the catalog does not silently choose replacements to meet quotas.

Czech labels for 143 of the 241 records were fetched from Wikidata entity labels (CC0) on 22 November 2026 and are cached in `RiverSources/czech-labels.json`; the manifest pins their SHA-256 hash. See https://www.wikidata.org/wiki/Wikidata:Licensing. The other 98 use authored Czech exonyms or unchanged local Latin-script proper names (the English word “River” is removed). All names are unique in the shipped catalog. A full Czech editorial terminology review, particularly for less familiar transliterations, remains outstanding.

## Pins and collisions

`pyproj.Geod(ellps="WGS84")` measures the complete ordered, unsimplified mapped course. The tool locates half the cumulative geodesic length and interpolates along that segment on the ellipsoid. The persisted anchor is independent of projection, clipping, theme, device and runtime. No bounding-box centers, vertex-count midpoints or arithmetic longitude interpolation are used.

All 241 exported anchors use fraction 0.5. There are **no pin overrides**. An independent validator minimizes geodesic distance against every segment and checks recovered chainage within 1e-6 and position within 1 m. All-region/all-filter collision simulations use iPhone-short, iPhone-portrait and iPad-landscape map sizes; every included pair separates by the 44-point target diameter at zoom 96. Overlapping overview targets form deterministic connected-component clusters; tapping a cluster zooms/centers and never submits.

## Rebuild and acceptance

```sh
python3 -m venv /tmp/river-tools
/tmp/river-tools/bin/pip install -r Scripts/requirements-rivers.txt
/tmp/river-tools/bin/python Scripts/prepare_river_maps.py --source-dir /tmp/river-sources --fetch
/tmp/river-tools/bin/python -m unittest discover -s Scripts -p test_river_data.py
/tmp/river-tools/bin/python Scripts/validate_river_data.py --allow-partial
/tmp/river-tools/bin/python Scripts/validate_river_data.py
```

The last command deliberately fails until exactly 380 valid IDs satisfy every original quota. `--allow-partial` checks the current usable subset without misrepresenting full-content acceptance. `Tests/reference-rivers.json` is transcribed from the supplied candidate inventory, independently of generated geometry/catalog output. `river-validation.json` contains complete collision/count results and missing IDs. Keep the original CSV and system design in `RiverSources/` for comparison.

## Saved data and gameplay

Old preferences decode River difficulty as `all`. An optional difficulty field in new session configuration distinguishes future river records; old session configurations decode it as absent. Historical modes, raw enum values and profiles retain their meanings. Dataset ID is `map-focus-countries-seas-rivers-wonders-v5`; timing reference version is 2. Rivers use the distinct `pinTap` interaction with **no provisional speed reference**, so ordinary XP works but there is no uncalibrated pin-tap speed bonus. Existing country/sea timing references remain unchanged. The profile schema stays at 1 because all serialized additions are backward-compatible optional fields/new enum values for new runs.

`Kolem světa` retains its explicit original four-mode allowlist. Rivers are not included in mixed mode.
