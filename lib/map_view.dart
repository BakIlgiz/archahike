const mapHtml = r'''
<!DOCTYPE html>
<html><head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<link href="https://unpkg.com/maplibre-gl@4.7.1/dist/maplibre-gl.css" rel="stylesheet">
<script src="https://unpkg.com/maplibre-gl@4.7.1/dist/maplibre-gl.js"></script>
<style>html,body,#map{margin:0;height:100%}</style>
</head><body><div id="map"></div><script>
const map = new maplibregl.Map({
  container: 'map',
  style: 'https://tiles.openfreemap.org/styles/liberty',
  center: [74.483, 42.565],
  zoom: 12,
  maxPitch: 60,
  antialias: false,
  maxTileCacheSize: 80,
  refreshExpiredTiles: false,
  cancelPendingTileRequestsWhileZooming: true
});

const line = c => ({
  type: 'Feature',
  geometry: { type: 'LineString', coordinates: c }
});
const point = c => ({
  type: 'Feature',
  geometry: { type: 'Point', coordinates: c }
});
const empty = { type: 'FeatureCollection', features: [] };

let baseVisibility = {};
let baseCaptured = false;

function captureBase() {
  if (baseCaptured) return;
  map.getStyle().layers.forEach(l => {
    if (l.id !== 'background') {
      baseVisibility[l.id] = (l.layout && l.layout.visibility) || 'visible';
    }
  });
  baseCaptured = true;
}

function setBaseVisible(vis) {
  if (!baseCaptured) captureBase();
  Object.keys(baseVisibility).forEach(id => {
    if (map.getLayer(id)) {
      map.setLayoutProperty(id, 'visibility', vis ? baseVisibility[id] : 'none');
    }
  });
}

map.on('load', () => {
  captureBase();

  const dem = {
    type: 'raster-dem',
    encoding: 'terrarium',
    tileSize: 256,
    maxzoom: 14,
    tiles: [
      'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png'
    ]
  };
  map.addSource('dem', dem);
  map.addSource('shade', dem);

  map.addLayer({
    id: 'shade',
    type: 'hillshade',
    source: 'shade',
    layout: { visibility: 'none' },
    paint: {
      'hillshade-exaggeration': 0.35,
      'hillshade-shadow-color': '#263238',
      'hillshade-highlight-color': '#d7ccc8',
      'hillshade-accent-color': '#455a64',
      'hillshade-illumination-direction': 315,
      'hillshade-illumination-anchor': 'map'
    }
  });

  map.addSource('topo', {
    type: 'raster',
    tileSize: 256,
    maxzoom: 16,
    tiles: [
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Topo_Map/MapServer/tile/{z}/{y}/{x}'
    ],
    attribution:
      'Tiles © Esri — Esri, DeLorme, NAVTEQ, TomTom, Intermap, iPC, USGS, FAO, NPS, NRCAN, GeoBase, Kadaster NL, Ordnance Survey, Esri Japan, METI, Esri China (Hong Kong), and the GIS User Community'
  });

  map.addLayer({
    id: 'topo',
    type: 'raster',
    source: 'topo',
    paint: { 'raster-fade-duration': 0 }
  });

  map.addSource('track', { type: 'geojson', data: empty });
  map.addSource('me', { type: 'geojson', data: empty });

  map.addLayer({
    id: 'track-casing',
    type: 'line',
    source: 'track',
    layout: { 'line-cap': 'round', 'line-join': 'round' },
    paint: { 'line-color': '#ffffff', 'line-width': 9, 'line-opacity': 0.9 }
  });

  map.addLayer({
    id: 'track',
    type: 'line',
    source: 'track',
    layout: { 'line-cap': 'round', 'line-join': 'round' },
    paint: { 'line-color': '#FF6B2C', 'line-width': 5 }
  });

  map.addLayer({
    id: 'me',
    type: 'circle',
    source: 'me',
    paint: {
      'circle-radius': 8,
      'circle-color': '#1E88E5',
      'circle-stroke-width': 3,
      'circle-stroke-color': '#ffffff'
    }
  });

  Ready.postMessage('ok');
});

function set3d(on) {
  map.setTerrain(on ? { source: 'dem', exaggeration: 1.1 } : null);
  map.easeTo({ pitch: on ? 52 : 0, duration: 600 });
}

function setPlaces(data) {
  map.addSource('places', { type: 'geojson', data });

  const is = k => ['==', ['get', 'kind'], k];
  const color = ['match', ['get', 'kind'],
    'peak', '#4E342E',
    'hut', '#C62828',
    'water', '#0277BD',
    '#2E7D32'
  ];

  [
    {
      id: 'area',
      type: 'fill',
      filter: is('area'),
      paint: { 'fill-color': '#2E7D32', 'fill-opacity': 0.25 }
    },
    {
      id: 'route',
      type: 'line',
      filter: is('route'),
      layout: { 'line-cap': 'round', 'line-join': 'round' },
      paint: {
        'line-color': '#1B5E20',
        'line-width': 3.5,
        'line-dasharray': [2, 1]
      }
    },
    {
      id: 'spot',
      type: 'circle',
      filter: ['==', ['geometry-type'], 'Point'],
      paint: {
        'circle-radius': 5,
        'circle-color': color,
        'circle-stroke-color': '#ffffff',
        'circle-stroke-width': 2
      }
    },
    {
      id: 'spotname',
      type: 'symbol',
      filter: ['==', ['geometry-type'], 'Point'],
      layout: {
        'text-field': ['get', 'label'],
        'text-font': ['Noto Sans Regular'],
        'text-size': ['interpolate', ['linear'], ['zoom'], 10, 11, 13, 13, 15, 15],
        'text-anchor': 'bottom',
        'text-offset': [0, -0.7],
        'text-max-width': 7,
        'text-optional': true
      },
      paint: {
        'text-color': color,
        'text-halo-color': '#ffffff',
        'text-halo-width': 2.5,
        'text-halo-blur': 0.5
      }
    }
  ].forEach(l => map.addLayer({ ...l, source: 'places' }, 'track-casing'));
}

function rotate(d) {
  map.easeTo({ bearing: map.getBearing() + d });
}

function setTopo(on) {
  if (map.getLayer('topo')) {
    map.setLayoutProperty('topo', 'visibility', on ? 'visible' : 'none');
  }
  if (map.getLayer('shade')) {
    map.setLayoutProperty('shade', 'visibility', on ? 'none' : 'visible');
  }
  setBaseVisible(!on);
}

function setLang(en) {
  if (!map.getLayer('spotname')) return;
  if (en) {
    map.setLayoutProperty('spotname', 'text-field', [
      'case',
      ['!=', ['coalesce', ['get', 'en'], ''], ''],
      ['get', 'en'],
      ['get', 'label']
    ]);
  } else {
    map.setLayoutProperty('spotname', 'text-field', ['get', 'label']);
  }
}

function goAlpineCamp() {
  map.flyTo({
    center: [74.4824, 42.5625],
    zoom: 15.5,
    pitch: map.getPitch(),
    bearing: map.getBearing()
  });
}

function showTrack(c, follow) {
  map.getSource('track').setData(c.length > 1 ? line(c) : empty);
  map.getSource('me').setData(
    follow && c.length ? point(c[c.length - 1]) : empty
  );
  if (!c.length) return;
  if (follow) {
    map.easeTo({ center: c[c.length - 1] });
    return;
  }
  const b = c.reduce(
    (b, p) => b.extend(p),
    new maplibregl.LngLatBounds(c[0], c[0])
  );
  map.fitBounds(b, {
    padding: { top: 100, bottom: 240, left: 60, right: 60 },
    maxZoom: 15
  });
}
</script></body></html>
''';
