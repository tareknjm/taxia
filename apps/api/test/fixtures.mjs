// Jeux de données construits par l'API elle-même (aucune écriture directe en base).
import { uid } from './http.mjs';

const ok = (r) => {
  if (r.status >= 300) throw new Error(`${r.status} ${JSON.stringify(r.body)}`);
  return r.body;
};

/** Ligne fictive plein sud, longitude constante : environ 5,5 km de 34.00 à 33.95. */
export const LON = -6.85;
/** Décalage en longitude correspondant à `m` mètres à cette latitude. */
export const east = (m) => LON + m / 92_470;

export async function publishedLine(api, admin) {
  const post = async (url, body) => ok(await api.req('POST', url, { token: admin.token, body }));
  const city = await post('/cities', { name: `Ville ${uid()}` });
  const line = await post('/lines', {
    cityId: city.id,
    label: `L-${uid()}`,
    direction: 'Nord → Sud',
    coordinates: [[LON, 34.0], [LON, 33.95]],
    stops: [{ name: 'Nord', lon: LON, lat: 34.0 }, { name: 'Sud', lon: LON, lat: 33.95 }],
  });
  return post(`/lines/${line.id}/publish`);
}

export const dossierBody = (over = {}) => ({
  licenseNumber: `AG-${uid()}`,
  vehicle: { plate: `P-${uid()}`, model: 'Dacia Lodgy', maxSeats: 6 },
  documents: ['permis', 'carte_grise', 'agrement', 'assurance'].map((type) => ({ type, ref: `test/${type}.pdf` })),
  ...over,
});

export async function approvedDriver(api, admin, over) {
  const driver = await api.account('driver');
  const { id } = ok(await api.req('PUT', '/dossiers/me', { token: driver.token, body: dossierBody(over) }));
  ok(await api.req('POST', '/dossiers/me/submit', { token: driver.token }));
  ok(await api.req('POST', `/dossiers/${id}/decision`, { token: admin.token, body: { decision: 'approved' } }));
  return { ...driver, dossierId: id };
}

/** Course ouverte avec un taxi positionné à `lat` sur la ligne. */
export async function openTaxi(api, admin, line, { capacity = 4, lat = 33.99 } = {}) {
  const driver = await approvedDriver(api, admin);
  const ride = ok(await api.req('POST', '/rides', { token: driver.token, body: { lineId: line.id, capacity } }));
  ok(await sendPosition(api, driver, ride.id, 1, lat));
  return { driver, ride };
}

export const sendPosition = (api, driver, rideId, seq, lat, measuredAt = new Date()) =>
  api.req('POST', `/rides/${rideId}/position`, {
    token: driver.token,
    body: { lon: LON, lat, seq, measuredAt: measuredAt.toISOString() },
  });
