// Contenu en arabe : noms de lignes et d'arrêts, textes des notifications dans la langue du compte.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { startApi, uid } from './http.mjs';
import { openTaxi } from './fixtures.mjs';

const require = createRequire(import.meta.url);
const { pushText } = require('../dist/realtime/push-text.js');
const { PushService } = require('../dist/realtime/push.service.js');

let api, admin;
before(async () => { api = await startApi(); admin = await api.account('admin'); });
after(() => api.close());

const lineBody = (cityId, extra = {}) => ({
  cityId,
  label: `L-${uid()}`,
  direction: 'Gare → Centre',
  coordinates: [[-6.85, 34.0], [-6.85, 33.95]],
  stops: [{ name: 'Gare', lon: -6.85, lat: 34.0 }, { name: 'Centre', lon: -6.85, lat: 33.95 }],
  ...extra,
});
const city = async () => (await api.req('POST', '/cities', { token: admin.token, body: { name: `Ville-${uid()}` } })).body;

test('une ligne porte ses noms en arabe, y compris ceux des arrêts, et le sens inverse les garde', async () => {
  const c = await city();
  const r = await api.req('POST', '/lines', {
    token: admin.token,
    body: lineBody(c.id, {
      labelAr: 'الخط 7',
      directionAr: 'المحطة ← الوسط',
      stops: [{ name: 'Gare', nameAr: 'المحطة', lon: -6.85, lat: 34.0 }, { name: 'Centre', nameAr: 'الوسط', lon: -6.85, lat: 33.95 }],
    }),
  });
  assert.equal(r.status, 201);
  assert.equal(r.body.labelAr, 'الخط 7');
  assert.equal(r.body.directionAr, 'المحطة ← الوسط');
  assert.deepEqual(r.body.stops.map((s) => s.nameAr), ['المحطة', 'الوسط']);

  const back = await api.req('POST', `/lines/${r.body.id}/reverse`, {
    token: admin.token,
    body: { direction: 'Centre → Gare', directionAr: 'الوسط ← المحطة' },
  });
  assert.equal(back.status, 201);
  assert.equal(back.body.labelAr, 'الخط 7');
  assert.equal(back.body.directionAr, 'الوسط ← المحطة');
  assert.deepEqual(back.body.stops.map((s) => s.nameAr), ['الوسط', 'المحطة']);
});

test('sans arabe saisi, les champs valent null : l’application retombe sur le français', async () => {
  const c = await city();
  const r = await api.req('POST', '/lines', { token: admin.token, body: lineBody(c.id) });
  assert.equal(r.body.labelAr, null);
  assert.equal(r.body.directionAr, null);
  assert.deepEqual(r.body.stops.map((s) => s.nameAr), [null, null]);
});

test('le nom arabe accompagne la ligne dans la course, la réservation et la recherche', async () => {
  const c = await city();
  const line = (await api.req('POST', '/lines', {
    token: admin.token,
    body: lineBody(c.id, { labelAr: 'الخط 9', directionAr: 'المحطة ← الوسط' }),
  })).body;
  await api.req('POST', `/lines/${line.id}/publish`, { token: admin.token });
  const taxi = await openTaxi(api, admin, line, { capacity: 4 });
  assert.equal(taxi.ride.directionAr, 'المحطة ← الوسط');
  assert.equal(taxi.ride.labelAr, 'الخط 9');
  const found = await api.req('POST', '/rides/search', {
    token: (await api.account('client')).token,
    body: { cityId: c.id, pickup: { lon: -6.85, lat: 33.98 }, dropoff: { lon: -6.85, lat: 33.96 }, partySize: 1 },
  });
  assert.equal(found.status, 200);
  assert.ok(found.body.length >= 1);
  assert.equal(found.body[0].directionAr, 'المحطة ← الوسط');
});

test('langue du compte : modifiable, limitée à fr et ar', async () => {
  const user = await api.account('client');
  assert.equal((await api.req('PUT', '/auth/me/locale', { token: user.token, body: { locale: 'ar' } })).status, 200);
  const { rows } = await api.db.query('SELECT locale FROM users WHERE id = $1', [user.id]);
  assert.equal(rows[0].locale, 'ar');
  assert.equal((await api.req('PUT', '/auth/me/locale', { token: user.token, body: { locale: 'en' } })).status, 400);
  assert.equal((await api.req('PUT', '/auth/me/locale', { body: { locale: 'fr' } })).status, 401);
});

test('textes push : chaque événement existe en français et en arabe, sans trou', () => {
  const events = ['booking.pending', 'booking.accepted', 'booking.refused', 'booking.approaching', 'booking.on_board',
    'booking.dropped', 'booking.cancelled', 'booking.expired', 'report.closed', 'account.suspended', 'account.reinstated'];
  const generic = pushText('inconnu', {}, 'fr');
  for (const event of events) {
    const fr = pushText(event, { partySize: 2, reference: 'GT-1' }, 'fr');
    const ar = pushText(event, { partySize: 2, reference: 'GT-1' }, 'ar');
    assert.ok(fr.title && fr.body && ar.title && ar.body, event);
    assert.notDeepEqual(fr, generic, `${event} a son propre texte`);
    assert.match(ar.title + ar.body, /[؀-ۿ]/, `${event} est en arabe`);
    assert.doesNotMatch(fr.title + fr.body, /[؀-ۿ]/);
  }
  assert.match(pushText('booking.pending', { partySize: 2, reference: 'GT-1' }, 'ar').body, /راكبان/);
  assert.match(pushText('booking.pending', { partySize: 1, reference: 'GT-1' }, 'ar').body, /راكب واحد/);
  assert.match(pushText('booking.pending', { partySize: 3, reference: 'GT-1' }, 'ar').body, /3 ركاب/);
  assert.match(pushText('booking.pending', { partySize: 1, reference: 'GT-1' }, 'fr').body, /1 passager ·/);
  assert.match(pushText('inconnu', {}, 'ar').title, /بلاصة/);
});

test('le service d’envoi remet au fournisseur le texte dans la langue du compte', async () => {
  const service = api.app.get(PushService, { strict: false });
  const sent = [];
  const original = api.push.send;
  api.push.send = async (m) => { sent.push(m); return true; };
  try {
    const user = await api.account('client');
    await api.req('PUT', '/auth/me/locale', { token: user.token, body: { locale: 'ar' } });
    // Notification écrite à la main et datée du passé : elle passe en tête du lot (trié par échéance), même si la base
    // de test garde un arriéré d'envois d'autres tests. Les autres processus de test partagent la base.
    await api.db.query(
      `INSERT INTO notifications (user_id, event, payload, next_attempt_at) VALUES ($1, 'booking.accepted', '{}', now() - interval '100 years')`, [user.id]);
    await service.tick();
    const message = sent.find((m) => m.userId === user.id);
    assert.ok(message, 'une notification est remise au fournisseur : ' + JSON.stringify(sent));
    assert.equal(message.locale, 'ar');
    assert.match(message.title, /[\u0600-\u06FF]/);
    assert.equal(message.event, 'booking.accepted');

    const fr = await api.account('client');
    await api.db.query(
      `INSERT INTO notifications (user_id, event, payload, next_attempt_at) VALUES ($1, 'booking.accepted', '{}', now() - interval '100 years')`, [fr.id]);
    await service.tick();
    const french = sent.find((m) => m.userId === fr.id);
    assert.equal(french.locale, 'fr');
    assert.doesNotMatch(french.title + french.body, /[\u0600-\u06FF]/);
  } finally {
    api.push.send = original;
  }
});
