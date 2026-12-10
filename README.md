# Rise Tomorrow

**Build a Better Version of You**

![Flutter](https://img.shields.io/badge/Flutter-3.6.0%2B-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.6.0%2B-0175C2?logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Firestore%20%7C%20Auth%20%7C%20FCM-FFCA28?logo=firebase&logoColor=black)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)

Rise Tomorrow is a productivity application designed to blend task management, deep focus tracking, and native Android app blocking into a cohesive daily workflow. Built with Flutter and integrated with Android-native foreground and alarm/schedule services, it helps you stay focused and track your progress.

---

## 🚀 Key Features

* **Advanced Task Management**
  * Organize your day with high-priority flagging, tagging, and multi-step subtasks.
  * Synced instantly across devices using Firebase Firestore.
* **Intelligent Focus Timers**
  * Choose between classic Countdown intervals, continuous Stopwatches, or a fully automated Pomodoro sequence.
  * **Analytics Engine:** Timers automatically log completions to Firebase, computing daily totals, consecutive streaks, and weekly focus trends. 
* **Native App Blocking (Android)**
  * Take back your time by preventing access to distracting installed applications.
  * Powered by a native Kotlin Foreground Service and Device Accessibility/Overlay configurations.
  * **Scheduled Blocking:** Define custom schedules (days and hours) to automatically trigger App Blocking in the background using `WorkManager`, regardless of whether the app is open.
* **Modern UI Architecture**
  * Beautiful dark mode designs with glassmorphic elements and buttery smooth micro-animations.
  * Implemented with cutting-edge state management (`flutter_riverpod`).

---

## 🛠 Tech Stack

* **Frontend:** Flutter (`sdk: ^3.6.0`, Material 3 architecture)
* **Backend:** Firebase (Authentication, Firestore, Cloud Messaging, Analytics, Crashlytics)
* **State Management:** Riverpod (`flutter_riverpod`)
* **Local Storage:** Hive (`hive_flutter`) and Secure Storage
* **Native Android:** Kotlin (Foreground Services, MethodChannels, WorkManager)

---

## ⚙️ Project Setup

### Prerequisites
1. Install [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.6.0+)
2. Install [Android Studio](https://developer.android.com/studio) and SDK tools.
3. Have a Firebase project configured with Firestore, Auth, and Analytics rules established. 

### Local Run 

1. **Clone the repository:**
   ```bash
   git clone https://github.com/Pradnyil31/rise-tomorrow.git
   cd rise_tomorrow
   ```

2. **Retrieve dependencies:**
   ```bash
   flutter pub get
   ```

3. **Provide Firebase Configuration:**
   Firebase configuration files are gitignored. Before building, add your own:
   * Drop your `google-services.json` into `android/app/`
   * Generate `lib/firebase_options.dart` via `flutterfire configure` (or provide your own)
   * *(Optional, for iOS)* Include `GoogleService-Info.plist` in `ios/Runner/`

4. **Run the App:**
   ```bash
   flutter run
   ```

5. **Run Tests & Build Release APK:**
   ```bash
   flutter test
   flutter build apk --release
   ```

### 📱 Android Permissions Note
If compiling for Android and testing the **App Blocker**, grant the following permissions in Settings upon first launch:
- Notification Permissions
- Usage Data Access (`PACKAGE_USAGE_STATS`)
- Display over other apps (`SYSTEM_ALERT_WINDOW`)
- Exact Alarms (`SCHEDULE_EXACT_ALARM`) for scheduled blocking

---

## 📁 Project Structure

```text
rise_tomorrow/
├── android/                  # Native Android Kotlin services (AppBlockerForegroundService, AlarmReceiver, etc.)
├── assets/                   # Audio & image assets
├── lib/
│   ├── config/               # Routes & theme configuration
│   ├── models/               # Data models
│   ├── providers/            # Riverpod state providers
│   ├── screens/              # App screens (home, timer, tasks, app_blocker, analytics, settings, etc.)
│   ├── services/             # Firebase, timer, notification, export, and app-blocking services
│   └── widgets/              # Reusable UI components
├── test/                     # Unit and widget tests
├── firebase.json             # Firebase CLI configuration
├── firestore.rules           # Firestore security rules
└── firestore.indexes.json    # Firestore composite indexes
```

---

*Rise Tomorrow - Build a Better Version of You*
