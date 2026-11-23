# Natural Earth country boundaries

Source: [Natural Earth 1:50m Cultural Vectors](https://www.naturalearthdata.com/downloads/50m-cultural-vectors/), Admin 0 Countries.

[Terms of use](https://www.naturalearthdata.com/about/terms-of-use/): Natural Earth raster and vector map data are in the public domain. Attribution is provided voluntarily. Existing country metadata and flag licences remain separate and unchanged.

Upstream GeoJSON mirror: nvkelso/natural-earth-vector, pinned commit `9380cca83db5f9aef52d5e762765100745f84b27`.

[Exact source file](https://raw.githubusercontent.com/nvkelso/natural-earth-vector/9380cca83db5f9aef52d5e762765100745f84b27/geojson/ne_50m_admin_0_countries.geojson)

Source SHA-256: `3e458fc036ad0a66411f2c1e6cac49c5d7bfb81cb1123bc513b22511a2b7fdeb`.

Bundled SHA-256: `4d0bb62388527785abcb522daef316c8aa69bc763827d3da8c0402c8d5de5c1a`.

Prepared resource: `GeographyQuiz/Resources/country-maps.geojson`, 2,078,825 bytes, 242 features, 99,613 coordinate positions. Properties contain stable IDs, canonical region and playability only. Country names are supplied exclusively by the existing country database. All polygons and holes are retained; coordinate precision is rounded to five decimal places. No topology simplification or invented boundary shapes are used.

Reproduce from the project directory:

```sh
python3 Scripts/prepare_country_maps.py
# Or use an already downloaded pinned source (fully offline):
python3 Scripts/prepare_country_maps.py /path/to/ne_50m_admin_0_countries.geojson
```

The script verifies the source checksum and validates all 197 playable IDs against the separate reference inventory, then writes the resource and `Documentation/map-coverage-report.json`. Runtime use needs no downloads.

## Sea quiz geometry

The quiz includes 90 distinct marine areas (65 original seas plus 25 gulfs, bays and channels). The Mediterranean, Red, Marmara, Alboran, Aden and Suez areas are available in two continent filters and appear once in worldwide play. The Amerika filter combines North and South America into 18 unique questions, including the Caribbean Sea once. Each question uses its target's North or South America map, with the Caribbean Sea shown on the North America map. The displayed outlines are generalized for the quiz.

Most sea polygons come from the public-domain [Natural Earth 1:50m physical vectors](https://www.naturalearthdata.com/downloads/50m-physical-vectors/) at the same pinned commit as the country layer. [Exact marine source file](https://raw.githubusercontent.com/nvkelso/natural-earth-vector/9380cca83db5f9aef52d5e762765100745f84b27/geojson/ne_50m_geography_marine_polys.geojson). Its SHA-256 is `6fe58083e0cc5c7fad9e396970e28a8580bbd8770cfa4d1d7b5a34423e912f97`.

The detailed outlines listed in `DETAILED_SEAS` in the preparation script come from the [1:10m marine GeoJSON at the same Natural Earth commit](https://raw.githubusercontent.com/nvkelso/natural-earth-vector/9380cca83db5f9aef52d5e762765100745f84b27/geojson/ne_10m_geography_marine_polys.geojson). Its SHA-256 is `53f865e8ffa966cdd402145c82c5cd14ee7ce974cd0eb9a3f59f03a4cfd2d66c`.

The Celtic Sea and Scotia Sea polygons are from the British Oceanographic Data Centre (2023), [Polygon dataset of the extent of water bodies from the SeaVoX Salt and Fresh Water Body Gazetteer v19](https://doi.org/10.14284/590), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The geometries are extracted as GeoJSON and given Czech quiz metadata. The app projects them and masks them against the land layer for display. [Celtic Sea feature request, MRGID 24208](https://geo.vliz.be/geoserver/MarineRegions/wfs?service=WFS&version=2.0.0&request=GetFeature&typeNames=MarineRegions%3Aseavox_v19&outputFormat=application%2Fjson&cql_filter=mrgid_sr%3D%2724208%27). [Scotia Sea feature request, MRGID 24034](https://geo.vliz.be/geoserver/MarineRegions/wfs?service=WFS&version=2.0.0&request=GetFeature&typeNames=MarineRegions%3Aseavox_v19&outputFormat=application%2Fjson&cql_filter=mrgid_sr%3D%2724034%27).

The Argentine Sea outline approximates the shallow Atlantic shelf from the Río de la Plata to Burdwood Bank. The preparation script subtracts the 200 m layer from the 0 m layer within that area and simplifies the result for quiz display. The Natural Earth bathymetry is public domain. [Argentina's geographic description](https://www.argentina.gob.ar/node/205344) · [Natural Earth bathymetry](https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-bathymetry/)

- 0 m layer SHA-256 `e5efd9f47d56791c949de6d099d6a9cdd4d1aeca98d5dd63947c0b44b9966008`. [Exact 0 m layer](https://raw.githubusercontent.com/nvkelso/natural-earth-vector/9380cca83db5f9aef52d5e762765100745f84b27/geojson/ne_10m_bathymetry_L_0.geojson)
- 200 m layer SHA-256 `5c6c182da8608153ea2dce22dfb32c987e5390e0bd4a122266143ba181a7b636`. [Exact 200 m layer](https://raw.githubusercontent.com/nvkelso/natural-earth-vector/9380cca83db5f9aef52d5e762765100745f84b27/geojson/ne_10m_bathymetry_K_200.geojson)

## Sea expansion: sources and offline reproduction

All 25 additions use **Natural Earth public-domain geometry** at the same exact pinned commit above: 20 named 1:50m areas, four named 1:10m areas (Guayaquil, Sidra, Suez and Papua), and one independently derived 1:10m coastal outline for the Gulf of Venezuela. Source attributes `name`, `name_en` and `label` are reconciled to the canonical Czech names/IDs/regions in `SeaSources/additions.csv`. No IHO Sea Areas v3 geometry, noncommercial dataset or ODbL geometry has been added.

The named Gulf of Guinea and Great Australian Bight retain Natural Earth's area conventions, including the broad Bight limits. Venezuela follows the published Punta Espada–Punta Macolla entrance convention and uses only an extracted Natural Earth coastal arc; see [derivation and precision limits](SeaSources/VENEZUELA-DERIVATION.md). Its coastline headland proxies are generalized by approximately 2.4/3.8 km; it is not an authoritative navigational polygon.

[Per-addition source manifest](SeaSources/manifest.json) records all 25 canonical IDs and Czech names, regions, provider/dataset, exact Git version, upstream URL, source names and feature IDs, uncompressed source checksum, license and modifications. It also pins all legacy inputs and the generated catalog checksum. The original 65 features retain exactly the same geometry and metadata; their independent fingerprints are in `Tests/reference-seas.json`.

Compressed, exact developer-time input snapshots are committed under `Documentation/SeaSources/inputs/`. They are not app resources and require no runtime download. The SeaVoX snapshots contain only the two already-used Celtic/Scotia features, attributed to BODC (2023), SeaVoX v19, DOI [10.14284/590](https://doi.org/10.14284/590), CC BY 4.0. They match the existing geometry exactly. SeaVoX metadata/license and the download page were rechecked on 23 November 2026: [dataset record](https://marineinfo.org/imis?dasid=8194&module=dataset), [license page](https://www.marineregions.org/download_file.php?name=SeaVoX_sea_areas_polygons_v19.zip). Attribution and license links remain in the app's existing menu credits.

The cached Argentine geometry is an unchanged extracted snapshot of the existing derived outline, whose original public-domain bathymetric sources and method are documented above. Re-deriving that old shelf with `prepare_argentine_sea.py` requires its original bathymetry inputs and Shapely; adopting a different result requires review rather than silently changing the original area. The sea generator itself uses only the Python standard library and accepts plain or gzipped inputs, verifying their uncompressed checksums first.

Run fully offline from the repository root:

```sh
python3 Scripts/prepare_sea_maps.py \
  Documentation/SeaSources/inputs/ne_50m_geography_marine_polys.geojson.gz \
  Documentation/SeaSources/inputs/scotia.json.gz \
  GeographyQuiz/Resources/sea-maps.geojson \
  --detailed-source Documentation/SeaSources/inputs/ne_10m_geography_marine_polys.geojson.gz \
  --celtic Documentation/SeaSources/inputs/celtic.json.gz \
  --argentine Documentation/SeaSources/inputs/argentine.geojson.gz
python3 -m unittest discover -s Scripts -p test_sea_preparation.py
# Topology validation reuses the existing Shapely pin from Natural Wonders tooling:
python3 -m venv /tmp/sea-gis
/tmp/sea-gis/bin/pip install -r Scripts/requirements-natural-wonders.txt
/tmp/sea-gis/bin/python Scripts/validate_sea_data.py
```

The original positional CLI is preserved; `--additions` and `--manifest` optionally override the canonical CSV and provenance-output paths. Rebuild is deterministic and fails before overwriting the resource if an input fingerprint changes or a requested named area is absent. Rings and holes are retained, with no simplification or repair of the originals.

Bundled SHA-256: `82988cab4663667a04689c3d585508b849eea0a0b01bb1e2b9c6d22c53c99eca`.

[Implementation and validation report](SEAS-EXPANSION.md) · [Independent data audit](SeaSources/validation.json).
