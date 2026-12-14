-- ============================================================
-- Havenmark Estates — Administrator Dashboard migration
-- Run once in Supabase Dashboard → SQL Editor → New query → Run.
-- Safe to re-run: every statement is idempotent. No tables or
-- data are dropped. Requires the base schema (database-schema.sql).
-- ============================================================

-- ---------- 1) Status columns for enquiry / appointment tracking ----------
alter table public.inquiries
  add column if not exists status text not null default 'new'
  check (status in ('new','in_progress','resolved'));

alter table public.appointments
  add column if not exists status text not null default 'pending'
  check (status in ('pending','approved','rejected'));

create index if not exists idx_inquiries_status on public.inquiries(status);
create index if not exists idx_appointments_status on public.appointments(status);
create index if not exists idx_appointments_date on public.appointments(preferred_date);

-- ---------- 2) Richer owner-submission fields (images shown in Approvals) ----------
alter table public.property_submissions
  add column if not exists images text[] not null default '{}';
alter table public.property_submissions
  add column if not exists furnishing text;
alter table public.property_submissions
  add column if not exists amenities text[] not null default '{}';
alter table public.property_submissions
  add column if not exists possession_status text;

-- ---------- 3) Admin helper (re-created idempotently) ----------
create or replace function public.is_admin()
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

-- ---------- 4) Prevent self-promotion to admin ----------
-- profiles_update_own lets a signed-in user update their own row, which
-- would otherwise include the role column. This trigger (invoker, so
-- current_user is the caller's role) silently keeps role unchanged
-- unless the caller is already an admin, the service_role key, or a
-- direct SQL-editor (postgres) session.
create or replace function public.prevent_role_self_escalation()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  privileged boolean := public.is_admin()
    or current_user::text in ('postgres', 'service_role', 'supabase_admin');
begin
  if tg_op = 'INSERT' then
    if new.role = 'admin' and not privileged then
      new.role := 'user';
    end if;
  elsif tg_op = 'UPDATE' then
    if new.role is distinct from old.role and not privileged then
      new.role := old.role;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_prevent_role_self_escalation on public.profiles;
create trigger trg_prevent_role_self_escalation
  before insert or update of role on public.profiles
  for each row execute function public.prevent_role_self_escalation();

-- ---------- 5) Admin write policies the dashboard needs ----------
drop policy if exists "profiles_update_admin" on public.profiles;
create policy "profiles_update_admin" on public.profiles
  for update using (public.is_admin()) with check (public.is_admin());

drop policy if exists "inquiries_update_admin" on public.inquiries;
create policy "inquiries_update_admin" on public.inquiries
  for update using (public.is_admin()) with check (public.is_admin());

drop policy if exists "appointments_update_admin" on public.appointments;
create policy "appointments_update_admin" on public.appointments
  for update using (public.is_admin()) with check (public.is_admin());

-- ============================================================
-- MAKE YOURSELF THE FIRST ADMINISTRATOR
-- 1) Create/sign up a normal account on the website first.
-- 2) Then uncomment and run the statement below (replace email).
--    Running it in this SQL Editor works because the postgres
--    session is privileged in the trigger above.
-- ============================================================
-- update public.profiles set role = 'admin'
-- where email = 'you@example.com';
