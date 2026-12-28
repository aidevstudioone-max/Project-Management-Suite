-- STEP 2 of 2. Closes public access. Run ONLY after the new portal is live and you have signed in to it.
-- Everything is one transaction: if any part fails, nothing changes.
begin;

do $$
declare p record;
begin
  if not exists (select 1 from public.thikops_members) then
    raise exception 'No team members found. Run 1_team_access.sql first.';
  end if;
  -- Remove every old policy on the two tables, whatever it was called.
  for p in select tablename, policyname from pg_policies
           where schemaname = 'public' and tablename in ('thikops_state','thikops_footfall')
             and policyname not in ('team full access','team reads traffic')
  loop execute format('drop policy %I on public.%I', p.policyname, p.tablename); end loop;
end $$;

alter table public.thikops_state    enable row level security;
alter table public.thikops_footfall enable row level security;

revoke all on public.thikops_state    from anon;
revoke all on public.thikops_footfall from anon;
revoke insert, update, delete, truncate on public.thikops_footfall from authenticated;

-- Websites may still record a visit, and nothing else.
grant insert on public.thikops_footfall to anon, authenticated;
create policy "sites record visits" on public.thikops_footfall
  for insert to anon, authenticated with check (site = 'thikaana.co');

commit;

-- Result: every row should say OK. Send any CHECK row to whoever maintains the portal.
select c.relname as table_name,
  case
    when c.relname = 'thikops_state' or c.relname = 'thikops_members' or c.relname = 'thikops_footfall' then
      case when c.relrowsecurity
            and not has_table_privilege('anon', c.oid, 'select')
            and not has_table_privilege('anon', c.oid, 'update')
            and not has_table_privilege('anon', c.oid, 'delete')
           then 'OK: locked' else 'CHECK: still open' end
    when has_table_privilege('anon', c.oid, 'select')
      and (not c.relrowsecurity or exists (
        select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname
          and p.roles && array['anon','public']::name[]))
      then 'CHECK: another table the public may be able to read'
    else 'OK' end as result
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind in ('r','p')
order by result, table_name;
