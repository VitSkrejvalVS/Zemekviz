# Major rivers: original source geometry audit

**Implementation update:** All 75 candidates below are now playable, bringing the catalog to 241 rivers and completing all 105 Easy-tier candidates. The table and findings retain the original pre-implementation audit; they no longer describe missing gameplay content. Explicit selections and resolved identity/interior-join issues are documented in [Easy-tier implementation](RIVERS-EASY-IMPLEMENTATION.md).

## Original source-audit snapshot

Checked all **75 then-excluded Easy-tier candidates** against the four pinned Natural Earth archives on 22 November 2026. Amazonka is now included and is covered separately in the data policy. This original report checked source availability; the later implementation explicitly admits all 75.

Connected components below join source reach endpoints within 1 m, as the importer does. Lengths sum raw reaches within each component; overlaps/branches can inflate totals. A component is not necessarily an unbranched mainstem or a complete source-to-mouth river. Endpoint gaps are measured distances, not approved straight-line connectors. Different Wikidata IDs are reported separately and need geographic identity review.

## Findings needing editorial attention

- **Nile:** three source reaches already join into about 2,739 km of continuous named course; a separate approximately 20 km reach causes rejection. Check the short reach as a parallel/duplicate channel, similarly to Amazonka.
- **Xingu:** an approximately 1,520 km continuous path plus an isolated sub-kilometer reach. Another strong candidate for explicit main-channel selection.
- **Danube:** two reaches join into about 2,155 km; the approximately 416 km upper course stops about 825 m away. Main-channel geometry exists; the short gap needs reviewed reconciliation.
- **Lena:** approximately 1,962 km and 1,995 km reaches end about 468 m apart. Main-channel geometry exists on both sides of the gap.
- **Vistula:** main and upper reaches have an approximately 13 m endpoint mismatch. This is a small topology gap, not an absent main channel.
- **Yangtze:** most of the named mapped course is present; joins near 675 m and 948 m apart and a short isolated reach require explicit selection/reconciliation. Its mapped upper/lower extent still needs review.
- **Mississippi, Colorado, Paraná, Murray, Fraser:** multiple same-name identities are matched; these are identity-selection problems as well as any topology problems. Fraser has an approximately 1,156 km continuous path under Q269710. Murray has a connected base-source course under Q183078; the other identity is a different short river.
- **Congo and Yenisei:** source reaches exist but larger gaps remain (roughly 765 km and 205 km between component endpoints, respectively). Do not treat these like a short endpoint repair.
- **Pearl River and Paraguay:** the current exact-name/alias matcher finds no identity. This does not establish that Natural Earth lacks geometry; inspect source names/identities before seeking new geometry.

## Complete Easy-tier audit

