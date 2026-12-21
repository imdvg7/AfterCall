# AfterCall — Cloud Firestore & Storage Schema (Phase 1)

All user data is strictly isolated under `/users/{uid}/...` and enforced by `firestore.rules` and `storage.rules`.

## 1. `/users/{uid}` (User Profile Document)
```json
{
  "email": "owner@business.com",
  "displayName": "Aarav Mehta",
  "businessName": "Mehta Dental Studio",
  "photoUrl": "https://lh3.googleusercontent.com/...",
  "createdAt": "Timestamp (immutable)",
  "updatedAt": "Timestamp"
}
```

## 2. `/users/{uid}/settings/automation` (Singleton Preferences)
```json
{
  "masterEnabled": true,
  "triggerIncoming": true,
  "triggerOutgoing": false,
  "triggerMissed": true,
  "whatsappEnabled": true,
  "smsEnabled": true,
  "useAndroidLocalWhatsappFallback": false,
  "smsSimSlot": 0,
  "smsSimSubscriptionId": 1,
  "smsSenderNumber": "+919820100001",
  "whatsappSimSlot": 1,
  "whatsappSenderNumber": "+919820100002",
  "whatsappPhoneNumberId": "109283746501928",
  "whatsappLocalPackage": "com.whatsapp.w4b",
  "repeatGapDays": 5,
  "sendOnceEver": false,
  "dailySmsCap": 100,
  "skipSavedContacts": false,
  "defaultCountryIso": "IN",
  "updatedAt": "Timestamp"
}
```
- **Sync Strategy:** Cached locally in Drift `AutomationSettingsCache` (singleton `id = 1`) via Firestore snapshot listener. Background call triggers always read SQLite first for zero network delay.

## 3. `/users/{uid}/assets/{assetId}` (Message Assets)
```json
{
  "type": "text_card | card_image | business_link",
  "title": "Primary Business Intro",
  "textBody": "Thanks for calling Mehta Dental Studio. Mon-Sat 10 AM - 7 PM.",
  "url": "https://mehtadental.example/book",
  "storagePath": "users/{uid}/card_images/{assetId}.jpg",
  "fileSizeBytes": 248320,
  "isActive": true,
  "sortOrder": 0,
  "createdAt": "Timestamp (immutable)",
  "updatedAt": "Timestamp"
}
```
- **Image Constraint:** Client compresses JPG/PNG/WebP to `<= 500 KB` (`512,000` bytes) prior to upload. Enforced server-side in both `storage.rules` and `firestore.rules`.

## 4. `/users/{uid}/blocklist/{phoneE164}` (Excluded Numbers)
- Document ID is the normalized E.164 number (e.g., `+919876543210`).
```json
{
  "phoneE164": "+919876543210",
  "label": "Office Reception",
  "source": "manual | contacts",
  "addedAt": "Timestamp"
}
```

## 5. `/users/{uid}/contact_dispatch_log/{phoneE164}` (Cooldown Ledger)
Mirrors the local SQLite table `contact_dispatch_log` so multi-device and Cloud VoIP webhook triggers respect the same `repeatGapDays` interval.
```json
{
  "phoneE164": "+919876543210",
  "lastSentAtMs": 1766320000000,
  "lastChannelsSent": ["whatsapp", "sms"],
  "totalSentCount": 2
}
```

## 6. `/users/{uid}/dispatch_history/{eventId}` (Append-Only Audit Log)
```json
{
  "phoneE164": "+919876543210",
  "callDirection": "incoming | outgoing | missed",
  "status": "SENT | PARTIAL_SENT | SKIPPED_MASTER_OFF | SKIPPED_TRIGGER_DISABLED | SKIPPED_INVALID_NUMBER | SKIPPED_BLOCKED | SKIPPED_SAVED_CONTACT | SKIPPED_ALREADY_SENT | SKIPPED_COOLDOWN | SKIPPED_DAILY_LIMIT | SKIPPED_DEBOUNCE | FAILED",
  "channelsAttempted": ["whatsapp", "sms"],
  "detailMessage": "Cooldown active: 3.2 days remaining",
  "occurredAtMs": 1766320000000
}
```

## 7. Firebase Storage Path Layout
```text
gs://<bucket>/users/{uid}/card_images/{assetId}.jpg   (<= 500 KB, image/jpeg|png|webp)
```
