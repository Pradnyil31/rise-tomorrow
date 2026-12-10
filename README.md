<div align="center">

<img src="assets/images/app_logo.jpg" alt="Rise Tomorrow Logo" width="110" style="border-radius: 20px;" />

# Rise Tomorrow

**Build a Better Version of You**

[![Flutter](https://img.shields.io/badge/Flutter-3.6.0%2B-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.6.0%2B-0175C2?style=for-the-badge&logo=dart&logoColor=white)](https://dart.dev)
[![Firebase](https://img.shields.io/badge/Firebase-Firestore%20%7C%20Auth%20%7C%20FCM-FFCA28?style=for-the-badge&logo=firebase&logoColor=black)](https://firebase.google.com)
[![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://www.android.com)

*A productivity app built with Flutter and native Android services that combines task management, focus timers, analytics, and scheduled app blocking.*

</div>

---

## ✨ Key Features

| Feature | Description |
| :--- | :--- |
| **📋 Task Management** | Organize daily tasks with priorities, tags, and subtasks, synced across devices with Cloud Firestore. |
| **⏱️ Focus Timers** | Switch between **Countdown**, **Stopwatch**, and **Pomodoro** modes with automatic session logging. |
| **📊 Analytics & Streaks** | Track daily focus totals, consecutive streaks, and weekly productivity trends. |
| **🛡️ Native App Blocker** | Block distracting Android apps using a native Kotlin Foreground Service, `AlarmManager`, and overlay screen. |
| **📅 Scheduled Blocking** | Configure custom days and time windows for automatic background blocking via `WorkManager` and exact alarms. |
| **🎨 Modern Dark UI** | Material 3 dark theme with smooth animations and Riverpod state management. |

---

## 🛠️ Tech Stack

| Layer | Technologies |
| :--- | :--- |
| **Frontend** | Flutter (`sdk: ^3.6.0`), Material 3, `go_router`, `fl_chart` |
| **State Management** | Riverpod (`flutter_riverpod`) |
| **Backend & Cloud** | Firebase Auth, Cloud Firestore, Cloud Messaging (FCM), Analytics, Crashlytics |
| **Local Storage** | Hive (`hive_flutter`), `shared_preferences`, `flutter_secure_storage` |
| **Native Android** | Kotlin (Foreground Service, `AlarmManager`, `WorkManager`, `MethodChannel`) |

---

## ⚙️ Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) `3.6.0+`
- [Android Studio](https://developer.android.com/studio) & Android SDK tools
- A configured Firebase project (Auth, Firestore, FCM, Analytics)

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/Pradnyil31/rise-tomorrow.git
   cd rise_tomorrow
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Add Firebase configuration** *(gitignored)*
   - Place `google-services.json` in `android/app/`
   - Generate `lib/firebase_options.dart` using `flutterfire configure`
   - *(Optional for iOS)* Place `GoogleService-Info.plist` in `ios/Runner/`

4. **Run the app**
   ```bash
   flutter run
   ```

5. **Run tests & build release APK**
   ```bash
   flutter test
   flutter build apk --release
   ```

---

## 📱 Android Permissions

To use the **App Blocker** on Android, grant the following permissions on first launch:

| Permission | Purpose |
| :--- | :--- |
| **Notifications** | Foreground service status & timer alerts |
| **Usage Access** (`PACKAGE_USAGE_STATS`) | Detect the currently active app |
| **Display Over Other Apps** (`SYSTEM_ALERT_WINDOW`) | Show the block overlay screen |
| **Exact Alarms** (`SCHEDULE_EXACT_ALARM`) | Trigger scheduled blocking windows on time |

---

## 📁 Project Structure

```text
rise_tomorrow/
├── android/                  # Native Android Kotlin services, receivers, & manifest
├── assets/                   # Audio & image assets
├── lib/
│   ├── config/               # Routes & theme configuration
│   ├── models/               # Data models
│   ├── providers/            # Riverpod state providers
│   ├── screens/              # App screens (home, timer, tasks, app_blocker, analytics, settings)
│   ├── services/             # Firebase, timer, notification, export, & app-blocking services
│   └── widgets/              # Reusable UI components
├── test/                     # Unit & widget tests
├── firebase.json             # Firebase CLI configuration
├── firestore.rules           # Firestore security rules
└── firestore.indexes.json    # Firestore composite indexes
```

---

<div align="center">

*Rise Tomorrow — Build a Better Version of You*

</div>