| Candidate | Identity | Endpoint-connected component lengths (km) | Nearest gap from largest component (m) |
|---|---|---|---:|
| Danube | Q1653 | 2155, 416 | 825.4 |
| Rhine | Q584 | 1031, 62 | 521.5 |
| Volga | Q626 | 2390, 470, 280, 180, 109, 54 | 72.8 |
| Dnieper | Q40855 | 1114, 355, 283, 99, 40 | 451.2 |
| Don | Q1229 | 1284, 336 | 752.5 |
| Elbe | Q1644 | 466, 434, 92, 23 | 475.0 |
| Oder | Q552 | 744, 96 | 44657.3 |
| Vistula | Q548 | 916, 35 | 13.3 |
| Loire | Q1469 | 483, 333 | 8.0 |
| Rhône | Q602 | 529, 154, 46 | 26.7 |
| Tagus | Q14294 | 352, 272, 135 | 158.3 |
| Douro | Q14299 | 630, 97 | 1028.3 |
| Ural | Q80240 | 1397, 350 | 151.9 |
| Tisza | Q134350 | 466, 289, 125 | 553.6 |
| Yangtze | Q5413 | 1356, 776, 334, 3 | 675.4 |
| Yellow River | Q7355 | 4067, 583, 91, 27 | 623.9 |
| Mekong | Q41179 | 2601, 619, 542, 236, 233 | 528.5 |
| Ganges | Q5089 | 2179, 402, 363, 246, 159, 149, 139 | 45605.0 |
| Brahmaputra | Q45403 | 1515, 136 | 26706.3 |
| Indus | Q7348 | 1631, 1022, 51, 44, 28, 16, 12, 5 | 10.5 |
| Tigris | Q35591 | 1270, 311 | 988.4 |
| Euphrates | Q34589 | 1212, 658, 396, 225 | 130.2 |
| Ob | Q973 | 3331, 66 | 18478.2 |
| Irtysh | Q128102 | 2054, 1029, 532 | 409.3 |
| Yenisei | Q78707 | 2205, 544 | 205132.2 |
| Lena | Q46841 | 1995, 1962 | 467.5 |
| Amur | Q6862 | 2346, 263 | 8.1 |
| Pearl River | No current name match | — | — |
| Irrawaddy | Q26076 | 1472, 271, 210, 187, 107, 93 | 23408.7 |
| Chao Phraya | Q118850 | 316, 252 | 36498.5 |
| Jordan | Q40059 | 290, 11 | 83.6 |
| Amu Darya | Q8493 | 1411, 147 | 102477.0 |
| Syr Darya | Q483159 | 1591, 59 | 35.7 |
| Songhua | Q210326 | 880, 330, 221, 204 | 325.5 |
| Godavari | Q191314 | 1329, 80 | 71364.3 |
| Nile | Q3392 | 2738, 20 | 331124.1 |
| Congo | Q3503 | 1870, 387 | 765234.4 |
| Niger | Q3542 | 1396, 1298, 931, 422, 164, 163, 138, 54, 45, 10 | 233.0 |
| Zambezi | Q43106 | 1601, 581, 505, 56, 16 | 31.2 |
| Orange | Q181475 | 1637, 323 | 1065.4 |
| Senegal | Q3569 | 570, 375 | 1039.1 |
| Gambia | Q160819 | 527, 360 | 686.1 |
| Okavango | Q188773 | 1392, 337, 130, 68 | 352.3 |
| White Nile | Q4814791 | 1968, 672, 33 | 36.3 |
| Blue Nile | Q882739 | 1571, 126 | 38574.7 |
| Kasai | Q186541 | 1440, 101 | 722.7 |
| Mississippi | Q1497 | 2238, 991, 84, 23, 15 | 70.0 |
| Mississippi | Q1503538 | 166 | — |
| Missouri | Q5419 | 1277, 464, 338, 260, 243, 183, 153, 145, 131, 37 | 691.0 |
| Colorado River | Q1265 | 174, 155, 37, 33, 4 | 229286.8 |
| Colorado River | Q270627 | 793, 556, 274, 257, 245, 130, 115, 105, 46, 26 | 642.6 |
| Colorado River | Q847785 | 702, 509, 123, 72, 39 | 2.7 |
| Rio Grande | Q160636 | 838, 680, 360, 272, 177, 65, 33 | 6.9 |
| Columbia | Q2251 | 563, 288, 279, 183, 168, 126, 115 | 107.0 |
| Yukon | Q104437 | 1110, 727, 451, 296, 188 | 320.5 |
| Mackenzie | Q3411 | 1810, 86, 84, 84, 83, 74, 69, 63, 58, 58, 56, 46, 43, 42, 42, 39, 37, 35, 35, 34, 33, 31, 31, 30, 29, 29, 29, 27, 25, 21, 20, 20, 16, 16, 15, 13, 13, 13, 9, 9 | 19711.5 |
| Ohio | Q4915 | 832, 658 | 8.5 |
| Snake | Q272074 | 972, 208, 130, 60, 30, 20 | 142.7 |
| Snake | Q7547066 | 275 | — |
| Fraser | Q22507743 | 114 | — |
| Fraser | Q269710 | 1156 | — |
| Sacramento | Q335575 | 320, 85, 74 | 13.6 |
| San Joaquin | Q751347 | 204, 133, 54, 11 | 6.5 |
| Nelson | Q3292 | 282, 212, 151 | 25.0 |
| Saskatchewan | Q3047 | 195, 110, 108, 105, 98, 41, 5 | 7.3 |
| Peace | Q2220 | 1410 | — |
| Peace | Q3373802 | 118 | — |
| Platte | Q655754 | 445 | — |
| Platte | Q750839 | 160 | — |
| Paraná | Q127892 | 809, 641, 225, 4 | 1441.5 |
| Paraná | Q21847787 | 2183, 991, 175 | 206.1 |
| Orinoco | Q131792 | 1882, 76, 69, 58 | 65282.6 |
| São Francisco | Q142148 | 2058, 115 | 127.2 |
| Paraguay | No current name match | — | — |
| Magdalena | Q191829 | 911, 455 | 753.3 |
| Rio Negro (Amazon) | Q118771 | 1760, 876, 300 | 275650.0 |
| Rio Negro (Amazon) | Q817337 | 564 | — |
| Rio Negro (Amazon) | Q859548 | 632 | — |
| Tocantins | Q156054 | 984, 715, 345 | 743.0 |
| Xingu | Q49544 | 1520, 1 | 241648.9 |
| Murray | Q1225655 | 97 | — |
| Murray | Q183078 | 1485 | — |
| Waikato | Q1048219 | 276, 40 | 58.8 |
| Fly | Q739751 | 279, 242, 51 | 744.7 |
| Sepik | Q848308 | 874, 37 | 17175.0 |
| Fitzroy River (Queensland) | Q1421409 | 241 | — |
| Fitzroy River (Queensland) | Q1421418 | 526 | — |

Exact per-identity feature IDs and lengths: [audit JSON](RiverSources/major-river-audit.json). Archive URLs, versions and hashes: [source manifest](RiverSources/manifest.json).

Not checked: medium/hard excluded candidates, alternate source-name searches for unmatched candidates, satellite/field confirmation, and full hydrological mainstem continuity. The later implementation uses explicit per-river source paths and joins, rather than enabling rivers based only on component length.
