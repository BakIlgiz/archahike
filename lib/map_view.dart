const mapHtml = r'''
<!DOCTYPE html>
<html><head>
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
<link href="https://unpkg.com/maplibre-gl@4.7.1/dist/maplibre-gl.css" rel="stylesheet">
<script src="https://unpkg.com/maplibre-gl@4.7.1/dist/maplibre-gl.js"></script>
<style>html,body,#map{margin:0;height:100%}</style>
</head><body><div id="map"></div><script>
const map = new maplibregl.Map({
  container: 'map', style: 'https://tiles.openfreemap.org/styles/liberty',
  center: [74.483, 42.565], zoom: 12, maxPitch: 75
});
const line = c => ({type:'Feature', geometry:{type:'LineString', coordinates:c}});
const point = c => ({type:'Feature', geometry:{type:'Point', coordinates:c}});
const empty = {type:'FeatureCollection', features:[]};

map.on('load', () => {
  const dem = {type:'raster-dem', encoding:'terrarium', tileSize:256, maxzoom:14,
    tiles:['https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png']};
  map.addSource('dem', dem);
  map.addSource('shade', dem);
  map.addLayer({id:'shade', type:'hillshade', source:'shade',
    paint:{'hillshade-exaggeration':0.3}});
  map.addSource('topo', {type:'raster', tileSize:256, maxzoom:17,
    tiles:['https://a.tile.opentopomap.org/{z}/{x}/{y}.png'],
    attribution:'© OpenTopoMap (CC-BY-SA), © OpenStreetMap'});
  map.addSource('track', {type:'geojson', data:empty});
  map.addSource('me', {type:'geojson', data:empty});
  map.addLayer({id:'track', type:'line', source:'track',
    paint:{'line-color':'#FF6B2C', 'line-width':5}});
  map.addLayer({id:'me', type:'circle', source:'me', paint:{'circle-radius':8,
    'circle-color':'#1E88E5', 'circle-stroke-width':3, 'circle-stroke-color':'#fff'}});
  map.addLayer({id:'topo', type:'raster', source:'topo',
    layout:{visibility:'none'}}, 'track');
  Ready.postMessage('ok');
});

function set3d(on) {
  map.setTerrain(on ? {source:'dem', exaggeration:1.3} : null);
  map.easeTo({pitch: on ? 65 : 0});
}
function setPlaces(data) {
  map.addSource('places', {type:'geojson', data});
  const is = k => ['==', ['get','kind'], k];
  const color = ['match', ['get','kind'], 'peak', '#5D4037', 'hut', '#C62828',
    'water', '#0277BD', '#2E7D32'];
  [{id:'area', type:'fill', filter:is('area'),
      paint:{'fill-color':'#2E7D32', 'fill-opacity':0.25}},
   {id:'route', type:'line', filter:is('route'),
      paint:{'line-color':'#2E7D32', 'line-width':3, 'line-dasharray':[2,1]}},
   {id:'spot', type:'circle', filter:['==', ['geometry-type'], 'Point'],
      paint:{'circle-radius':4, 'circle-color':color,
        'circle-stroke-color':'#fff', 'circle-stroke-width':1.5}},
   {id:'spotname', type:'symbol', filter:['==', ['geometry-type'], 'Point'],
      layout:{'text-field':['get','label'], 'text-font':['Noto Sans Regular'],
        'text-size':12, 'text-anchor':'bottom', 'text-offset':[0,-0.6]},
      paint:{'text-color':color, 'text-halo-color':'#fff', 'text-halo-width':1.5}}
  ].forEach(l => map.addLayer({...l, source:'places'}, 'track'));
}
function rotate(d) { map.easeTo({bearing: map.getBearing() + d}); }
function setTopo(on) {
  map.setLayoutProperty('topo', 'visibility', on ? 'visible' : 'none');
}
function setLang(en) {
  map.setLayoutProperty('spotname', 'text-field', ['get', en ? 'en' : 'label']);
}
function goAlaArcha() { map.flyTo({center:[74.50, 42.52], zoom:12}); }
function showTrack(c, follow) {
  map.getSource('track').setData(c.length > 1 ? line(c) : empty);
  map.getSource('me').setData(follow && c.length ? point(c[c.length-1]) : empty);
  if (!c.length) return;
  if (follow) { map.easeTo({center: c[c.length-1]}); return; }
  const b = c.reduce((b, p) => b.extend(p), new maplibregl.LngLatBounds(c[0], c[0]));
  map.fitBounds(b, {padding: {top:100, bottom:240, left:60, right:60}, maxZoom: 15});
}
</script></body></html>
''';
