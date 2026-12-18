// Creates the Metabase dashboard with no manual steps (UC-197) and proves its two questions return rows (NFR-103). Safe to run twice.
// Crea el tablero de Metabase sin pasos manuales (UC-197) y prueba que sus dos preguntas devuelven filas (NFR-103). Se puede correr dos veces.
// Usage / Uso: METABASE_ADMIN_EMAIL=... METABASE_ADMIN_PASSWORD=... WAREHOUSE_PASSWORD=... node tools/metabase-setup.mjs
const MB = process.env.METABASE_URL ?? 'http://localhost:3100';
const email = process.env.METABASE_ADMIN_EMAIL ?? 'admin@faro.example';
const password = process.env.METABASE_ADMIN_PASSWORD;
const warehousePassword = process.env.WAREHOUSE_PASSWORD;
if (!password || !warehousePassword) throw new Error('Set METABASE_ADMIN_PASSWORD and WAREHOUSE_PASSWORD (run.ps1 reads them from .env).');

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function call(method, path, body, session) {
  const res = await fetch(`${MB}/api${path}`, { method, headers: { 'Content-Type': 'application/json', ...(session ? { 'X-Metabase-Session': session } : {}) }, body: body ? JSON.stringify(body) : undefined });
  const text = await res.text();
  if (!res.ok) throw new Error(`${method} ${path} -> ${res.status} ${text.slice(0, 300)}`);
  return text ? JSON.parse(text) : null;
}

for (let i = 0; i < 90; i++) { try { await call('GET', '/health'); break; } catch { await sleep(2000); } }

const props = await call('GET', '/session/properties');
let session;
if (props['setup-token']) {
  session = (await call('POST', '/setup', { token: props['setup-token'], user: { first_name: 'Faro', last_name: 'Admin', email, password, site_name: 'Faro analytics' }, prefs: { site_name: 'Faro analytics', allow_tracking: false } })).id;
} else {
  session = (await call('POST', '/session', { username: email, password })).id;
}

const dbs = (await call('GET', '/database', null, session)).data;
let db = dbs.find((d) => d.name === 'Faro DW');
if (!db) {
  db = await call('POST', '/database', { engine: 'postgres', name: 'Faro DW', details: { host: 'warehouse', port: 5432, dbname: 'faro_dw', user: 'faro', password: warehousePassword, ssl: false }, is_full_sync: true }, session);
}
for (let i = 0; i < 60; i++) { // wait for the first sync to see the gold tables / esperar la primera sincronización para ver las tablas de oro
  const meta = await call('GET', `/database/${db.id}/metadata`, null, session);
  if (meta.tables?.some((t) => t.schema === 'gold' && t.name === 'mart_revenue_by_location_month')) break;
  await call('POST', `/database/${db.id}/sync_schema`, null, session).catch(() => {});
  await sleep(2000);
}

const questions = [
  { name: 'Hours booked by location', display: 'bar', sql: "select location_name, round(sum(hours_booked), 1) as hours_booked from gold.mart_occupancy_by_location_day group by location_name order by hours_booked desc" },
  { name: 'Net revenue by location and month (ARS)', display: 'bar', sql: "select year_month, location_name, sum(net_revenue) as net_revenue from gold.mart_revenue_by_location_month where currency = 'ARS' group by year_month, location_name order by year_month, location_name" },
];
const existing = await call('GET', '/card', null, session);
const cards = [];
for (const q of questions) {
  let card = existing.find((c) => c.name === q.name && !c.archived);
  if (!card) card = await call('POST', '/card', { name: q.name, display: q.display, visualization_settings: {}, dataset_query: { type: 'native', database: db.id, native: { query: q.sql } } }, session);
  cards.push(card);
}

let dash = (await call('GET', '/dashboard', null, session)).find((d) => d.name === 'Faro: occupancy and revenue');
if (!dash) {
  dash = await call('POST', '/dashboard', { name: 'Faro: occupancy and revenue' }, session);
  await call('PUT', `/dashboard/${dash.id}`, { dashcards: cards.map((c, i) => ({ id: -(i + 1), card_id: c.id, row: 0, col: i * 12, size_x: 12, size_y: 8 })) }, session);
}

for (const c of cards) { // NFR-103: each question must return rows / cada pregunta debe devolver filas
  const result = await call('POST', `/card/${c.id}/query`, {}, session);
  const rows = result.data?.rows?.length ?? 0;
  if (rows === 0) throw new Error(`The question "${c.name}" returned no rows.`);
  console.log(`ok: "${c.name}" returns ${rows} rows`);
}
console.log(`dashboard: ${MB}/dashboard/${dash.id}`);
