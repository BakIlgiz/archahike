# 🏔️ ArchaHike

**A hiking app for Ala-Archa and the mountains of Kyrgyzstan.**  
Built for myself and my friends because I really love nature, mountains, and hiking.  
The goal: convenient navigation where there is no network, and sharing routes with each other.

![Flutter](https://img.shields.io/badge/Flutter-3.x-blue?logo=flutter)
![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS-green)
![Map](https://img.shields.io/badge/Map-MapLibre%20GL%20JS-orange)
![Status](https://img.shields.io/badge/Status-In%20progress-yellow)

---

## ✨ Why Flutter

I chose Flutter so I can write the app once and get **Android and iOS** right away.  
The map is rendered with `webview_flutter` + **MapLibre GL JS**.

---

## 🗺️ Current features

- 🏞️ Interactive map of Ala-Archa (MapLibre GL JS, OpenFreeMap Liberty)
- ⛰️ 3D terrain and hillshade using DEM tiles (Terrarium)
- 🗺️ Topographic map layer (ESRI World Topo Map)
- 📍 Points of interest: peaks, huts, camps, waterfalls, trails and areas (OSM data via `fetch_osm.py`)
- 🏷️ Peak labels, map rotation, reset north, zoom, quick jump to **Alpine Camp**
- 📡 GPS track recording: altitude, time, distance, accuracy filter
- 💾 Local hike storage (`hikes.json`) and saved hike history
- 🌐 RU / EN language toggle

---

## 🚧 Roadmap / ideas

- [ ] **Offline map** — cache tiles/style and work in the mountains without network
- [ ] **Accounts and cloud** — users publish completed routes to peaks
- [ ] **Hike records** — route description and photos of important places along the way
- [ ] **Rating** — likes and route ratings
- [ ] **Search** — by route name, peak, or hike record title
- [ ] **Online/offline sync** — prepare routes online at home, use them offline in the mountains
- [ ] **Map detail** — improve readability of trails, terrain, and labels for navigation

---

## 🚀 Run

```bash
flutter pub get
# optionally refresh OSM places:
python3 fetch_osm.py
flutter run