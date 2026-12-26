# Store privacy answers

Answers for the Google Play "Data safety" form and the App Store "App Privacy" section. The
only data leaving the device is Sentry crash and error reports, which players can turn off, and
bug reports they write themselves (ui/crash_reports.gd): no ads, accounts or purchases. Re-check these answers whenever that changes. The Android export needs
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
| App info and performance › Crash logs | Yes | No | Yes (off switch in Settings) | Analytics |
| App info and performance › Diagnostics | Yes | No | Yes (off switch in Settings) | Analytics |
| Device or other IDs (random installation ID) | Yes | No | Yes (off switch in Settings) | Analytics |
| Personal info › Email address (only in a bug report, if typed) | Yes | No | Yes | Developer communications |
| Messages › Other in-app messages (the text of a bug report) | Yes | No | Yes | Developer communications |

Processed ephemerally: No. Result shown on the store listing: "No data shared with third
parties" and the data types above under "Data collected".

Privacy policy URL (required): host `store/privacy-policy.md` and enter its public URL.

## App Store: App Privacy

| Question | Answer |
|---|---|
| Do you or your third-party partners collect data from this app? | Yes |
| Data types | Diagnostics › Crash Data, Performance Data, Other Diagnostic Data; Contact Info › Email Address and User Content › Customer Support (bug reports only) |
| Linked to the user's identity? | Diagnostics: No. Email address and bug report text: Yes, if an email is given |
| Used for tracking? | No |
| Purpose | App Functionality |

Result shown on the store listing: "Data Not Linked to You: Diagnostics" and "Data Linked to
You: Contact Info, User Content".

## Other Play Console declarations

| Declaration | Answer |
|---|---|
| Ads | No, my app does not contain ads |
| App access | All functionality is available without special access |
| Target audience | 18+ (the game has a playable casino with in-game money, and drug, alcohol, crime and relationship themes; see content-rating.md) |
| News app | No |
| Government app | No |
| Financial features | None |
| Health features | None (in-game illnesses are fiction) |
