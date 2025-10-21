const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

// ⚡ Notification quand une nouvelle tâche est créée
exports.sendTaskNotification = functions.firestore
  .document('users/{userId}/tasks/{taskId}')
  .onCreate(async (snap, context) => {
    const task = snap.data();
    const userId = context.params.userId;

    // Récupérer le token FCM de l'utilisateur
    const userDoc = await admin.firestore().collection('users').doc(userId).get();
    const fcmToken = userDoc.data().fcmToken;

    if (!fcmToken) return null;

    const message = {
      token: fcmToken,
      notification: {
        title: 'Nouvelle tâche assignée',
        body: task.title,
      },
    };

    return admin.messaging().send(message);
  });

// ⚡ Notification quand une tâche est terminée
exports.taskCompletedNotification = functions.firestore
  .document('users/{userId}/tasks/{taskId}')
  .onUpdate(async (change, context) => {
    const before = change.before.data();
    const after = change.after.data();
    const userId = context.params.userId;

    if (before.status !== 'terminé' && after.status === 'terminé') {
      const userDoc = await admin.firestore().collection('users').doc(userId).get();
      const fcmToken = userDoc.data().fcmToken;

      if (!fcmToken) return null;

      const message = {
        token: fcmToken,
        notification: {
          title: 'Tâche terminée',
          body: `✅ ${after.title} a été marquée comme terminée`,
        },
      };

      return admin.messaging().send(message);
    }

    return null;
  });
