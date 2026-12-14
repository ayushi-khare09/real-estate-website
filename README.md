# Havenmark Estates — Premium Real Estate Website

A complete, single-file real estate web application: **one HTML file** with all CSS and
JavaScript inline. Open it in any modern browser — no build step, no server required.

**Brand:** Havenmark Estates (original identity) · Deep navy `#0e1b29`, ivory, champagne gold.

---

## Deliverables in this folder

| File | Purpose |
|---|---|
| `real-estate-website.html` | **The complete application** (primary deliverable, ~190 KB, zero local dependencies) |
| `database-schema.sql` | Supabase PostgreSQL schema + Row-Level-Security policies |
| `README.md` | This document: setup, configuration, deployment, testing report |

## Run it (demo mode — works immediately, no keys needed)

Double-click `real-estate-website.html`, or serve the folder:

```bash
npx serve .            # or:  python -m http.server 8000
# then open http://localhost:3000  (or the printed URL)
```

In demo mode everything below works against 26 bundled, realistic listings and
browser `localStorage`. Demo admin login: **`admin@havenmark.in` / `Haven123!`**
(Admin Panel in the nav/footer). Demo user accounts are created via Sign Up and
stored locally with SHA-256-hashed passwords.

## What is fully functional

- **Homepage:** hero search (Buy/Rent/Commercial tabs, location with suggestions,
  type, budget), 6 clickable category cards, featured properties, popular locations,
  newly listed, builders, Why Choose Us, premium collection, How It Works,
  auto-rotating testimonials, owner CTA, newsletter, animated counters.
- **Search & filters (combined, live):** keyword partial-text search, city, locality
  (depends on city), type, Buy/Rent/Commercial, min/max budget, min beds/baths,
  min/max area, furnishing, ready-to-move/under-construction, new/luxury/verified
  toggles, amenity checkboxes. Apply, Reset (keeps your Buy/Rent/Commercial tab),
  results count, empty state with recovery action.
- **Sorting:** Featured, Newest, Price ↑, Price ↓, Area. **Grid / List / Map-split**
  views, Load More pagination (9 per page).
- **Property details:** 5-photo gallery with thumbnails, arrows, keyboard navigation
  and fullscreen lightbox; price + ₹/sq.ft. + indicative EMI; specs, amenities,
  full details table, nearby facilities, agent card, location map (by place name —
  no fabricated coordinates), similar properties — all rendered from the selected record.
- **Wishlist:** heart on every card/detail, Saved page, badge counter, persists
  across refreshes in `localStorage`.
- **Enquiry / Callback / Appointment:** validated forms (Indian mobile, email,
  future date + time slot for visits), duplicate-submission prevention, reference
  numbers, success shown **only after** the record is actually saved.
- **List Your Property:** full validated owner form with photo upload + preview;
  submissions stay **pending verification** and never auto-publish.
- **Auth:** Sign Up / Login / Logout / Forgot Password / Profile update.
- **Admin panel (role-protected):** live-property stats, add/edit/delete/feature
  properties, approve/reject owner submissions (approval publishes the listing),
  view enquiries and appointments.
- **Responsive** mobile/tablet/desktop layouts, mobile drawer menu and filter panel,
  accessible labels, focus states, lazy-loaded images with `onerror` fallbacks,
  SEO/Open-Graph meta.

## Demo mode vs production-connected features (honest boundaries)

| Capability | Demo mode (no keys) | With Supabase keys pasted into `CONFIG` |
|---|---|---|
| Browse/search/details/wishlist | Bundled 26 listings + localStorage | **Published `properties` rows replace demo data** (guarded loader falls back to demo data on any error) |
| Enquiries, appointments, submissions | Stored in `localStorage` ("hm_enquiries" etc.) | Inserted into Supabase tables (`inquiries`, `appointments`, `property_submissions`) via RLS-protected REST |
| Sign-up/login/logout/reset | Local demo accounts, SHA-256 hashed, clearly labelled in the auth modal | Real Supabase Auth (email confirmation, secure reset emails) |
| Admin panel | Demo-admin sign-in (local only, clearly labelled) | Header **Admin** link / `#admin`; sign-in verified server-side via `profiles.role='admin'` + RLS (`admin-migration.sql`) |
| Map | Leaflet + OpenStreetMap tiles, interactive pins with photo/price popups (no API key). Pins use stored `lat`/`lng` when present, otherwise a cached Nominatim geocode of the listed address — no invented coordinates | Same; optionally store verified `properties.lat`/`lng` for exact pins |
| Photos | 47 curated Unsplash CDN photos (all verified loading) | Supabase Storage bucket `property-images` (optional) |

