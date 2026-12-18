# Ka Gyi Cloudflare setup

Use a private computer with Node.js 24 LTS and npm from https://nodejs.org/en/download. Unzip the entire package first. In Cloudflare Workers & Pages, ensure your workers.dev subdomain is registered. Use a single Cloudflare account or set CLOUDFLARE_ACCOUNT_ID to the intended account. No payment processor is connected by this setup.

On Windows run Start-Windows.cmd. On macOS open Terminal in this directory and run sh Start-Mac.command. Approve Wrangler in your browser after checking the account. This installs Wrangler and deploys a public Worker, admin page and deletion page with a dedicated D1 database. Check for the verified status and admin URLs. If interrupted, retry on the same computer and user profile. Do not retry on another machine without restoring the private backup.

Back up the private .ka-gyi-cloudflare directory inside your user home to encrypted storage. On Windows open %USERPROFILE%\\.ka-gyi-cloudflare. Never upload this folder or paste secrets in chat. Transfer the admin key from admin-private.txt to a password manager and the time-based setup key to a separate authenticator (SHA1, six digits, 30 seconds). The Worker secrets file also contains both credentials. Protect it and use this installer only for initial provisioning, never after rotating credentials. Only the URL and public key in app-config.json are for the mobile build.

Sales start disabled. Configure RESEND_KEY and MAIL_FROM for a verified sender and PLAY_CREDENTIALS for Google Play as Worker secrets. Test with a separate staging deployment and test accounts. Check email delivery, activation, restore, revocation, deletion and Play internal testing with a signed app. The preview APK cannot connect to production. Enable manual sales only after verification by setting SALES_ENABLED to true in Worker variables. Check the actual payment in the receiving wallet before recording a transfer. Setting SALES_ENABLED to false pauses new manual entries. It does not disable Play purchases or revoke existing access.

## GitHub integration via Cloudflare Workers Builds

This is an independent alternative to local installation. Do not run both. Select sharedbyatt-maker/ka-gyi, main only, previews off, project kagyi-premium, root server, no build command, npm run deploy. Allow dependency installation. Use a dedicated Workers Builds token restricted to the intended account with D1 Edit in addition to Worker deployment rights. Never put credentials in the repository or build output. Reserve kagyi-premium-d1 for this Worker alone. The command migrates that database on subsequent main builds. Back up before schema changes. Verify /api/health and /admin after deployment.

Configure ADMIN_KEY, ADMIN_TOTP, OTP_SECRET and SIGNING_KEY in Worker runtime secrets before using the admin console. See docs/premium-release.md in the repository for formats and payment configuration. Keep SALES_ENABLED off while testing.

Schema 3 uses no Workers Cron slots. Each new rate-limit bucket removes up to eight expired rows per temporary table in D1. With no traffic, physical cleanup waits for new requests. Session and OTP expiry checks still apply. The health endpoint verifies the cleanup trigger. A successful rollout reports schema 3 and ok true.

## Optional Brevo delivery

Verify a sender and enable transactional sending with Brevo. Configure BREVO_API_KEY (API v3 key, not SMTP credentials) and MAIL_FROM (plain verified email address) as Production Worker secrets. A Brevo key takes precedence over Resend. Remove it to revert to Resend after restoring the appropriate sender. There is no automatic cross-provider fallback. The provider receives the recipient, purpose and one-time code for delivery. Update privacy disclosures before enabling this service. Free mailbox senders may be rewritten by Brevo and are suitable for initial testing. Prefer an authenticated domain before launch.

In Setup, send a test to the configured sender. Provider acceptance is not delivery confirmation. Verify receipt, spam filtering and delay. This test does not create access. Keep manual sales paused until verification with a separate test account, an app signed for internal testing and an actual OTP login. The dashboard reports active local receipts only. Revoked entries are excluded from historical revenue. Google Play counts reflect the last verification and are not settlement totals.
