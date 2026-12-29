# ResQ — Neighborhood Community and Emergency Readiness

ResQ supports neighborhood coordination and emergency preparedness drills. The local preview stores test accounts, SOS reports, and community posts in Firebase emulators. The Android preview includes nearby text and SOS alerts with optional relay, plus on-device photo labeling. The browser preview uses sample scenarios for those device features. Call local emergency services for urgent help.

## Local mobile preview

For a signed APK that connects to your own Firebase project, follow the
[Android pilot setup and OpenAI secret instructions](PILOT_SETUP.md).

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

The [refinement and release checklist](REFINEMENT.md) covers the emergency Home,
responder authorization and two-phone testing. See the [privacy notice draft](PRIVACY_DRAFT.md)
for current data behavior and operator decisions.

### Echo text chat

Open the **AI** tab for Echo. In this workspace, the local model runs on the preview computer and answers follow-up questions. Echo labels generated replies **Local AI** and uses built-in **Local guidance** when the model cannot respond.

To restart the configured local model, run this in a terminal from the repository root.

```powershell
& 'build/echo-model/runtime/llama-server.exe' -m 'build/echo-model/qwen2.5-1.5b-instruct-q4_k_m.gguf' --host 127.0.0.1 --port 8086 --alias echo-local --ctx-size 8192 --parallel 1 --threads 4 --n-gpu-layers 0 --no-webui --cache-ram 0 --log-disable
```

In the terminal that starts the preview server, set `$env:RESQ_LOCAL_AI_MODEL = 'echo-local'` before running `node tool/serve_local_preview.cjs`. The generated `build/echo-model` directory contains the Windows x64 CPU release of [llama.cpp b8918](https://github.com/ggml-org/llama.cpp/releases/tag/b8918) and the [Qwen2.5 1.5B Instruct Q4_K_M weights](https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF).

For OpenAI replies, set `OPENAI_API_KEY` in the server environment before launch. `OPENAI_MODEL` can override the default `gpt-5.4-mini`. Turn on **Use OpenAI** in Echo to send fictional prompts to OpenAI. The preview server calls the Responses API and keeps the key out of the app.

For the Android debug preview, forward the chat server with `adb reverse tcp:8082 tcp:8082` while the local preview server is running.

### Neighborhood community

From the dashboard, open **Community**. Banjara Layout, Bengaluru is the starter feed. Select **Change neighborhood** to save another feed to your account. Use **New post** for an everyday update, neighborhood highlight, help request, or safety update. **Join** saves your volunteer membership for the selected neighborhood. A second signed-in demo account can select **I can help** on a request and withdraw its offer later. The author sees the offer count and can close a request. The safety view shows community posts alongside a shortcut to the SOS form. Community posts are visible to signed-in demo accounts that open the neighborhood.

**Nearby places** shows OpenStreetMap shops, groceries, clothing stores, pharmacies, food, and services near Banjara Layout by default. Select **Use my location** to search around a rounded GPS position. Positions are used for map search and aren’t written to Firestore. Map listings and neighbor safety updates may be incomplete or outdated.

The local preview uses Firebase Auth for sign-in and Firestore rules for ownership. Firestore stores the neighborhood feed, offers, and memberships. A change to the sign-in provider would also require reviewing how client accounts are authorized by Firestore.

### Android local debug preview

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
| Providers and automation | Echo text chat with a local model, built-in guidance, and a server-side OpenAI connection. Voice, smart scan, and broadcasts use sample scenarios. | Live OpenAI verification, credential restrictions, FCM, cleanup and backend logging. |
| App integration | Neighborhood updates, volunteer memberships, community offers, safety feed, nearby places, SOS, readiness, and opt-in nearby alert relay. | Three-phone radio validation and shared official broadcast records. |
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
