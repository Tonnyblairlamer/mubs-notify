const { onValueCreated } = require('firebase-functions/v2/database');
const { initializeApp } = require('firebase-admin/app');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp();

/**
 * Fires whenever a new notice is created under /notices/{noticeId}.
 * Sends a push notification to all students via the 'all' FCM topic,
 * and also to the specific category topic (e.g. 'academics', 'exams').
 */
exports.onNoticeCreated = onValueCreated(
  {
    ref: '/notices/{noticeId}',
    region: 'us-central1',
  },
  async (event) => {
    const notice = event.data.val();
    if (!notice) return;

    const title = notice.title || 'New Notice';
    const body = notice.body
      ? notice.body.length > 120
        ? notice.body.substring(0, 120) + '…'
        : notice.body
      : '';
    const category = (notice.category || 'general').toLowerCase()
      .replace(/[^a-z0-9_-]/g, '_');
    const noticeId = event.params.noticeId;

    const messaging = getMessaging();

    // Build the message — sent to 'all' topic so every student gets it
    const message = {
      topic: 'all',
      notification: {
        title: `📢 ${title}`,
        body: body,
      },
      data: {
        noticeId: noticeId,
        category: notice.category || '',
        click_action: 'FLUTTER_NOTIFICATION_CLICK',
      },
      android: {
        notification: {
          channelId: 'mubs_noticeboard_channel',
          priority: 'high',
          sound: 'default',
        },
        priority: 'high',
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
            badge: 1,
          },
        },
      },
    };

    try {
      // Send to 'all' topic
      await messaging.send(message);
      console.log(`Sent notification for notice ${noticeId} to topic 'all'`);

      // Also send to the specific category topic
      await messaging.send({ ...message, topic: category });
      console.log(`Sent notification for notice ${noticeId} to topic '${category}'`);
    } catch (err) {
      console.error('Error sending notification:', err);
    }
  }
);

/**
 * Optional: fires when a notice is deleted — useful for future cleanup tasks.
 */
exports.onNoticeDeleted = onValueCreated(
  {
    ref: '/notices/{noticeId}',
    region: 'us-central1',
  },
  async (event) => {
    // Placeholder for future cleanup (e.g. remove engagement data)
    console.log(`Notice ${event.params.noticeId} was created`);
  }
);
