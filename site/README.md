# WiFiBuddy website

The SvelteKit site serves static documentation plus a server-only support intake
endpoint at `POST /api/support`. Production is `https://wifibuddy.alkinum.com` on
the `wifibuddy-docs` Cloudflare Worker.

## Build and verify

```sh
pnpm install --frozen-lockfile
pnpm check
pnpm test
pnpm build
pnpm dlx --allow-build esbuild --allow-build workerd wrangler@4.129.1 deploy --dry-run --no-autoconfig
```

`pnpm build` uses the Cloudflare adapter. Deploy the Worker and its generated
`.svelte-kit/cloudflare` assets together. `build:static` is for documentation
exports only and does not provide the support API.

```sh
pnpm dlx --allow-build esbuild --allow-build workerd wrangler@4.129.1 deploy --no-autoconfig
```

## Support integration

- Product: WiFiBuddy (`3bd05c9f-2a6d-4d08-bc14-36a4e68b3370`).
- OnFire API: `https://support.alkinum.io/api/toc`.
- Product and category IDs are server-owned Wrangler variables. The browser
  sends only a topic (`bug`, `help`, `feature`, `privacy`), never a product or
  template version to be trusted by the server.
- OnFire categories are Product Issues, Usage Questions, Feature Requests, and
  Privacy Requests. Each owns an immutable form with optional `app_version`,
  `macos_version`, and `mac_model` fields. Standard email, subject and description
  are not duplicated in form metadata. All use the tenant's default team.
- Each submission resolves the category's current form version. If an
  administrator adds required fields, update this site's form/validator before
  activating that schema.
- `ONFIRE_API_KEY` is a Worker secret created specifically for this website.
  Store or replace it with `wrangler secret put ONFIRE_API_KEY`. Never put it in
  public environment variables, the source tree, generated assets, or logs.
- The API exchanges the submitted email for an internal OnFire customer token,
  creates the ticket, and returns only the ticket ID. Email entry is not proof
  of identity: never expose that token or add ticket history to this flow
  without email verification.
- The endpoint requires a same-origin JSON POST, bounds request/response sizes,
  validates fields, and limits each visitor to five attempts per minute using
  a Cloudflare rate limit binding. This edge limit is supplemented by OnFire's
  own token-issuance and ticket-submission limits.
- The public Turnstile key is in `src/lib/support.ts`. OnFire owns the matching
  secret and verifies the single-use token once. Do not verify and consume it
  in the website Worker before forwarding it. The Turnstile widget must allow
  `wifibuddy.alkinum.com`.
- Network failures never trigger automatic ticket-creation retries. An
  ambiguous result asks the visitor to contact support before submitting again.
- WiFiBuddy's outbound email provider was not configured at integration time.
  Configure it on the OnFire WiFiBuddy product Email tab before relying on
  automated replies or confirmations. The website displays a ticket reference
  after successful intake; it does not promise an automatic confirmation email.

## Local testing

`pnpm test` covers intake boundaries and upstream failures with mocked APIs.
For browser development, `pnpm dev` retains the public site key; the real widget
requires an allowed hostname. Use an isolated browser route fixture for UI
states instead of shipping test credentials or bypassing server verification.

Do not create unsolicited production tickets during smoke tests. Verify the
form, challenge readiness, rejection of missing challenges, and deployed asset
hashes; a real user submission can confirm delivery in the OnFire Dashboard.

## Deployment verification

On 2026-09-08, Worker `bacb33a5-932a-4074-b789-b02fcedce76b` was
deployed to `wifibuddy.alkinum.com`. The production support asset matches the
local build, the real Turnstile widget succeeds on the production hostname,
missing-challenge submissions return 400, and cross-origin submissions return
403. Thirteen intake tests and 1440px/390px light/dark browser fixtures pass.
No production test ticket was sent.

The support design revision is deployed as Worker
`23184dd5-9401-4eff-8d0a-47d6c1b8035d`. The heading and form share one panel
and identical horizontal insets. Request categories are keyboard-accessible
radio choices; optional device information and FAQs expand on demand. Browser
checks cover 320, 360, 390, 768, and 1440px in light/dark mode, including aligned
widths, draft retention after an error, and submission success fixtures. The
production Turnstile challenge and matching deployed component were verified.

The mobile follow-up is deployed as Worker
`61241f34-d9ed-455e-a18e-0b4b718fa028`. Turnstile switches between compact and
flexible sizes when the available width crosses 300px, preserves form drafts,
and defers challenge replacement during submission. Inputs retain a 16px font
in both orientations; device/FAQ disclosure rows and verification retry controls
have larger touch targets. Successful submissions focus and scroll to the
confirmation so it remains visible on a small screen.

Eighteen Chromium/WebKit browser profiles passed in light/dark mode, covering
320–430px phones, tablet/desktop widths, portrait/landscape changes, reduced
viewport height, touch input, validation, failed-submission drafts, challenge
renewal, and confirmation visibility. These are browser simulations, not
physical-device tests. The 13 intake tests, type check, and production build
also passed. On production, the real challenge succeeded at 320px, after
resizing to 740px, and again at 320px with no clipping or lost draft. The
deployed component's SHA-256 matches the local build. No production ticket was
created during this verification.


## Canonical domain and trust boundary

Production uses `https://wifibuddy.alkinum.com`. The dedicated redirect Worker
in `../../alkinum-official/redirects` redirects the old `.io` origin with HTTP 308
and preserves paths and query strings. Keep the `.io` Custom Domain attached
for DNS/TLS. Workers.dev and preview URLs are disabled. Existing tabs on the
old origin must reload before submitting; the support endpoint accepts only
the exact HTTPS `.com` request origin and matching browser Origin header.

Origin checking prevents cross-site browser submissions, but a non-browser
client can forge that header. It is not cryptographic proof of caller identity.
OnFire authenticates the website server using the dedicated product API key,
whose random secret is stored hashed in OnFire and as a Worker secret here.
The key grants product-scoped customer-token issuance, not merely a create-only
capability, so it must remain server-side and be revoked/rotated if exposed.
This website returns only a new ticket reference; it does not expose customer
JWTs, ticket history, or proof that the entered email belongs to the sender.

Turnstile verification and IP rate limits reduce automated abuse. The current
OnFire verifier checks Cloudflare's success result; it does not yet enforce a
WiFiBuddy-specific returned hostname/action. Stronger service provenance would
require a separately enforced private service entrypoint, mTLS, or signed
requests with timestamps/nonces. Header allowlists alone cannot provide it.
The real widget was verified successfully on the `.com` hostname during the
2026-09-08 migration. OnFire remains at `support.alkinum.io` for this integration.
