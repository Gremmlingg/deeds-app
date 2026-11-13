# UserPortal Mobile App (Flutter)

A cross-platform mobile application for **iOS**, **Android**, **Web**, and **Desktop** built with Flutter, interfacing seamlessly with the UserPortal PHP REST API.

---

## 📱 Features

- **Authentication & Security**:
  - Secure login with **Bearer Token** authorization.
  - **Two-Factor Authentication (2FA)** support (6-digit TOTP / backup recovery codes).
  - New user registration.
- **Items & Media**:
  - Responsive items feed with dynamic superitem filter cards (Car, Motorbike, Truck, etc.).
  - Search items by title and keyword.
  - Multi-image carousel viewer (up to dynamic maximum images per item).
  - Upload new items using **Camera** or **Photo Library** with automatic size optimization ($\le 0.5\text{ MB}$).
- **Messaging & Real-time Chat**:
  - Conversation thread list with unread notification badges.
  - Chat screen with message bubbles and embedded item previews.
  - Direct *"Message Author"* shortcut from any item.
- **Profile & Personalization**:
  - User details, location, bio, and total items count.
  - **Dark / Light theme switcher** that adapts across the entire app.
  - 2FA security status badge.
  - Seamless Sign Out.

---

## 🛠️ Project Structure

```text
userportal_mobile/
├── pubspec.yaml
├── analysis_options.yaml
└── lib/
    ├── main.dart                          # App entry point, MultiProvider & Theme setup
    ├── config/
    │   └── api_config.dart                # Base URL & endpoint routes
    ├── models/
    │   ├── user.dart                      # User profile model
    │   ├── superitem.dart                 # Superitem & Subitem models
    │   ├── item.dart                      # Item & ItemImage models
    │   └── message.dart                   # Message & Conversation models
    ├── services/
    │   ├── api_service.dart               # HTTP client with Bearer auth injection
    │   ├── auth_service.dart              # Login, Register, 2FA, Logout
    │   ├── item_service.dart              # Feed, upload, edit, reorder, delete
    │   ├── message_service.dart           # Threads, chat history, send message
    │   └── storage_service.dart           # Local storage for tokens & preferences
    ├── providers/
    │   ├── auth_provider.dart             # Authentication state management
    │   └── theme_provider.dart            # Light / Dark theme state management
    ├── screens/
    │   ├── splash_screen.dart             # Token check & route gateway
    │   ├── auth/
    │   │   ├── login_screen.dart          # Sign in & server URL configuration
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

## 🚀 Running the App

### 1. Prerequisites
Make sure the Flutter SDK is installed on your computer. If you haven't installed Flutter yet:
* [Download Flutter SDK](https://flutter.dev/docs/get-started/install)

### 2. Configure Backend API URL
By default, the app connects to `http://localhost/api`.
* **Android Emulator**: In the Login screen, tap the settings icon (top-right) and set the URL to:
  `http://10.0.2.2/api`
* **Real Phone (iOS / Android)**: Set the URL to your computer's local Wi-Fi IP:
  `http://192.168.1.xxx/api`

### 3. Run the App
```bash
cd userportal_mobile
flutter pub get
flutter run
```

---

## 📄 License

This project is licensed under the GNU General Public License v3.0 (GPL-3.0) - see the [LICENSE](LICENSE) file for details.
