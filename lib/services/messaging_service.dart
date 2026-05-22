import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../utils/categories.dart';

// ─── Android notification channel ────────────────────────────────────────────
const _androidChannel = AndroidNotificationChannel(
  'mubs_noticeboard_channel', // id
  'MUBS Noticeboard', // name shown in system settings
  description: 'Notices from Makerere University Business School',
  importance: Importance.high,
  playSound: true,
);

// Singleton plugin instance — shared between the service and the background handler
final FlutterLocalNotificationsPlugin flnPlugin =
    FlutterLocalNotificationsPlugin();

// ─── Background / terminated message handler ─────────────────────────────────
// Must be a top-level function (not a class method) as required by FCM.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase is already initialised by the time this runs on Android.
  // Show a local notification so the user sees it even when the app is closed.
  final notif = message.notification;
  if (notif != null) {
    await flnPlugin.show(
      notif.hashCode,
      notif.title,
      notif.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }
}

// ─── MessagingService ─────────────────────────────────────────────────────────
class MessagingService {
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;

  /// Callback invoked when the user taps a notification while the app is open
  /// or in the background. Receives the notice ID from the notification payload.
  void Function(String noticeId)? onNotificationTap;

  Future<void> init() async {
    // ── Local notifications setup ──────────────────────────────────────────
    const androidInit =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false, // we request via FCM below
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await flnPlugin.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: _onLocalNotificationTap,
    );

    // Create the Android channel (no-op on iOS / already-existing channels)
    await flnPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_androidChannel);

    // ── FCM permissions ────────────────────────────────────────────────────
    await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Show notifications while app is in the foreground (iOS 14+)
    await _fcm.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // ── Register background handler ────────────────────────────────────────
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // ── Foreground message handler ─────────────────────────────────────────
    FirebaseMessaging.onMessage.listen(_showLocalNotification);

    // ── Notification tap: app in background (not terminated) ──────────────
    FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteMessageTap);

    // ── Notification tap: app was terminated ──────────────────────────────
    final initial = await _fcm.getInitialMessage();
    if (initial != null) _handleRemoteMessageTap(initial);
  }

  /// Subscribe to all category topics so the device receives push notifications
  /// for every category. Call after [init].
  Future<void> subscribeDefaultTopics() async {
    await _fcm.subscribeToTopic('all');
    for (final category in NoticeCategories.all) {
      // FCM topic names must be alphanumeric + hyphens/underscores only
      await _fcm.subscribeToTopic(_topicName(category));
    }
  }

  /// Subscribe to a single category topic (e.g. when user picks a preference).
  Future<void> subscribeToCategory(String category) =>
      _fcm.subscribeToTopic(_topicName(category));

  /// Unsubscribe from a single category topic.
  Future<void> unsubscribeFromCategory(String category) =>
      _fcm.unsubscribeFromTopic(_topicName(category));

  /// Show a local-only notification — useful for in-app events like a new
  /// notice arriving via the Firebase real-time stream.
  Future<void> showLocalNotification({
    required String title,
    required String body,
    String? noticeId,
  }) async {
    await flnPlugin.show(
      title.hashCode ^ body.hashCode,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: noticeId, // passed back in onDidReceiveNotificationResponse
    );
  }

  // ── Private helpers ────────────────────────────────────────────────────────

  /// Converts a category name to a valid FCM topic name.
  String _topicName(String category) =>
      category.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_-]'), '_');

  void _showLocalNotification(RemoteMessage message) {
    final notif = message.notification;
    if (notif == null) return;
    showLocalNotification(
      title: notif.title ?? 'New Notice',
      body: notif.body ?? '',
      noticeId: message.data['noticeId'] as String?,
    );
  }

  void _handleRemoteMessageTap(RemoteMessage message) {
    final noticeId = message.data['noticeId'] as String?;
    if (noticeId != null) onNotificationTap?.call(noticeId);
  }

  void _onLocalNotificationTap(NotificationResponse response) {
    final noticeId = response.payload;
    if (noticeId != null && noticeId.isNotEmpty) {
      onNotificationTap?.call(noticeId);
    }
  }
}
