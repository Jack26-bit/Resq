# ResQ privacy notice draft

**Operator, contact details, effective date, release jurisdiction and public
account-deletion URL are pending.** This draft describes the local preview and
must be checked against the actual deployed configuration.

| Feature | Data and handling |
| --- | --- |
| Account and profile | Firebase Authentication assigns a user ID. Email and password are used for an email account. The preview also offers a demo guest. Firestore can store profile and family contact data for the owner. |
| Emergency reports | The device queues a report ID, account ID, time, category, description, and any selected approximate location and attachments. Firebase stores synced reports and attachment files. Report read access is limited to the owner and accounts with the trusted responder claim. Operators with backend access can process reports. |
| Permissions | Location is requested by SOS, sharing or nearby lookup when selected. Camera and microphone may be used during media capture, including video audio. There is no address-book import in the emergency card or share flow. |
| Trusted contact and sharing | The emergency card is stored on the device in local preferences. The sharing screen passes text and any selected location to the app selected by the user. That app handles recipient and delivery. |
| Neighborhood | Signed-in users can view neighborhood posts. Membership and offers include user identifiers and timestamps with scoped access. Avoid posting private addresses or incident details that identify individuals. |
| Maps and AI | Nearby lookup may send a search area to the map data provider used by the backend. Optional native map tiles use Google Maps. Echo prompts are sent to the configured preview backend and may be forwarded to OpenAI if configured. Do not include sensitive personal data in prompts. |
| Practice and nearby | Practice uses fictional on-screen data. Nearby emergency delivery is disabled in the supported preview. |

The operator must establish how long account data, posts, offers, reports,
attachments, receipts, deletion requests, logs and backups are retained, and
whether any items must be retained for legal or safety purposes. Expiring device
retries does not erase a report. A stored report can leave a minimal local
receipt. Local emulator data depends on how the emulators are started.

The local app can record a private account deletion request. It does not erase
data on submission. Before release, designate an operator and a public deletion
page, verify identity and ownership, and implement the deletion workflow for
Auth, account profiles, family subcollections, community data, reports,
receipts, attachment objects and applicable backups. Define how retained data
is explained, how local copies are cleared, and how users receive completion
confirmation. [Play account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111)
