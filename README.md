# SocietyPlay (`in.mahato.societyplay`)

> **"Your Society. Your Team. Your Game."**

SocietyPlay is a community sports and activities platform built with **Flutter**, **Riverpod**, **GoRouter**, and **Firebase** for Indian apartment societies, gated communities, and private play groups.

---

## Architecture & Project Structure

- `lib/core/` — Theme (Material 3 Light/Dark), GoRouter navigation, centralized `RolePermissions`, `Validators`, `AppException` mapper, and shared UI widgets (`AsyncValueWidget`, `EmptyStateWidget`, `ErrorStateWidget`).
- `lib/data/models/` — Immutable Firestore domain models (`UserProfile`, `Community`, `CommunityMember`, `JoinRequest`, `Invitation`, `PlayGroup`, `MatchEvent`, `GroupPurchase`, `Contribution`, `EquipmentItem`, `EquipmentTransaction`).
- `lib/data/services/` — `CloudFunctionsService`, `StorageService`, `MessagingService`.
- `lib/data/repositories/` — `AuthRepository`, `UserRepository`, `SocietyRepository`, `SportsRepository`, `PoolingEquipmentRepository`, and Riverpod providers (`providers.dart`).
- `lib/features/` — Feature-first UI modules:
  - `authentication/`, `profile/`, `society/`, `membership/`, `invitations/`, `play_groups/`, `matches/`, `pooling/`, `equipment/`
- `functions/` — TypeScript Firebase Cloud Functions for atomic username reservation, rate-limited username login resolution, community creation, join request approvals, role management, contribution confirmation, equipment reservation conflict checks, and FCM push triggers.
- `firestore.rules`, `firestore.indexes.json`, `storage.rules`, `firebase.json` — Production Firebase security & indexing configuration.

---

## Setup Instructions

### 1. Prerequisites
- Flutter SDK (`>= 3.47`) & Dart (`>= 3.13`)
- Node.js (`>= 20`) & Firebase CLI (`npm install -g firebase-tools`)
- FlutterFire CLI (`dart pub global activate flutterfire_cli`)

### 2. Firebase Configuration
1. Create a Firebase project in the Firebase Console.
2. Enable **Authentication** providers:
   - **Email/Password**
   - **Google** (add Android SHA-1/SHA-256 and iOS URL schemes)
3. Enable **Cloud Firestore**, **Firebase Storage**, **Cloud Functions**, **Cloud Messaging**, **App Check** (Play Integrity / App Attest), **Crashlytics**, and **Analytics**.
4. Configure FlutterFire in the project root:
   ```bash
   flutterfire configure --project=<YOUR_FIREBASE_PROJECT_ID> --platforms=android,ios
   ```
   Then import `firebase_options.dart` in `lib/main.dart` and pass `options: DefaultFirebaseOptions.currentPlatform` to `Firebase.initializeApp(...)`.

### 3. Deploy Backend (Rules, Indexes, Cloud Functions)
```bash
cd functions
npm install
npm run build
cd ..
firebase deploy --only firestore:rules,firestore:indexes,storage,functions
```

### 4. Run the Flutter App
```bash
flutter pub get
flutter run
```

---

## Testing

Run static analysis and unit/widget tests:
```bash
flutter analyze
flutter test
```

Run Cloud Functions TypeScript build check:
```bash
cd functions && npm run build
```
