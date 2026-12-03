# Install Codenote on an iPad from Windows

## Read this first

The GitHub Actions artifact is an **unsigned IPA**. It cannot be installed by copying it to the iPad. A signing tool must sign it with **your own Apple ID** on **your own computer**.

Codenote does not include, request, or link to:

- enterprise certificates
- jailbreaks
- third-party Apple ID credentials
- provisioning profiles owned by someone else

You sign in yourself in the sideloading tool. Never send your Apple ID password or 2FA code to this repository or to anyone helping with the build.

## Requirements

- iPad running iPadOS 17.0 or later (deployment target).
- Windows 10/11 64-bit.
- A USB-C or Lightning cable.
- Apple's **Apple Devices** app (or iTunes) for Windows, for drivers/device communication.
- A free or paid Apple ID.
- The `.ipa` and `.sha256` files from the Actions artifact or GitHub Release.

## Recommended path: Sideloadly

Sideloadly is the most direct, widely used Windows tool for installing IPAs on iPad with a free Apple ID. It uses Apple's normal development-signing mechanism.

1. Install [Apple Devices](https://apps.microsoft.com/detail/9np83lwlpz9k) from Microsoft Store.
2. Download Sideloadly from its official site (`sideloadly.io`) and install it.
3. Verify the IPA hash on Windows:
   ```powershell
   Get-FileHash .\Codenote-1.0.0-<run>.ipa -Algorithm SHA256
   Get-Content .\Codenote-1.0.0-<run>.ipa.sha256
   ```
4. Connect the iPad, unlock it, and tap **Trust This Computer**.
5. Open Sideloadly. Drag the `.ipa` onto it.
6. Confirm the device and the **bundle ID** (`com.codenote.app`).
7. Enter your Apple ID in Sideloadly when prompted. Complete 2FA in Apple's flow. This happens locally in the signing tool.
8. Start signing/installation and wait for completion.
9. On iPad: **Settings → General → VPN & Device Management → Developer App** → trust your Apple ID profile.
10. If iPadOS asks: **Settings → Privacy & Security → Developer Mode → On**, then restart the iPad. Developer Mode is required by modern iPadOS for development-signed apps.
11. Open Codenote.

### Free Apple ID limits

| Limit | Meaning |
|---|---|
| 7-day signature | The app stops opening after 7 days until re-signed. |
| 3 sideloaded apps per device | Apple counts all apps signed by a free Apple ID. |
| ~10 App IDs per week | Repeated bundle-ID churn consumes App ID slots. |
| No app extensions | Codenote intentionally has none, avoiding extra App ID requirements. |

Routine: connect the iPad and re-sign with the **same bundle ID** before the 7 days expire. Avoid deleting the app; deleting it removes its local notes. Keep a Codenote backup `.zip` in Files.

## Applying updates

Sign and install the new IPA over the existing app with the **same bundle ID**. This normally preserves the app's data container. Always make a backup first from **Codenote → Settings → Back Up Library**, then save the `.zip` to Files or iCloud Drive.

If a signing tool forces a different bundle ID (for example because an ID is already registered), the app is treated as a different app and will not see the old data. Change the ID only before the first install, and keep it consistent afterwards.

## Alternative: iPASide (evaluation)

[iPASide](https://github.com/pwnapplehat/iPASide) is a credible MIT-licensed, open-source Windows sideloader. It uses `pymobiledevice3` and a Python signing engine, supports free Apple IDs, and its README documents end-to-end installs on physical iPhones.

**Important caveat for this project:** the iPASide README documents iPhones, not iPads. Its device layer is based on Apple's standard installation service, so iPad is likely to work, but the project does not claim iPad verification, and this project has not device-tested it. For that reason Sideloadly is the primary recommendation above.

If you prefer iPASide:

1. Install Apple Devices for USB support.
2. Install iPASide from its releases page; Windows SmartScreen may warn because it is unsigned — build from source if you prefer.
3. Sign in with your own Apple ID and complete 2FA.
4. Connect the iPad, unlock, and trust the computer.
5. Drag the Codenote `.ipa` into Sideload → Sideload.
6. Trust the developer profile on iPad and enable Developer Mode if requested.

Do not use iPASide's tweak-injection or jailbreak features for Codenote. They are unrelated to this app.

## Other tools

- **AltStore / SideStore**: workable with a free Apple ID, but iPad + Windows workflows are more involved. Codenote has no app extensions, so it avoids one common free-signing limitation.
- **Paid Apple Developer Program**: an optional paid account gives longer-lived development signing and more device slots. It is not required, and Codenote does not require App Store distribution.

## Security notes

- Never commit Apple ID credentials, app-specific passwords, 2FA codes, or certificates.
- If you use an app-specific password, revoke it after signing.
- Prefer a spare Apple ID if you want to keep your main account's app IDs separate.
- Only install the IPA if its SHA-256 matches the published checksum.
- Only install software you are entitled to run.

## Reporting install results

If installation fails, record:

- iPad model and iPadOS version
- Sideloading tool + version
- Exact error text
- Whether Developer Mode and the developer profile were enabled

Do not include Apple ID credentials or 2FA codes in a report.
