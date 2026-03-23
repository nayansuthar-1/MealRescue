/**
 * MealRescue - Free Push Notification Backend
 * Local Testing / Render Deployment
 */

const express = require('express');
const bodyParser = require('body-parser');
const cors = require('cors');
const admin = require('firebase-admin');

// 1. Initialize Firebase Admin SDK
// For LOCAL testing, you must place your downloaded 'service-account.json' in this folder.
// For RENDER deployment, you can set the JSON as an Environment Variable.
let serviceAccount;
try {
    serviceAccount = require('./service-account.json');
} catch (error) {
    console.log('⚠️ Warning: service-account.json not found.');
    console.log('You must add this file to test locally or deploy securely.');
}

if (serviceAccount) {
    admin.initializeApp({
        credential: admin.credential.cert(serviceAccount)
    });
    console.log('✅ Firebase Admin initialized');
} else {
    // Attempt default initialization if env vars are present (e.g., Render)
    try {
        admin.initializeApp();
    } catch (e) {
        console.log('⚠️ Could not initialize Firebase Admin implicitly.');
    }
}

const app = express();
app.use(cors({ origin: true }));
app.use(bodyParser.json());

// 2. Health Check Endpoint
app.get('/', (req, res) => {
    res.status(200).send('MealRescue Push Server is running! 🚀');
});

// 3. Send Notification Endpoint
// Flutter app will call: POST /send-notification
app.post('/send-notification', async (req, res) => {
    try {
        const { token, title, body, donationId, type, objectId } = req.body;

        if (!token) {
            return res.status(400).json({ error: 'Missing FCM token' });
        }

        // Construct the Firebase Message
        const message = {
            token: token,
            notification: {
                title: title || 'MealRescue',
                body: body || 'You have a new notification',
            },
            data: {
                donationId: donationId || '',
                type: type || 'general',
                relatedId: objectId || '',
                click_action: 'FLUTTER_NOTIFICATION_CLICK' // Triggers background click handling
            },
        };

        // Send using Admin SDK
        await admin.messaging().send(message);

        console.log(`Push sent successfully! Title: "${title}"`);
        return res.status(200).json({ success: true, message: 'Notification sent' });

    } catch (error) {
        console.error('Error sending push notification:', error);
        return res.status(500).json({ error: error.message });
    }
});

// 4. Start Server
const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
    console.log(`Server listening on port ${PORT}`);
});
