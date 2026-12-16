// Recette T04, T05, T06, T08 au niveau base de données (concurrence réelle, plusieurs connexions).
import test, { after } from 'node:test';
import assert from 'node:assert/strict';
import { pool, makeRide, makeBooking, call, ride, q, randomUUID } from './helpers.mjs';

after(() => pool.end());

test('T04 — deux groupes de 2 pour les 2 dernières places : un accepté, un refusé, solde nul', async () => {
  const { driver, ride: r, user } = await makeRide(2);
  const b1 = await makeBooking(r, await user('client'), 2);
  const b2 = await makeBooking(r, await user('client'), 2);
  const res = await Promise.all([
    call('fn_accept_booking', b1, randomUUID(), driver),
    call('fn_accept_booking', b2, randomUUID(), driver),
  ]);
  assert.equal(res.filter((x) => x.ok).length, 1);
  assert.equal(res.find((x) => !x.ok).reason, 'places_indisponibles');
  const row = await ride(r);
  assert.equal(row.committed_seats, 2);
  assert.equal(row.committed_seats + row.onboard_seats, row.capacity_offered);
});

test('T04 bis — 50 demandes concurrentes de 1 place sur 6 places : jamais plus de 6 engagées', async () => {
  const { driver, ride: r, user } = await makeRide(6);
  const ids = [];
  for (let i = 0; i < 50; i++) ids.push(await makeBooking(r, await user('client'), 1));
  const res = await Promise.all(ids.map((b) => call('fn_accept_booking', b, randomUUID(), driver)));
  assert.equal(res.filter((x) => x.ok).length, 6);
  assert.equal((await ride(r)).committed_seats, 6);
});

test('T05 — acceptation après échéance : expirée, aucune place engagée, même réponse au rejeu', async () => {
  const { driver, ride: r, user } = await makeRide(4);
  const b = await makeBooking(r, await user('client'), 2, -1);
  const cmd = randomUUID();
  const first = await call('fn_accept_booking', b, cmd, driver);
  const replay = await call('fn_accept_booking', b, cmd, driver);
  assert.equal(first.reason, 'expired');
  assert.deepEqual(replay, first);
  assert.equal((await ride(r)).committed_seats, 0);
});

test('T06 — annulation et montée simultanées : une seule transition validée, solde cohérent', async () => {
  const { driver, ride: r, user } = await makeRide(4);
  const client = await user('client');
  const b = await makeBooking(r, client, 2);
  await call('fn_accept_booking', b, randomUUID(), driver);
  await call('fn_start_approach', b, randomUUID(), driver);
  const [cancel, board] = await Promise.all([
    call('fn_cancel_booking', b, randomUUID(), client),
    call('fn_board_booking', b, randomUUID(), driver),
  ]);
  assert.equal([cancel, board].filter((x) => x.ok).length, 1);
  const row = await ride(r);
  const state = (await q('SELECT state FROM bookings WHERE id=$1', [b])).rows[0].state;
  if (state === 'on_board') assert.deepEqual([row.committed_seats, row.onboard_seats], [0, 2]);
  else assert.deepEqual([state, row.committed_seats, row.onboard_seats], ['cancelled', 0, 0]);
});

test('T08 — dépose rejouée : une seule dépose, 2 sièges libérés au total', async () => {
  const { driver, ride: r, user } = await makeRide(4);
  const b = await makeBooking(r, await user('client'), 2);
  await call('fn_accept_booking', b, randomUUID(), driver);
  await call('fn_start_approach', b, randomUUID(), driver);
  await call('fn_board_booking', b, randomUUID(), driver);
  const cmd = randomUUID();
  const first = await call('fn_drop_booking', b, cmd, driver);
  const replay = await call('fn_drop_booking', b, cmd, driver);
  const again = await call('fn_drop_booking', b, randomUUID(), driver); // nouvelle commande, déjà déposé
  assert.equal(first.ok, true);
  assert.deepEqual(replay, first);
  assert.equal(again.ok, false);
  const row = await ride(r);
  assert.deepEqual([row.committed_seats, row.onboard_seats], [0, 0]);
});

test('Un autre chauffeur ne peut pas accepter une demande', async () => {
  const { ride: r, user } = await makeRide(4);
  const b = await makeBooking(r, await user('client'), 1);
  const res = await call('fn_accept_booking', b, randomUUID(), await user('driver'));
  assert.equal(res.reason, 'forbidden');
});
