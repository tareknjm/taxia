// Démonstration de BF1 à BF5 par de vraies requêtes HTTP. Lancer : npm run demo
// Crée ses propres comptes, sa ville et sa ligne fictives dans la base LOCALE.
import { createRequire } from 'node:module';
import { randomUUID } from 'node:crypto';
import { setTimeout as pause } from 'node:timers/promises';
import { io } from 'socket.io-client';

const dbUrl = process.env.DATABASE_URL ?? 'postgres://taxi:taxi_dev@localhost:5433/taxi';
if (!['localhost', '127.0.0.1'].includes(new URL(dbUrl).hostname)) {
  console.error('La démonstration crée un compte admin : elle ne tourne que sur une base locale.');
  process.exit(1);
}

const require = createRequire(import.meta.url);
require('reflect-metadata');
const { NestFactory } = require('@nestjs/core');
const { FastifyAdapter } = require('@nestjs/platform-fastify');
const { AppModule } = require('../dist/app.module.js');
const { DbService } = require('../dist/db.service.js');

const app = await NestFactory.create(AppModule, new FastifyAdapter(), { logger: ['error'] });
await app.listen(0, '127.0.0.1');
const base = await app.getUrl();
const run = randomUUID().slice(0, 6);
let failures = 0;

const call = async (method, path, token, body) => {
  const r = await fetch(base + path, {
    method,
    headers: {
      ...(body && { 'content-type': 'application/json' }),
      ...(token && { authorization: `Bearer ${token}` }),
    },
    body: body && JSON.stringify(body),
  });
  const text = await r.text();
  return { status: r.status, body: text ? JSON.parse(text) : null };
};
const title = (t) => console.log(`\n=== ${t} ===`);
const check = (ref, expected, ok, got) => {
  if (!ok) failures++;
  console.log(`${ok ? '[OK]   ' : '[ECHEC]'} ${ref.padEnd(9)} ${expected}\n          réponse : ${got}`);
};
const account = async (role, displayName) => {
  const credentials = { email: `demo-${role}-${run}-${randomUUID().slice(0, 4)}@test.local`, password: randomUUID() };
  const r = await call('POST', '/auth/register', null, { ...credentials, displayName, role });
  return { ...credentials, id: r.body.user.id, token: r.body.token };
};

