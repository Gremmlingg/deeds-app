# deeds Mobile App (`at.deeds.app`)

[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Web%20%7C%20Desktop-green.svg)](https://flutter.dev)
[![Package](https://img.shields.io/badge/Package-at.deeds.app-orange.svg)](https://gitlab.com/Gremmlingg/deeds-app)
[![Website](https://img.shields.io/badge/Web%20Portal-deeds.at-blue.svg)](https://deeds.at)

An open-source cross-platform mobile client for **Android**, **iOS**, **Web**, and **Desktop** built with Flutter, interfacing seamlessly with the [deeds.at](https://deeds.at) PHP REST API.

Download the latest Android release directly at [deeds.at/download.php](https://deeds.at/download.php).

---

## 📱 Features

- **Authentication & Security**:
  - Secure login with **Bearer Token** authorization.
  - **Two-Factor Authentication (2FA)** support (6-digit TOTP authenticator app / backup recovery codes).
  - New user registration with dynamic captcha verification.
  - Session persistence and secure token storage.
- **Items & Classifieds Feed**:
  - Responsive items feed with dynamic category/superitem filter pills (Auto, Motorrad, LKW, etc.).
  - Fast search by title, description, and keywords.
  - Multi-image swipeable carousel viewer with thumbnail bar.
  - Upload items with **Camera** or **Photo Library** with automatic on-device compression ($\le 0.5\text{ MB}$).
  - Full author controls: publish, edit title/description/subitems, reorder or add/delete photos, and delete items.
- **Real-time Messaging & Chat**:
  - Conversation thread list with unread notification badges.
  - Interactive chat screen with message bubbles and embedded item previews.
  - Direct *"Message Author"* shortcut from any item detail page.
- **Profile, Languages & Personalization**:
  - User details, location, bio, item statistics, and account management.
  - Multi-language support: German (DE), English (EN), Bosnian/Croatian/Serbian (BA), and Chinese (CN).
  - **Dark / Light / System theme switcher** adapting seamlessly across all screens.
  - 2FA security status badge, password change, and profile picture upload.
  - GDPR-compliant upload archive export and account sign-out.

---

## 🛠️ Project Structure

```text
deeds-app/
├── pubspec.yaml                           # Flutter package metadata (deeds_app)
├── analysis_options.yaml                  # Lint rules
├── android/                               # Android native code (at.deeds.app)
│   ├── app/build.gradle.kts               # Application ID, signing & dependencies
│   └── app/src/main/kotlin/at/deeds/app/  # MainActivity with native share channel
├── ios/                                   # iOS native runner (at.deeds.app)
├── fastlane/metadata/android/             # F-Droid & store listings (EN/DE)
└── lib/
    ├── main.dart                          # App entry point, MultiProvider & Theme setup
    ├── config/
    │   └── api_config.dart                # Production & development API endpoints
    ├── models/
    │   ├── user.dart                      # User profile model
    │   ├── superitem.dart                 # Superitem & Subitem category models
    │   ├── item.dart                      # Item & ItemImage models
    │   └── message.dart                   # Message & Conversation models
    ├── services/
    │   ├── api_service.dart               # HTTP client with Bearer auth injection
    │   ├── auth_service.dart              # Login, Register, 2FA, Logout
    │   ├── item_service.dart              # Feed, upload, edit, reorder, delete
    │   ├── message_service.dart           # Threads, chat history, send message
    │   ├── share_service.dart             # Native share integration
    │   └── storage_service.dart           # Encrypted local storage for tokens & prefs
    ├── providers/
    │   ├── auth_provider.dart             # Authentication state management
    │   └── theme_provider.dart            # Light / Dark theme state management
    ├── screens/
    │   ├── splash_screen.dart             # Token check & route gateway
    │   ├── auth/
    │   │   ├── login_screen.dart          # Sign in & server URL configuration dialog
    │   │   ├── two_factor_screen.dart     # 2FA code verification
    │   │   └── register_screen.dart       # Account registration
    │   ├── home/
    │   │   └── home_screen.dart           # NavigationBar (Items, Upload, Messages, Profile)
    │   ├── items/
    │   │   ├── item_list_screen.dart      # Superitem chips, search, responsive grid
    │   │   ├── item_detail_screen.dart    # Image carousel, metadata, author contact
    │   │   ├── upload_item_screen.dart    # Multi-image picker, superitem selector
    │   │   ├── my_items_screen.dart       # User items management & filters
    │   │   └── edit_item_screen.dart      # Edit item title, desc, subitems & images
    │   ├── messages/
    │   │   ├── threads_screen.dart        # Conversation threads list
    │   │   └── chat_screen.dart           # Chat view with message composer
    │   └── profile/
    │       └── profile_screen.dart        # Account settings, 2FA status, theme toggle
    └── widgets/
        ├── superitem_chip.dart            # Themed superitem filter pill
        └── item_card.dart                 # Feed card with thumbnail & badges
```

---

## 🚀 Getting Started

### 1. Prerequisites
Ensure the Flutter SDK (3.0.0 or later) is installed on your development machine.
* [Download Flutter SDK](https://flutter.dev/docs/get-started/install)
* Verify setup:
  ```bash
  flutter doctor
  ```

### 2. Clone the Repository
```bash
git clone https://gitlab.com/Gremmlingg/deeds-app.git
cd deeds-app
flutter pub get
```

### 3. Backend API URL Configuration
The mobile app connects to the **deeds REST API**.

* **Production (Default)**:
  Out of the box, the app connects directly to the official production server:
  ```text
  https://deeds.at/api
  ```
  No configuration is required to use the production backend.

* **Switching Servers in the App (Login Screen)**:
  On the Login screen, tap the settings cog ⚙️ in the top-right corner to open the **Server Settings** dialog:
  - **deeds.at (Production)**: `https://deeds.at/api`
  - **Android Emulator (Local Dev)**: `http://10.0.2.2:8000/api` (connects to `localhost:8000` on your host PC)
  - **Real Phone (iOS & Android)**: Connect your phone to the same local Wi-Fi as your development machine and enter: `http://<your-computer-ip>:8000/api` (e.g. `http://192.168.1.150:8000/api`)

* **Compile-Time URL Override**:
  You can build or run the app with a custom API URL using `--dart-define`:
  ```bash
  flutter run --dart-define=API_URL=https://deeds.at/api
  ```

---

## 📲 Running & Building

### Run Locally (Debug Mode)
```bash
flutter run
```

### Run Unit & Widget Tests
```bash
flutter test
```

### Build Production Android APK
```bash
flutter build apk --release
```
The output APK will be placed at `build/app/outputs/flutter-apk/app-release.apk`.

### Build Production Android App Bundle (Google Play)
```bash
flutter build appbundle --release
```
The output App Bundle will be placed at `build/app/outputs/bundle/release/app-release.aab`.

---

## 🔒 Release Signing
To sign release builds, create `android/key.properties` (git-ignored) with your keystore credentials:
```properties
storePassword=<YOUR_STORE_PASSWORD>
keyPassword=<YOUR_KEY_PASSWORD>
keyAlias=<YOUR_KEY_ALIAS>
storeFile=/path/to/deeds-release.jks
```

---

## 📄 License

This project is open-source software licensed under the **GNU General Public License v3.0 (GPL-3.0)**.
See the [LICENSE](LICENSE) file for the full license text.
