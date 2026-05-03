# Watch-a-Block

Property management platform for property crews. Map-driven UX with Mapbox, Supabase backend, Next.js 15 App Router. See [`PLAN.md`](./PLAN.md) for the full design.

## Stack

- Next.js 15 + React 19 + TypeScript
- Supabase (Postgres, Auth, Storage)
- Mapbox GL JS
- Tailwind v4
- Resend (email — added in Week 6)

## Setup

```bash
# 1. Install dependencies
npm install

# 2. Create your env file
cp .env.local.example .env.local
# Then fill in:
#   - NEXT_PUBLIC_SUPABASE_URL          (Supabase project → Settings → API)
#   - NEXT_PUBLIC_SUPABASE_ANON_KEY     (same)
#   - SUPABASE_SERVICE_ROLE_KEY         (same — keep secret)
#   - NEXT_PUBLIC_MAPBOX_TOKEN          (mapbox.com → Access tokens)

# 3. Apply the database migrations
#    Easiest: paste each file in order into the Supabase SQL Editor:
#      supabase/migrations/0001_initial_schema.sql
#      supabase/migrations/0002_rls_policies.sql
#    Or with the Supabase CLI:
#      supabase db push

# 4. Run the dev server
npm run dev
```

Open http://localhost:3000 → redirects to `/login`.

## First user / org bootstrap

The schema requires every `users` row to belong to an `organizations` row. To create the first user:

1. In Supabase Studio → Authentication → Add user (email + password).
2. In SQL Editor:
   ```sql
   insert into organizations (name) values ('Demo Crew') returning id;
   -- copy the returned UUID, then:
   insert into users (id, org_id, email, full_name, role)
   values ('<auth.users id>', '<org id>', '<email>', 'You', 'executive');
   ```
3. Sign in at `/login`.

A bootstrap script and admin UI for this lands in Week 1 polish.

## Project layout

```
src/
  app/
    login/page.tsx          # email+password sign in
    map/page.tsx            # default landing (shell — Mapbox in Week 2)
  lib/
    supabase/
      client.ts             # browser-side Supabase client
      server.ts             # server components / server actions client
      middleware.ts         # session refresh on every request
    audit.ts                # audit_log helper for all mutations
  middleware.ts             # wires Supabase session refresh
supabase/migrations/        # SQL schema + RLS policies
PLAN.md                     # design + phased build
```

## Build phase status

- [x] Week 1 foundation — repo, Next + Supabase wired, auth, schema, RLS, audit helper
- [ ] Week 2 — properties, units, Mapbox map, polygon drawing, photo upload
- [ ] Week 3 — tenants, leases, payments
- [ ] Week 4 — issues, utilities, maintenance
- [ ] Week 5 — dashboard, audit viewer, refunds
- [ ] Week 6 — CSV import, email triggers, polish
