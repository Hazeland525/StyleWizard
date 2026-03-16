# STYLE WIZARD
### AI-Powered Live Style Advisor · Built for Google Gemini Hackathon 2026

---

## 📱 What is Style Wizard?

Style Wizard is a real-time AI personal stylist that lives in your phone. You hold it up, talk to it like a friend, point it at your wardrobe, and it builds complete outfits tailored to your event — then renders a virtual try-on of you wearing those looks.

No more standing in front of your closet wondering what to wear.

---

## ✨ Features

| Feature | Description |
|---|---|
| **Live AI Conversation** | Talk to your stylist in real time through the front camera. Gemini sees you and hears you simultaneously. |
| **Clothing Detection** | Point the back camera at any outfit. Tap the scan button — Gemini identifies each garment and pins a label to it. Tap `+` to add items to your selection. |
| **Mix & Match Rules Engine** | A built-in rule engine deduplicates conflicting categories, respects matching sets, resolves layering order, and checks color harmony before generating any look. |
| **Virtual Try-On (Multi-Look)** | Generates 2–3 distinct outfit combinations using your preset user photo + selected garments, rendered by Gemini's image generation model. Swipe to compare, save what you love. |
| **Occasion-Aware Styling** | The AI parses your conversation for occasion keywords ("rooftop party", "office meeting", "beach vacation") and adapts both its commentary and the try-on background accordingly. |
| **OOTD Gallery & Closet** | Saved looks appear in a personal gallery. Every item you tag goes into your digital closet, with preset preview images. |

---

## 🏗️ Architecture

```
┌────────────────────────────────────────────────────────────────┐
│                        Flutter App (iOS)                       │
│                                                                │
│  ┌──────────────┐   ┌──────────────┐   ┌───────────────────┐  │
│  │ Front Camera │   │ Back Camera  │   │  Virtual Try-On   │  │
│  │  (Live Feed) │   │ (Freeze +    │   │  Screen           │  │
│  │              │   │  Detect)     │   │                   │  │
│  └──────┬───────┘   └──────┬───────┘   └────────┬──────────┘  │
│         │                  │                    │              │
│         ▼                  ▼                    ▼              │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │                    AppProvider (ChangeNotifier)          │  │
│  │  • Session state    • Mix & Match rules                  │  │
│  │  • Audio stream     • Look subset generation             │  │
│  │  • Occasion parser  • Save / Closet management           │  │
│  └───────────┬──────────────────────┬───────────────────────┘  │
│              │                      │                          │
│     ┌────────▼────────┐    ┌────────▼────────┐                 │
│     │ GeminiLive      │    │  Firebase AI    │                 │
│     │ Service         │    │  (Direct calls) │                 │
│     └────────┬────────┘    └────────┬────────┘                 │
└──────────────┼──────────────────────┼─────────────────────────┘
               │                      │
               ▼                      ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Google Cloud / Firebase AI Logic              │
│                                                                  │
│  ┌─────────────────────────────┐  ┌──────────────────────────┐  │
│  │  Vertex AI                  │  │  Google AI (Dev API)     │  │
│  │                             │  │                          │  │
│  │  gemini-live-2.5-flash-     │  │  gemini-2.5-flash        │  │
│  │  native-audio               │  │  → Clothing detection    │  │
│  │  → Real-time voice + vision │  │    (bounding boxes +     │  │
│  │    conversation             │  │     label JSON)          │  │
│  │                             │  │                          │  │
│  │                             │  │  gemini-3.1-flash-image- │  │
│  │                             │  │  preview ("Nano Banana") │  │
│  │                             │  │  → Virtual try-on image  │  │
│  │                             │  │    generation            │  │
│  └─────────────────────────────┘  └──────────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘

Audio path (separate from API calls):
  Phone mic → PCM 16-bit 16kHz → GeminiLiveService → Vertex AI
  Vertex AI → PCM 24kHz chunks → AudioOutput (flutter_soloud) → Speaker
```

---

## 🛠️ Technologies Used

### Google Cloud & AI
| Service | Model / API | Usage |
|---|---|---|
| **Vertex AI via Firebase AI Logic** | `gemini-live-2.5-flash-native-audio` | Real-time bidirectional voice + vision conversation |
| **Google AI via Firebase AI Logic** | `gemini-2.5-flash` | Frame-level clothing detection (JSON bounding boxes) |
| **Google AI via Firebase AI Logic** | `gemini-3.1-flash-image-preview` | Image-in → image-out virtual try-on ("Nano Banana") |

