// City Food Cart: new-order alerts for restaurants and new-delivery alerts for riders (Cloudflare
// Worker, free plan).
//
// When a customer's order is saved in Firestore, this sends a push notification to the phones
// where that restaurant's owner is logged in, even if the app is closed there:
//   1. POST / {"orderId": "..."}  the customer's phone calls this right after saving an order;
//   2. every minute (Cron Trigger "* * * * *") it looks for orders nobody announced yet.
// Each order is announced once: OrderAlerts/{orderId} is created first, and only one run can.
//
// The same two ways, a restaurant that picks a rider rings that rider's phones: once when picked,
// and once more if the food is marked ready before they answered.
//
// Secret (Settings > Variables and Secrets): FIREBASE_KEY = the whole service account JSON file.
// Never put the key in this file. Setup steps: README.md.

const LOOK_BACK_MS = 5 * 60 * 1000;
const MAX_ORDER_AGE_MS = 10 * 60 * 1000;
const MAX_PINGS_PER_MINUTE = 20; // per caller
const SCOPES = 'https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase.messaging';

// Kept while this copy of the Worker stays warm.
let account = null; // {source, email, project, key}
let access = null; // {token, until}
const pings = new Map();

export default {
  async fetch(request, env) {
    if (request.method === 'GET') return json({ ok: true, app: 'City Food Cart alerts', keySet: Boolean(env.FIREBASE_KEY) });
    if (request.method !== 'POST') return json({ ok: false }, 405);
    if (tooMany(request.headers.get('cf-connecting-ip') || '', Date.now())) return json({ ok: false }, 429);
    let id;
    try {
      id = (await request.json()).orderId;
    } catch {
      // handled below
    }
    if (typeof id !== 'string' || !/^[A-Za-z0-9]{10,40}$/.test(id)) return json({ ok: false }, 400);
    try {
      const doc = await firestore(env, 'GET', `/OrderRequests/${id}`);
      const order = doc && toOrder(doc);
      if (order && isFresh(order, Date.now())) await announce(env, order);
      else if (order && waitsForRider(order, Date.now())) await announceToRider(env, order);
    } catch (e) {
      console.error(`Order ${id}: ${e.message}`); // the next minute's check tries again
      return json({ ok: false }, 502);
    }
    // The same answer whether or not the order exists.
    return json({ ok: true });
  },

  async scheduled(event, env) {
    await checkOrders(env, Date.now());
  },
};

export async function checkOrders(env, now) {
  const [created, changed] = await Promise.all([ordersSince(env, 'createdAt', now), ordersSince(env, 'updatedAt', now)]);
  const jobs = [
    ...created.filter((o) => isFresh(o, now)).map((o) => [o, announce]),
    ...changed.filter((o) => waitsForRider(o, now)).map((o) => [o, announceToRider]),
  ];
  let calls = 3;
  for (const [order, send] of jobs) {
    // The free plan allows 50 calls per run, and one order can take 14 (10 phones). The rest wait
    // for the next minute.
    if (calls + 14 > 50) break;
    try {
      calls += (await send(env, order)) === 'already' ? 1 : 14;
    } catch (e) {
      calls += 14;
      console.error(`Order ${order.id}: ${e.message}`); // the others still go out
    }
  }
}

/** The orders whose [field] (a time) is in the last few minutes, oldest first. */
async function ordersSince(env, field, now) {
  const rows = await firestore(env, 'POST', ':runQuery', {
    structuredQuery: {
      from: [{ collectionId: 'OrderRequests' }],
      where: {
        fieldFilter: {
          field: { fieldPath: field },
          op: 'GREATER_THAN',
          value: { timestampValue: new Date(now - LOOK_BACK_MS).toISOString() },
        },
      },
      orderBy: [{ field: { fieldPath: field }, direction: 'ASCENDING' }],
      limit: 30,
    },
  });
  return (rows || []).filter((r) => r.document).map((r) => toOrder(r.document));
}

/** Sends the order to the restaurant's phones, once. */
export function announce(env, order) {
  return once(env, order, order.id, () => devicesOf(env, order.restaurantId), message);
}

/** Sends the delivery to the picked rider's phones, once for each time the restaurant changed it. */
export function announceToRider(env, order) {
  return once(env, order, `${order.id}_${order.updatedAt}`, () => riderDevicesOf(env, order.riderId), riderMessage);
}

async function once(env, order, key, findDevices, write) {
  const claimed = await firestore(env, 'POST', `/OrderAlerts?documentId=${key}`, {
    fields: { at: { timestampValue: new Date().toISOString() }, restaurantId: { stringValue: order.restaurantId } },
  });
  if (!claimed) return 'already';
  try {
    const devices = await findDevices();
    const results = await Promise.all(devices.map((d) => push(env, write(order, d), d)));
    if (results.length && !results.includes('sent') && results.includes('failed')) throw new Error('Nothing sent');
    console.log(`Order ${key}: ${results.length} phone(s), ${results.join(', ') || 'none registered'}`);
    return results.length ? 'sent' : 'no devices';
  } catch (e) {
    // Let the next check try again.
    await firestore(env, 'DELETE', `/OrderAlerts/${key}`).catch(() => {});
    throw e;
  }
}