## API configuration — exactly what to fill in

Open `real-estate-website.html`, find the `CONFIG` block at the top of the `<script>`
(also explained in comments there). All keys default to empty = demo mode.

| Variable | Public or secret? | Where to get it | Notes |
|---|---|---|---|
| `SUPABASE_URL` | Public | supabase.com → your project → Project Settings → API ("Project URL") | Safe in browser with RLS on |
| `SUPABASE_PUBLISHABLE_KEY` | Public (publishable/anon) | Same page ("publishable key" / anon key) | **Never** paste the `service_role` secret key here — it bypasses RLS |
| Map (Leaflet/OSM) | Public, no key | unpkg Leaflet 1.9.4 CDN + tiles from `CONFIG.OSM_TILE_URL` (default `tile.openstreetmap.org`) with © OpenStreetMap contributors attribution via `CONFIG.OSM_TILE_ATTRIBUTION` | No Google Maps dependency, no API key/secret. One Leaflet map + tile layer is reused across filter changes (only markers update). Public OSM tiles/Nominatim are low-volume only — point `OSM_TILE_URL` at a compliant hosted provider or your own tile server at production scale, and serve the page over HTTP(S) so browsers send a valid Referer |
| `IMAGE_API_KEY` | Public | Not needed — curated Unsplash CDN URLs are built in | Kept for future Unsplash-API use |
| `EMAIL_SERVICE_PUBLIC_KEY` / `EMAIL_SERVICE_TEMPLATE_ID` | Public | e.g. EmailJS dashboard | Optional; enquiry emails are not sent in demo mode |

**Security rules followed:** no secret keys in the file, no plain-text passwords,
RLS policies for every table, admin rights decided by database role (not hidden UI),
owner submissions require approval before publishing.

## Administrator Dashboard

**Where it is:** header **Admin** link (desktop nav, mobile menu, and footer) or directly at `#admin`.
The section always existed, but the desktop header had no Admin link (only the mobile menu and
footer did), and it only operated on local demo data — it is now fully wired to Supabase.

**Security model:** there are no hardcoded production admin credentials. In production mode the
Admin gate signs in through Supabase Auth and then verifies `profiles.role = 'admin'` on the
server (RLS `is_admin()`); changing browser local storage grants nothing. A trigger
(`prevent_role_self_escalation`, in `admin-migration.sql` / `database-schema.sql`) stops users
from promoting themselves. The old demo-admin credentials work **only** when no Supabase keys
are configured (demo mode, labelled on the gate).

**Screens:** Overview (live counts: properties, approved/published, pending + rejected
submissions, users, enquiries incl. pending, appointments) · Properties (search/status filter,
add/edit with status, address and image URLs, feature toggle, publish/draft, delete with
confirmation) · Property Approvals (owner, location, price, type, date, images; Approve publishes
to `properties`, Reject keeps it unpublished) · Users (search/role filter, submission counts,
promote/demote role) · Enquiries (search/status filter; New → In Progress → Resolved) ·
Appointments (status + date filters; Pending/Approved/Rejected). The sidebar collapses to a
horizontal scroll strip on mobile. To suspend an auth account, use Supabase Dashboard →
Authentication → Users → Ban user (no password data is ever shown in the dashboard).

**Required one-time setup:** run **`admin-migration.sql`** in Supabase Dashboard → SQL Editor
(adds enquiry/appointment `status` columns, admin update policies, the anti-self-promotion
trigger, and richer submission fields). Fresh installs get the same via `database-schema.sql`.

**Create the first administrator:**
1. On the website, **Sign Up** with the email you want to make admin (and confirm your email if enabled).
2. In Supabase Dashboard → SQL Editor, run:
   `update public.profiles set role = 'admin' where email = 'you@example.com';`
