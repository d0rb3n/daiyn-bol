# Дайын бол · Daiyn Bol

Offline iPhone app that helps people in Almaty prepare for an earthquake and act
safely right after one, even when the internet is down.

Student Digital Public Good (DPG) project for the course *Ethical Digital Design*.
SDG 11.5 / 11.b, Sendai Framework.

> This is **not** an official app of the Emergency Department. In danger, call **112**.

## Status

| Stage | What | State |
|---|---|---|
| 0 | Open data: 384 official reception points + OSM map layers | done |
| 1 | App shell: 3 languages, onboarding & consent, settings, delete-all-data, data sources | done |
| 2 | Offline scheme map with points | done |
| 3 | GPS, nearest point, compass, Apple Maps | done |
| 4 | "Shaking now / after shaking", myths & facts | done |
| 5 | Emergency bag checklist (family plan and "I'm safe" SMS postponed) | done |
| 6 | First aid, emergency numbers | done |
| — | In-app display settings: text size, bold text, high contrast, black map icons | done |
| 7 | SOS and accessibility drill | next |
| 8 | Polish, accessibility audit, docs | |

## Principles

- **No personal data leaves the phone.** No accounts, analytics, ads or servers.
- **Works offline.** Map, points and guides are bundled in the app.
- **Transparent data.** Every point shows its source and how its location was found.
- **Accessible.** Kazakh / Russian / English, VoiceOver, Dynamic Type, WCAG AA contrast.
- **No AI inside the app.** All advice is fixed text from official guidance.

## Data

| File | Content |
|---|---|
| `data/source/open-almaty-2024.tsv` | Official list of reception points (ДЧС г. Алматы, 23.01.2024; open-almaty.kz, 18.04.2024) |
| `data/points.geojson`, `data/points.csv` | The same list with coordinates and a `method` field: `osm` (exact OSM object), `address` (geocoded address), `street` (approximate), `none` |
| `data/points_report.md` | Coordinate quality report and points that need manual checking |
| `data/map_layers.json` | Simplified roads, rivers and pharmacies for the offline map |

Rebuild: `python3 tools/fetch_osm.py && python3 tools/build_points.py && python3 tools/build_map.py`

## Build

Open `DaiynBol.xcodeproj` in Xcode 26+, choose an iPhone, Run. Minimum iOS 17.

Kazakh strings are marked *needs review* in the String Catalog until checked by a native speaker.

## Licences

- Code: Apache-2.0
- Texts and guides: CC BY 4.0
- Data: ODbL 1.0 — map data and coordinates © OpenStreetMap contributors