/** Phones registered for the restaurant by its current owner (a former owner's phone is skipped). */
async function devicesOf(env, restaurantId) {
  const [restaurant, rows] = await Promise.all([
    firestore(env, 'GET', `/Restaurants/${encodeURIComponent(restaurantId)}?mask.fieldPaths=ownerEmail`),
    registered(env, 'OwnerDevices', 'restaurantId', restaurantId),
  ]);
  const owner = restaurant && text(restaurant, 'ownerEmail').toLowerCase();
  return owner ? toDevices(rows, 'OwnerDevices', (d) => text(d, 'email') === owner) : [];
}

/** Phones registered for the rider by the person whose profile it is. */
async function riderDevicesOf(env, riderId) {
  const [rider, rows] = await Promise.all([
    firestore(env, 'GET', `/DeliveryRiders/${encodeURIComponent(riderId)}?mask.fieldPaths=ownerUid`),
    registered(env, 'RiderDevices', 'riderId', riderId),
  ]);
  const uid = rider && text(rider, 'ownerUid');
  return uid ? toDevices(rows, 'RiderDevices', (d) => text(d, 'uid') === uid) : [];
}

function registered(env, collection, field, id) {
  return firestore(env, 'POST', ':runQuery', {
    structuredQuery: {
      from: [{ collectionId: collection }],
      where: { fieldFilter: { field: { fieldPath: field }, op: 'EQUAL', value: { stringValue: id } } },
      limit: 10,
    },
  });
}

function toDevices(rows, collection, allowed) {
  // The Flutter app gives a Firebase Installation ID, the Java app a registration token.
  const byAddress = new Map();
  for (const { document: d } of rows || []) {
    const address = d && (text(d, 'fid') || text(d, 'token'));
    if (!address || !allowed(d)) continue;
    byAddress.set(address, {
      collection,
      id: d.name.split('/').pop(),
      to: text(d, 'fid') ? { fid: address } : { token: address },
      app: text(d, 'app'),
      lang: text(d, 'lang'),
    });
  }
  return [...byAddress.values()];
}

async function push(env, content, device) {
  const { project } = await serviceAccount(env);
  const res = await fetch(`https://fcm.googleapis.com/v1/projects/${project}/messages:send`, {
    method: 'POST',
    headers: { authorization: `Bearer ${await accessToken(env)}`, 'content-type': 'application/json' },
    body: JSON.stringify({ message: content }),
  });
  if (res.ok) return 'sent';
  const error = await res.text();
  // The app was removed or logged out there: forget that phone.
  if (res.status === 404 && error.includes('UNREGISTERED')) {
    await firestore(env, 'DELETE', `/${device.collection}/${encodeURIComponent(device.id)}`).catch(() => {});
    return 'gone';
  }
  console.error(`Push ${res.status}: ${error.slice(0, 300)}`);
  return 'failed';
}

/** The restaurant's notification. No customer name, phone or address: it can show on a locked screen. */
export function message(order, device) {
  const total = `Rs. ${Math.round(order.total).toLocaleString('en-US')}`;
  const ur = device.lang === 'ur';
  const title = ur ? `🧾 ${order.restaurantName} کے لیے نیا آرڈر` : `🧾 New order for ${order.restaurantName}`;
  const items = ur ? `${order.itemCount} آئٹم` : order.itemCount === 1 ? '1 item' : `${order.itemCount} items`;
  const body = ur
    ? `آرڈر ${order.pickupCode} · ${items} · ${total}۔ تصدیق کے لیے ٹیپ کریں۔`
    : `Order ${order.pickupCode} · ${items} · ${total}. Tap to confirm it.`;
  const data = { type: 'newOrder', orderId: order.id, restaurantId: order.restaurantId };
  return toPhone(device, title, body, data, 'new_orders', order.id);
}

/**
 * The rider's notification: what to collect and where to take it. The customer's name and phone
 * number are only in the app, as this can show on a locked screen.
 */
export function riderMessage(order, device) {
  const total = `Rs. ${Math.round(order.total).toLocaleString('en-US')}`;
  const ur = device.lang === 'ur';
  const title = ur ? `🛵 ${order.restaurantName} سے نئی ڈیلیوری` : `🛵 New delivery from ${order.restaurantName}`;
  const items = ur ? `${order.itemCount} آئٹم` : order.itemCount === 1 ? '1 item' : `${order.itemCount} items`;
  const ready = order.status === 'ready';
  const address = order.address.replace(/\s+/g, ' ').trim();
  const body = [
    `${ur ? 'آرڈر' : 'Order'} ${order.pickupCode} · ${items} · ${total}`,
    address && `📍 ${address.length > 150 ? `${address.slice(0, 149)}…` : address}`,
    ready ? (ur ? '✅ ابھی لے جانے کے لیے تیار' : '✅ Ready to collect now') : ur ? '⏳ تیار ہو رہا ہے' : '⏳ Being prepared',
    ur ? 'جواب دینے کے لیے ٹیپ کریں۔' : 'Tap to answer.',
  ].filter(Boolean).join('\n');
  return toPhone(device, title, body, { type: 'riderOrder', orderId: order.id }, 'rider_orders', `rider_${order.id}`);
}

