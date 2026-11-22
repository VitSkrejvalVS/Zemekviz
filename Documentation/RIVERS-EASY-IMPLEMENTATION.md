# Complete Easy-tier river inclusion

**All 75 rivers from the original Easy-tier audit are now playable on dev.** The runtime catalog contains 241 rivers, including all 105 original Easy candidates. Original IDs, regions and difficulty assignments are preserved; the other 166 records are unchanged. The remaining 139 Medium/Hard candidates stay excluded.

| Region | Easy | Medium | Hard | Total |
|---|---:|---:|---:|---:|
| europe | 20 | 16 | 14 | 50 |
| asia | 25 | 12 | 12 | 49 |
| africa | 15 | 15 | 7 | 37 |
| northAmerica | 20 | 10 | 16 | 46 |
| southAmerica | 15 | 14 | 6 | 35 |
| oceania | 10 | 6 | 8 | 24 |

## Source decisions

- Geometry remains Natural Earth 1:10m, public domain. No additional geometry library or runtime network dependency was added.
- Every new river has an explicit replay recipe in [editorial-mainstems.json](RiverSources/editorial-mainstems.json): canonical identity, source archive, feature/part, complete-path checksum, retained vertex range, order/reversal and measured join limit. The manifest pins the recipe file checksum.
- Duplicate source IDs in separate feature records are disambiguated by the full coordinate checksum. Changed or ambiguous paths, invalid slices and joins above their per-join limit or 2.2 km fail export.
- Congo uses mapped Lualaba reaches; Yenisei and Yellow River include their untagged lake centerlines. Columbia and lower Tocantins use connecting sections mislabeled Snake and Araguaia. This fills the apparent large identity gaps with existing geometry.
- Paraná follows the existing interior join at vertex 28 of feature 1159129199 path 0. Its apparent 90 km gap disappears when the parallel return arm is clipped. Paraguay uses path 0 of the mislabeled Paraná feature 1159118169, ending at its actual Paraná confluence; Paraná uses the distinct lower path 1.
- Mississippi, Colorado, Fraser, Peace, Platte, Murray, Fitzroy and Rio Negro have explicit identity/course selections excluding same-name rivers elsewhere. US Colorado river reaches carry an incorrect Argentina identity in Natural Earth; the recipe corrects that identity and combines the actual US river and lake centerlines.
- Pearl uses the western Nanpan–Hongshui–Qian–Xun–Xi main course. Niger is clipped at its mapped inland-delta junction; Songhua uses its southern upper course and the lower main channel.
- Isolated delta branches, duplicates and unresolved outlying/headwater fragments may be omitted. These are mapped cartographic extents, not certified full physical source-to-mouth surveys. Endpoints and pin chainage refer to the selected extent.
- Remaining joins are short straight geodesic approximations between mapped endpoints. They are explicitly capped, not automatically inferred at rebuild time. The largest is approximately 2.12 km on Mekong. All anchors use WGS84 half-length chainage of the final course; no manual pin offsets were added.

