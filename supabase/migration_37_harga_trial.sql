-- ========== migration_37_harga_trial.sql ==========
-- SSR SPACE migration 37: harga skema A + trial Pro 14 hari (P2-7, 2026-12-18).
-- Keputusan Sendy: 6 bulan Rp30.000 (tetap), 1 tahun Rp49.900,
-- permanen Rp99.000. Lynk di luar app tidak disentuh.
-- Jalankan SETELAH migration_26 (plan_pricing/payment_orders) dan
-- migration_20 (user_entitlements/org_plan/plan_status).
-- Idempotent: upsert harga, unique index if not exists, RPC or replace.
-- Pengguna yang sudah bayar: masa aktif/hak TIDAK berubah — migrasi ini
-- hanya mengubah harga jual berikutnya + menambah jalur trial.
-- Trial: sekali per akun (unique index source='trial'), tanpa kartu,
-- mulai eksplisit via RPC start_pro_trial dari paywall. Entitlement
-- trial memakai jalur org_plan yang sama dengan VIP, jadi semua gate
-- server (check_quota/trigger) terbuka selama trial dan tertutup lagi
-- sesudah habis tanpa menghapus data apa pun.

-- 1. Harga skema A (sumber kebenaran plan_pricing; QRIS dinamis
--    create-qris-order membaca price_idr dari sini).
insert into plan_pricing (plan_code, name, price_idr, duration_days, benefits, is_active)
values
  ('6bulan', '6 Bulan', 30000, 180, '["Akses SSR-SPACE 6 bulan"]'::jsonb, true),
  ('1tahun', '1 Tahun', 49900, 365, '["Akses SSR-SPACE 1 tahun"]'::jsonb, true),
  ('permanen', 'Permanen', 99000, null, '["Akses SSR-SPACE permanen"]'::jsonb, true)
on conflict (plan_code) do update
  set name = excluded.name,
      price_idr = excluded.price_idr,
      duration_days = excluded.duration_days,
      benefits = excluded.benefits,
      is_active = true;

-- 2. Sekali trial per akun, ditegakkan DB (bukan sekadar cek RPC).
create unique index if not exists user_entitlements_user_trial_uidx
  on user_entitlements (user_id) where source = 'trial';

