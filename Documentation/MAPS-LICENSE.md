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

The quiz includes 65 distinct seas. The Mediterranean, Red, Marmara and Alboran seas are available in two continent filters and appear once in worldwide play. The Amerika filter combines North and South America into 10 questions, including the Caribbean Sea once. Each question uses its target's North or South America map, with the Caribbean Sea shown on the North America map. The displayed outlines are generalized for the quiz.

Most sea polygons come from the public-domain [Natural Earth 1:50m physical vectors](https://www.naturalearthdata.com/downloads/50m-physical-vectors/) at the same pinned commit as the country layer. [Exact marine source file](https://raw.githubusercontent.com/nvkelso/natural-earth-vector/9380cca83db5f9aef52d5e762765100745f84b27/geojson/ne_50m_geography_marine_polys.geojson). Its SHA-256 is `6fe58083e0cc5c7fad9e396970e28a8580bbd8770cfa4d1d7b5a34423e912f97`.

The detailed outlines listed in `DETAILED_SEAS` in the preparation script come from the [1:10m marine GeoJSON at the same Natural Earth commit](https://raw.githubusercontent.com/nvkelso/natural-earth-vector/9380cca83db5f9aef52d5e762765100745f84b27/geojson/ne_10m_geography_marine_polys.geojson). Its SHA-256 is `53f865e8ffa966cdd402145c82c5cd14ee7ce974cd0eb9a3f59f03a4cfd2d66c`.

The Celtic Sea and Scotia Sea polygons are from the British Oceanographic Data Centre (2023), [Polygon dataset of the extent of water bodies from the SeaVoX Salt and Fresh Water Body Gazetteer v19](https://doi.org/10.14284/590), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The geometries are extracted as GeoJSON and given Czech quiz metadata. The app projects them and masks them against the land layer for display. [Celtic Sea feature request, MRGID 24208](https://geo.vliz.be/geoserver/MarineRegions/wfs?service=WFS&version=2.0.0&request=GetFeature&typeNames=MarineRegions%3Aseavox_v19&outputFormat=application%2Fjson&cql_filter=mrgid_sr%3D%2724208%27). [Scotia Sea feature request, MRGID 24034](https://geo.vliz.be/geoserver/MarineRegions/wfs?service=WFS&version=2.0.0&request=GetFeature&typeNames=MarineRegions%3Aseavox_v19&outputFormat=application%2Fjson&cql_filter=mrgid_sr%3D%2724034%27).

The Argentine Sea outline approximates the shallow Atlantic shelf from the Río de la Plata to Burdwood Bank. The preparation script subtracts the 200 m layer from the 0 m layer within that area and simplifies the result for quiz display. The Natural Earth bathymetry is public domain. [Argentina's geographic description](https://www.argentina.gob.ar/node/205344) · [Natural Earth bathymetry](https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-bathymetry/)

- 0 m layer SHA-256 `e5efd9f47d56791c949de6d099d6a9cdd4d1aeca98d5dd63947c0b44b9966008`. [Exact 0 m layer](https://raw.githubusercontent.com/nvkelso/natural-earth-vector/9380cca83db5f9aef52d5e762765100745f84b27/geojson/ne_10m_bathymetry_L_0.geojson)
- 200 m layer SHA-256 `5c6c182da8608153ea2dce22dfb32c987e5390e0bd4a122266143ba181a7b636`. [Exact 200 m layer](https://raw.githubusercontent.com/nvkelso/natural-earth-vector/9380cca83db5f9aef52d5e762765100745f84b27/geojson/ne_10m_bathymetry_K_200.geojson)

Rebuild the bundled resource from the downloaded GeoJSON files. The Argentine Sea preparation requires Shapely 2.2.0. The app uses the generated resource directly.

```sh
python3 Scripts/prepare_argentine_sea.py bathymetry-0.geojson bathymetry-200.geojson argentine.geojson
python3 Scripts/prepare_sea_maps.py marine.geojson scotia.json GeographyQuiz/Resources/sea-maps.geojson \
    --detailed-source marine-10m.geojson --celtic celtic.geojson --argentine argentine.geojson
```

Bundled SHA-256 is `51d3e84dd7a3af656ee41c7ae53413acd53db31317ce97b633e56e81ee668e05`.
