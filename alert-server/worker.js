// City Food Cart: new-order alerts for restaurants (Cloudflare Worker, free plan).
//
// When a customer's order is saved in Firestore, this sends a push notification to the phones
// where that restaurant's owner is logged in, even if the app is closed there:
//   1. POST / {"orderId": "..."}  the customer's phone calls this right after saving an order;
//   2. every minute (Cron Trigger "* * * * *") it looks for orders nobody announced yet.
// Each order is announced once: OrderAlerts/{orderId} is created first, and only one run can.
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
    } catch (e) {
      console.error(`Order ${id}: ${e.message}`); // the next minute's check tries again
      return json({ ok: false }, 502);
    }
    // The same answer whether or not the order exists.
    return json({ ok: true });
  },

  async scheduled(event, env) {
    await checkNewOrders(env, Date.now());
  },
};

export async function checkNewOrders(env, now) {
  const rows = await firestore(env, 'POST', ':runQuery', {
    structuredQuery: {
      from: [{ collectionId: 'OrderRequests' }],
      where: {
        fieldFilter: {
          field: { fieldPath: 'createdAt' },
          op: 'GREATER_THAN',
          value: { timestampValue: new Date(now - LOOK_BACK_MS).toISOString() },
        },
      },
      orderBy: [{ field: { fieldPath: 'createdAt' }, direction: 'ASCENDING' }],
      limit: 30,
    },
  });
  let calls = 2;
  for (const row of rows || []) {
    // The free plan allows 50 calls per run, and one order can take 14 (10 phones). The rest wait
    // for the next minute.
    if (calls + 14 > 50) break;
    const order = row.document && toOrder(row.document);
    if (!order || !isFresh(order, now)) continue;
    try {
      calls += (await announce(env, order)) === 'already' ? 1 : 14;
    } catch (e) {
      calls += 14;
      console.error(`Order ${order.id}: ${e.message}`); // the others still go out
    }
  }
}

/** Sends the order to the restaurant's phones, once. */
export async function announce(env, order) {
  const claimed = await firestore(env, 'POST', `/OrderAlerts?documentId=${order.id}`, {
    fields: { at: { timestampValue: new Date().toISOString() }, restaurantId: { stringValue: order.restaurantId } },
  });
  if (!claimed) return 'already';
  try {
    const devices = await devicesOf(env, order.restaurantId);
    const results = await Promise.all(devices.map((d) => push(env, order, d)));
    if (results.length && !results.includes('sent') && results.includes('failed')) throw new Error('Nothing sent');
    console.log(`Order ${order.id}: ${results.length} phone(s), ${results.join(', ') || 'none registered'}`);
    return results.length ? 'sent' : 'no devices';
  } catch (e) {
    // Let the next check try again.
    await firestore(env, 'DELETE', `/OrderAlerts/${order.id}`).catch(() => {});
    throw e;
  }
}

/** Phones registered for the restaurant by its current owner (a former owner's phone is skipped). */
async function devicesOf(env, restaurantId) {
  const [restaurant, rows] = await Promise.all([
    firestore(env, 'GET', `/Restaurants/${encodeURIComponent(restaurantId)}?mask.fieldPaths=ownerEmail`),
    firestore(env, 'POST', ':runQuery', {
      structuredQuery: {
        from: [{ collectionId: 'OwnerDevices' }],
        where: {
          fieldFilter: { field: { fieldPath: 'restaurantId' }, op: 'EQUAL', value: { stringValue: restaurantId } },
        },
        limit: 10,
      },
    }),
  ]);
  const owner = restaurant && text(restaurant, 'ownerEmail').toLowerCase();
  if (!owner) return [];
  // The Flutter app gives a Firebase Installation ID, the Java app a registration token.
  const byAddress = new Map();
  for (const { document: d } of rows || []) {
    const address = d && (text(d, 'fid') || text(d, 'token'));
    if (!address || text(d, 'email') !== owner) continue;
    byAddress.set(address, {
      id: d.name.split('/').pop(),
      to: text(d, 'fid') ? { fid: address } : { token: address },
      app: text(d, 'app'),
      lang: text(d, 'lang'),
    });
  }
  return [...byAddress.values()];
}

async function push(env, order, device) {
  const { project } = await serviceAccount(env);
  const res = await fetch(`https://fcm.googleapis.com/v1/projects/${project}/messages:send`, {
    method: 'POST',
    headers: { authorization: `Bearer ${await accessToken(env)}`, 'content-type': 'application/json' },
    body: JSON.stringify({ message: message(order, device) }),
  });
  if (res.ok) return 'sent';
  const error = await res.text();
  // The app was removed or logged out there: forget that phone.
  if (res.status === 404 && error.includes('UNREGISTERED')) {
    await firestore(env, 'DELETE', `/OwnerDevices/${encodeURIComponent(device.id)}`).catch(() => {});
    return 'gone';
  }
  console.error(`Push ${res.status}: ${error.slice(0, 300)}`);
  return 'failed';
}

/** The notification. No customer name, phone or address: it can show on a locked screen. */
export function message(order, device) {
  const total = `Rs. ${Math.round(order.total).toLocaleString('en-US')}`;
  const ur = device.lang === 'ur';
  const title = ur ? `🧾 ${order.restaurantName} کے لیے نیا آرڈر` : `🧾 New order for ${order.restaurantName}`;
  const items = ur ? `${order.itemCount} آئٹم` : order.itemCount === 1 ? '1 item' : `${order.itemCount} items`;
  const body = ur
    ? `آرڈر ${order.pickupCode} · ${items} · ${total}۔ تصدیق کے لیے ٹیپ کریں۔`
    : `Order ${order.pickupCode} · ${items} · ${total}. Tap to confirm it.`;
  const data = { type: 'newOrder', orderId: order.id, restaurantId: order.restaurantId };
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
      notification: { channel_id: 'new_orders', tag: order.id, sound: 'default' },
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
    createdAt: Date.parse(doc.fields?.createdAt?.timestampValue || '') || 0,
  };
}

export function isFresh(order, now) {
  return order.status === 'sent' && Boolean(order.restaurantId) && now - order.createdAt < MAX_ORDER_AGE_MS;
}

function text(doc, field) {
  return doc.fields?.[field]?.stringValue || '';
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
