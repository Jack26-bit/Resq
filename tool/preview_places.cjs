const endpoint = 'https://overpass-api.de/api/interpreter';
const cache = new Map();
const cacheDuration = 5 * 60_000;
let pending = 0;

function category(tags) {
  if (['clothes', 'shoes', 'tailor', 'fashion_accessories'].includes(tags.shop)) return 'Clothing';
  if (['supermarket', 'convenience', 'greengrocer', 'bakery'].includes(tags.shop)) return 'Groceries';
  if (tags.amenity === 'pharmacy' || tags.shop === 'chemist') return 'Pharmacy';
  if (tags.amenity === 'clinic') return 'Services';
  if (tags.amenity) return 'Food';
  return 'Shops';
}

function json(response, code, data) {
  response.writeHead(code, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
  });
  response.end(JSON.stringify(data));
}

async function handleNearbyPlaces(request, response, url) {
  const host = request.headers.host ?? '';
  if (!/^(localhost|127\.0\.0\.1)(:\d+)?$/.test(host) ||
      (request.headers.origin && request.headers.origin !== `http://${host}`)) {
    return json(response, 403, { error: 'Nearby places are available on the local preview.' });
  }
  if (request.method !== 'GET') return json(response, 405, { error: 'Use GET.' });
  const lat = Number(url.searchParams.get('lat')?.trim() || NaN);
  const lon = Number(url.searchParams.get('lon')?.trim() || NaN);
  if (!Number.isFinite(lat) || !Number.isFinite(lon) || Math.abs(lat) > 85 || Math.abs(lon) > 180) {
    return json(response, 400, { error: 'Choose a valid location.' });
  }
  const latitude = lat.toFixed(3);
  const longitude = lon.toFixed(3);
  const key = `${latitude},${longitude}`;
  const cached = cache.get(key);
  if (cached && cached.expires > Date.now()) return json(response, 200, cached.data);
  if (pending >= 2) return json(response, 429, { error: 'Nearby search is busy. Try again shortly.' });
  pending++;
  try {
    const query = `[out:json][timeout:10][maxsize:4000000];(nwr(around:1500,${key})[shop][name];nwr(around:1500,${key})[amenity~"^(pharmacy|clinic|restaurant|cafe|fast_food)$"][name];);out center;`;
    const result = await fetch(endpoint, {
      method: 'POST',
      body: new URLSearchParams({ data: query }),
      headers: { 'User-Agent': 'ResQ neighborhood preview (https://github.com/Jack26-bit/Resq)' },
      signal: AbortSignal.timeout(13_000),
    });
    if (!result.ok) throw new Error('Place search failed');
    const { elements, remark } = await result.json();
    if (!Array.isArray(elements) || remark) throw new Error('Incomplete place search');
    const longScale = Math.cos(lat * Math.PI / 180);
    const distance = place => Math.hypot(place.lat - lat, (place.lon - lon) * longScale);
    const places = elements.flatMap(element => {
      const name = element.tags?.name?.trim();
      const coords = element.center ?? element;
      if (!name || !Number.isFinite(coords.lat) || !Number.isFinite(coords.lon)) return [];
      return [{ name: name.slice(0, 100), category: category(element.tags), lat: coords.lat, lon: coords.lon }];
    }).sort((a, b) => distance(a) - distance(b)).slice(0, 80);
    const data = { places };
    if (cache.size >= 24) cache.delete(cache.keys().next().value);
    cache.set(key, { data, expires: Date.now() + cacheDuration });
    return json(response, 200, data);
  } catch {
    return json(response, 503, { error: 'The place directory is unavailable. The map is still available. Try again shortly.' });
  } finally {
    pending--;
  }
}

module.exports = { handleNearbyPlaces };
