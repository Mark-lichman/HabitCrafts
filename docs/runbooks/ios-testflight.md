# Upload an iOS build to TestFlight

Plan 2026-12-26-two-trees-and-design-gaps, Task 1.5 (PIN-7, PIN-16, End state 14,
backstop row 1).

A manual workflow builds a signed release on a macOS runner and uploads it to TestFlight
under the old HabitCrafts app record. Before its first run, the operator does the
one-time hand steps below. No run can do them, because each needs the operator's Apple
developer account.

## Where the names live

This runbook restates no secret name and no bundle id, so neither can drift from its
source.

- **Secret names:** the `Needs:` block at the top of `.github/workflows/ios-testflight.yml`
  lists every GitHub secret the workflow reads, with what each one holds.
- **Bundle ids:** `ios/Runner.xcodeproj/project.pbxproj` holds the
  `PRODUCT_BUNDLE_IDENTIFIER` of each target. The app is the `Runner` target. The
  extension is the `ImageNotification` target. The workflow's `BUNDLE_ID` env value is the
  app record it uploads to.

## Hand steps

Do these once, in order. Steps 3 to 5 repeat only when a certificate or a profile expires.

1. **Create the App Store Connect API key.** In App Store Connect, open Users and Access,
   then Integrations, then App Store Connect API. Generate a team key with the App
   Manager role. Note its key id and the issuer id shown above the key list. Download
   the `.p8` file. Apple lets you download it once only.
2. **Register the extension App ID.** In the Apple developer portal, open Certificates,
   Identifiers & Profiles, then Identifiers. Check that the app's App ID exists and has
   the capabilities the Runner target's entitlements file asks for. Register an App ID
   for the extension under the same team, with the extension target's bundle id from
   `project.pbxproj`. Turn on no extra capability unless the target's entitlements ask
   for one.
3. **Export the distribution certificate.** Create an Apple Distribution certificate if
   the team has none. On a Mac, open Keychain Access, select the certificate with its
   private key, and export both as one `.p12` file with a password.
4. **Create and download both App Store profiles.** Under Profiles, create one App Store
   Connect distribution profile for the app's App ID and one for the extension's App ID.
   Pick the certificate from step 3 for both. Download both `.mobileprovision` files.
5. **Add the secrets.** In the GitHub repo, open Settings, then Secrets and variables,
   then Actions. Add one repository secret for each name in the workflow's `Needs:`
   block. Encode each file as base64 first, as that block says (on a Mac:
   `base64 -i <file> | pbcopy`). The team id is on the developer portal's Membership
   page. Delete the local `.p12`, `.p8` and profile copies once the secrets are saved.
   Never commit any of them.

## Run it

1. Merge to main first. The job skips a run on any other branch.
2. In GitHub, open Actions, then iOS TestFlight, then Run workflow on main.
3. The run picks the build name and build number by PIN-16 and prints both in its log
   and its summary. App Store Connect then processes the build before testers see it.

## When a run fails

- **A secret is not set:** the first step names it. Add it as in hand step 5.
- **A profile belongs to another team, lists devices, or names another bundle id:**
  the profile is the wrong kind. Make an App Store profile as in hand step 4.
- **No target has a bundle id:** a profile names an App ID that `project.pbxproj` does
  not use. Check hand steps 2 and 4 against the pointer section above.
- **The upload is refused for a used build number:** another upload took the number
  first. Run the workflow again. It reads the new highest build.
