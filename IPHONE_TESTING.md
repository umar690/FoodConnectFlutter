# Testing FoodConnect on your iPhone (free, no Mac, no $99)

How it works: a free GitHub macOS machine builds the iPhone app (`FoodConnect.ipa`).
**Sideloadly** on your Windows PC signs it with your normal Apple ID and installs it over USB.

Limits of the free route:
- The app stops opening **7 days** after you install it. Install it again (step C) to get another 7 days; your data in the app is kept.
- A free Apple ID can have at most **3** sideloaded apps at a time.
- Only your own iPhone can use it. To share with others you need TestFlight (the $99 Apple Developer account).

---

## A. One-time setup on your Windows PC

1. **Install iTunes and iCloud from Apple's website.** Sideloadly needs Apple's iPhone drivers.
   - iTunes: https://www.apple.com/itunes/ → "Windows" → download the **64-bit installer from Apple** (if a Microsoft Store version is already installed and Sideloadly can't see your phone, uninstall it and use Apple's installer).
   - iCloud for Windows: https://support.apple.com/en-us/103232
   - Restart the PC after installing.
2. **Install Sideloadly** from its official site: https://sideloadly.io → Download for Windows → install.
3. **Connect the iPhone with a USB cable.** Unlock the phone and tap **Trust** → enter your iPhone passcode.
4. Open iTunes once and check that the iPhone icon appears (then you can close iTunes).

## B. One-time setup on your iPhone

1. **Turn on Developer Mode** (iOS 16 or newer). It only appears after the first sideload attempt, so do this after step C.4 if you don't see it yet:
   Settings → Privacy & Security → **Developer Mode** → On → Restart → after the restart tap **Turn On** and enter your passcode.

## C. Get the app and install it (repeat every 7 days)

1. **Download the latest build.** On GitHub open the FoodConnect repository → **Actions** tab → **iOS unsigned IPA** → the newest run with a green tick → under **Artifacts** click **FoodConnect-ipa**. It downloads a `.zip`.
   (To make a fresh build: Actions → iOS unsigned IPA → **Run workflow**. It takes about 15–25 minutes.)
2. **Unzip it.** Right-click the zip → Extract All. Inside is `FoodConnect.ipa`.
3. **Open Sideloadly.**
   - It should show your iPhone at the top (if not, re-plug the cable and unlock the phone).
   - Drag `FoodConnect.ipa` onto the big IPA icon.
   - **Apple account**: type your Apple ID email.
   - Click **Start**.
4. **Sign in.** Sideloadly asks for your Apple ID password, then the 2-factor code that appears on your iPhone. Type them into Sideloadly yourself.
   (Tip: you can create a second, free Apple ID just for sideloading if you prefer not to use your main one.)
5. Wait until Sideloadly says **Done**. The FoodConnect icon appears on the iPhone.
6. **Trust the app (first time only).** On the iPhone: Settings → General → **VPN & Device Management** → under "Developer App" tap your Apple ID → **Trust** → Trust.
7. If iOS asks for **Developer Mode**, do section B now, then open the app.
8. Open **FoodConnect**.

## D. Optional: automatic 7-day refresh

In Sideloadly, open **Advanced options** before clicking Start and tick **Automatic refresh** (and "Use Wi-Fi" if you want it to work without the cable). Sideloadly re-installs the app before it expires, as long as the PC is on with Sideloadly running and the iPhone is on the same Wi-Fi.

## Troubleshooting

| Problem | Fix |
|---|---|
| Sideloadly doesn't see the iPhone | Unlock the phone, tap Trust, use Apple's iTunes installer (not the Store one), try another cable/USB port. |
| "Maximum number of apps" | A free Apple ID allows 3 sideloaded apps: delete one you don't need from the iPhone and try again. |
| "Untrusted Developer" when opening | Step C.6. |
| App won't open after a week | The 7 days ran out: repeat section C (your data in the app is kept). |
| "Developer Mode required" | Section B. |
| Calling / WhatsApp buttons | They work on a real iPhone (they don't in simulators). |