Context references for the identity review: [NASA: Paraná/Paraguay confluence](https://science.nasa.gov/resource/parana-river-argentina-and-paraguay/), [USGS: Colorado system and reservoirs](https://pubs.usgs.gov/publication/fs20253036), [Pearl-system mainstem research](https://www.sciencedirect.com/science/article/abs/pii/S0341816225009506). These references support geographic identity/mainstem context; the redistributed geometry comes exclusively from the pinned Natural Earth archives.

## Added mapped courses

Lengths below describe selected, generalized cartographic lines. Join maxima include only approximate connections of 1 m or more. Source path details and per-river decisions are in the replay recipes.

| River | Region | Mapped km | Largest approximate join (m) | Selected endpoints (lon, lat) |
|---|---|---:|---:|---|
| Dunaj | europe | 2571.5 | 826 | (28.747, 45.231) → (8.179, 48.094) |
| Rýn | europe | 1094.0 | 522 | (4.985, 51.824) → (8.710, 46.623) |
| Volha | europe | 3319.9 | 322 | (32.598, 57.250) → (47.556, 45.766) |
| Dněpr | europe | 1792.1 | 452 | (32.646, 46.650) → (33.735, 55.874) |
| Don | europe | 1620.1 | 753 | (38.306, 54.064) → (39.378, 47.111) |
| Labe | europe | 924.8 | 1164 | (10.066, 53.461) → (15.583, 50.693) |
| Odra | europe | 744.2 | — | (17.618, 49.739) → (14.596, 53.598) |
| Visla | europe | 951.1 | 14 | (18.879, 49.644) → (18.954, 54.359) |
| Loira | europe | 816.5 | 9 | (-1.735, 47.211) → (4.191, 44.827) |
| Rhôna | europe | 683.5 | 27 | (8.379, 46.579) → (4.695, 43.579) |
| Tajo | europe | 759.7 | 159 | (-1.660, 40.556) → (-8.765, 39.098) |
| Douro | europe | 728.4 | 1029 | (-2.945, 41.975) → (-8.648, 41.149) |
| Ural | europe | 1747.1 | 152 | (59.448, 54.703) → (51.724, 46.944) |
| Tisa | europe | 755.4 | 554 | (24.148, 47.912) → (20.278, 45.142) |
| Jang-c’-ťiang | asia | 2467.6 | 949 | (119.606, 32.197) → (103.851, 28.668) |
| Chuang-che | asia | 4829.1 | 624 | (119.235, 37.777) → (96.164, 35.130) |
| Mekong | asia | 4001.1 | 2119 | (96.941, 31.966) → (106.119, 10.238) |
| Ganga | asia | 2178.8 | — | (79.841, 30.888) → (89.749, 23.848) |
| Brahmaputra | asia | 1514.6 | — | (94.356, 29.310) → (90.250, 23.462) |
| Indus | asia | 2698.1 | 1036 | (79.735, 32.444) → (67.532, 24.060) |
| Tigris | asia | 1582.2 | 989 | (47.434, 31.019) → (39.173, 38.424) |
| Eufrat | asia | 2491.3 | 358 | (41.455, 40.180) → (47.469, 30.968) |
| Ob | asia | 3330.9 | — | (85.056, 52.434) → (68.965, 66.810) |
| Irtyš | asia | 3615.8 | 410 | (90.325, 47.650) → (68.861, 61.124) |
| Jenisej | asia | 3021.5 | — | (83.177, 70.083) → (94.465, 51.734) |
| Lena | asia | 3958.1 | 468 | (107.980, 54.004) → (126.690, 72.294) |
| Amur | asia | 2609.5 | 9 | (121.405, 53.317) → (140.707, 53.111) |
| Perlová řeka | asia | 1922.0 | 758 | (113.166, 22.576) → (103.922, 25.879) |
| Iravadí | asia | 1472.2 | — | (97.486, 25.701) → (94.992, 16.251) |
| Chao Phraya | asia | 315.8 | — | (100.598, 13.612) → (100.141, 15.707) |
| Jordán | asia | 301.3 | 84 | (35.864, 33.596) → (35.401, 31.230) |
| Amudarja | asia | 1410.9 | — | (68.212, 37.022) → (58.316, 44.424) |
| Syrdarja | asia | 1650.7 | 36 | (70.355, 40.435) → (60.900, 46.120) |
| Sungari | asia | 1372.7 | 1844 | (127.376, 42.567) → (132.518, 47.707) |
| Godavari | asia | 1329.4 | — | (73.652, 20.013) → (81.712, 16.312) |
| Nil | africa | 2738.2 | — | (32.490, 15.635) → (31.237, 30.124) |
| Kongo | africa | 3168.2 | 827 | (26.441, -8.272) → (13.184, -5.856) |
| Niger | africa | 3865.7 | 234 | (-10.732, 9.090) → (5.496, 5.142) |
| Zambezi | africa | 2687.9 | 136 | (24.266, -11.379) → (36.134, -18.808) |
| Oranžská řeka | africa | 1960.9 | 1066 | (29.058, -29.082) → (16.487, -28.573) |
| Senegal | africa | 946.9 | 1040 | (-10.851, 13.814) → (-16.542, 15.806) |
| Gambia | africa | 887.6 | 687 | (-12.315, 11.433) → (-15.300, 13.495) |
| Okavango | africa | 1459.8 | 353 | (23.272, -19.406) → (16.145, -12.654) |
| Bílý Nil | africa | 2673.5 | 122 | (31.768, -0.936) → (32.490, 15.635) |
| Modrý Nil | africa | 1570.5 | — | (32.489, 15.633) → (37.387, 11.634) |
| Kasai | africa | 1541.8 | 723 | (22.237, -11.249) → (16.200, -3.190) |
| Mississippi | northAmerica | 3314.6 | 1173 | (-95.180, 47.216) → (-89.414, 28.928) |
| Missouri | northAmerica | 3233.0 | 691 | (-90.133, 38.819) → (-111.516, 46.362) |
| Colorado | northAmerica | 1885.1 | 450 | (-105.846, 40.404) → (-115.035, 31.966) |
| Rio Grande | northAmerica | 2424.3 | 199 | (-107.427, 37.776) → (-97.139, 25.966) |
| Columbia | northAmerica | 1743.6 | 212 | (-123.180, 46.179) → (-115.865, 50.287) |
| Yukon | northAmerica | 2586.7 | 2113 | (-164.482, 62.745) → (-134.916, 61.568) |
| Mackenzie | northAmerica | 1810.0 | — | (-113.704, 61.246) → (-134.313, 69.154) |
| Ohio | northAmerica | 1490.1 | 9 | (-79.991, 40.448) → (-89.124, 36.980) |
| Snake | northAmerica | 1400.6 | 187 | (-110.631, 43.837) → (-119.030, 46.215) |
| Fraser | northAmerica | 1156.1 | — | (-118.319, 52.522) → (-123.041, 49.151) |
| Sacramento | northAmerica | 478.5 | 23 | (-122.425, 41.254) → (-121.689, 38.148) |
| San Joaquin | northAmerica | 403.0 | 23 | (-118.737, 37.096) → (-121.445, 38.004) |
| Nelson | northAmerica | 644.6 | 87 | (-92.882, 56.915) → (-97.914, 53.519) |
| Saskatchewan | northAmerica | 662.4 | 206 | (-97.914, 53.519) → (-105.065, 53.240) |
| Peace | northAmerica | 1409.6 | — | (-124.836, 56.757) → (-111.411, 59.005) |
| Platte | northAmerica | 445.5 | — | (-100.310, 41.006) → (-95.870, 41.050) |
| Paraná | southAmerica | 2566.7 | 57 | (-50.490, -19.020) → (-58.447, -34.007) |
| Orinoko | southAmerica | 1882.2 | — | (-63.436, 2.374) → (-62.326, 9.721) |
| São Francisco | southAmerica | 2172.7 | 128 | (-45.089, -19.051) → (-36.408, -10.496) |
| Paraguay | southAmerica | 2183.0 | — | (-55.075, -14.319) → (-58.605, -27.316) |
| Magdalena | southAmerica | 1367.3 | 754 | (-76.507, 1.943) → (-74.859, 11.132) |
| Rio Negro (Amazon) | southAmerica | 1760.2 | — | (-70.336, 2.058) → (-59.905, -3.127) |
| Tocantins | southAmerica | 2069.3 | 744 | (-49.670, -2.676) → (-49.179, -15.926) |
| Xingu | southAmerica | 1520.3 | — | (-53.444, -11.444) → (-52.256, -1.699) |
| Murray | oceania | 1485.1 | — | (148.005, -36.967) → (139.363, -35.377) |
| Waikato | oceania | 316.2 | 59 | (175.791, -38.956) → (174.833, -37.292) |
| Fly | oceania | 573.8 | 889 | (142.139, -8.227) → (141.755, -5.355) |
| Sepik | oceania | 874.1 | — | (144.297, -3.802) → (141.846, -5.206) |
| Fitzroy (Queensland) | oceania | 240.6 | — | (149.776, -23.622) → (150.821, -23.509) |

## Verification

- Independent catalog audit: all 241 IDs, geometry, finite coordinates, provenance, geodesic midpoint, length and all-region/all-filter pin collisions. Original Easy inventory is complete.
- All 87 portable Swift tests and 91 native iOS unit tests passed: question generation/All completion for every regional difficulty, all 241 pin hit targets at maximum zoom, XP/persistence and historical settings.
- All 7 Python tests passed: source fingerprint/ambiguity rejection, clipped/reversed path replay, approved join limits, and strict automatic stitching unchanged.
- Visual source/selection review: all 75 courses across six regional contact sheets; approximate joins distinguished from source paths.

- iPhone UI: all-region overview/zoom screenshots, difficulty selection/immediate feedback, and Amazonka pin submission passed. iPad UI: all-region landscape maps and Amazonka pin submission passed across focused runs. The cluster test waits for view replacement and uses predicate queries for long identifiers, avoiding XCTest's 128-character direct-query limit.
- The iOS Release build passed. Its bundled river files match the final repository files byte for byte; repeated source export is reproducible. Installed the same signed update on the paired iPad and paired iPhone, preserving their application identifier and data. The existing development profile expires 24 November 2026 at 18:50 CET.

Not checked: physical-device gameplay (the iPad was locked), surveyed headwaters/mouths, field/satellite verification of every source vertex, or filling the remaining Medium/Hard inventory. Source generalization and short approximate joins remain educational-map limitations.
