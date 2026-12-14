-- ============================================================
-- Havenmark Estates — Supabase PostgreSQL schema + RLS policies
-- Paste into Supabase Dashboard → SQL Editor → New query → Run.
-- Frontend uses ONLY the publishable (anon) key. Never expose the
-- service-role key in real-estate-website.html.
-- ============================================================

-- ---------- Extensions ----------
create extension if not exists "pgcrypto";

-- ---------- profiles (role drives admin access) ----------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  email text unique,
  role text not null default 'user' check (role in ('user','admin')),
  created_at timestamptz not null default now()
);

-- ---------- properties ----------
create table if not exists public.properties (
  id bigint generated always as identity primary key,
  code text unique,
  title text not null,
  city text not null,
  locality text,
  address text,
  lat double precision check (lat between -90 and 90),
  lng double precision check (lng between -180 and 180),
  price bigint not null check (price >= 0),
  listing text not null default 'buy' check (listing in ('buy','rent','commercial')),
  type text not null default 'Apartment',
  beds int not null default 0,
  baths int not null default 0,
  area int not null default 0 check (area >= 0),
  carpet int,
  furnishing text,
  possession_status text default 'Ready to Move',
  possession text,
  floor text,
  parking text,
  featured boolean not null default false,
  verified boolean not null default true,
  is_new boolean not null default false,
  luxury boolean not null default false,
  builder text,
  images text[] not null default '{}',
  amenities text[] not null default '{}',
  description text default '',
  nearby jsonb not null default '[]'::jsonb,
  status text not null default 'published' check (status in ('published','draft')),
  created_at timestamptz not null default now()
);

-- Optional verified coordinates for exact Leaflet pins. When lat/lng are
-- null the site geocodes the listed address instead; never guess values.
alter table public.properties add column if not exists lat double precision check (lat between -90 and 90);
alter table public.properties add column if not exists lng double precision check (lng between -180 and 180);

-- ---------- property_images (optional normalised gallery) ----------
create table if not exists public.property_images (
  id bigint generated always as identity primary key,
  property_id bigint not null references public.properties(id) on delete cascade,
  image_url text not null,
  sort_order int not null default 0,
  created_at timestamptz not null default now()
);

-- ---------- favorites ----------
create table if not exists public.favorites (
  id bigint generated always as identity primary key,
  user_id uuid references auth.users(id) on delete cascade,
  property_id bigint references public.properties(id) on delete cascade,
  property_code text,
  created_at timestamptz not null default now(),
  unique (user_id, property_id)
);

-- ---------- inquiries (enquiry + callback) ----------
create table if not exists public.inquiries (
  id bigint generated always as identity primary key,
  property_id bigint,
  property_code text,
  full_name text not null,
  email text not null,
  phone text not null,
  message text default '',
  preferred_date date,
  preferred_time text,
  type text not null default 'enquiry',
  status text not null default 'new' check (status in ('new','in_progress','resolved')),
  created_at timestamptz not null default now()
);

-- ---------- appointments ----------
create table if not exists public.appointments (
  id bigint generated always as identity primary key,
  property_id bigint,
  property_code text,
  full_name text not null,
  email text not null,
  phone text not null,
  message text default '',
  preferred_date date,
  preferred_time text,
  type text not null default 'appointment',
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now()
);

-- ---------- property_submissions (owner listings, pending review) ----------
create table if not exists public.property_submissions (
  id bigint generated always as identity primary key,
  owner_name text,
  email text,
  phone text,
  title text,
  type text,
  listing_type text,
  city text,
  locality text,
  price bigint,
  area int,
  bedrooms int,
  bathrooms int,
  description text,
  images text[] not null default '{}',
  furnishing text,
  amenities text[] not null default '{}',
  possession_status text,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now()
);

-- ---------- Indexes ----------
create index if not exists idx_properties_city on public.properties(city);
create index if not exists idx_properties_listing on public.properties(listing);
create index if not exists idx_properties_status on public.properties(status);
create index if not exists idx_properties_featured on public.properties(featured);
create index if not exists idx_submissions_status on public.property_submissions(status);

-- ---------- Helper: admin check (security definer avoids RLS recursion) ----------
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

-- ---------- Auto-create profile on signup ----------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, email, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    new.email,
    'user'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- Prevent role self-escalation (users must not grant themselves admin) ----------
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

-- ---------- Row Level Security ----------
alter table public.profiles enable row level security;
alter table public.properties enable row level security;
alter table public.property_images enable row level security;
alter table public.favorites enable row level security;
alter table public.inquiries enable row level security;
alter table public.appointments enable row level security;
alter table public.property_submissions enable row level security;

-- profiles: own row read/update; admins read all
create policy "profiles_select_own_or_admin" on public.profiles
  for select using (auth.uid() = id or public.is_admin());
create policy "profiles_update_own" on public.profiles
  for update using (auth.uid() = id) with check (auth.uid() = id);
create policy "profiles_insert_own" on public.profiles
  for insert with check (auth.uid() = id);
create policy "profiles_update_admin" on public.profiles
  for update using (public.is_admin()) with check (public.is_admin());

-- properties: anyone reads published; only admins write
create policy "properties_select_published" on public.properties
  for select using (status = 'published' or public.is_admin());
create policy "properties_insert_admin" on public.properties
  for insert with check (public.is_admin());
create policy "properties_update_admin" on public.properties
  for update using (public.is_admin()) with check (public.is_admin());
create policy "properties_delete_admin" on public.properties
  for delete using (public.is_admin());

-- property_images: follow parent visibility
create policy "property_images_select" on public.property_images
  for select using (
    exists (select 1 from public.properties p
            where p.id = property_images.property_id
              and (p.status = 'published' or public.is_admin()))
  );
create policy "property_images_write_admin" on public.property_images
  for all using (public.is_admin()) with check (public.is_admin());

-- favorites: rows belong to the signed-in user
create policy "favorites_all_own" on public.favorites
  for all using (auth.uid() = user_id or public.is_admin())
  with check (auth.uid() = user_id or public.is_admin());

-- inquiries / appointments: visitors may create; only admins read
create policy "inquiries_insert_any" on public.inquiries
  for insert with check (true);
create policy "inquiries_select_admin" on public.inquiries
  for select using (public.is_admin());
create policy "inquiries_update_admin" on public.inquiries
  for update using (public.is_admin()) with check (public.is_admin());
create policy "appointments_insert_any" on public.appointments
  for insert with check (true);
create policy "appointments_select_admin" on public.appointments
  for select using (public.is_admin());
create policy "appointments_update_admin" on public.appointments
  for update using (public.is_admin()) with check (public.is_admin());

-- property_submissions: visitors may create (pending); only admins read/decide
create policy "submissions_insert_any" on public.property_submissions
  for insert with check (status = 'pending');
create policy "submissions_select_admin" on public.property_submissions
  for select using (public.is_admin());
create policy "submissions_update_admin" on public.property_submissions
  for update using (public.is_admin()) with check (public.is_admin());

-- ---------- Make yourself an admin (after signing up once) ----------
-- update public.profiles set role = 'admin'
-- where email = 'you@example.com';

-- ---------- Storage bucket for property photos (optional) ----------
-- Run in Dashboard → Storage → New bucket "property-images" (public),
-- then add a policy: authenticated users may insert; everyone may select.
-- insert into storage.buckets (id, name, public)
-- values ('property-images', 'property-images', true)
-- on conflict (id) do nothing;