-- 3. Kelayakan trial pemanggil untuk satu org.
--    Pernah Pro = pernah entitlement apa pun (VIP/trial/dll), pernah
--    bayar QRIS lunas, atau owner workspace yang pernah/sedang Pro
--    (kolom plan tetap 'pro' sesudah expiry, jadi riwayat terbaca).
--    Trial hanya bisa dimulai owner workspace aktif: entitlement
--    melekat ke owner di org_plan, memulai sebagai anggota biasa
--    akan membuang jatah trial tanpa membuka apa pun.
create or replace function public.trial_eligibility(p_org_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_trial_exp timestamptz;
  v_used boolean;
  v_owner boolean;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select e.expires_at into v_trial_exp
  from user_entitlements e
  where e.user_id = v_uid and e.source = 'trial'
  limit 1;

  v_used := exists (
      select 1 from user_entitlements e where e.user_id = v_uid
    )
    or exists (
      select 1 from payment_orders po
      where po.user_id = v_uid and po.status = 'paid'
    )
    or exists (
      select 1 from org_members m
      join organizations o on o.id = m.org_id
      where m.user_id = v_uid and m.role = 'owner' and o.plan = 'pro'
    );

  v_owner := exists (
    select 1 from org_members m
    where m.org_id = p_org_id and m.user_id = v_uid and m.role = 'owner'
  );

  return jsonb_build_object(
    'trial_available', (not v_used) and v_owner,
    'trial_used', v_used,
    'trial_active', v_trial_exp is not null and v_trial_exp > now(),
    'trial_expires_at', v_trial_exp,
    'trial_days_left', case
      when v_trial_exp is null or v_trial_exp <= now() then 0
      else ceil(extract(epoch from (v_trial_exp - now())) / 86400)::int
    end
  );
end $$;

revoke all on function public.trial_eligibility(uuid) from public, anon;
grant execute on function public.trial_eligibility(uuid) to authenticated;

-- 4. plan_status diperluas: source membedakan trial, plus status trial
--    pemanggil. Kunci lama (plan/source/expires_at) dipertahankan persis
--    agar app lama tetap jalan; source VIP tetap 'vip'.
create or replace function public.plan_status(p_org_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_org_exp timestamptz;
  v_ent_exp timestamptz;
  v_ent_source text;
  v_trial jsonb;
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if not exists (select 1 from org_members
                 where org_id = p_org_id and user_id = auth.uid()) then
    raise exception 'NOT_MEMBER';
  end if;

  v_trial := public.trial_eligibility(p_org_id);

  select o.plan_expires_at into v_org_exp
  from organizations o
  where o.id = p_org_id
    and o.plan = 'pro'
    and (o.plan_expires_at is null or o.plan_expires_at > now());
  if found then
    return jsonb_build_object(
      'plan', 'pro', 'source', 'org', 'expires_at', v_org_exp) || v_trial;
  end if;

  select e.expires_at,
         case when e.source = 'vip_code' then 'vip' else e.source end
    into v_ent_exp, v_ent_source
  from user_entitlements e
  join org_members m on m.user_id = e.user_id
  where m.org_id = p_org_id
    and m.role = 'owner'
    and (e.expires_at is null or e.expires_at > now())
  order by e.expires_at nulls first
  limit 1;
  if found then
    return jsonb_build_object(
      'plan', 'pro', 'source', v_ent_source,
      'expires_at', v_ent_exp) || v_trial;
  end if;

  return jsonb_build_object(
    'plan', 'free', 'source', null, 'expires_at', null) || v_trial;
end $$;

revoke all on function public.plan_status(uuid) from public, anon;
grant execute on function public.plan_status(uuid) to authenticated;

-- 5. Mulai trial 14 hari. Idempoten selama trial aktif (double-tap
--    mengembalikan trial yang sama); sesudah pernah Pro/trial ditolak
--    TRIAL_USED; bukan owner ditolak TRIAL_NOT_OWNER (jatah tak hangus).
create or replace function public.start_pro_trial(p_org_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_elig jsonb;
  v_exp timestamptz;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if not exists (select 1 from org_members
                 where org_id = p_org_id and user_id = v_uid) then
    raise exception 'NOT_MEMBER';
  end if;

  v_elig := public.trial_eligibility(p_org_id);

  if (v_elig->>'trial_active')::boolean then
    return jsonb_build_object(
      'plan', 'pro', 'source', 'trial',
      'expires_at', v_elig->'trial_expires_at',
      'days_left', (v_elig->>'trial_days_left')::int);
  end if;
  if (v_elig->>'trial_used')::boolean then
    raise exception 'TRIAL_USED';
  end if;
  if not (v_elig->>'trial_available')::boolean then
    raise exception 'TRIAL_NOT_OWNER';
  end if;

  v_exp := now() + interval '14 days';
  begin
    insert into user_entitlements (user_id, plan, expires_at, source, source_ref)
    values (v_uid, 'pro', v_exp, 'trial', 'trial14');
  exception when unique_violation then
    -- Balapan double-tap: baris trial pemenang yang berlaku.
    select e.expires_at into v_exp
    from user_entitlements e
    where e.user_id = v_uid and e.source = 'trial'
    limit 1;
    if v_exp is null or v_exp <= now() then
      raise exception 'TRIAL_USED';
    end if;
  end;

  return jsonb_build_object(
    'plan', 'pro', 'source', 'trial', 'expires_at', v_exp,
    'days_left', ceil(extract(epoch from (v_exp - now())) / 86400)::int);
end $$;

revoke all on function public.start_pro_trial(uuid) from public, anon;
grant execute on function public.start_pro_trial(uuid) to authenticated;
