# Gulf of Venezuela: independently derived quiz outline

Neither pinned Natural Earth marine layer nor the SeaVoX v19 catalog contains a named Gulf of Venezuela polygon. This addition is therefore explicitly derived, not presented as an authoritative SeaVoX/IHO polygon.

Alicia Apitz de Parra's *Estado Zulia*, in *GeoVenezuela*, Fundación Empresas Polar, printed page 514 (PDF page 25), describes the northern gulf entrance as the line joining **Punta Espada and Punta Macolla**. This is the geographic convention used here, without drawing national maritime jurisdiction claims. [Original geographic reference](https://bibliofep.fundacionempresaspolar.org/media/1378337/gv_t7_c59_p490_631_zulia_lres_single_preview.pdf#page=25).

All coastline coordinates come exclusively from the **public-domain Natural Earth** 1:10m `Caribbean Sea` polygon, feature `ne_id=1159115379`, at Git commit `9380cca83db5f9aef52d5e762765100745f84b27`. The source file checksum is pinned in the manifest. The exterior-ring arc from indices **116 through 157 inclusive** follows the coast around the gulf and is closed once across the named entrance. No source holes intersect this extracted arc; island/land masking is retained at runtime. The outline has 42 coastal vertices plus the repeated closure position; it is valid and nonrectangular. No polygon, drawing or imagery from the geographic reference is copied or traced.

The entrance endpoints are existing generalized coastline vertices:

| Headland proxy | Longitude | Latitude |
|---|---:|---:|
| Punta Macolla | -70.202815 | 12.098383 |
| Punta Espada | -71.137332 | 12.046526 |

They are approximately 2.4 km and 3.8 km from nominal headland locations. This is a generalized educational outline, not a navigational boundary or a survey of those headlands. Its representative marine tap is **[-71.2, 11.5]**. The original, larger Caribbean Sea feature is unchanged; smaller-area tap and drawing priority makes the gulf reachable on the South America map.

The exact cached Natural Earth source is in `inputs/ne_10m_geography_marine_polys.geojson.gz`. `venezuela_polygons` in `Scripts/prepare_sea_maps.py` verifies the source shape type and entrance vertices; the preparation pipeline also verifies the complete upstream checksum before deriving it. Changed source vertices require review rather than silently moving the entrance. `Scripts/validate_sea_data.py` checks topology and marine containment; the Swift sea fixture tests exercise the actual land-masked `CountryMapRegion.hitID` at multiple zoom levels and screen sizes.
