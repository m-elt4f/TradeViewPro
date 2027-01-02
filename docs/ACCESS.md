# Access operations

Beta 7 leaves the deployed invite service, signed origin and Keychain identity intact. A successful online response updates the token, validation time and server expiry together in device-only Keychain. A Beta 6 raw token is validated online before migration. For returning users with an unexpired receipt less than five minutes old, the interface can be visible while the foreground check is pending. The check begins immediately and repeats about every 30 seconds while active. A recent revocation can therefore be detected after the UI is visible. A rejected session clears the token and requires activation. Transport failure parks the model for retry. Older receipts, clock rollback and legacy tokens wait for online confirmation with a neutral spinner. A separate task enforces the server expiry while using the app. No offline renewal exists.

The production Worker and signed discovery record are live. The owner invite has been configured and verified through the production HTTPS endpoint. Use the local list command to check expiration. The verification session was logged out. The steps below document initial setup and recovery. Do not replace an existing catalog or reinitialize keys when adding a tester.

## Owner account and deployment

Use an owner-controlled [Cloudflare Workers Free account](https://developers.cloudflare.com/durable-objects/platform/pricing/) with a workers.dev subdomain and SQLite Durable Objects. Use only the Free plan. Requests stop working if free quotas run out. This is a single-object design for a small private beta. Do not enable paid overages.

1. From the repository root on the owner's Windows profile, use PowerShell 7. Run `npx --yes wrangler@4.177.0 login` and approve the official OAuth prompt in the browser. Check the account with `npx --yes wrangler@4.177.0 whoami`. The account must allow Worker deployment, Worker secrets and SQLite Durable Object migrations. Keep tokens, OAuth output, DPAPI state and invite codes out of Git, chat, logs and CI.
2. Run `./access/owner.ps1 init`. This reads the initialized local state and prints only the public key. Compare it with AccessOrigin.publicKey in Invite.swift. Stop on mismatch. Initializing on a new profile creates a different key that installed builds will reject. The signing key and HMAC key live in Windows DPAPI-protected state under %LOCALAPPDATA%\TradeWorldOwner. Losing the profile or private key can require a new app release. Keep a protected backup of the owner profile.
3. Deploy with `npx --yes wrangler@4.177.0 deploy --config access/wrangler.jsonc`. Check the assigned HTTPS address belongs to this account. The Worker fails closed without the INVITES secret.
4. Use `./access/owner.ps1 add -Label owner` and enter the approved code at the hidden prompt with its original case and spacing. Only the keyed hash is saved. Run `./access/owner.ps1 publish` to replace the secret with the full local catalog. Verify valid activation and validation, failed activation and revoked access with a disposable invite on the deployed endpoint before distribution.
5. Set $url to the exact workers.dev origin with no path or trailing slash. Run `./access/owner.ps1 sign -Origin $url | Set-Content access/origin.json -Encoding utf8NoBOM`. Review and commit only the signed public origin. The device resolves this record from main on GitHub over HTTPS, checks the hostname and verifies the P-256 signature. The origin is cached in memory until process exit. Never relinquish a previously signed subdomain while these builds are supported.

## Managing the catalog

Use nonsecret labels. Add defaults to 90 days. An explicit -Until accepts an ISO date with offset. Changes are staged locally until publish succeeds. Publish from a single authoritative Windows profile. A stale catalog can revert a revocation. Keep the JSON within the [Worker secret size limit](https://developers.cloudflare.com/workers/platform/limits/).

```powershell
./access/owner.ps1 list
./access/owner.ps1 add -Label tester
./access/owner.ps1 publish
./access/owner.ps1 expire -Label tester
./access/owner.ps1 revoke -Label tester
./access/owner.ps1 publish
```

There is no admin HTTP endpoint. Adding a previously revoked code creates a new identity. The Worker checks current membership on every validation. It rate limits activation to eight requests per IP per ten minutes and 300 globally, and session requests to 80 per IP per minute and 2,000 globally. Shared networks can encounter limits. Use strong unique invitations. A shared code admits anyone who knows it until expiry or revocation.

## Privacy and trust

The code goes only to the configured Worker via HTTPS. The Worker uses keyed SHA-256 for invite and IP lookup, random 256-bit bearer tokens and SHA-256 session digests in SQLite. The Worker secret contains both the HMAC key and hashes, so protect account access. No chart, library or trading data is sent for activation. Cloudflare and GitHub receive normal connection metadata. The app stores the session in device-only Keychain for at most 30 days or until invite expiry. It checks at launch, on foreground entry and about every 30 seconds while active. Revocation takes effect on the next check after secret propagation. Network failures lock the app and allow retry. Background alert refresh also requires validation. This gate protects access through the distributed app. An altered open-source client or an earlier version cannot be controlled by this gate.

Debug simulator builds use an isolated loopback instance of the same request handler with throwaway SQLite and test-only codes. Run Node 24 or later with `node access/local.mjs --serve` during simulator UI tests. Release builds have no test endpoint. Linux CI runs the Worker under Miniflare with disposable credentials. Neither local test establishes production availability.
