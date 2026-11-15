# Country inventory and quiz policy

Reviewed 8 November 2026. The playable world comprises 197 records: 193 UN members, two UN observer states, plus Kosovo and Taiwan. The later requirement to include Australia and Oceania supersedes the original five-continent restriction. All 197 records are playable offline.

## Classification

Use UN M49 continental regions, with North America combining Northern America, Central America and the Caribbean. South America includes Guyana and Suriname. Oceania includes Australia, New Zealand, Melanesia, Micronesia and Polynesia, restricted to sovereign UN member states. The Cook Islands, Niue and dependent territories are outside this specified inventory. Antarctica has no sovereign-country records.

Each record has exactly one primary continent. Russia is Europe; Turkey, Kazakhstan, Georgia, Azerbaijan, Armenia and Cyprus are Asia; Egypt is Africa. These are quiz classifications, not statements on national identity. Kosovo is Europe and Taiwan is Asia. The two-letter identifiers are ISO 3166-1 alpha-2 except XK, an explicitly user-assigned code for Kosovo. VA represents the Holy See observer through Vatican City.

| Region | Countries |
|---|---:|
| Europe | 45 |
| Asia | 49 |
| Africa | 54 |
| North America | 23 |
| South America | 12 |
| Australia and Oceania | 14 |
| Combined | 197 |

The inventory in `Tests/reference-inventory.json` is independently enumerated, rather than extracted from the production database or imported API. `Scripts/validate_data.py` compares exact sets per continent, duplicate IDs, capital fields and PNG files and creates both coverage reports. Swift tests independently compare the bundled dataset to that inventory. Coverage validation establishes completeness relative to this defined policy; it is not a claim that every geopolitical designation has universal agreement.

## Capital policy

The primary capital is the sole displayed correct answer. Alternatives represent other accepted capital roles or administrative seats, not additional buttons. Generation excludes any distractor whose accepted capitals overlap the target's accepted capitals, ignoring case and diacritics. Special notes appear after answering in capital mode. Flags mode never displays the country name in the question or flag accessibility label.

| Country | Primary quiz answer | Other roles / explanation |
|---|---|---|
| South Africa | Pretoria | Administrative; Cape Town legislative, Bloemfontein traditional judicial capital |
| Bolivia | Sucre | Constitutional; La Paz is the seat of government |
| Netherlands | Amsterdam | Constitutional; government in The Hague |
| Eswatini | Mbabane | Administrative; Lobamba royal and legislative |
| Sri Lanka | Šrí Džajavardanapura Kotte | Official capital, parliament; Colombo retains institutions |
| Benin | Porto Novo | Official capital; government in Cotonou |
| Palestine | Východní Jeruzalém | Claimed capital; Ramallah administrative seat; international status disputed |
| Israel | Jeruzalém | Declared capital; international status disputed; overlaps Palestine, so the two are excluded from one another's distractor pools |
| Nauru | Yaren | No official capital; Yaren is the district containing government offices, used as the explicit quiz convention |
| Malaysia | Kuala Lumpur | Putrajaya federal administrative centre |
| Côte d'Ivoire | Yamoussoukro | Abidjan retains many institutions |
| Switzerland | Bern | Federal city; de facto capital |
| Tanzania | Dodoma | Dar es Salaam retains some institutions |
| Montenegro | Podgorica | Cetinje is the old royal capital |
| Yemen | Saná | Constitutional; internationally recognised government uses Aden |
| Indonesia | Jakarta | Capital transfer to Nusantara is in progress; Jakarta retained in this snapshot pending completed legal transfer |
| Equatorial Guinea | Ciudad de la Paz | New capital under decree 1/2026 of 2 January 2026; replaces Malabo |

Czech names are stored locally, with manually curated Czech capital exonyms. Names with no standard Czech exonym retain local spelling. No live API is used during play.

## Source trail

- [UN member states](https://www.un.org/en/about-us/member-states) and [UN observer states](https://research.un.org/en/unmembers/observers): sovereign baseline.
- [UN M49](https://unstats.un.org/unsd/methodology/m49/): geographical classification and code conventions.
- [ISO country codes](https://www.iso.org/iso-3166-country-codes.html): identifier convention.
- [mledoze/countries](https://github.com/mledoze/countries): initial country names and structured country metadata, cross-checked against the separate inventory; not treated as authority for special capitals. ODbL attribution and licence in THIRD-PARTY.md.
- [PCGN toponymic factfiles](https://www.gov.uk/government/publications/toponymic-factfiles.): supplementary national capital and naming reference.
- [African Union on Eswatini capital roles](https://au.int/en/cities/lobambaroyal-and-legislative-mbabane-administrative): Mbabane and Lobamba.
- [Porto-Novo municipality](https://porto-novo.mairie.bj/decouverte): Benin capital.
- [South African government](https://www.gov.za/about-sa/south-africa-glance): three capital roles.
- [Sri Lankan Ministry of Foreign Affairs](https://d1t3s6gdbxjnjw.cloudfront.net/en/national-profile-and-geography): official capital.
- [UNCTAD Nauru profile](https://dgff2021.unctad.org/wp-content/uploads/pdf/Dgff2021_Cp_520.pdf): no official capital; Yaren convention.
- [Indonesian National Police, September 2025](https://inp.polri.go.id/artikel/jakarta-remains-indonesias-capital-governor-pramono-clarifies-amid-ikn-shift) and [Cabinet Secretariat, January 2026](https://setkab.go.id/en/govt-to-fast-track-new-capital-development-minister-says/): Jakarta/Nusantara transition.
- [Equatorial Guinea government decree 1/2026](https://www.guineaecuatorialpress.com/index.php/noticias/decreto_ley_por_el_que_se_declara_la_ciudad_de_la_paz_djibloho_capital_de_la_republica_de_guinea_ecuatorial): Ciudad de la Paz.
- [hampusborgos/country-flags](https://github.com/hampusborgos/country-flags): original SVG national flags, rasterized at 1200 pixels wide with original aspect ratios; upstream public-domain statement preserved in FLAGS-LICENSE.md.

## Flag convention for Afghanistan

The bundled AF image is the black-red-green republic tricolour still used by some diplomatic missions, rather than the white Shahada flag of the de facto Taliban authorities. This deliberate educational convention is recorded in the country note. See the [Afghan Embassy flag description](https://www.afghanembassy.ca/about-afghanistan/afghanistan-flag.html). Syria uses the current green-white-black flag with three red stars.

## Finite-session constraint

Twenty distinct countries cannot be selected from South America's 12 or Oceania's 14. The menu disables 20 for these regions, explains the limit and switches an existing 20 selection to 10 on region change. Ten and unlimited work for every region. Twenty works for every other region and the combined pool. The engine rejects an oversized finite configuration as well; it never silently repeats or invents countries.
