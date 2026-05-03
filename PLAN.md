# Property Management Platform — Plan

A phone-first responsive property management web app for property crews. Map-driven UX with a polygon-drawing interface. SaaS-shaped (one company per org), built initially for a single demo crew.

## Stack

- **Next.js 15** (App Router) + React 19 + TypeScript
- **Supabase** — Postgres, Auth, Storage, Row-Level Security
- **Mapbox GL JS** + Mapbox Draw for polygons
- **Tailwind CSS + shadcn/ui**
- **Resend** for transactional email
- **Vercel** hosting
- Locale: Antigua (`America/Antigua`); currency XCD with USD toggle.
- All free tier.

## Roles

| Role | Summary |
|---|---|
| **Staff** | Phone-first field role. Can see only properties they're assigned to; enters utility readings, opens/updates issues, adds photos, requests POs (v2). Can view tenant contact info for their property. |
| **Manager** | Full property/unit/tenant/lease/payment management for their org. Approves POs (v2). Adds staff. Draws areas of interest on the map. |
| **Executive** | Adds managers. Full edit on everything. All edits audited (same as everyone else). |

Every write — by anyone, including executive — passes through a server action that records to `audit_log`. Edits do not destroy prior state.

## Data model

All tables: `id` (uuid), `org_id`, `created_at`, `created_by`, `updated_at`, `updated_by`, `deleted_at` (soft delete).

| Table | Key fields |
|---|---|
| `organizations` | name. Multi-crew root; everything scopes by `org_id`. |
| `users` | email, full_name, role (`staff`/`manager`/`executive`), active. Mirrors Supabase auth. |
| `property_assignments` | (user_id, property_id) — staff can be assigned to many properties. |
| `properties` | name, address, lat, lng, photo_url, owner_name (free text), is_single_unit (cached). |
| `units` | property_id, unit_number, size_sqft, rental_price, status (`occupied`/`vacant`/`not_managed`). |
| `utility_types` | manager-defined per org (water, electric, etc.). |
| `utility_readings` | unit_id, utility_type_id, period_month, value, cost. |
| `leases` | unit_id, start_date, end_date, monthly_rent, late_fee_rule (jsonb), pdf_url, previous_lease_id, status. |
| `lease_tenants` | join (lease_id, tenant_id) — many tenants per lease. |
| `tenants` | full_name, email, phone. |
| `rent_schedule` | auto-generated expected payments per lease per month. |
| `payments` | lease_id, amount, paid_on, method, expected_id (links to schedule row); `is_late`, `is_partial` computed. |
| `late_fees` | lease_id, amount, applied_on, reason, auto_or_manual. |
| `credits` | lease_id, amount, reason — used for overpayment refunds. |
| `issues` | property_id, unit_id (nullable), description, reported_by, reported_at, status, priority, photo_urls[]. |
| `maintenance_schedules` | name, frequency_months, next_due_date, target (property/unit). |
| `areas` | name, color, polygon (geojson), notes. |
| `audit_log` | entity_type, entity_id, action, changed_fields (jsonb), user_id, timestamp. |

Stub tables for v2: `vendors`, `purchase_orders`.

## Role matrix

| Action | Staff | Manager | Exec |
|---|:-:|:-:|:-:|
| Map — all properties | assigned only | ✓ | ✓ |
| Draw areas of interest | — | ✓ | ✓ |
| Create / edit property | — | ✓ | ✓ |
| Create / edit unit | — | ✓ | ✓ |
| Enter utility readings | ✓ | ✓ | ✓ |
| Open issue, update status, add photos | ✓ | ✓ | ✓ |
| View tenant contact (assigned property) | ✓ | ✓ | ✓ |
| Add tenant, upload lease PDF, create/renew lease | — | ✓ | ✓ |
| Record payment, apply/remove late fee, issue credit | — | ✓ | ✓ |
| Configure utility types | — | ✓ | ✓ |
| Assign staff to properties | — | ✓ | ✓ |
| Bulk CSV import | — | ✓ | ✓ |
| Add staff | — | ✓ | ✓ |
| Add manager | — | — | ✓ |
| Export dashboard PDF | — | ✓ | ✓ |
| View audit log | — | ✓ | ✓ |

## Versioning & audit

- **Updates**: live row gets the new value; `audit_log` row captures `{field: {old, new}}`, user, timestamp. One transaction.
- **Leases are special** — renewals create a new lease with `previous_lease_id` pointing to the prior. Lease history is a chain you can walk.
- **Card-level "last edited"** = most recent `audit_log` entry for the entity, surfaced on each unit/property card.
- **Full audit screen** = filterable view of `audit_log`.
- **Soft delete** via `deleted_at`. Hidden from queries, recoverable.

## Refresh strategy

Periodic, no websockets:
- Refetch on tab focus.
- Map + dashboard: every 60s.
- Unit detail: every 30s.
- Last-write-wins; the loser's value still lives in `audit_log`.

## Screens (phone-first responsive)

1. **Login** — email/password.
2. **Map** (default landing) — Mapbox canvas, collapsible left sheet listing properties scoped to role. Pins colored by aggregate unit status. Manager sees draw toolbar.
3. **Property detail** — header (photo, name, address, owner). If single-unit, inline unit panel. If multi-unit, grid of unit cards color-coded by status.
4. **Unit detail** — tenant + lease summary, PDF link, utility chart, issues list, maintenance schedule, audit footer.
5. **Tenant / lease form** — multi-tenant per lease, PDF upload.
6. **Payments view** (per lease) — schedule, received, late fees, credits.
7. **Dashboard** — KPI cards (occupancy %, vacant, rent collected MTD vs expected, late tenants, open issues, lease expirations 30/60/90), monthly rent + utility cost charts, late-tenants table, expirations table, PDF export.
8. **Audit log** — filterable.
9. **Settings** — utility types, staff assignments, user management.

## Build phases (~6 weeks to MVP)

**Week 1 — foundation.** Repo, Next.js + Supabase, auth, org/user/role guards, full schema migration.

**Week 2 — properties & units.** CRUD, Mapbox map + pins, polygon drawing, photo upload, single-unit shortcut.

**Week 3 — tenants, leases, payments.** Lease w/ PDF, rent schedule auto-gen, manual payment entry + matching, partial payments, late fee auto-calc + manual override.

**Week 4 — issues, utilities, maintenance.** Issue tracker w/ photos, monthly utility readings, recurring maintenance with next-due badge.

**Week 5 — dashboard, audit, refunds.** Dashboard + PDF export, audit log viewer + card footer, credit ledger.

**Week 6 — polish & demo.** CSV bulk import, email triggers (rent late, lease expiring, new issue, payment received), mobile QA, demo seed data.

## v2 backlog

Logged so they don't get lost:

- Tenant login / portal (pay, submit issues, view lease)
- Owner login / portal (view portfolio, financials)
- Purchase orders — full workflow (vendors, line items, approval flow, AP tracking)
- Sub-structure (building → floor → unit)
- Residential vs commercial distinction
- Tenant-side notifications (rent reminders, receipts)
- Security deposit tracking
- Accounting integrations (QuickBooks/Xero)
- Online payment processing (Stripe / Plaid ACH)
- Native mobile app
- Lease renewal workflow (templates, reminders) — v1 just stores PDFs and supports `previous_lease_id` chaining
- SSO (Google Workspace), MFA enforcement for executive role
