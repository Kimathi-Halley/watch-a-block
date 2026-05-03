-- Property Management Platform — initial schema (Week 1 foundation).
-- Run via: supabase db push, or paste into Supabase SQL editor.

create extension if not exists "pgcrypto";

-- ─────────────────────────────────────────────────────────────────────
-- Enums
-- ─────────────────────────────────────────────────────────────────────

create type user_role as enum ('staff', 'manager', 'executive');
create type unit_status as enum ('occupied', 'vacant', 'not_managed');
create type lease_status as enum ('active', 'ended', 'superseded');
create type payment_method as enum ('cash', 'check', 'bank_transfer', 'other');
create type issue_status as enum ('open', 'in_progress', 'resolved', 'closed');
create type issue_priority as enum ('low', 'medium', 'high', 'emergency');

-- ─────────────────────────────────────────────────────────────────────
-- Organizations (multi-crew root)
-- ─────────────────────────────────────────────────────────────────────

create table organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  currency text not null default 'XCD',
  timezone text not null default 'America/Antigua',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ─────────────────────────────────────────────────────────────────────
-- Users (mirrors auth.users with role + org)
-- ─────────────────────────────────────────────────────────────────────

create table users (
  id uuid primary key references auth.users(id) on delete cascade,
  org_id uuid not null references organizations(id) on delete cascade,
  email text not null unique,
  full_name text,
  role user_role not null default 'staff',
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index users_org_id_idx on users(org_id);

-- ─────────────────────────────────────────────────────────────────────
-- Properties
-- ─────────────────────────────────────────────────────────────────────

create table properties (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  name text not null,
  address text,
  lat double precision,
  lng double precision,
  photo_url text,
  owner_name text,
  is_single_unit boolean not null default false,
  created_at timestamptz not null default now(),
  created_by uuid references users(id),
  updated_at timestamptz not null default now(),
  updated_by uuid references users(id),
  deleted_at timestamptz
);

create index properties_org_id_idx on properties(org_id);
create index properties_deleted_at_idx on properties(deleted_at) where deleted_at is null;

-- ─────────────────────────────────────────────────────────────────────
-- Property assignments (staff ↔ property)
-- ─────────────────────────────────────────────────────────────────────

create table property_assignments (
  user_id uuid not null references users(id) on delete cascade,
  property_id uuid not null references properties(id) on delete cascade,
  assigned_at timestamptz not null default now(),
  assigned_by uuid references users(id),
  primary key (user_id, property_id)
);

create index property_assignments_property_id_idx on property_assignments(property_id);

-- ─────────────────────────────────────────────────────────────────────
-- Units
-- ─────────────────────────────────────────────────────────────────────

create table units (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  property_id uuid not null references properties(id) on delete cascade,
  unit_number text not null,
  size_sqft numeric,
  rental_price numeric,
  status unit_status not null default 'vacant',
  created_at timestamptz not null default now(),
  created_by uuid references users(id),
  updated_at timestamptz not null default now(),
  updated_by uuid references users(id),
  deleted_at timestamptz,
  unique (property_id, unit_number)
);

create index units_property_id_idx on units(property_id);
create index units_org_id_idx on units(org_id);

-- ─────────────────────────────────────────────────────────────────────
-- Tenants
-- ─────────────────────────────────────────────────────────────────────

create table tenants (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  full_name text not null,
  email text,
  phone text,
  created_at timestamptz not null default now(),
  created_by uuid references users(id),
  updated_at timestamptz not null default now(),
  updated_by uuid references users(id),
  deleted_at timestamptz
);

create index tenants_org_id_idx on tenants(org_id);

-- ─────────────────────────────────────────────────────────────────────
-- Leases (versioned via previous_lease_id chain)
-- ─────────────────────────────────────────────────────────────────────

create table leases (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  unit_id uuid not null references units(id) on delete cascade,
  start_date date not null,
  end_date date not null,
  monthly_rent numeric not null,
  late_fee_rule jsonb,           -- {grace_days, amount?: number, percent?: number}
  pdf_url text,
  previous_lease_id uuid references leases(id),
  status lease_status not null default 'active',
  created_at timestamptz not null default now(),
  created_by uuid references users(id),
  updated_at timestamptz not null default now(),
  updated_by uuid references users(id),
  deleted_at timestamptz
);

create index leases_unit_id_idx on leases(unit_id);
create index leases_org_id_idx on leases(org_id);

create table lease_tenants (
  lease_id uuid not null references leases(id) on delete cascade,
  tenant_id uuid not null references tenants(id) on delete cascade,
  primary key (lease_id, tenant_id)
);

-- ─────────────────────────────────────────────────────────────────────
-- Rent schedule (auto-generated expected payments per lease per month)
-- ─────────────────────────────────────────────────────────────────────

create table rent_schedule (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  lease_id uuid not null references leases(id) on delete cascade,
  due_date date not null,
  amount numeric not null,
  created_at timestamptz not null default now(),
  unique (lease_id, due_date)
);

create index rent_schedule_lease_id_idx on rent_schedule(lease_id);
create index rent_schedule_due_date_idx on rent_schedule(due_date);

-- ─────────────────────────────────────────────────────────────────────
-- Payments (manual entry, link to expected schedule row)
-- ─────────────────────────────────────────────────────────────────────

create table payments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  lease_id uuid not null references leases(id) on delete cascade,
  expected_id uuid references rent_schedule(id),
  amount numeric not null,
  paid_on date not null,
  method payment_method not null default 'cash',
  notes text,
  created_at timestamptz not null default now(),
  created_by uuid references users(id),
  updated_at timestamptz not null default now(),
  updated_by uuid references users(id),
  deleted_at timestamptz
);