### Flutter / Dart
| Package | Purpose |
|---|---|
| `firebase_ai ^3.9.0` | Firebase AI Logic SDK — gateway to all Gemini models |
| `firebase_core ^4.5.0` | Firebase app initialization |
| `camera ^0.11.0` | Front + back camera preview, freeze-frame capture |
| `record ^6.2.0` | Real-time PCM microphone streaming to Gemini |
| `flutter_soloud ^3.1.6` | Low-latency PCM audio playback for Gemini voice output |
| `provider ^6.1.2` | App-wide state management (`AppProvider` / `ChangeNotifier`) |
| `google_fonts ^6.2.1` | Instrument Sans typeface |
| `http ^1.2.2` | Supplementary REST calls |

### Native iOS
| Component | Purpose |
|---|---|
| `AVFoundation / AVAudioSession` | Hardware-level audio session configuration |
| `FlutterMethodChannel` | Dart ↔ Swift bridge for audio session control |

### Data
- **Preset clothing dataset**: ~20 garment images stored as Flutter assets under `assets/clothes/`, each with metadata (category, colors, tags, matching-set ID) defined in `lib/data/preset_clothes.dart`.
- **Preset user photos**: `assets/user/full_body.jpg` and `assets/user/face.jpg` are used as reference images for virtual try-on identity preservation.
- **User profile descriptor**: `lib/data/user_profile.dart` stores textual appearance descriptors (skin tone, height, build) injected into try-on prompts to improve consistency.

---

## 🔗 Code Repository

**GitHub**: https://github.com/Hazeland525/StyleWizard

### Proof of Google Cloud Deployment

The app connects directly to Vertex AI and Google AI through Firebase AI Logic. Key code references:

- **Vertex AI (Gemini Live)**: [`lib/services/gemini_live_service.dart`](lib/services/gemini_live_service.dart)
  ```dart
  // Primary: Vertex AI
  ai.FirebaseAI.vertexAI().liveGenerativeModel(
    model: 'gemini-live-2.5-flash-native-audio', ...
  )
  // Fallback: Google AI
  ai.FirebaseAI.googleAI().liveGenerativeModel(
    model: 'gemini-2.5-flash-native-audio-preview-12-2025', ...
  )
  ```

- **Google AI (Detection + Try-On)**: [`lib/services/app_provider.dart`](lib/services/app_provider.dart)
  ```dart
  // Object detection
  final model = ai.FirebaseAI.googleAI()
      .generativeModel(model: 'gemini-2.5-flash');

  // Virtual try-on image generation ("Nano Banana")
  final model = ai.FirebaseAI.googleAI().generativeModel(
    model: 'gemini-3.1-flash-image-preview',
    generationConfig: ai.GenerationConfig(
      responseModalities: [ResponseModalities.image, ResponseModalities.text],
    ),
  );
  ```

All API traffic routes through Firebase AI Logic → Google Cloud. No separate backend server is required.

---

## 🚀 Spin-Up Instructions

