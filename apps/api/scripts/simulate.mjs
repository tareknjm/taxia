// Lance une simulation sur l'API en marche et affiche ses résultats (BF6-US02).
// Usage : npm run simulate -- --seed 42 --scenario concurrent --clients 50 --drivers 1 --capacity 6 [--history 28]
//   puis : npm run simulate -- --forecast   (calcule la prévision sur les données simulées)
const args = Object.fromEntries(
  process.argv.slice(2).map((a, i, all) => (a.startsWith('--') ? [a.slice(2), all[i + 1]?.startsWith('--') || all[i + 1] === undefined ? 'true' : all[i + 1]] : null)).filter(Boolean),
);
const base = process.env.API_URL ?? 'http://localhost:3100';
const call = async (method, path, token, body) => {
  const r = await fetch(base + path, {
    method,
    headers: { 'content-type': 'application/json', ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const json = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(`${method} ${path} → ${r.status} ${JSON.stringify(json)}`);
  return json;
};

const { token } = await call('POST', '/auth/login', null, {
  email: process.env.ADMIN_EMAIL ?? 'admin@demo.test',
  password: process.env.ADMIN_PASSWORD ?? 'demo-admin',
});

if (args.forecast) {
  console.log(JSON.stringify(await call('POST', '/forecasts/compute', token, { source: 'simulated' }), null, 2));
} else {
  const lines = await call('GET', '/cities', token).then(async (cs) => (await call('GET', `/cities/${cs[0].id}/lines`, token)));
  const sim = await call('POST', '/simulations', token, {
    lineId: args.line ?? lines[0].id,
    seed: Number(args.seed ?? 1),
    scenario: args.scenario ?? 'nominal',
    clients: Number(args.clients ?? 20),
    drivers: Number(args.drivers ?? 3),
    capacity: Number(args.capacity ?? 4),
    historyDays: Number(args.history ?? 0),
  });
  console.log(`simulation ${sim.id}\ngraine ${sim.seed} · scénario ${sim.scenario} · empreinte ${sim.eventsHash.slice(0, 16)}… · ${sim.eventCount} événements`);
  console.log(JSON.stringify(sim.results, null, 2));
  console.log(`\nRejouer : POST ${base}/simulations/${sim.id}/replay`);
}