function toPhone(device, title, body, data, channel, tag) {
  // The Java app draws the notification itself.
  if (device.app === 'java') {
    return { ...device.to, data: { ...data, title, body }, android: { priority: 'HIGH', ttl: '3600s' } };
  }
  return {
    ...device.to,
    notification: { title, body },
    data,
    android: {
      priority: 'HIGH',
      ttl: '3600s',
      notification: { channel_id: channel, tag, sound: 'default' },
    },
    apns: { headers: { 'apns-priority': '10' }, payload: { aps: { sound: 'default' } } },
  };
}

// ---- Orders ----

export function toOrder(doc) {
  return {
    id: doc.name.split('/').pop(),
    restaurantId: text(doc, 'restaurantId'),
    restaurantName: text(doc, 'restaurantName'),
    status: text(doc, 'status'),
    pickupCode: text(doc, 'pickupCode'),
    itemCount: number(doc, 'itemCount'),
    total: number(doc, 'total'),
    createdAt: time(doc, 'createdAt'),
    updatedAt: time(doc, 'updatedAt'),
    address: text(doc, 'deliveryAddress'),
    riderId: text(doc, 'riderId'),
    riderAnswered: [text(doc, 'riderAcceptedId'), text(doc, 'riderDeclinedId')].includes(text(doc, 'riderId')),
  };
}

/** A rider was just picked (or the food just got ready) and hasn't answered. */
export function waitsForRider(order, now) {
  return ['confirmed', 'ready'].includes(order.status) && Boolean(order.riderId) && !order.riderAnswered
    && now - order.updatedAt < MAX_ORDER_AGE_MS;
}

export function isFresh(order, now) {
  return order.status === 'sent' && Boolean(order.restaurantId) && now - order.createdAt < MAX_ORDER_AGE_MS;
}

function text(doc, field) {
  return doc.fields?.[field]?.stringValue || '';
}

function time(doc, field) {
  return Date.parse(doc.fields?.[field]?.timestampValue || '') || 0;
}

function number(doc, field) {
  const v = doc.fields?.[field];
  return Number(v?.integerValue ?? v?.doubleValue ?? 0);
}

// ---- Google ----

/** Null when the document doesn't exist (or, when creating, already does). */
async function firestore(env, method, path, body) {
  const { project } = await serviceAccount(env);
  const res = await fetch(
    `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents${path}`,
    {
      method,
      headers: { authorization: `Bearer ${await accessToken(env)}`, 'content-type': 'application/json' },
      body: body && JSON.stringify(body),
    },
  );
  if (res.status === 404 || res.status === 409) return null;
  if (!res.ok) throw new Error(`Firestore ${res.status}: ${(await res.text()).slice(0, 300)}`);
  return res.json();
}

async function serviceAccount(env) {
  if (!env.FIREBASE_KEY) throw new Error('The FIREBASE_KEY secret is missing');
  if (account?.source !== env.FIREBASE_KEY) {
    const k = JSON.parse(env.FIREBASE_KEY);
    const der = Uint8Array.from(atob(k.private_key.replace(/-----[^-]+-----|\s/g, '')), (c) => c.charCodeAt(0));
    const key = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, [
      'sign',
    ]);
    account = { source: env.FIREBASE_KEY, email: k.client_email, project: k.project_id, key };
    access = null;
  }
  return account;
}

async function accessToken(env) {
  const now = Date.now();
  const a = await serviceAccount(env);
  if (!access || access.until < now) {
    const iat = Math.floor(now / 1000);
    const claims = { iss: a.email, scope: SCOPES, aud: 'https://oauth2.googleapis.com/token', iat, exp: iat + 3600 };
    const unsigned = `${base64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }))}.${base64url(JSON.stringify(claims))}`;
    const signature = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', a.key, new TextEncoder().encode(unsigned));
    const jwt = `${unsigned}.${base64url(String.fromCharCode(...new Uint8Array(signature)))}`;
    const res = await fetch('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'content-type': 'application/x-www-form-urlencoded' },
      body: `grant_type=${encodeURIComponent('urn:ietf:params:oauth:grant-type:jwt-bearer')}&assertion=${jwt}`,
    });
    if (!res.ok) throw new Error(`Google sign-in ${res.status}`);
    access = { token: (await res.json()).access_token, until: now + 50 * 60 * 1000 };
  }
  return access.token;
}

function base64url(s) {
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

// ---- Requests ----

function tooMany(caller, now) {
  if (pings.size > 1000) pings.clear();
  const p = pings.get(caller);
  if (!p || now - p.since > 60000) {
    pings.set(caller, { since: now, count: 1 });
    return false;
  }
  return ++p.count > MAX_PINGS_PER_MINUTE;
}

function json(body, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });
}
