# SMSDemo

A small SwiftUI iOS demo with two features:

- **Send Mail**: sends email through a Vercel backend that calls [Mailgun](https://www.mailgun.com).
- **Send SMS**: opens the native `MessageUI` message composer.

## Run the App

1. Open `SMSDemo.xcodeproj` in Xcode.
2. Select an iOS simulator or physical device and run the app.

Sending SMS needs an SMS-capable physical device; the simulator cannot send SMS.

## Email Backend (Vercel + Mailgun)

The app does not hold the Mailgun API key. It calls a small backend in `backend/`, deployed on Vercel at
`https://smsdemo-mail-backend.vercel.app`:

```
POST /api/send-email
Content-Type: application/json

{ "to": ["someone@example.com"], "subject": "Hi", "text": "Hello", "from": "optional" }
```

The backend reads these Vercel environment variables: `MAILGUN_API_KEY`, `MAILGUN_DOMAIN`, `MAILGUN_BASE_URL`,
`ALLOWED_RECIPIENTS` (comma-separated; mail to any other address is refused with 403), and optionally
`MAILGUN_FROM` (default `SMSDemo <postmaster@MAILGUN_DOMAIN>`). It accepts at most 10 recipients per request.

The endpoint is set in `SMSDemo/MailService.swift`. To allow another recipient, add it to `ALLOWED_RECIPIENTS` in Vercel and redeploy.
On a Mailgun sandbox domain, mail is delivered only to authorized recipients added in the Mailgun dashboard.

Redeploy after changes: `cd backend && npx vercel deploy --prod`.
