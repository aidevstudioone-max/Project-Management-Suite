# ठिkaana Ops: database and team access

All team data (clients, tickets, vault, expenses, meetings, audit log and more) lives in the
Supabase table `thikops_state`, one row per section. The page holds it in memory only after
someone signs in, and the database refuses everyone who is not in `thikops_members`.

The public ("anon") key in `thikaana-ops.html` and `track.js` is meant to be public. It is safe
only while the rules in `security/` are in place. **Never commit a password or the
`service_role` key. This repository and the live page are public.**

## Give someone access

1. Supabase > **Authentication > Users > Add user > Create new user**. Tick **Auto Confirm User**.
2. Add their email to the list in `security/1_team_access.sql` and run the file in the SQL Editor.
3. They sign in, then change the password in **Settings > Change your password**.

If their email matches an employee in the Employees tab, the portal signs them in under that name,
so the History tab shows who really made each change.

## Remove someone

Authentication > Users > delete the user. Their access ends straight away.

## Forgotten password

There is no reset link on the sign-in page. Delete the user, then follow "Give someone access"
again. No portal data is lost.

## First-time lock-down

Run `security/1_team_access.sql`, publish the page, confirm that everyone can sign in, then run
`security/2_lock_database.sql`. Keep **Authentication > Sign In / Providers > Allow new users to
sign up** switched off.

## Backups

**Settings > Reset Shared Data** deletes the real data for the whole team. Export the
`thikops_state` table as CSV from the Table Editor now and then.

---

# Footfall — website visitor analytics for thikaana.co

The **Footfall** section (under ठिkaana Workspace) shows live visitor stats for
`https://www.thikaana.co/`. It uses its own table, separate from the shared state.

## 1. Create the footfall table

**SQL Editor → New query → Run:**

```sql
create table public.thikops_footfall (
  id           bigint generated always as identity primary key,
  site         text not null default 'thikaana.co',
  product      text,          -- null = marketing website; else a product id (e.g. 'coaching-erp')
  path         text,
  referrer     text,
  visitor_id   text,
  session_id   text,
  user_agent   text,
  country      text,          -- from the visitor's IP (ipwho.is)
  country_code text,
  region       text,          -- state or region
  city         text,
  ts           timestamptz not null default now()
);
create index thikops_footfall_ts_idx on public.thikops_footfall (ts desc);

alter table public.thikops_footfall enable row level security;

-- Access rules are in security/1_team_access.sql and security/2_lock_database.sql.
```

> Websites can only add visits; only signed-in team members can read them. Anyone who
> finds the public key could still send fake visits, but cannot read or change anything.

### Already have the table? Add the new columns

If `thikops_footfall` was created before country / city / product tracking, run this
once (safe to re-run):

```sql
alter table public.thikops_footfall
  add column if not exists product      text,
  add column if not exists country      text,
  add column if not exists country_code text,
  add column if not exists region       text,
  add column if not exists city         text;
```

## 2. Add the tracker to the website and each product

Put this in the `<head>` of every page (or the shared template / footer include).
Keep `data-site="thikaana.co"` everywhere so it all rolls up together — the optional
`data-product` tag is what separates a product from the marketing site.

```html
<!-- marketing website -->
<script defer src="https://portal.thikaana.co/track.js" data-site="thikaana.co"></script>

<!-- a product -->
<script defer src="https://portal.thikaana.co/track.js" data-site="thikaana.co" data-product="coaching-erp"></script>
```

Product ids the Footfall screen already knows about: `coaching-erp`, `medicore`,
`eduvia`, `ops-portal`. To add more, edit `FOOTFALL_PROPS` near the top of the
`<script>` in `thikaana-ops.html`. The Footfall → **Setup** panel shows a
copy-paste snippet for each one.

`track.js` lives in this repo and is served by GitHub Pages. It writes one row per
page view: path, referrer, a per-browser `visitor_id` (localStorage), a per-tab
`session_id` (sessionStorage), and country / city from a one-per-day IP lookup via
the free [ipwho.is](https://ipwho.is) API (cached in localStorage, 1.2s fail-safe
so it never blocks the beacon). No cookies, no personal data stored.

## 3. Watch it in the app

Open **Footfall** or **Traffic** in ठिkaana Ops. It shows page views, unique visitors, sessions,
a per-day chart, top pages, top referrers and a live "recent visits" feed, plus:

- **Property tabs** (All / Website / each product) to filter everything below.
- **Website vs products** — how many visitors saw only the site, only a product, or both.
- **Visitors by country & city** — click a country to drill into its cities.

It auto-refreshes every 30 seconds while the tab is open. Ranges: 7 / 30 / 90 days.

Until a snippet is live somewhere the section just says "no visits recorded yet" —
that's expected, not an error.

## Inspecting / clearing footfall data

Table Editor → **thikops_footfall**. To wipe it: `delete from public.thikops_footfall;`
in the SQL Editor.