### Prerequisites
- Flutter SDK `^3.5.0` — [install guide](https://docs.flutter.dev/get-started/install)
- Xcode 15+ (for iOS deployment)
- A Firebase project with **Firebase AI Logic** (Vertex AI) enabled
- A physical iOS device (Gemini Live audio requires a real mic/speaker)
- A Google account with Vertex AI API enabled in Google Cloud Console

### 1. Clone the repo
```bash
git clone https://github.com/Hazeland525/StyleWizard.git
cd stylecast
```

### 2. Firebase setup

> **Security note:** The following files are intentionally **not committed** to this repository because they contain API keys and project credentials:
> - `lib/firebase_options.dart`
> - `ios/Runner/GoogleService-Info.plist`
> - `android/app/google-services.json`
>
> You must generate them yourself using the steps below.

```bash
# Install the Firebase CLI if you haven't
npm install -g firebase-tools
firebase login

# Install FlutterFire CLI
dart pub global activate flutterfire_cli

# Configure — point to your own Firebase project when prompted.
# This regenerates lib/firebase_options.dart, GoogleService-Info.plist,
# and google-services.json automatically.
flutterfire configure
```

Make sure the Firebase project you select has **Firebase AI Logic** enabled (you can do this in the Firebase console under *Build → AI Logic*). The app will not connect to Gemini without it.

### 3. Enable APIs in Google Cloud Console
In your Firebase project's linked GCP project, enable:
- **Vertex AI API**
- **Firebase AI Logic API** (formerly Firebase ML)

### 4. Add clothing assets *(optional — app ships with placeholder data)*
Drop your garment JPEG/PNG files into `assets/clothes/` and register them in `lib/data/preset_clothes.dart` following the existing examples.

### 5. Add user photos *(optional)*
Replace `assets/user/full_body.jpg` and `assets/user/face.jpg` with your own full-body and face photos for personalised try-on results. Update `lib/data/user_profile.dart` with matching descriptors.

### 6. Add the Canela Condensed font *(required for full UI)*
Place `CanelaCondensed-LightItalic-Trial.otf` into `assets/fonts/`. The font is a trial weight from Cala Type — download it from their website.

### 7. Install dependencies and run
```bash
flutter pub get
cd ios && pod install && cd ..
flutter run -d <your_device_id>
```
To find your device ID: `flutter devices`

---

## 📐 Data Sources

| Source | What it provides |
|---|---|
| **Gemini Live 2.5 Flash Native Audio** | Real-time AI stylist voice + vision |
| **Gemini 2.5 Flash** | Clothing detection bounding boxes (JSON output) |
| **Gemini 3.1 Flash Image Preview** | Virtual try-on image synthesis |
| **Preset clothing dataset** | ~20 hand-curated garment images with metadata tags |
| **Preset user photos** | Reference images for identity-preserving try-on generation |

---

## 💡 Findings & Learnings

**1. Gemini Live is genuinely magical — but fragile at the edges.**
Getting bidirectional audio to work (mic → Gemini → speaker, simultaneously) required careful stream lifecycle management. The `flutter_soloud` package was the only option that could handle real-time raw PCM playback without latency spikes. We learned that SoLoud's internal stream dies after ~500ms of silence, requiring active "keep-alive" padding between AI speech turns.

**2. Vision-language models hallucinate spatial coordinates.**
When prompting Gemini 2.5 Flash to return clothing bounding boxes as JSON, the model frequently returned malformed JSON, truncated numbers, or nested arrays. We built a multi-pass regex parser that handles all known failure modes, gracefully degrading to a centre-point pin if box data is unusable.

**3. Image generation identity preservation is hard.**
Getting `gemini-3.1-flash-image-preview` ("Nano Banana") to maintain consistent skin tone and facial features across generated looks required: (a) injecting the user's face as a second input image alongside the full-body photo, and (b) embedding textual appearance descriptors in the prompt (`UserProfile.toPromptString()`). Even then, variation exists — which we frame as creative styling rather than a bug.

**4. Sequential image chaining works better than single-prompt multi-garment.**
Rather than asking the model to composite all garments in one shot, we build outfit "subsets" (2–3 looks, each with a different garment combination) and generate each independently. This produces far more coherent results than trying to layer everything at once.

**5. No backend needed.**
Because Firebase AI Logic proxies all Gemini API calls from the Flutter client, we shipped the entire app — including real-time voice, computer vision, and image generation — with zero server infrastructure. This simplifies deployment, reduces latency, and eliminates a whole category of production ops concerns.

**6. Occasion parsing from conversation is more natural than a form.**
Instead of asking users to fill in an event field, we parse the AI transcript for occasion keywords (party, brunch, office, beach, etc.) using a simple string-matching approach. It works surprisingly well and keeps the onboarding flow feeling like a real conversation.

---

## 📁 Project Structure

```
stylecast/
├── lib/
│   ├── data/
│   │   ├── preset_clothes.dart     # Clothing dataset (20 items)
│   │   └── user_profile.dart       # User appearance descriptors
│   ├── models/
│   │   └── app_models.dart         # DetectedItem, SavedLook, ClosetItem, ...
│   ├── screens/
│   │   ├── landing_screen.dart     # Onboarding / branding
│   │   ├── live_session_screen.dart # Front camera + Gemini Live UI
│   │   ├── back_camera_screen.dart  # Back camera + detection UI
│   │   ├── virtual_tryon_screen.dart # Multi-look try-on + save
│   │   └── ootd_closet_screen.dart  # Gallery + closet
│   ├── services/
│   │   ├── app_provider.dart        # Central state + all AI orchestration
│   │   ├── gemini_live_service.dart # Vertex AI Live session wrapper
│   │   └── audio_session_service.dart # iOS AVAudioSession bridge
│   ├── theme/
│   │   └── app_theme.dart          # Dark theme, gold/magenta accent palette
│   └── utils/
│       └── audio_output.dart       # flutter_soloud PCM playback
├── ios/
│   └── Runner/
│       └── AppDelegate.swift        # FlutterMethodChannel + AVAudioSession
├── assets/
│   ├── clothes/                     # Preset garment images
│   ├── user/                        # full_body.jpg + face.jpg
│   └── fonts/                       # CanelaCondensed-LightItalic-Trial.otf
└── pubspec.yaml
```

---

## 👥 Team

Built at the **Google Gemini Hackathon 2026**.

---

*Style Wizard — because getting dressed should be the easiest part of your day.*