try {
  title('BF1 - Comptes');
  const client = await account('client', 'Salma (cliente)');
  const driver = await account('driver', 'Hassan (chauffeur)');
  const admin = await account('client', 'Administrateur démo');
  await app.get(DbService).query(`UPDATE users SET role = 'admin' WHERE id = $1`, [admin.id]);

  let r = await call('POST', '/auth/login', null, { email: client.email, password: client.password });
  check('BF1-US01', 'La cliente se connecte', r.status === 200, `${r.status}, rôle ${r.body.user?.role}`);
  r = await call('GET', '/auth/me', 'jeton-invalide');
  check('BF1-US01', 'Une session invalide ramène à la connexion', r.status === 401, `${r.status} ${r.body.message}`);
  r = await call('GET', '/dossiers', client.token);
  check('BF1-RG03', 'Une cliente ne voit pas les dossiers', r.status === 403, `${r.status} ${r.body.message}`);

  title('BF1 - Ligne');
  const LON = -6.85;
  const city = (await call('POST', '/cities', admin.token, { name: `Ville démo ${run}` })).body;
  const line = (await call('POST', '/lines', admin.token, {
    cityId: city.id,
    label: 'Ligne fictive',
    direction: 'Nord → Sud',
    coordinates: [[LON, 34.0], [LON, 33.95]],
    stops: [
      { name: 'Gare', lon: LON, lat: 34.0 },
      { name: 'Marché', lon: LON, lat: 33.98 },
      { name: 'Faculté', lon: LON, lat: 33.95 },
    ],
  })).body;
  const visible = async () => (await call('GET', `/cities/${city.id}/lines`, client.token)).body.length;
  let n = await visible();
  check('BF1-US04', 'Un brouillon est invisible pour la cliente', n === 0, `${n} ligne visible`);
  await call('POST', `/lines/${line.id}/publish`, admin.token);
  n = await visible();
  check('BF1-US04', 'La ligne publiée apparaît dans sa ville', n === 1, `${n} ligne visible, ${line.lengthM} m`);
  r = await call('POST', `/lines/${line.id}/reverse`, admin.token, { direction: 'Sud → Nord' });
  const order = r.body.stops.map((s) => s.name).join(' > ');
  check('BF1-US04', "Inverser le sens change l'ordre de passage", order === 'Faculté > Marché > Gare', order);

  title('BF1 - Dossier du chauffeur');
  const openRide = () => call('POST', '/rides', driver.token, { lineId: line.id, capacity: 4 });
  const dossier = (types) => ({
    licenseNumber: `AG-${run}`,
    vehicle: { plate: `DEMO-${run}`, model: 'Dacia Lodgy', maxSeats: 6 },
    documents: types.map((type) => ({ type, ref: `demo/${type}.pdf` })),
  });
  const ALL = ['permis', 'carte_grise', 'agrement', 'assurance'];
  const { id } = (await call('PUT', '/dossiers/me', driver.token, dossier(ALL.slice(0, 3)))).body;
  r = await call('POST', '/dossiers/me/submit', driver.token);
  check('BF1-US02', 'Un dossier incomplet indique la pièce manquante', r.body.missing?.[0] === 'assurance', `${r.status}, manque : ${r.body.missing}`);
  await call('PUT', '/dossiers/me', driver.token, dossier(ALL));
  r = await call('POST', '/dossiers/me/submit', driver.token);
  check('BF1-US02', 'Un dossier complet attend une décision', r.body.state === 'submitted', r.body.state);
  await call('POST', `/dossiers/${id}/decision`, admin.token, { decision: 'rejected', reason: 'Assurance illisible' });
  r = await call('GET', '/dossiers/me', driver.token);
  check('BF1-US03', 'Le chauffeur voit le motif du refus', r.body.decisionReason === 'Assurance illisible', `${r.body.state}, « ${r.body.decisionReason} »`);
  r = await openRide();
  check('T01', 'Chauffeur refusé : départ bloqué', r.status === 409, `${r.status} ${r.body.message}`);
  await call('PUT', '/dossiers/me', driver.token, dossier(ALL));
  await call('POST', '/dossiers/me/submit', driver.token);
  r = await call('POST', `/dossiers/${id}/decision`, admin.token, { decision: 'approved' });
  const history = r.body.history.map((h) => `${h.decision} le ${h.decidedAt.slice(0, 16)}`).join(', ');
  check('T01', "Le refus et l'approbation sont datés", r.body.history.length === 2, history);

  title('BF2 - Course');
  r = await openRide();
  const ride = r.body;
  check('BF2-US01', 'Chauffeur approuvé : course ouverte à 4 places', r.status === 201 && ride.freeSeats === 4, `${r.status}, ${ride.freeSeats} places libres`);
  r = await openRide();
  check('BF2-RG01', 'Une seule course ouverte par chauffeur', r.status === 409, `${r.status} ${r.body.message}`);

  const search = async (over = {}) =>
    (await call('POST', '/rides/search', client.token, {
      cityId: city.id, pickup: { lon: LON, lat: 33.98 }, dropoff: { lon: LON, lat: 33.96 }, partySize: 2, ...over,
    })).body;
  const move = (seq, lat) =>
    call('POST', `/rides/${ride.id}/position`, driver.token, { seq, lon: LON, lat, measuredAt: new Date().toISOString() });
  const found = (l) => `${l.length} taxi trouvé`;

  let l = await search();
  check('BF2-RG03', 'Taxi sans position : invisible', l.length === 0, found(l));
  await move(1, 33.99);
  l = await search();
  check('BF2-US03', 'Taxi avant le point de montée : proposé', l.length === 1,
    l[0] ? `${l[0].driverName}, ${l[0].kind}, arrivée dans ${l[0].etaSec} s, note ${l[0].rating ?? 'Nouveau'}` : found(l));
  l = await search({ partySize: 5 });
  check('BF2-US01', 'Groupe de 5 pour 4 places : non proposé', l.length === 0, found(l));
  l = await search({ pickup: { lon: LON, lat: 33.991 } });
  check('T02', 'Point de montée dépassé de 110 m : non proposé', l.length === 0, found(l));
  l = await search({ pickup: { lon: LON + 230 / 92_470, lat: 33.98 } });
  check('T02', 'Cliente à 230 m de la ligne : non proposé', l.length === 0, found(l));

  const metres = (s) => (s * (25 / 3.6)) / 2.6;
  const crossed = (s) => search({ dropoff: { lon: LON + metres(s) / 92_470, lat: 33.96 } });
  l = await crossed(110);
  check('T03', 'Trajet croisé, détour de 110 s : proposé', l[0]?.kind === 'crossed', `${found(l)}, détour ${l[0]?.detourSec} s`);
  l = await crossed(130);
  check('T03', 'Trajet croisé, détour de 130 s : écarté', l.length === 0, found(l));

  title('BF3 - Réservation');
  const ask = (token, partySize, commandId = randomUUID()) =>
    call('POST', '/bookings', token, {
      commandId, rideId: ride.id, partySize, pickup: { lon: LON, lat: 33.98 }, dropoff: { lon: LON, lat: 33.96 },
    });
  const act = (token, id, action, commandId = randomUUID()) =>
    call('POST', `/bookings/${id}/${action}`, token, { commandId });
  const free = async () => (await call('GET', '/rides/current', driver.token)).body.freeSeats;
  const tap = randomUUID();
  const [tap1, tap2] = await Promise.all([ask(client.token, 2, tap), ask(client.token, 2, tap)]);
  check('BF3-US01', 'Double appui : une seule demande', tap1.body.id && tap1.body.id === tap2.body.id,
    `${tap1.body.reference} et ${tap2.body.reference}, ${tap1.body.secondsLeft} s pour répondre`);
  r = await act(driver.token, tap1.body.id, 'accept');
  n = await free();
  check('BF3-US02', 'Groupe de 2 accepté : il reste 2 places', n === 2, `${r.body.state}, ${n} places libres`);

  const rivals = [await account('client', 'Omar'), await account('client', 'Lina')];
  const requests = [];
  for (const c of rivals) requests.push((await ask(c.token, 2)).body.id);
  const answers = await Promise.all(requests.map((b) => act(driver.token, b, 'accept')));
  n = await free();
  check('T04', 'Deux groupes de 2 pour 2 places : un seul accepté', n === 0 && answers.filter((x) => x.status === 200).length === 1,
    `${answers.map((x) => x.body.state ?? x.body.message).join(' / ')}, ${n} place libre`);
  await act(client.token, tap1.body.id, 'cancel');
  n = await free();
  check('BF3-US03', 'Annulation de la cliente : 2 places rendues', n === 2, `${n} places libres`);
  const winner = answers.findIndex((x) => x.status === 200);
  await act(rivals[winner].token, requests[winner], 'cancel');

  const late = (await ask(client.token, 2)).body;
  await app.get(DbService).query(`UPDATE bookings SET expires_at = now() - interval '1 second' WHERE id = $1`, [late.id]);
  r = await act(driver.token, late.id, 'accept');
  n = await free();
  check('T05', 'Acceptation après les 30 s : rejetée', r.body.message === 'expired' && n === 4, `${r.status} ${r.body.message}, ${n} places libres`);

  title('BF4 - Suivi en direct');
  const socket = io(base, { auth: { token: client.token }, transports: ['websocket'] });
  const views = [];
  socket.on('taxi', (t) => views.push(t));
  socket.on('sync', (_s, ack) => ack());
  socket.on('notification', (_n, ack) => ack());
  await new Promise((resolve) => socket.once('sync', resolve));
  const followed = (await ask(client.token, 2)).body;
  await act(driver.token, followed.id, 'accept');
  await move(3, 33.985);
  await pause(300);
  check('BF4-US01', 'La cliente voit le taxi en direct', views.length === 1,
    views[0] ? `${views[0].lat}, ${views[0].lon}, âge ${views[0].ageSec} s, arrivée dans ${views[0].etaSec} s` : 'rien reçu');
  const stage = async (action) => {
    const { body } = await act(driver.token, followed.id, action);
    const s = (await call('GET', '/rides/current', driver.token)).body;
    return { state: body.state, seats: `${s.committedSeats}/${s.onboardSeats}/${s.freeSeats}` };
  };
  let st = await stage('approach');
  check('BF4-US02', 'Le chauffeur lance son approche', st.state === 'approaching', st.state);
  st = await stage('board');
  check('BF4-US03', 'Montée : engagées/à bord/libres = 0/2/2', st.seats === '0/2/2', `${st.state}, ${st.seats}`);
  await move(4, 33.979);
  await pause(300);
  check('BF4-RG01', 'Le suivi est coupé dès la montée', views.length === 1, `${views.length} position reçue en tout`);
  st = await stage('drop');
  check('BF4-US04', 'Dépose : 4 places de nouveau libres', st.seats === '0/0/4', `${st.state}, ${st.seats}`);
  socket.close();

  title('BF5 - Historique, note et modération');
  r = await call('GET', '/bookings', client.token);
  const past = r.body.items.map((b) => `${b.reference} ${b.state}`).join(', ');
  check('BF5-US01', 'La cliente retrouve ses réservations et leur issue', r.body.items.length === 3, past);
  r = await call('POST', `/bookings/${late.id}/review`, client.token, { rating: 1 });
  check('T09', 'Avis sur un trajet non effectué : bloqué', r.status === 409, `${r.status} ${r.body.message}`);
  await call('POST', `/bookings/${followed.id}/review`, client.token, { rating: 4, comment: 'Conduite souple' });
  r = await call('POST', `/bookings/${followed.id}/review`, client.token, { rating: 5 });
  check('BF5-US02', 'Un seul avis par trajet', r.status === 409, `${r.status} ${r.body.message}`);
  await move(5, 33.99 - 0.0115);
  l = await search({ pickup: { lon: LON, lat: 33.97 }, dropoff: { lon: LON, lat: 33.96 } });
  check('BF5-RG03', 'La note apparaît dans la recherche', l[0]?.rating === 4, `note ${l[0]?.rating} sur ${l[0]?.ratingCount} avis`);

  const support = await account('client', 'Nadia (support)');
  await app.get(DbService).query(`UPDATE users SET role = 'support' WHERE id = $1`, [support.id]);
  const report = (await call('POST', `/bookings/${followed.id}/reports`, client.token, { reason: 'Sac oublié à bord' })).body;
  check('BF5-US03', 'Le signalement reçoit une référence et un statut', report.state === 'open', `${report.reference}, ${report.state}`);
  await call('POST', `/reports/${report.id}/take`, support.token);
  r = await call('POST', `/reports/${report.id}/suspend`, support.token, { account: 'driver', reason: 'Refuse de rendre le sac' });
  const sanction = r.body.accountDecisions[0];
  check('BF5-US04', 'Suspension : motif, auteur et date', sanction.decision === 'suspended', `« ${sanction.reason} », ${sanction.agent}, ${sanction.at.slice(0, 16)}`);
  r = await openRide();
  check('BF5-US04', 'Chauffeur suspendu : plus de nouvelle course', r.status === 403, `${r.status} ${r.body.message}`);
  await call('POST', `/accounts/${driver.id}/reinstate`, support.token, { reason: 'Sac rendu' });
  r = await call('POST', `/reports/${report.id}/close`, support.token, { decision: 'Sac rendu, compte rétabli' });
  check('BF5-RG02', 'Dossier clos avec sa décision', r.body.state === 'closed', `« ${r.body.decision} », ${r.body.actions.length} actions tracées`);

  title('BF2 - Suite de la course');
  await move(6, 33.975);
  r = await move(2, 33.99);
  check('T07', 'Position en retard : ignorée', r.body.accepted === false, JSON.stringify(r.body));
  l = await search();
  check('BF2-US03', 'Le taxi a dépassé la cliente : il disparaît', l.length === 0, found(l));
  r = await call('POST', `/rides/${ride.id}/close`, driver.token);
  check('BF4-RG03', 'Course vide : clôture acceptée', r.body.state === 'closed', r.body.state);

  console.log(`\n${failures ? `${failures} vérification(s) en échec` : 'Toutes les vérifications sont conformes.'}`);
} catch (e) {
  failures++;
  console.error('\nDémonstration interrompue :', e);
} finally {
  await app.close();
  process.exitCode = failures ? 1 : 0;
}
