# Дайын бол · Daiyn Bol

Offline iPhone app that helps people in Almaty prepare for an earthquake and act
safely right after one, even when the internet is down.

Student Digital Public Good (DPG) project for the course *Ethical Digital Design*.
SDG 11.5 / 11.b, Sendai Framework.

> This is **not** an official app of the Emergency Department. In danger, call **112**.

## What's in the app

**Map** — works without internet
- All 384 official reception points of Almaty (schools, kindergartens, colleges and universities, sports venues) on a built-in scheme map, plus pharmacies.
- The nearest point to you by GPS, or to any spot you tap on the map: distance, walking time and a compass arrow.
- Search and a list of all points by district. Each point shows its address, source and how exact its location is.
- With internet, the same points can be shown on Apple Maps and opened as a walking route.

**Prepare**
- Emergency bag checklist based on the advice of the Kazakhstan Emergency Ministry and the Almaty Emergency Department, with official items marked.
- A separate "if this is about you" group (glasses, hearing aids, children, pets) that is not counted in the progress.
- Practice alarm: start it with a 10 s, 30 s or 1 min delay, then close the app or lock the phone. On iOS 26 and later it rings as a system alarm (AlarmKit), like the Clock app: it fills the lock screen and sounds even on silent mode, in Focus and with the app closed. "Open" starts the full alarm in the app (flashing screen, flashlight, vibration and siren, clearly marked as a drill); "Switch off" opens the map at the nearest point. On older iOS a notification with a siren is used instead. The siren is made by `tools/make_siren.py`.
- The app says plainly that real warnings come from the Emergency Department (sirens, SMS, radio, TV) and that it does not receive them.

**Help** — works without internet
- Step-by-step guides: "It is shaking now", "After the shaking", "If you are trapped".
- Emergency numbers 112, 101, 102, 103, 104, called with one tap.
- First aid: heavy bleeding, an unconscious person, fractures, crush injuries, burns.
- Myths and facts: doorways, the "triangle of life", lifts, rumours about the next tremor and more.
- Every screen names its sources.

**Settings**
- Kazakh, Russian and English.
- Text size, bold text, high contrast and black map icons for colour-blind users, all inside the app.
- A data map showing what is stored on the phone, and one button to delete it all.

**SOS**
- One button sends SOS in Morse code (· · · — — — · · ·) with the flashlight, a loud whistle-like tone (plays even on silent), the screen and vibration, until you stop it.
- Starts only when you press it. The screen stays on and shows a button to call 112.
- The screen flashes no more than twice a second, and each signal can be switched off.

**Icon**
- A seismogram line that turns into the Alatau mountains, in light, dark and tinted versions. Drawn by `tools/make_icon.swift`: run `swift tools/make_icon.swift DaiynBol/Assets.xcassets/AppIcon.appiconset` to rebuild it.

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
