# Store privacy answers

Answers for the Google Play "Data safety" form and the App Store "App Privacy" section. The
only data leaving the device is Sentry crash and error reports (ui/app_main_loop.gd): no ads,
accounts or purchases. Re-check these answers whenever that changes. The Android export needs
`permissions/internet=true` and the Gradle build (the Sentry addon requires it).

## Google Play: Data safety

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | Yes |
| Is all of the user data collected by your app encrypted in transit? | Yes |
| Do you provide a way for users to request that their data is deleted? | Yes (email the contact address in the privacy policy) |

Data types collected (none shared: Sentry is a service provider processing on our behalf):

| Data type | Collected | Shared | Optional | Purpose |
|---|---|---|---|---|
| App info and performance › Crash logs | Yes | No | No (required) | Analytics |
| App info and performance › Diagnostics | Yes | No | No (required) | Analytics |
| Device or other IDs (random installation ID) | Yes | No | No (required) | Analytics |

Processed ephemerally: No. Result shown on the store listing: "No data shared with third
parties" and the data types above under "Data collected".

Privacy policy URL (required): host `store/privacy-policy.md` and enter its public URL.

## App Store: App Privacy

| Question | Answer |
|---|---|
| Do you or your third-party partners collect data from this app? | Yes |
| Data types | Diagnostics › Crash Data, Performance Data, Other Diagnostic Data |
| Linked to the user's identity? | No |
| Used for tracking? | No |
| Purpose | App Functionality |

Result shown on the store listing: "Data Not Linked to You: Diagnostics".

## Other Play Console declarations

| Declaration | Answer |
|---|---|
| Ads | No, my app does not contain ads |
| App access | All functionality is available without special access |
| Target audience | 13+ (the game has crime, alcohol, gambling and relationship themes; see content-rating.md) |
| News app | No |
| Government app | No |
| Financial features | None |
| Health features | None (in-game illnesses are fiction) |
