"""Скачивает места Ала-Арчи из OpenStreetMap и создаёт lib/places.dart."""
import heapq, json, math, subprocess

BOX = "(42.40,74.35,42.62,74.65)"
QUERY = f"""[out:json][timeout:90];(
node["natural"="peak"]{BOX};
nwr["tourism"~"alpine_hut|wilderness_hut|camp_site|chalet|hotel|hostel"]{BOX};
nwr["waterway"="waterfall"]{BOX};
nwr["name"~"[Аа]льплагер|[Рр]ацек|[Вв]одопад|Ratsek|Racek"]{BOX};
way["highway"~"path|footway|track|steps|service|unclassified"]{BOX};
);out body geom;"""

raw = subprocess.run(["curl", "-sf", "-A", "archahike-student-app",
    "--data-urlencode", "data=" + QUERY,
    "https://overpass-api.de/api/interpreter"],
    capture_output=True, check=True).stdout
elements = json.loads(raw)["elements"]

def dist(a, b):  # метры, точки как (lon, lat)
    x = math.radians(b[0] - a[0]) * math.cos(math.radians(a[1]))
    return 6371000 * math.hypot(x, math.radians(b[1] - a[1]))

features, graph, pos = [], {}, {}
hut = camp = None

def add(kind, geometry, label="", en=""):
    features.append({"type": "Feature", "geometry": geometry,
                     "properties": {"kind": kind, "label": label, "en": en or label}})

for e in elements:
    tags = e.get("tags", {})
    line = [(p["lon"], p["lat"]) for p in e.get("geometry", [])]
    if "highway" in tags:
        for node, point in zip(e["nodes"], line):
            pos[node] = point
        for a, b in zip(e["nodes"], e["nodes"][1:]):
            w = dist(pos[a], pos[b])
            graph.setdefault(a, []).append((b, w))
            graph.setdefault(b, []).append((a, w))
        continue
    if e["type"] == "node":
        center = (e["lon"], e["lat"])
    elif line:
        center = (sum(p[0] for p in line) / len(line),
                  sum(p[1] for p in line) / len(line))
    elif "bounds" in e:
        b = e["bounds"]
        center = ((b["minlon"] + b["maxlon"]) / 2, (b["minlat"] + b["maxlat"]) / 2)
    else:
        continue
    name = tags.get("name:ru") or tags.get("name") or ""
    low = " ".join(v for k, v in tags.items() if k.startswith("name")).lower()
    if tags.get("natural") == "peak":
        kind = "peak"
    elif tags.get("waterway") == "waterfall" or "водопад" in low:
        kind, name = "water", name or "Водопад"
    elif "рацек" in low or "ratsek" in low or "racek" in low:
        kind, hut = "hut", center
    elif "альплагер" in low:
        kind, camp = "camp", center
    elif "tourism" in tags:
        kind = "hut" if "hut" in tags["tourism"] else "camp"
    else:
        continue
    if kind == "camp" and not name:
        continue  # безымянные стоянки только засоряют карту
    en = tags.get("name:en") or tags.get("int_name") or name
    if name == "Водопад" and en == name:
        en = "Waterfall"
    if tags.get("ele"):
        en = f"{en}\n{tags['ele']} m".strip()
        name = f"{name}\n{tags['ele']} м".strip()
    if len(line) > 3 and line[0] == line[-1]:  # контур территории
        add("area", {"type": "Polygon", "coordinates": [line]})
        print("Есть контур:", name.replace("\n", " "))
    add(kind, {"type": "Point", "coordinates": center}, name, en)
    if kind != "peak":
        print(f"{kind}: {name!r}")

def route(start, goal):  # Дейкстра по тропам OSM
    if not graph:
        return None
    s = min(graph, key=lambda n: dist(pos[n], start))
    t = min(graph, key=lambda n: dist(pos[n], goal))
    if dist(pos[t], goal) > 300 or dist(pos[s], start) > 500:
        return None
    best, prev, queue = {s: 0}, {}, [(0, s)]
    while queue:
        d, u = heapq.heappop(queue)
        if u == t:
            path = [t]
            while path[-1] != s:
                path.append(prev[path[-1]])
            print(f"Тропа до хижины: {d / 1000:.1f} км")
            return [pos[n] for n in reversed(path)]
        if d > best[u]:
            continue
        for v, w in graph[u]:
            if d + w < best.get(v, math.inf):
                best[v], prev[v] = d + w, u
                heapq.heappush(queue, (d + w, v))

path = route(camp or (74.483, 42.565), hut) if hut else None
if path:
    add("route", {"type": "LineString", "coordinates": path})
else:
    print("Тропу построить не удалось (нет хижины или связной тропы в OSM)")
if not camp:
    print("Альплагерь по названию не найден")

data = json.dumps({"type": "FeatureCollection", "features": features},
                  ensure_ascii=False)
with open("lib/places.dart", "w", encoding="utf-8") as f:
    f.write(f"const placesJson = r'''{data}''';\n")
print("Готово, объектов:", len(features))
