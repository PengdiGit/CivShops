-- Preview shops stay hidden until released. Visible to the head admin, Salerno, and the test accounts.
begin;

alter table public.shops
  add column if not exists testers_only boolean not null default false;

create or replace function public.can_see_preview_shops()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and (
        p.is_head
        or p.id in (
          '8599b941-4c33-4a79-89dc-d82f3d18dabf'::uuid,
          'c1b50103-210b-4ddf-88ad-51c1f0ba2377'::uuid,
          '0356cb03-b7c0-4b8d-8a55-ae415124c0f2'::uuid
        )
      )
  );
$$;

revoke all on function public.can_see_preview_shops() from public;
grant execute on function public.can_see_preview_shops() to anon, authenticated, service_role;

drop policy if exists "read shops" on public.shops;
create policy "read shops" on public.shops
for select
using (
  (
    (not still_timed_out(timed_out, timed_out_until))
    and (not archived)
    and is_open
    and account_ok(owner_id)
    and ((not testers_only) or public.can_see_preview_shops())
  )
  or owns_shop(id)
  or (is_staff() and ((not testers_only) or public.can_see_preview_shops()))
);

drop policy if exists "custom read shops" on public.shops;
create policy "custom read shops" on public.shops
for select
to authenticated
using (
  (
    (select public.has_permission('mod_reports'))
    or (select public.has_permission('mod_shops'))
    or (select public.has_permission('mod_listings'))
    or (select public.has_permission('mod_comments'))
    or (select public.has_permission('mod_tips'))
    or (select public.has_permission('mod_delete_comments'))
    or (select public.has_permission('admin_accounts'))
    or (select public.has_permission('admin_delete_shops'))
    or (select public.has_permission('admin_transfer_shops'))
    or (select public.has_permission('admin_alias'))
    or (select public.has_permission('admin_sales'))
  )
  and ((not testers_only) or public.can_see_preview_shops())
);

drop policy if exists "read listings" on public.listings;
create policy "read listings" on public.listings
for select
using (
  (
    is_staff()
    and exists (
      select 1 from public.shops s
      where s.id = listings.shop_id
        and ((not s.testers_only) or public.can_see_preview_shops())
    )
  )
  or owns_shop(shop_id)
  or (
    (not still_timed_out(timed_out, timed_out_until))
    and exists (select 1 from public.shops s where s.id = listings.shop_id)
  )
);

drop policy if exists "custom read listings" on public.listings;
create policy "custom read listings" on public.listings
for select
to authenticated
using (
  (
    (select public.has_permission('mod_reports'))
    or (select public.has_permission('mod_shops'))
    or (select public.has_permission('mod_listings'))
    or (select public.has_permission('mod_tips'))
    or (select public.has_permission('admin_accounts'))
    or (select public.has_permission('admin_delete_shops'))
    or (select public.has_permission('admin_transfer_shops'))
  )
  and exists (
    select 1 from public.shops s
    where s.id = listings.shop_id
      and ((not s.testers_only) or public.can_see_preview_shops())
  )
);

do $$
declare
  def text;
begin
  def := pg_get_functiondef('public.market_now(boolean)'::regprocedure);
  if position('testers_only' in def) = 0 then
    def := replace(
      def,
      'and not p.timed_out',
      'and not p.timed_out and not coalesce(s.testers_only, false)'
    );
    execute def;
  end if;
end $$;

commit;