create index payments_lease_id_idx on payments(lease_id);
create index payments_paid_on_idx on payments(paid_on);

-- ─────────────────────────────────────────────────────────────────────
-- Late fees and credits (separate ledger items)
-- ─────────────────────────────────────────────────────────────────────

create table late_fees (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  lease_id uuid not null references leases(id) on delete cascade,
  schedule_id uuid references rent_schedule(id),
  amount numeric not null,
  applied_on date not null,
  reason text,
  source text not null default 'auto',  -- 'auto' | 'manual'
  removed_at timestamptz,
  removed_by uuid references users(id),
  created_at timestamptz not null default now(),
  created_by uuid references users(id)
);

create index late_fees_lease_id_idx on late_fees(lease_id);

create table credits (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  lease_id uuid not null references leases(id) on delete cascade,
  amount numeric not null,
  reason text,
  created_at timestamptz not null default now(),
  created_by uuid references users(id)
);

create index credits_lease_id_idx on credits(lease_id);

-- ─────────────────────────────────────────────────────────────────────
-- Utility types & readings (per-org configurable; per-unit submeter)
-- ─────────────────────────────────────────────────────────────────────

create table utility_types (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  name text not null,
  unit_label text,                       -- 'kWh', 'gal', 'm3'…
  created_at timestamptz not null default now(),
  unique (org_id, name)
);

create table utility_readings (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  unit_id uuid not null references units(id) on delete cascade,
  utility_type_id uuid not null references utility_types(id) on delete cascade,
  period_month date not null,            -- always first of the month
  reading_value numeric,
  cost numeric,
  created_at timestamptz not null default now(),
  created_by uuid references users(id),
  unique (unit_id, utility_type_id, period_month)
);

create index utility_readings_unit_period_idx on utility_readings(unit_id, period_month);

-- ─────────────────────────────────────────────────────────────────────
-- Issues (property- or unit-level)
-- ─────────────────────────────────────────────────────────────────────

create table issues (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  property_id uuid not null references properties(id) on delete cascade,
  unit_id uuid references units(id) on delete cascade,
  description text not null,
  status issue_status not null default 'open',
  priority issue_priority not null default 'medium',
  photo_urls text[] not null default '{}',
  reported_by uuid references users(id),
  reported_at timestamptz not null default now(),
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references users(id),
  deleted_at timestamptz
);

create index issues_property_id_idx on issues(property_id);
create index issues_status_idx on issues(status) where deleted_at is null;

-- ─────────────────────────────────────────────────────────────────────
-- Maintenance schedules (recurring/preventive)
-- ─────────────────────────────────────────────────────────────────────

create table maintenance_schedules (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  property_id uuid references properties(id) on delete cascade,
  unit_id uuid references units(id) on delete cascade,
  name text not null,
  frequency_months integer not null,
  next_due_date date not null,
  notes text,
  created_at timestamptz not null default now(),
  created_by uuid references users(id),
  updated_at timestamptz not null default now(),
  updated_by uuid references users(id),
  deleted_at timestamptz,
  check (property_id is not null or unit_id is not null)
);

-- ─────────────────────────────────────────────────────────────────────
-- Areas of interest (drawn polygons)
-- ─────────────────────────────────────────────────────────────────────

create table areas (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  name text not null,
  color text,
  polygon jsonb not null,                -- GeoJSON Polygon
  notes text,
  created_at timestamptz not null default now(),
  created_by uuid references users(id),
  updated_at timestamptz not null default now(),
  updated_by uuid references users(id),
  deleted_at timestamptz
);

create index areas_org_id_idx on areas(org_id);

-- ─────────────────────────────────────────────────────────────────────
-- Audit log (every write, every entity)
-- ─────────────────────────────────────────────────────────────────────

create table audit_log (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id) on delete cascade,
  entity_type text not null,             -- 'property' | 'unit' | 'lease' | …
  entity_id uuid not null,
  action text not null,                  -- 'create' | 'update' | 'delete'
  changed_fields jsonb,                  -- {field: {old, new}}
  user_id uuid references users(id),
  occurred_at timestamptz not null default now()
);

create index audit_log_entity_idx on audit_log(entity_type, entity_id);
create index audit_log_org_time_idx on audit_log(org_id, occurred_at desc);

-- ─────────────────────────────────────────────────────────────────────
-- updated_at triggers
-- ─────────────────────────────────────────────────────────────────────

create or replace function set_updated_at()
returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

do $$
declare t text;
begin
  for t in
    select table_name from information_schema.columns
    where table_schema = 'public' and column_name = 'updated_at'
  loop
    execute format(
      'create trigger %I_updated_at before update on %I
       for each row execute function set_updated_at()',
      t, t
    );
  end loop;
end $$;
