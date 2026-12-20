-- Migration 41 (batch +365, 20 Des 2026): model server Mang AI
-- disamakan jalur kunci manual (sb/google/gemini-3.5-flash-lite
-- lewat router, kunci sebagai Edge Function secret). Kuota AI
-- per plan tetap ditegakkan server dan kini BERBATAS untuk
-- semua plan: Gratis 30 panggilan/bulan (tetap), Pro
-- 1.000 panggilan/bulan (sebelumnya tanpa batas). Kind lain
-- tidak berubah. Idempotent (CREATE OR REPLACE).

create or replace function public.check_quota(p_org_id uuid, p_kind text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_plan text := 'free';
  v_used int := 0;
  v_limit int := 0;
  v_pro int := 0;
  v_month text := to_char(current_date, 'YYYY-MM');
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if coalesce(p_kind, '') not in (
    'auto', 'members', 'workspaces', 'wallets', 'budgets', 'ai'
  ) then
    raise exception 'QUOTA_UNKNOWN_KIND';
  end if;

  if p_kind = 'workspaces' then
    select count(*) into v_used
    from org_members where user_id = auth.uid();
    v_limit := 2;
    select count(*) into v_pro
    from organizations o
    join org_members m on m.org_id = o.id
    where m.user_id = auth.uid() and public.org_plan(o.id) = 'pro';
    return jsonb_build_object(
      'allowed', v_used < v_limit or v_pro > 0,
      'used', v_used, 'limit', v_limit, 'plan',
      case when v_pro > 0 then 'pro' else 'free' end);
  end if;

  if not exists (select 1 from org_members
                 where org_id = p_org_id and user_id = auth.uid()) then
    raise exception 'NOT_MEMBER';
  end if;
  v_plan := public.org_plan(p_org_id);

  if p_kind = 'auto' then
    v_limit := 150;
    select count(*) into v_used
    from transactions
    where org_id = p_org_id
      and source_package is not null
      and date >= date_trunc('month', current_date)::date;
  elsif p_kind = 'members' then
    v_limit := 3;
    select count(*) into v_used
    from org_members where org_id = p_org_id;
  elsif p_kind = 'wallets' then
    v_limit := 7;
    select count(*) into v_used
    from wallets where org_id = p_org_id;
  elsif p_kind = 'budgets' then
    v_limit := 7;
    select count(*) into v_used
    from budgets where org_id = p_org_id and month = v_month;
  else
    -- 'ai': batas per plan, dua-duanya berbatas (+365).
    v_limit := case when v_plan = 'pro' then 1000 else 30 end;
    select count(*) into v_used
    from ai_usage
    where org_id = p_org_id
      and user_id = auth.uid()
      and created_at >= date_trunc('month', now());
  end if;

  return jsonb_build_object(
    'allowed',
      case when p_kind = 'ai' then v_used < v_limit
           else v_plan <> 'free' or v_used < v_limit end,
    'used', v_used, 'limit', v_limit, 'plan', v_plan);
end $$;

revoke all on function public.check_quota(uuid, text) from public, anon;
grant execute on function public.check_quota(uuid, text) to authenticated;

-- Roadmap tetap tepat 5 item; item suara diperbarui jujur
-- (kini juga jalan lewat server tanpa kunci manual).
update roadmap_items
set description = 'Catat transaksi cukup dengan bicara, AI menyusun drafnya — kini juga lewat Mang AI Server tanpa kunci manual.',
    updated_at = now()
where id = 'rm-mang-ai-voice';

insert into announcements (id, title, body, kind, pinned, published_at)
values (
  '2026-12-20-mang-ai-server-model-sama',
  'Mang AI Server kini model yang sama',
  'Mang AI tanpa kunci manual kini memakai model yang sama cepatnya dengan jalur kunci sendiri, untuk chat, scan struk, dan suara. Kuota tetap per paket: Gratis 30 panggilan/bulan, Pro 1.000 panggilan/bulan, reset tiap tanggal 1.',
  'update', false, '2026-12-20T00:00:00Z'
)
on conflict (id) do nothing;
