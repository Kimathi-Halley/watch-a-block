-- Row-Level Security policies. Org-scoped: a user can only see/touch rows in their own org.
-- Run after 0001_initial_schema.sql.

-- Helper: lookup the current user's org and role from the users table.
create or replace function current_user_org() returns uuid
language sql stable security definer as $$
  select org_id from users where id = auth.uid()
$$;

create or replace function current_user_role() returns user_role
language sql stable security definer as $$
  select role from users where id = auth.uid()
$$;

-- Enable RLS on every domain table.
alter table organizations          enable row level security;
alter table users                  enable row level security;
alter table properties             enable row level security;
alter table property_assignments   enable row level security;
alter table units                  enable row level security;
alter table tenants                enable row level security;
alter table leases                 enable row level security;
alter table lease_tenants          enable row level security;
alter table rent_schedule          enable row level security;
alter table payments               enable row level security;
alter table late_fees              enable row level security;
alter table credits                enable row level security;
alter table utility_types          enable row level security;
alter table utility_readings       enable row level security;
alter table issues                 enable row level security;
alter table maintenance_schedules  enable row level security;
alter table areas                  enable row level security;
alter table audit_log              enable row level security;

-- Generic org-scoped policies (read for all org members; write per role enforced in app
-- via server actions — RLS here just blocks cross-org leaks).

create policy org_read on organizations
  for select using (id = current_user_org());

create policy users_read on users
  for select using (org_id = current_user_org());

-- Domain tables: read if same org. Staff additionally limited by property_assignments
-- for properties/units/issues — handled at the app layer for clarity. RLS here is the
-- safety net against cross-org reads.
do $$
declare t text;
begin
  for t in
    select unnest(array[
      'properties','units','tenants','leases','lease_tenants','rent_schedule',
      'payments','late_fees','credits','utility_types','utility_readings',
      'issues','maintenance_schedules','areas','audit_log','property_assignments'
    ])
  loop
    execute format(
      'create policy %I_org_read on %I for select using (
         %s
       )',
      t || '_org_read',
      t,
      case t
        when 'lease_tenants' then
          'exists (select 1 from leases l where l.id = lease_id and l.org_id = current_user_org())'
        when 'property_assignments' then
          'exists (select 1 from properties p where p.id = property_id and p.org_id = current_user_org())'
        else 'org_id = current_user_org()'
      end
    );
  end loop;
end $$;

-- Writes: gated by app-side server actions. To reinforce, allow writes for any authed
-- user inside their org — server actions check the role before issuing the SQL.
-- (You can tighten this later with role-aware policies once the app is stable.)
do $$
declare t text;
begin
  for t in
    select unnest(array[
      'properties','units','tenants','leases','lease_tenants','rent_schedule',
      'payments','late_fees','credits','utility_types','utility_readings',
      'issues','maintenance_schedules','areas','audit_log','property_assignments'
    ])
  loop
    execute format(
      'create policy %I_org_write on %I for all using (
         %s
       ) with check (
         %s
       )',
      t || '_org_write',
      t,
      case t
        when 'lease_tenants' then
          'exists (select 1 from leases l where l.id = lease_id and l.org_id = current_user_org())'
        when 'property_assignments' then
          'exists (select 1 from properties p where p.id = property_id and p.org_id = current_user_org())'
        else 'org_id = current_user_org()'
      end,
      case t
        when 'lease_tenants' then
          'exists (select 1 from leases l where l.id = lease_id and l.org_id = current_user_org())'
        when 'property_assignments' then
          'exists (select 1 from properties p where p.id = property_id and p.org_id = current_user_org())'
        else 'org_id = current_user_org()'
      end
    );
  end loop;
end $$;
