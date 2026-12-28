-- STEP 1 of 2. Gives approved team accounts access. Safe to run while the current portal is live.
-- Before running: create the team's users in Authentication > Users (tick "Auto Confirm User").

create table if not exists public.thikops_members (
  user_id  uuid primary key references auth.users(id) on delete cascade,
  email    text not null,
  added_at timestamptz not null default now()
);
alter table public.thikops_members enable row level security;
revoke all on public.thikops_members from anon, authenticated;
grant select on public.thikops_members to authenticated;
drop policy if exists "members see own row" on public.thikops_members;
create policy "members see own row" on public.thikops_members
  for select to authenticated using (user_id = (select auth.uid()));

-- The approved team. To add someone later: create their user, add the email here, run this file again.
insert into public.thikops_members (user_id, email)
select id, lower(email) from auth.users
where email_confirmed_at is not null
  and lower(email) in (
    'ankit@thikaana.co',
    'chandan@thikaana.co',
    'bhuvanesh@thikaana.co',
    'irfan@thikaana.co'
  )
on conflict (user_id) do nothing;

create or replace function public.is_thikops_member() returns boolean
language sql stable security definer set search_path = ''
as $$ select exists (select 1 from public.thikops_members m where m.user_id = (select auth.uid())) $$;
revoke all on function public.is_thikops_member() from public, anon;
grant execute on function public.is_thikops_member() to authenticated;

grant select, insert, update, delete on public.thikops_state to authenticated;
drop policy if exists "team full access" on public.thikops_state;
create policy "team full access" on public.thikops_state
  for all to authenticated
  using ((select public.is_thikops_member())) with check ((select public.is_thikops_member()));

grant select on public.thikops_footfall to authenticated;
drop policy if exists "team reads traffic" on public.thikops_footfall;
create policy "team reads traffic" on public.thikops_footfall
  for select to authenticated using ((select public.is_thikops_member()));

-- Check: this must list exactly the people who should have access.
select email, added_at from public.thikops_members order by email;
