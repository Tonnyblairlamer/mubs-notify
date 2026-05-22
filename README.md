# MUBS Digital Noticeboard (Flutter + Firebase Realtime Database)

A simple, production-ready starter implementing:
- Email/password authentication with role (Admin/Student)
- Admin: create & delete notices (edit simplified)
- Student: view notices, filter by category, search, mark read/unread
- Push notifications via Firebase Cloud Messaging (subscribe to topics)

## 1) Prerequisites
- Flutter SDK installed
- Firebase project (Android app at minimum)
- Android: add `google-services.json`
- iOS (optional): add `GoogleService-Info.plist` and configure notifications

## 2) Setup
```bash
flutter pub get
dart pub global activate flutterfire_cli
flutterfire configure  # generates lib/firebase_options.dart
```
Make sure Realtime Database is in **test mode** (or set rules properly). Create the following paths as you use the app:
- `/users/{uid} -> { email, role }`
- `/notices/{autoId} -> { title, body, category, createdAt, updatedAt, authorUid }`
- `/userReads/{uid}/{noticeId} -> true`

Enable Authentication -> Email/Password in Firebase Console.

## 3) Android config
In `android/build.gradle` and `android/app/build.gradle`, ensure Google services plugin is applied.
Follow standard Firebase setup for Flutter (docs). Also add a notification channel if you customize local notifications.

## 4) Notifications
- App subscribes to topics: `all`, `Academics`, `Exams`, `Events`, `Admin`.
- Send notifications from Firebase Console (Cloud Messaging) targeting a topic.
- To target a category, publish to that topic name.

## 5) Run
```bash
flutter run
```

## 6) Notes
- Editing an existing notice is simplified in this template. You can delete and re-create, or extend `NoticeFormScreen` to perform updates.
- Role is stored in Realtime DB under `/users/{uid}/role`. For security, add DB rules to restrict writes/deletes to Admins only.
- This project uses Material 3 and a green seed color (light theme).
