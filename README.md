# ResQ — Neighborhood Community and Emergency Readiness

ResQ is a portfolio prototype for fictional training exercises. Do not rely on it in a real emergency. The local preview stores test accounts and SOS reports in Firebase emulators. Mesh relay, broadcasts, community offers and provider tools use sample scenarios.

## Local mobile preview

From the repository root, start the Firebase emulators. The example below uses Firebase CLI 14 with Java 17. Firebase CLI 15 requires Java 21.

```powershell
npm.cmd exec --yes --package firebase-tools@14.22.0 -- firebase emulators:start --project demo-resq-local --config firebase.rules-test.json --only auth,firestore,storage
```

In a second terminal, build and serve the preview.

```powershell
flutter pub get
flutter build web --dart-define=RESQ_LOCAL_PREVIEW=true --no-web-resources-cdn
node tool/serve_local_preview.cjs
```

Open [the phone-sized preview](http://localhost:8082/mobile) or [the full web app](http://localhost:8082/). Select **Open as demo guest** or create a test account using an `@example.test` address. Use fictional text and media in the SOS form. The Firebase data lives in the running emulator session.

### Android local debug preview (Phase 1 only)

Keep the above local Firebase emulator processes running. Do not use real
accounts or emergency data. The native preview is a separate debug application
(`com.example.resqnet_ai.localpreview`); it does not load `google-services.json`.
Accept Android SDK licenses and prepare an Android emulator or authorized test
device first. With exactly one test device connected:

```powershell
adb devices
adb reverse tcp:19099 tcp:19099
adb reverse tcp:18080 tcp:18080
adb reverse tcp:19199 tcp:19199
flutter build apk --debug --dart-define=RESQ_LOCAL_PREVIEW=true
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -n com.example.resqnet_ai.localpreview/com.example.resqnet_ai.MainActivity
```

If adb is not on PATH, use the SDK's platform-tools/adb.exe. Use `adb -s
<test-device-id>` if more than one device is connected. Reverse ports are
required for this build; Android cleartext traffic is allowed only for loopback
in debug. Do not enable the experimental hosted mode. The Android checkpoint
must verify auth restoration, offline SQLite queue survival across force-stop,
one server-confirmed report after reconnect, and cross-account denial before
claiming device support. Emulator rule and widget tests alone are not device
evidence.

### Firebase checklist status

| Area | Local preview coverage | Remaining work |
| --- | --- | --- |
| Project setup | Repository Firebase config lists `resq-51f7f`. The preview uses `demo-resq-local`. | Verify Firebase Console registration, billing and quotas. Android `google-services.json` was absent locally. |
| Authentication | Emulator email/password signup, sign-in, sign-out and account restoration. The UI creates a private profile. | Phone verification and managed user, responder and admin roles. |
| Firestore | Owner-scoped SOS outbox and report snapshots. Tests cover profile access and allowed responder status transitions. | Live collection review, index deployment, and end-to-end reconnect tests on devices. |
| Storage | SOS attachment path is wired to the emulator. Tests cover upload, retrieval, file-type restrictions and cross-account access. | Upload progress, interrupted upload recovery and a deletion policy. |
| Providers and automation | Sample screens for AI, voice, smart scan and broadcasts. | Provider backend, credential restrictions, FCM, cleanup and backend logging. |
| App integration | Dashboard, SOS form, reports, readiness, plus fictional mesh, community and incident workflows. | Real peer relay, shared community/broadcast records and two-device validation. |
| Release | Flutter web build, 10 Flutter tests, 13 outbox checks and four emulator tests passed locally. | Android APK, release signing, and Android device and permission testing. |

🌍 **Overview**
The project explores local SOS queuing, nearby sharing, and emergency coordination interfaces. The feature list below describes the project design. Use the local preview to see the flows available in this build.

## 🚨 Core Features

### 🔴 Panic-Ping (SOS System)
- One-tap emergency trigger
- Sends:
  - 📍 Location
  - 📸 Images / 🎥 Video
  - ⚠️ Emergency type (Medical, Fire, Structural, Trapped)
- AI-assisted detection (ML Kit)
- Works online + offline

### 📡 Offline Mesh Network
- Peer-to-peer communication (Nearby Connections)
- No internet required
- Forms a local emergency communication network

### 🧠 AI Assistance
- Smart object detection (ML Kit)
- Context-aware emergency guidance
- Voice + text interaction

### 🎙️ Voice Agent
- Hands-free emergency interaction
- Calm AI responses (ElevenLabs integration)
- Designed for panic scenarios

### 🗺️ Tactical Map System
- Online: Live maps & updates
- Offline: Grid-based fallback
- Shows:
  - Safe zones
  - Nearby responders
  - Active SOS signals

### ⚔️ Disaster & War Modes
- Predefined emergency protocols
- Optimized UI for high-risk environments

### 🤝 Community Response
- Peer-to-peer assistance
- Nearby responders
- Decentralized rescue coordination

## 📱 App Screens

- `/` → Signup / Login
- `/home` → Dashboard
- `/sos` → SOS Report
- `/map` → Tactical Map
- `/community` → Community Help
- `/local` → Local Incidents
- `/disaster` → Disaster Mode
- `/war` → War Mode
- `/mesh` → Offline Mesh Chat

## 🧠 Architecture

```text
            ┌────────────────────────────┐
            │        ResQ App UI         │
            │  (SOS, Map, Mesh, AI UI)   │
            └────────────┬───────────────┘
                         │
         ┌───────────────┼────────────────┐
         │               │                │
         ▼               ▼                ▼
 ┌────────────┐  ┌──────────────┐  ┌──────────────┐
 │ ML Kit AI  │  │ Mesh Network │  │ Voice Agent  │
 │ Detection  │  │ (P2P Nearby) │  │ (ElevenLabs) │
 └────────────┘  └──────────────┘  └──────────────┘
         │               │                │
         └───────┬───────┴───────┬────────┘
                 ▼               ▼
          ┌──────────────┐  ┌──────────────┐
          │ Firebase     │  │ Google Cloud │
          │ Firestore    │  │ APIs         │
          │ Auth + FCM   │  │ Maps/Weather │
          └──────────────┘  └──────────────┘
```

## 🚀 Tech Stack

- **Frontend:** Flutter
- **Backend:** Firebase (Firestore, Auth, FCM)
- **AI:** OpenAI Responses API, local Echo model, and ML Kit utilities
- **Voice AI:** ElevenLabs
- **Connectivity:** Nearby Connections (P2P Mesh)
- **APIs:** Google Maps, Weather, Solar

## ⚙️ How to Run the Project

### 1️⃣ Install Dependencies

```bash
flutter pub get
```

### 2️⃣ Run the App

```bash
flutter devices

flutter run -d chrome
flutter run -d emulator-5554
flutter run -d iPhone
```

### 3️⃣ Build APK (IMPORTANT)

```bash
flutter build apk --release
```

📦 Output file:

```text
build/app/outputs/flutter-apk/app-release.apk
```

👉 Use this APK for:
- Demo submission
- Judge testing
- Direct installation

### 4️⃣ Run Web Version (Optional)

```bash
flutter build web
cd build/web
python3 -m http.server 8080
```

Open:

```text
http://localhost:8080
```

## 📦 Dependencies

- `google_fonts`
- `flutter_animate`
- `google_maps_flutter`
- `firebase_core`
- `nearby_connections`
- `cryptography`
- `uuid`
- `shared_preferences`

## 🌐 Connectivity Behavior

| Feature | Online | Offline |
|---|---|---|
| SOS | Cloud sync | Mesh broadcast |
| AI | Advanced | Basic/local |
| Maps | Full maps | Grid fallback |
| Communication | Internet | P2P |

## 🎨 Design System

- **Background:** `#131313`
- **Primary:** `#FFFFFF`
- **Accent:** Cyan / Teal
- **Error:** `#FFB4AB`
- **Fonts:**
  - SpaceGrotesk (Headlines)
  - Inter (Body)

## 🏆 Why ResQ Stands Out

- Works without internet
- Real-time Panic-Ping emergency system
- Combines AI + Voice + Mesh Networking
- Built using Google technologies
- Designed for real disaster survival

## ⚠️ Disclaimer

ResQ provides AI-assisted guidance and emergency communication tools.  
Always follow official emergency services when available.

## 🧠 Tagline

“Intelligence that survives.”
