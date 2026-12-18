// Builds fixtures/events.jsonl: sample BookingStatusChanged envelopes with the same body Faro puts on analytics.events (UC-193). Deterministic: same file every run.
// Genera fixtures/events.jsonl: sobres BookingStatusChanged de ejemplo con el mismo cuerpo que Faro pone en analytics.events. Determinista: el mismo archivo en cada corrida.
// Usage / Uso: node tools/make-fixtures.mjs
import { createHash } from 'node:crypto';
import { writeFileSync } from 'node:fs';

let seed = 24;
const rnd = () => ((seed = (seed * 1664525 + 1013904223) % 4294967296) / 4294967296);
const pick = (a) => a[Math.floor(rnd() * a.length)];
const uuid = (key) => { const h = createHash('md5').update(key).digest('hex'); return `${h.slice(0, 8)}-${h.slice(8, 12)}-4${h.slice(13, 16)}-a${h.slice(17, 20)}-${h.slice(20, 32)}`; };
const round2 = (n) => Math.round(n * 100) / 100;

const tenantId = uuid('tenant:faro-demo');
const locations = ['Palermo Hub', 'Belgrano Norte', 'Microcentro'].map((name) => ({ id: uuid('loc:' + name), name }));
const kinds = [['MeetingRoom', 12000], ['PhoneBooth', 4000], ['FlexDesk', 3000], ['PrivateOffice', 25000]];
const spaces = locations.flatMap((l) => kinds.map(([type, rate], i) => ({ id: uuid(`space:${l.name}:${type}`), name: `${type} ${i + 1}`, type, rate, location: l })));
const members = Array.from({ length: 25 }, (_, i) => uuid('member:' + i));

const events = [];
const emit = (b, status, at, refund = 0) => {
  const payload = {
    tenantId, bookingId: b.id, memberId: b.member, locationId: b.space.location.id, locationName: b.space.location.name,
    spaceId: b.space.id, spaceName: b.space.name, spaceType: b.space.type, status,
    startsAt: b.start.toISOString(), endsAt: b.end.toISOString(), attendees: b.attendees,
    net: b.net, vat: b.vat, total: b.total, currency: b.currency, refundAmount: refund, occurredAt: at.toISOString(),
  };
  const messageId = uuid(`msg:${b.id}:${status}`);
  events.push({ at, line: JSON.stringify({ messageId, type: 'BookingStatusChanged', version: 1, tenantId, correlationId: uuid('corr:' + messageId).replaceAll('-', ''), payload: JSON.stringify(payload), sentAt: at.toISOString(), traceParent: null }) });
};

const day = 86400000;
const first = Date.UTC(2026, 9, 15);
for (let i = 0; i < 160; i++) {
  const space = pick(spaces);
  const hours = 1 + Math.floor(rnd() * 3);
  const start = new Date(first + Math.floor(rnd() * 78) * day + (9 + Math.floor(rnd() * 8)) * 3600000);
  const end = new Date(start.getTime() + hours * 3600000);
  const net = round2(space.rate * hours);
  const vat = round2(net * 0.21);
  const b = { id: uuid('booking:' + i), member: pick(members), space, start, end, attendees: 1 + Math.floor(rnd() * 6), net, vat, total: round2(net + vat), currency: rnd() < 0.9 ? 'Ars' : 'Usd' };
  const paidAt = new Date(start.getTime() - (1 + Math.floor(rnd() * 5)) * day);
  const r = rnd();
  if (r < 0.7) {
    emit(b, 'Confirmed', paidAt);
    const later = rnd();
    if (later < 0.2) emit(b, 'Cancelled', new Date(paidAt.getTime() + day / 2), pick([0, round2(b.total / 2), b.total]));
    else if (later < 0.3) emit(b, 'NoShow', new Date(end.getTime() + 1800000));
    else if (later < 0.7) emit(b, 'CheckedIn', start);
  } else if (r < 0.85) emit(b, 'Cancelled', paidAt);
  else emit(b, 'Expired', new Date(paidAt.getTime() + 3600000));
}
events.sort((a, b) => a.at - b.at);
writeFileSync(new URL('../fixtures/events.jsonl', import.meta.url), events.map((e) => e.line).join('\n') + '\n');
console.log(`fixtures/events.jsonl: ${events.length} events`);
