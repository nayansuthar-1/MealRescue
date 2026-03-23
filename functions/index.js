/**
 * MealRescue – Firebase Cloud Functions (Phase 5)
 *
 * Server-side notification triggers using Firebase Cloud Messaging.
 *
 * Functions:
 *   1. onDonationCreated  → Notify top 3 AI-ranked NGOs (from recommendedNgoIds)
 *   2. onDonationUpdated  → Notify donor on accept, both on complete
 *   3. onDonationCompleted → Update NGO reliability score
 *
 * Deploy: firebase deploy --only functions
 */

const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

const db = admin.firestore();
const messaging = admin.messaging();

// ── 1. New Donation → Notify Top 3 AI-Ranked NGOs ───────────────────

exports.onDonationCreated = functions.firestore
  .document("donations/{donationId}")
  .onCreate(async (snap, context) => {
    const donation = snap.data();

    // Phase 5: Use recommended NGO IDs from AI matching engine
    const recommendedIds = donation.recommendedNgoIds || [];

    if (recommendedIds.length === 0) {
      console.log("No recommended NGOs found, skipping notification.");
      return null;
    }

    // Only notify top 3 scored NGOs
    const topIds = recommendedIds.slice(0, 3);
    const tokens = [];

    // Fetch FCM tokens for the recommended NGOs
    for (const ngoId of topIds) {
      const ngoDoc = await db.collection("users").doc(ngoId).get();
      const ngo = ngoDoc.data();
      if (ngo && ngo.fcmToken) {
        tokens.push(ngo.fcmToken);
      }
    }

    if (tokens.length === 0) {
      console.log("No valid FCM tokens for recommended NGOs.");
      return null;
    }

    // Build notification content (just for reference if you want to also create a notification doc here)
    // Currently handled by client-side _notifyNearbyNgos which creates Notification docs.
    console.log(`Donation created with ${tokens.length} potential top AI tokens, but push is now handled by onNotificationCreated.`);
    return null;
  });

// ── 2. Donation Status Change → Notify Relevant Parties ─────────────

exports.onDonationUpdated = functions.firestore
  .document("donations/{donationId}")
  .onUpdate(async (change, context) => {
    const before = change.before.data();
    const after = change.after.data();

    // Only react to status changes
    if (before.status === after.status) return null;

    const donationId = context.params.donationId;

    // ── Donation Accepted ─────────────────────────────────────────
    if (after.status === "accepted" && before.status === "open") {
      // NOTE: Push notification for donor is now handled dynamically by onNotificationCreated 
      // when the client creates the in-app notification document.

      // Update NGO stats: increment totalAccepted + acceptedTodayCount
      if (after.ngoId) {
        await db
          .collection("users")
          .doc(after.ngoId)
          .update({
            totalAccepted: admin.firestore.FieldValue.increment(1),
            acceptedTodayCount: admin.firestore.FieldValue.increment(1),
          })
          .catch((err) =>
            console.log("Failed to update NGO stats:", err.message)
          );
      }
    }

    // ── Donation Completed ────────────────────────────────────────
    if (after.status === "completed" && before.status === "accepted") {
      // Notify the NGO + update reliability score
      if (after.ngoId) {
        const ngoDoc = await db.collection("users").doc(after.ngoId).get();
        const ngo = ngoDoc.data();

        if (ngo) {

          // Update NGO reliability: increment totalCompleted + reliability
          const currentReliability = ngo.reliabilityScore || 0.5;
          const newReliability = Math.min(1.0, currentReliability + 0.05);

          await db
            .collection("users")
            .doc(after.ngoId)
            .update({
              totalCompleted: admin.firestore.FieldValue.increment(1),
              reliabilityScore: newReliability,
            })
            .catch((err) =>
              console.log("Failed to update NGO reliability:", err.message)
            );
        }
      }

      console.log(`Completed donation ${donationId} processed stats.`);
    }

    return null;
  });

// ── 3. Notification Created → Send FCM Push ──────────────────────────

exports.onNotificationCreated = functions.firestore
  .document("notifications/{notificationId}")
  .onCreate(async (snap, context) => {
    const notification = snap.data();

    // We only send a push if there is a userId to target
    if (!notification.userId) return null;

    const userDoc = await db.collection("users").doc(notification.userId).get();
    const user = userDoc.data();

    // If user has an FCM token, send the push notification matching the in-app content
    if (user && user.fcmToken) {
      const message = {
        token: user.fcmToken,
        notification: {
          title: notification.title || "MealRescue",
          body: notification.body || "You have a new notification",
        },
        data: {
          notificationId: context.params.notificationId,
          type: notification.type || "general",
          relatedId: notification.relatedId || "",
          click_action: "FLUTTER_NOTIFICATION_CLICK" // Helps with background navigation
        },
      };

      await messaging
        .send(message)
        .catch((err) => console.log("Failed to send push notification:", err.message));

      console.log(`Push sent to user ${notification.userId} for notification ${context.params.notificationId}`);
    }

    return null;
  });
