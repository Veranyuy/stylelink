# Supabase database

## Authoritative path

Apply the migrations in filename order. `migrations/20261109000000_launch_readiness.sql`
is the launch baseline, and `migrations/20261208000000_showcase_country.sql`
adds the visual showcase, country isolation and lead-fee settlement. Both are
idempotent: they create a fresh database and repair the existing one (missing
columns/tables, old permissive policies, legacy PIN column).

`20261208000000_showcase_country.sql` must run after the launch migration
because it replaces `provider_is_visible` and relies on the existing booking
RPCs and storage policies.

```bash
# From the stylelink project root
supabase link --project-ref mzmumrggvwzwrootgcie
supabase db push
```

Then run [`verify_launch_readiness.sql`](./verify_launch_readiness.sql) in the
Supabase SQL Editor. It raises an exception listing every failed check. Do not
invite users until it prints:

```
StyleLink launch readiness: PASS
```

For production, apply the migration to a Supabase development branch or a
staging project first, run the verification script and the acceptance tests in
`docs/LAUNCH_READINESS.md`, then apply to production. Take a database backup
before the first production run.

## What the migration changes

- `profiles` is owner-only. Other users read `public.public_profiles`, which
  exposes only display fields (no email, phone, or FCM token).
- Columns that clients may not write (`role`, `rating`, `review_count`,
  `is_verified`, `email`) are protected with column-level grants.
- `bookings` has no client INSERT/UPDATE/DELETE grants. Every mutation goes
  through validated SECURITY DEFINER RPCs:
  `create_booking`, `provider_respond_booking`, `provider_mark_arrived`,
  `provider_verify_pin`, `provider_complete_booking`,
  `provider_update_booking_status`, `provider_cancel_booking`,
  `client_cancel_booking`, `client_reschedule_booking`,
  `provider_respond_reschedule`, `provider_counter_booking`.
- `create_booking` computes the price from active services, checks that every
  service belongs to the provider, serializes slot checks per provider, and
  generates the 4-digit PIN.
- PINs live in `booking_pins` with no client grants. The client reads its own
  through `get_my_booking_pin`; providers verify through `provider_verify_pin`
  (five failed attempts lock verification for 15 minutes).
- Reviews require the reviewer's own completed booking and the matching
  provider. Provider rating/review counts are maintained by a trigger.
- Storage buckets and owner-only write policies are created/updated.
- Realtime publication and analytics functions are ensured.

## Visual showcase and country launch migration

`20261208000000_showcase_country.sql` adds:

- `country_code` to `profiles`, `providers` and `bookings`, with existing rows
  backfilled to `CM`. Signup metadata and provider/booking triggers keep the
  country consistent; Ghana uses `GH`.
- `showcase_posts` with a unique `provider_id`, a linked priced service, a
  140-character caption limit, and one public image under
  `showcase_posts/<user-id>/`.
- `post_likes` and `saved_posts`; like counts are maintained by a trigger.
- `publish_showcase_post` and `delete_showcase_post` RPCs. Publishing replaces
  the provider's single post, resets likes, and returns the row so the client
  can remove the previous storage object.
- `lead_fees` and a completion trigger. A completed booking creates the
  country's flat fee (`100 FCFA` / `3 GHS`), and `provider_is_visible` hides a
  provider with an unpaid fee from new bookings and the public feed.
- `get_booking_contacts`, which returns the counterpart's phone only after the
  booking is confirmed.

After applying it, verify the bucket is public and the
`publish_showcase_post`, `delete_showcase_post` and `get_booking_contacts`
RPCs appear in the API schema.

## Edge Functions

Deploy after the migration:

```bash
supabase functions deploy send-booking-notification
supabase functions deploy send-hidden-shop-nudge
supabase functions deploy delete-account
supabase functions deploy lead-fee-checkout
supabase functions deploy paystack-webhook
```

Set the Firebase service-account secrets described in
[`NOTIFICATION_SETUP.md`](./NOTIFICATION_SETUP.md). `delete-account` uses the
automatically injected service-role key and needs no extra secret.

For lead-fee settlement, set the Paystack secret as a Supabase function secret
(never in Flutter or git):

```bash
supabase secrets set PAYSTACK_SECRET_KEY=sk_live_xxx
```

Point the Paystack webhook at
`https://<project-ref>.supabase.co/functions/v1/paystack-webhook` and subscribe
to `charge.success`. The webhook verifies the `x-paystack-signature` header and
marks only the matching `lead_fees` row paid. The checkout function reads the
fee amount and currency from the database; `lead-fees` RLS prevents a provider
from reading another provider's fees.

Paystack's supported-currency list should be checked before enabling the
Cameroon (`XAF`/`FCFA`) path. Ghana (`GHS`) is the verified-compatible path in
this codebase.

## Legacy files

Every other `*.sql` file in this directory is historical. Some were hotfixes
for the pre-migration database and contain permissive policies that are
deliberately removed by the launch migration. Do not run them on a fresh
database, and do not run them after the launch migration.
