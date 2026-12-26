# New-order alert server

Sends restaurants a push notification for each new order, and riders one when a restaurant picks them,
even when the app is closed there.
Runs free on Cloudflare Workers, with no bank card; Firebase stays on its free (Spark) plan.
Android phones only for now: iPhone needs a paid Apple Developer account.

## Set up (about 10 minutes, once)

**1. The server**
1. Sign up at https://dash.cloudflare.com/sign-up (choose the Free plan).
2. **Workers & Pages** > **Create** > start from the "Hello World" Worker. Name it `cityfoodcart-alerts` > **Deploy**.
3. **Edit code**: delete what's there, paste all of [worker.js](worker.js) > **Deploy**.

**2. The key (a secret: never send it to anyone or add it to this project)**
1. Firebase console > project settings > **Service accounts** > **Generate new private key**. A `.json` file downloads.
2. In Cloudflare, open the Worker > **Settings** > **Variables and Secrets** > **Add**. Type **Secret**, name
   `FIREBASE_KEY`, value: everything inside the `.json` file > **Deploy**.
3. Delete the downloaded `.json` file.

**3. The check every minute**
Worker > **Settings** > **Triggers** > **Add** > **Cron Triggers** > `* * * * *` > **Add**.

**4. Check it**
Open the Worker's address (`https://cityfoodcart-alerts.<your name>.workers.dev`). It should say `"keySet":true`.

**5. The apps**
Put that address in `AlertServer.url` (`lib/notifications/owner_push.dart`) and `OwnerPush.SERVER` (the Java
app), then update both apps. Riders' phones only register once it's there.

The Firestore rules must include `OwnerDevices` and `RiderDevices` (firestore.rules in the Java project).

## If alerts don't arrive
- Worker > **Logs** shows each order and any error. "none registered" means no owner's phone has
  opened the new app version since the rules were published.
- On the restaurant's phone: Profile > **New order alerts**.

## Tests
`test.html` runs `worker.js` against a pretend Firestore. GitHub runs it on every change.