3. Sign in via the header **Admin** link with that account. Further admins can be promoted from
   Dashboard → Users → **Make Admin** (admins only, enforced by RLS).

### Supabase setup (5 minutes)

1. Create a project at supabase.com.
2. SQL Editor → paste **`database-schema.sql`** → Run.
3. Authentication → Providers → Email: enable Email + confirmations as desired.
4. Sign up once in the site, then in SQL: `update public.profiles set role='admin' where email='you@example.com';`
5. (Optional) Insert rows into `properties` (Dashboard → Table Editor) — they appear
   on the site automatically. Columns match the loader in the script.
6. Paste Project URL + publishable key into `CONFIG`. Reload.

## Deployment

The HTML file is deployable as a static page anywhere:

- **Netlify / Vercel:** drag the folder (or this single file renamed `index.html`) onto
  the dashboard, or `npx netlify deploy --dir=. --prod`.
- **GitHub Pages:** push `real-estate-website.html` (rename to `index.html` for the
  root URL), enable Pages from the branch.
- Keep the Supabase keys out of git history if you treat the URL as private —
  they are publishable by design, but rotate if leaked alongside a permissive RLS setup.

## Testing report (actually executed, 14 Dec 2026)

- **Node syntax check** of the extracted inline script — passed.
- **Pure filter-engine tests (Node):** 26 properties; Buy=18, Rent=4, Commercial=4,
  Under Construction=4; combined city+beds, budget+amenity, and multi-word search
  (`"whitefield villa"` → exactly the Whitefield villa) correct; price sorts correct;
  empty combinations return 0. INR formatting verified (`₹4.85 Cr`, `₹85,000` rent).
- **Automated DOM interaction suite (jsdom, 58 assertions — all passing):** homepage
  rendering (6 featured / 3 new / 3 premium / 6 categories / 4 builders), favourite
  toggle adds/removes exactly once, Buy pagination 9→18 via Load More, Mumbai filter,
  Reset behaviour, sort order, list/map toggles (map iframe renders), hero
  partial-text search, dynamic detail page (correct property, gallery arrows +
  thumbnails), appointment validation (bad phone rejected, valid stored, duplicate
  prevented, success only after save), saved-page persistence, owner submission
  stored as *pending* and **not** published, admin gate → login → stats →
  submission approval publishes the listing, appointments tab, logout, demo
  sign-up (password absent in plain text from storage), mobile menu, contact-form
  validation, newsletter storage, zero fatal JS errors.
- **Real-browser render (Microsoft Edge headless):** desktop (1440px) and mobile
  (390px) screenshots rendered successfully with the hero imagery loaded.
- **Image audit:** all 47 unique Unsplash photo IDs fetched individually — 47/47 OK
  (one dead ID found and replaced during QA).

Not tested against a live Supabase project (no credentials were supplied); the
Supabase code paths are guarded so a missing/unreachable backend can never break
browsing — it falls back to the bundled dataset.

## Code structure (inside the single file)

- `<style>` — CSS variables, sectioned components, responsive breakpoints (1100px / 640px).
- Inline SVG icon sprite (`#i-*`) — no icon font, no emoji icons.
- `<script>` sections: `CONFIG` → safe storage → helpers → image sets → 26-record
  dataset → merged data source (base + admin edits + approved submissions − deleted) →
  pure filter engine → favourites → card/detail rendering → routing (hash views) →
  modals → enquiry/appointment → auth → list-property → contact/newsletter →
  testimonials → admin → hero/filter wiring → `init()`.

Hash routes: `#home #buy #rent #commercial #new-projects #saved #list-property
#about #contact #admin #/property/:id` — all deep-linkable and back-button friendly.

## Troubleshooting

- **Images slow/offline:** every image has an `onerror` fallback; the site stays usable offline (map needs internet).
- **Auth says “Demo mode”:** expected until Supabase keys are pasted — see steps above.
- **Admin gate rejects you:** use the demo credentials above, or promote your Supabase profile to `admin` (SQL in the schema file).
- **Map blank:** the keyless Google embed can be blocked by some networks; the “Open in OpenStreetMap” link under it always works.
