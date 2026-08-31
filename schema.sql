-- CoachOS Supabase schema
create extension if not exists pgcrypto;

do $$ begin create type public.user_role as enum ('admin','trainer','client'); exception when duplicate_object then null; end $$;
do $$ begin create type public.connection_status as enum ('pending','accepted','rejected'); exception when duplicate_object then null; end $$;
do $$ begin create type public.payment_status as enum ('pending','paid','refunded','failed'); exception when duplicate_object then null; end $$;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text unique not null,
  full_name text not null default '',
  role public.user_role not null default 'client',
  avatar_url text,
  bio text,
  specialty text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.access_codes (
  id uuid primary key default gen_random_uuid(),
  code text unique not null,
  role public.user_role not null default 'client',
  used_by uuid references public.profiles(id) on delete set null,
  used_at timestamptz,
  active boolean not null default true,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.connections (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.profiles(id) on delete cascade,
  trainer_id uuid not null references public.profiles(id) on delete cascade,
  status public.connection_status not null default 'pending',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(client_id, trainer_id)
);

create table if not exists public.programs (
  id uuid primary key default gen_random_uuid(),
  trainer_id uuid not null references public.profiles(id) on delete cascade,
  client_id uuid references public.profiles(id) on delete set null,
  title text not null,
  description text default '',
  content jsonb not null default '[]'::jsonb,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  body text not null,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  payer_id uuid not null references public.profiles(id) on delete cascade,
  trainer_id uuid references public.profiles(id) on delete set null,
  amount numeric(10,2) not null check(amount >= 0),
  currency text not null default 'USD',
  status public.payment_status not null default 'pending',
  provider text default 'demo',
  provider_payment_id text,
  created_at timestamptz not null default now()
);

create index if not exists idx_profiles_role on public.profiles(role);
create index if not exists idx_connections_client on public.connections(client_id);
create index if not exists idx_connections_trainer on public.connections(trainer_id);
create index if not exists idx_programs_client on public.programs(client_id);
create index if not exists idx_messages_pair on public.messages(sender_id,recipient_id,created_at desc);

create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path=public as $$
begin
  insert into public.profiles(id,email,full_name,role) values(new.id,new.email,coalesce(new.raw_user_meta_data->>'full_name',''),'client')
  on conflict (id) do update set email=excluded.email;
  return new;
end; $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

create or replace function public.is_admin() returns boolean language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.profiles where id=auth.uid() and role='admin'); $$;

create or replace function public.redeem_access_code(p_code text) returns public.user_role language plpgsql security definer set search_path=public as $$
declare r public.user_role; c_id uuid;
begin
 if auth.uid() is null then raise exception 'No autenticado'; end if;
 select id, role into c_id,r from public.access_codes where code=upper(trim(p_code)) and active=true and used_by is null for update;
 if c_id is null then raise exception 'Código inválido o ya utilizado'; end if;
 update public.access_codes set used_by=auth.uid(), used_at=now() where id=c_id;
 update public.profiles set role=r, updated_at=now() where id=auth.uid();
 return r;
end; $$;

create or replace function public.generate_access_code(p_role public.user_role default 'client') returns text language plpgsql security definer set search_path=public as $$
declare c text;
begin
 if not public.is_admin() then raise exception 'Solo administradores'; end if;
 loop
  c := upper(substr(md5(random()::text || clock_timestamp()::text),1,4)||'-'||substr(md5(random()::text),1,4)||'-'||substr(md5(random()::text),1,4));
  exit when not exists(select 1 from public.access_codes where code=c);
 end loop;
 insert into public.access_codes(code,role,created_by) values(c,p_role,auth.uid());
 return c;
end; $$;

alter table public.profiles enable row level security;
alter table public.access_codes enable row level security;
alter table public.connections enable row level security;
alter table public.programs enable row level security;
alter table public.messages enable row level security;
alter table public.payments enable row level security;

drop policy if exists profiles_self_or_admin on public.profiles;
create policy profiles_self_or_admin on public.profiles for all using(id=auth.uid() or public.is_admin()) with check(id=auth.uid() or public.is_admin());
drop policy if exists profiles_discovery on public.profiles;
create policy profiles_discovery on public.profiles for select using(auth.uid() is not null);

drop policy if exists access_admin on public.access_codes;
create policy access_admin on public.access_codes for select using(public.is_admin());

drop policy if exists connections_participants on public.connections;
create policy connections_participants on public.connections for select using(client_id=auth.uid() or trainer_id=auth.uid() or public.is_admin());
create policy connections_client_insert on public.connections for insert with check(client_id=auth.uid());
create policy connections_update on public.connections for update using(client_id=auth.uid() or trainer_id=auth.uid() or public.is_admin()) with check(client_id=auth.uid() or trainer_id=auth.uid() or public.is_admin());

drop policy if exists programs_access on public.programs;
create policy programs_access on public.programs for select using(trainer_id=auth.uid() or client_id=auth.uid() or public.is_admin());
create policy programs_trainer_insert on public.programs for insert with check(trainer_id=auth.uid());
create policy programs_trainer_update on public.programs for update using(trainer_id=auth.uid() or public.is_admin()) with check(trainer_id=auth.uid() or public.is_admin());
create policy programs_trainer_delete on public.programs for delete using(trainer_id=auth.uid() or public.is_admin());

drop policy if exists messages_participants on public.messages;
create policy messages_participants on public.messages for select using(sender_id=auth.uid() or recipient_id=auth.uid() or public.is_admin());
create policy messages_send on public.messages for insert with check(sender_id=auth.uid());
create policy messages_read on public.messages for update using(recipient_id=auth.uid()) with check(recipient_id=auth.uid());

drop policy if exists payments_participants on public.payments;
create policy payments_participants on public.payments for select using(payer_id=auth.uid() or trainer_id=auth.uid() or public.is_admin());
create policy payments_create on public.payments for insert with check(payer_id=auth.uid() or public.is_admin());

insert into public.access_codes(code,role) values
('ADMIN-DEMO-001','admin'),('TRAINER-DEMO-001','trainer'),('TRAINER-DEMO-002','trainer'),('CLIENT-DEMO-001','client'),('CLIENT-DEMO-002','client')
on conflict(code) do nothing;

grant execute on function public.redeem_access_code(text) to authenticated;
grant execute on function public.generate_access_code(public.user_role) to authenticated;
