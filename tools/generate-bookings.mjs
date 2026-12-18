// Makes real bookings in a running Faro (compose stack) so Faro itself publishes the events that faro-analytics reads (UC-191, UC-198). Synthetic data only.
// Crea reservas reales en un Faro corriendo (stack de compose) para que el propio Faro publique los eventos que lee faro-analytics. Solo datos sintéticos.
// Usage / Uso: node tools/generate-bookings.mjs [count=24]   (API=http://localhost:5080 KC=http://localhost:8180 to change the addresses / para cambiar las direcciones)
const API = process.env.API ?? 'http://localhost:5080';
const KC = process.env.KC ?? 'http://localhost:8180';
const count = Number(process.argv[2] ?? 24);

async function login() {
  const res = await fetch(`${KC}/realms/faro/protocol/openid-connect/token`, {
    method: 'POST',
    body: new URLSearchParams({ client_id: 'faro-tests', grant_type: 'password', username: process.env.KC_USER ?? 'ana', password: 'Faro-demo-2026!' }), // synthetic dev realm user / usuario sintético del realm de desarrollo
  });
  if (!res.ok) throw new Error(`Keycloak login failed: ${res.status}`);
  const token = (await res.json()).access_token;
  const claims = JSON.parse(Buffer.from(token.split('.')[1], 'base64url').toString());
  return { token, tenant: claims.tenant_id, member: claims.member_id };
}

const { token, tenant, member } = await login();
const headers = { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' };
const base = `${API}/api/v1/tenants/${tenant}`;
const spaces = (await (await fetch(`${base}/spaces?pageSize=50`, { headers })).json()).items.filter((s) => ['MeetingRoom', 'PhoneBooth'].includes(s.type));
const pad = (n) => String(n).padStart(2, '0');
const at = (d, h) => `${d.getUTCFullYear()}-${pad(d.getUTCMonth() + 1)}-${pad(d.getUTCDate())}T${pad(h)}:00:00-03:00`;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

let created = 0, confirmed = 0, cancelled = 0;
for (let i = 0; i < count; i++) {
  const space = spaces[i % spaces.length];
  const day = new Date(Date.now() + (2 + Math.floor(i / spaces.length) + (i % 7)) * 86400000);
  const hour = 10 + (i % 6);
  const res = await fetch(`${base}/bookings`, { method: 'POST', headers: { ...headers, 'Idempotency-Key': `analytics-${Date.now()}-${i}` }, body: JSON.stringify({ memberId: member, spaceId: space.id, start: at(day, hour), end: at(day, hour + 1) }) });
  if (res.status !== 201) continue; // slot taken (409) or rule (422): fine for sample data / franja ocupada o regla: está bien para datos de ejemplo
  created++;
  const id = (await res.json()).id;
  if ((await fetch(`${base}/bookings/${id}/confirm`, { method: 'POST', headers })).status === 202) confirmed++;
  if (i % 5 === 4) { // every fifth one is cancelled after the payment answered / una de cada cinco se cancela después de que el pago respondió
    await sleep(1500);
    const r = await fetch(`${base}/bookings/${id}/cancel`, { method: 'POST', headers, body: JSON.stringify({ reason: 'Sample cancellation' }) });
    if (r.ok) cancelled++;
  }
}
console.log(`bookings created ${created}, confirm requested ${confirmed}, cancelled ${cancelled}`);
