-- Suite test RLS SSR SPACE — dijalankan run.sh SETELAH schema + baseline squash.
-- Aktor: `set role authenticated` + `set test.user_id = '<uuid>'` (lihat setup.sql).
-- Konvensi: kegagalan assert = exception → psql ON_ERROR_STOP → CI merah.

-- ===== Helper =====
create or replace function public.t_assert(p_ok boolean, p_name text)
returns text language plpgsql as $$
begin
  if p_ok is distinct from true then
    raise exception 'ASSERT GAGAL: %', p_name;
  end if;
  return 'ok: ' || p_name;
end $$;

-- ===== Fixture =====
insert into auth.users (id) values
  ('11111111-1111-4111-8111-111111111111'),  -- alice
  ('22222222-2222-4222-8222-222222222222'),  -- bob (pengintai)
  ('33333333-3333-4333-8333-333333333333')   -- carol (join via invite)
on conflict (id) do nothing;

-- Org dibuat lewat jalur kebijakan (uji positif "auth create org" + "join own org")
set role authenticated;

set test.user_id = '11111111-1111-4111-8111-111111111111';
insert into organizations (id, name, created_by)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Org A',
        '11111111-1111-4111-8111-111111111111');
insert into org_members (org_id, user_id, role)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
        '11111111-1111-4111-8111-111111111111', 'owner');

set test.user_id = '22222222-2222-4222-8222-222222222222';
insert into organizations (id, name, created_by)
values ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2', 'Org B',
        '22222222-2222-4222-8222-222222222222');
insert into org_members (org_id, user_id, role)
values ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
        '22222222-2222-4222-8222-222222222222', 'owner');

-- Seed data org A (superuser, bypass RLS) supaya tes isolasi baca bermakna.
reset role;
insert into wallets (id, org_id, name, type) values
  ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeee01', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Kas A', 'cash'),
  ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeee02', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2', 'Kas B', 'cash');
insert into transactions (id, org_id, type, amount, wallet_id, category, note, date, created_by) values
  ('dddddddd-dddd-4ddd-8ddd-ddddddddddd1', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
   'in', 50000, 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee01', 'Gaji', 'seed', current_date,
   '11111111-1111-4111-8111-111111111111'),
  ('dddddddd-dddd-4ddd-8ddd-ddddddddddd2', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
   'out', 10000, 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee02', 'Makan', 'seed', current_date,
   '22222222-2222-4222-8222-222222222222');
insert into budgets (org_id, category, month, limit_amount)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Makan', '2026-09', 500000);
insert into subscriptions (org_id, plan, status)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'pro', 'active');

-- ===== T01: regresi migration_08 (RLS recursion) =====
-- Dulu: policy SELECT org_members subquery org_members → "Gagal memuat dompet".
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert((select count(*) from org_members) = 1,
  'T01 baca org_members sendiri tanpa recursion');
select t_assert((select count(*) from wallets) = 1,
  'T01 baca wallets member (query org_members) tanpa recursion');
select t_assert((select count(*) from organizations) = 1,
  'T01 baca organizations member');

-- ===== T02: isolasi baca lintas org (bob vs org A) =====
set test.user_id = '22222222-2222-4222-8222-222222222222';
select t_assert((select count(*) from organizations) = 1,
  'T02 bob hanya melihat Org B');
select t_assert((select count(*) from wallets where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 0,
  'T02 wallets org A tak terlihat bob');
select t_assert((select count(*) from transactions where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 0,
  'T02 transaksi org A tak terlihat bob');
select t_assert((select count(*) from audit_logs where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 0,
  'T02 audit_logs org A tak terlihat bob');
select t_assert((select count(*) from budgets where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 0,
  'T02 budgets org A tak terlihat bob');
select t_assert((select count(*) from subscriptions where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 0,
  'T02 subscriptions org A tak terlihat bob');
select t_assert((select count(*) from org_members where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 0,
  'T02 keanggotaan org A tak terlihat bob');

-- ===== T03: tulis lintas org ditolak =====
do $$
begin
  insert into wallets (org_id, name) values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'jebol');
  raise exception 'ASSERT GAGAL: T03 insert wallet lintas org lolos';
exception when sqlstate '42501' then null;
end $$;

do $$
begin
  insert into transactions (org_id, type, amount)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 1000);
  raise exception 'ASSERT GAGAL: T03 insert transaksi lintas org lolos';
exception when sqlstate '42501' then null;
end $$;

do $$
declare n int;
begin
  update transactions set note = 'jebol'
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
  get diagnostics n = row_count;
  if n <> 0 then
    raise exception 'ASSERT GAGAL: T03 update lintas org kena % baris', n;
  end if;
exception when sqlstate '42501' then null;
end $$;
-- verifikasi sebagai alice (bob tak bisa melihat org A sama sekali)
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert(
  (select note from transactions where id = 'dddddddd-dddd-4ddd-8ddd-ddddddddddd1') = 'seed',
  'T03 transaksi org A tak berubah');
set test.user_id = '22222222-2222-4222-8222-222222222222';

do $$
begin
  insert into budgets (org_id, category, month, limit_amount)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Jebol', '2026-09', 1);
  raise exception 'ASSERT GAGAL: T03 insert budget lintas org lolos';
exception when sqlstate '42501' then null;
end $$;

-- ===== T04: auto-join org korban ditolak =====
do $$
begin
  insert into org_members (org_id, user_id)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '22222222-2222-4222-8222-222222222222');
  raise exception 'ASSERT GAGAL: T04 auto-join org korban lolos';
exception when sqlstate '42501' then null;
end $$;
select t_assert(
  not exists (
    select 1 from org_members
    where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
      and user_id = '22222222-2222-4222-8222-222222222222'
  ),
  'T04 bob tetap bukan member org A');

-- ===== T05: mint_tx_code wajib member =====
set test.user_id = '22222222-2222-4222-8222-222222222222';
do $$
begin
  perform public.mint_tx_code('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1');
  raise exception 'ASSERT GAGAL: T05 mint_tx_code non-member lolos';
exception when others then
  if sqlerrm not like '%not a member of workspace%' then
    raise;
  end if;
end $$;
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert(public.mint_tx_code('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 'TX-000001',
  'T05 mint_tx_code member menghasilkan TX-000001');

-- ===== T06: rate limit auto-insert 10/60s/org + audit trigger =====
do $$
declare i int;
begin
  for i in 1..10 loop
    insert into transactions (org_id, type, amount, source_package)
    values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 1000, 'id.dana');
  end loop;
  begin
    insert into transactions (org_id, type, amount, source_package)
    values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 1000, 'id.dana');
    raise exception 'ASSERT GAGAL: T06 rate limit 10/60s tidak aktif';
  exception when others then
    if sqlerrm not like '%RATE_LIMITED%' then
      raise;
    end if;
  end;
  insert into transactions (org_id, type, amount, source_package)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 7777, null);
end $$;
select t_assert(
  (select count(*) from transactions
   where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1' and source_package = 'id.dana') = 10,
  'T06 tepat 10 auto-insert tersimpan');
select t_assert(
  (select count(*) from transactions
   where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
     and amount = 7777 and source_package is null) = 1,
  'T06 insert manual bebas rate limit');
select t_assert(
  (select count(*) from audit_logs
   where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1' and event = 'tx_auto_insert') = 10,
  'T06 audit tx_auto_insert tercatat 10');

-- ===== T07: audit_logs client write ditolak =====
set test.user_id = '22222222-2222-4222-8222-222222222222';
do $$
begin
  insert into audit_logs (org_id, event)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'forged');
  raise exception 'ASSERT GAGAL: T07 client insert audit_logs lolos';
exception when sqlstate '42501' then null;
end $$;
-- verifikasi sebagai alice: baris forgery harus tak tersimpan di DB manapun
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert(
  (select count(*) from audit_logs
   where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1' and event = 'forged') = 0,
  'T07 audit_logs forgery tak tersimpan');
set test.user_id = '22222222-2222-4222-8222-222222222222';

-- ===== T08: client_errors hanya milik sendiri =====
do $$
begin
  insert into client_errors (user_id, message, app_version)
  values ('11111111-1111-4111-8111-111111111111', 'error punya alice', 'test');
  raise exception 'ASSERT GAGAL: T08 tulis error milik user lain lolos';
exception when sqlstate '42501' then null;
end $$;
insert into client_errors (user_id, message, app_version)
values ('22222222-2222-4222-8222-222222222222', 'error bob', 'test');
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert(
  (select count(*) from client_errors
   where user_id = '22222222-2222-4222-8222-222222222222') = 0,
  'T08 client_errors lintas user tak terlihat');

-- ===== T09: invite workspace (hash, sekali pakai, admin only) =====
set test.user_id = '22222222-2222-4222-8222-222222222222';
do $$
begin
  insert into org_invites (org_id, created_by, token_hash)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '22222222-2222-4222-8222-222222222222', 'deadbeef');
  raise exception 'ASSERT GAGAL: T09 non-admin buat invite lolos';
exception when sqlstate '42501' then null;
end $$;

set test.user_id = '11111111-1111-4111-8111-111111111111';
insert into org_invites (org_id, role, token_hash, created_by, max_uses)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'member',
        encode(sha256(convert_to('ABCD1234', 'UTF8')), 'hex'),
        '11111111-1111-4111-8111-111111111111', 1);
select t_assert(
  not exists (select 1 from org_invites where token_hash in ('ABCD1234', 'abcd1234')),
  'T09 token asli tak pernah disimpan (hanya hash)');

set test.user_id = '22222222-2222-4222-8222-222222222222';
select t_assert(
  (select count(*) from org_invites where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 0,
  'T09 invite tak terbaca non-admin');

set test.user_id = '33333333-3333-4333-8333-333333333333';
select t_assert(public.join_org_by_invite('ABCD1234') = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
  'T09 join via invite sukses');
select t_assert(
  (select count(*) from org_members
   where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
     and user_id = '33333333-3333-4333-8333-333333333333') = 1,
  'T09 carol jadi member org A');
select t_assert(
  (select count(*) from org_invites where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 0,
  'T09 member non-admin tetap tak baca invite (tanpa recursion)');

set test.user_id = '22222222-2222-4222-8222-222222222222';
do $$
begin
  perform public.join_org_by_invite('ABCD1234');
  raise exception 'ASSERT GAGAL: T09 invite habis masih bisa dipakai';
exception when others then
  if sqlerrm not like '%INVITE_EXHAUSTED%' then
    raise;
  end if;
end $$;
select t_assert(
  not exists (
    select 1 from org_members
    where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
      and user_id = '22222222-2222-4222-8222-222222222222'
  ),
  'T09 join gagal tak meninggalkan membership (rollback)');

set test.user_id = '33333333-3333-4333-8333-333333333333';
select t_assert(public.join_org_by_invite('ABCD1234') = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
  'T09 re-join member idempoten');
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert(
  (select used_count from org_invites
   where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 1,
  'T09 used_count idempoten = 1');
select t_assert(
  exists (select 1 from audit_logs
          where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
            and event = 'org_join'
            and actor_user_id = '33333333-3333-4333-8333-333333333333'),
  'T09 trigger audit org_join tercatat untuk carol');

-- anon tak boleh execute RPC invite
set role anon;
set test.user_id = '';
do $$
begin
  perform public.join_org_by_invite('ABCD1234');
  raise exception 'ASSERT GAGAL: T09 anon bisa execute join_org_by_invite';
exception when others then
  if sqlerrm not like '%permission denied%' then
    raise;
  end if;
end $$;
set role authenticated;

-- ===== T10: tx_sequences tak terbaca client langsung =====
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert((select count(*) from tx_sequences) = 0,
  'T10 tx_sequences tersembunyi dari client (RLS deny)');

-- ===== T11: wallet_balance mengikuti pemanggil (security_invoker) =====
select t_assert(
  (select balance from wallet_balance
   where wallet_id = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee01') = 50000,
  'T11 saldo wallet A = 50000 (tanpa bocor auto-insert)');
set test.user_id = '22222222-2222-4222-8222-222222222222';
select t_assert((select count(*) from wallet_balance) = 1,
  'T11 bob hanya melihat saldo org B');
select t_assert(
  (select count(*) from wallet_balance
   where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 0,
  'T11 saldo org A tak terlihat bob');

-- ===== T12: list_org_members hanya untuk member =====
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert((select count(*) from public.list_org_members('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1')) = 2,
  'T12 owner melihat 2 anggota org A');
set test.user_id = '99999999-9999-4999-8999-999999999999';
select t_assert((select count(*) from public.list_org_members('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1')) = 0,
  'T12 non-member melihat 0 anggota');

-- ===== T13: kick_member guard =====
set test.user_id = '22222222-2222-4222-8222-222222222222';
do $$
begin
  perform public.kick_member('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '33333333-3333-4333-8333-333333333333');
  raise exception 'ASSERT GAGAL: T13 non-admin bisa kick';
exception when others then
  if sqlerrm not like '%NOT_ADMIN%' then raise; end if;
end $$;
-- dave admin di A (superuser, karena tanpa policy UPDATE role)
reset role;
insert into auth.users (id) values ('44444444-4444-4444-8444-444444444444') on conflict (id) do nothing;
insert into org_members (org_id, user_id, role) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '44444444-4444-4444-8444-444444444444', 'admin')
on conflict do nothing;
set role authenticated;
set test.user_id = '44444444-4444-4444-8444-444444444444';
do $$
begin
  perform public.kick_member('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '11111111-1111-4111-8111-111111111111');
  raise exception 'ASSERT GAGAL: T13 kick owner-terakhir lolos';
exception when others then
  if sqlerrm not like '%KICK_LAST_OWNER%' then raise; end if;
end $$;
set test.user_id = '11111111-1111-4111-8111-111111111111';
do $$
begin
  perform public.kick_member('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '11111111-1111-4111-8111-111111111111');
  raise exception 'ASSERT GAGAL: T13 kick diri sendiri lolos';
exception when others then
  if sqlerrm not like '%KICK_SELF%' then raise; end if;
end $$;
select public.kick_member('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '44444444-4444-4444-8444-444444444444');
select t_assert(
  not exists (select 1 from org_members
    where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
      and user_id = '44444444-4444-4444-8444-444444444444'),
  'T13 kick admin oleh owner lolos');
select public.kick_member('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '33333333-3333-4333-8333-333333333333');
select t_assert(
  not exists (select 1 from org_members
    where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
      and user_id = '33333333-3333-4333-8333-333333333333'),
  'T13 kick member oleh owner lolos');

-- ===== T14: delete_workspace guard + cascade =====
set test.user_id = '22222222-2222-4222-8222-222222222222';
do $$
begin
  perform public.delete_workspace('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1');
  raise exception 'ASSERT GAGAL: T14 non-owner bisa hapus';
exception when others then
  if sqlerrm not like '%NOT_OWNER%' then raise; end if;
end $$;
set test.user_id = '11111111-1111-4111-8111-111111111111';
insert into organizations (id, name, created_by)
values ('cccccccc-cccc-4ccc-8ccc-ccccccccccc3', 'Org C',
        '11111111-1111-4111-8111-111111111111');
insert into org_members (org_id, user_id, role)
values ('cccccccc-cccc-4ccc-8ccc-ccccccccccc3',
        '11111111-1111-4111-8111-111111111111', 'owner');
insert into wallets (id, org_id, name, type) values
  ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeee03', 'cccccccc-cccc-4ccc-8ccc-ccccccccccc3', 'Kas C', 'cash');
insert into transactions (id, org_id, type, amount, wallet_id, category, note, date, created_by) values
  ('dddddddd-dddd-4ddd-8ddd-ddddddddddd3', 'cccccccc-cccc-4ccc-8ccc-ccccccccccc3',
   'out', 25000, 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee03', 'Makan', 'seed C', current_date,
   '11111111-1111-4111-8111-111111111111');
insert into budgets (org_id, category, month, limit_amount)
values ('cccccccc-cccc-4ccc-8ccc-ccccccccccc3', 'Makan', '2026-09', 100000);
insert into org_invites (org_id, created_by, token_hash)
values ('cccccccc-cccc-4ccc-8ccc-ccccccccccc3',
        '11111111-1111-4111-8111-111111111111', 'C3SEEDHASH000000000000000000000001');
select public.delete_workspace('cccccccc-cccc-4ccc-8ccc-ccccccccccc3');
select t_assert(
  not exists (select 1 from organizations where id = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc3'),
  'T14 org C terhapus');
select t_assert(
  not exists (select 1 from org_members where org_id = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc3'),
  'T14 members C cascade');
select t_assert(
  not exists (select 1 from wallets where org_id = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc3'),
  'T14 wallets C cascade');
select t_assert(
  not exists (select 1 from transactions where org_id = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc3'),
  'T14 transactions C cascade');
select t_assert(
  not exists (select 1 from budgets where org_id = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc3'),
  'T14 budgets C cascade');
select t_assert(
  not exists (select 1 from org_invites where org_id = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc3'),
  'T14 invites C cascade');

-- ===== T15: anon tak boleh execute RPC admin =====
set role anon;
set test.user_id = '';
do $$
begin
  perform public.kick_member('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '11111111-1111-4111-8111-111111111111');
  raise exception 'ASSERT GAGAL: T15 anon bisa kick_member';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
do $$
begin
  perform public.delete_workspace('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1');
  raise exception 'ASSERT GAGAL: T15 anon bisa delete_workspace';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
do $$
begin
  perform public.list_org_members('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1');
  raise exception 'ASSERT GAGAL: T15 anon bisa list_org_members';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
set role authenticated;

-- ===== T16-T20: We Space (migration_15) =====
-- User fiktif BARU (carol/dave sudah di-kick di T13, jangan dipakai).
reset role;
insert into auth.users (id) values
  ('55555555-5555-4555-8555-555555555555'),
  ('66666666-6666-4666-8666-666666666666')
on conflict (id) do nothing;
insert into org_members (org_id, user_id, role) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '55555555-5555-4555-8555-555555555555', 'member'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '66666666-6666-4666-8666-666666666666', 'admin')
on conflict do nothing;
set role authenticated;

-- T16: mode bebas (default) → member bisa insert.
set test.user_id = '55555555-5555-4555-8555-555555555555';
insert into transactions (org_id, type, amount, wallet_id, note, date)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 7000,
  'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee01', 'T16 bebas-member', current_date);
select t_assert(exists (select 1 from transactions where note = 'T16 bebas-member'),
  'T16 bebas-member insert lolos');

-- T20a (duluankan): set_space_mode oleh member DITOLAK.
do $$
begin
  perform public.set_space_mode('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'bendahara');
  raise exception 'ASSERT GAGAL: T20 member bisa set mode';
exception when others then
  if sqlerrm not like '%NOT_ADMIN%' then raise; end if;
end $$;

-- Owner set bendahara (jalur RPC resmi).
set test.user_id = '11111111-1111-4111-8111-111111111111';
select public.set_space_mode('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'bendahara');
select t_assert((select space_mode from organizations where id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 'bendahara',
  'T20 owner set bendahara lolos');
select t_assert(exists (select 1 from audit_logs
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1' and event = 'space_mode_change'),
  'T20 audit space_mode_change tertulis');

-- T17: mode bendahara → member insert DITOLAK RLS.
set test.user_id = '55555555-5555-4555-8555-555555555555';
do $$
begin
  insert into transactions (org_id, type, amount, wallet_id, note, date)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 7001,
    'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee01', 'T17 harus-gagal', current_date);
  raise exception 'ASSERT GAGAL: T17 member bisa tulis di mode bendahara';
exception when others then
  if sqlerrm not like '%row-level security%' then raise; end if;
end $$;

-- T18: bendahara → owner + admin tetap bisa tulis.
set test.user_id = '11111111-1111-4111-8111-111111111111';
insert into transactions (org_id, type, amount, wallet_id, note, date)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 7002,
  'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee01', 'T18 owner-bendahara', current_date);
set test.user_id = '66666666-6666-4666-8666-666666666666';
insert into transactions (org_id, type, amount, wallet_id, note, date)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 7003,
  'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee01', 'T18 admin-bendahara', current_date);
select t_assert(exists (select 1 from transactions where note = 'T18 admin-bendahara'),
  'T18 admin tulis di bendahara lolos');

-- T19: baca member tetap jalan di mode bendahara.
set test.user_id = '55555555-5555-4555-8555-555555555555';
select t_assert((select count(*) from transactions
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') >= 3,
  'T19 member baca di bendahara lolos');

-- T20b: owner kembalikan bebas (bersih untuk test lain).
set test.user_id = '11111111-1111-4111-8111-111111111111';
select public.set_space_mode('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'bebas');
select t_assert((select space_mode from organizations where id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 'bebas',
  'T20 mode kembali bebas');

-- ===== T21: warn muncul saat capai 85% =====
set test.user_id = '11111111-1111-4111-8111-111111111111';
insert into budgets (org_id, category, month, limit_amount)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Makan', to_char(current_date, 'YYYY-MM'), 100000)
on conflict (org_id, category, month) do update set limit_amount = excluded.limit_amount;
insert into transactions (org_id, type, amount, category)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 85000, 'Makan');
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and month = to_char(current_date, 'YYYY-MM')
    and category = 'Makan' and level = 'warn') = 1,
  'T21 warn muncul di 85%');
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and month = to_char(current_date, 'YYYY-MM')
    and category = 'Makan' and level = 'breach') = 0,
  'T21 belum breach di 85%');

-- ===== T22: dedup warn tetap 1 =====
insert into transactions (org_id, type, amount, category)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 5000, 'Makan');
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and month = to_char(current_date, 'YYYY-MM')
    and category = 'Makan' and level = 'warn') = 1,
  'T22 dedup warn tetap 1');

-- ===== T23: breach muncul saat total >= 100% =====
insert into transactions (org_id, type, amount, category)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 20000, 'Makan');
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and month = to_char(current_date, 'YYYY-MM')
    and category = 'Makan' and level = 'breach') = 1,
  'T23 breach muncul di >=100%');
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and month = to_char(current_date, 'YYYY-MM')
    and category = 'Makan' and level = 'warn') = 1,
  'T23 warn tetap 1 setelah breach');

-- ===== T24: subkategori masuk grup lapis-atas =====
insert into budgets (org_id, category, month, limit_amount)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Minum', to_char(current_date, 'YYYY-MM'), 100000)
on conflict (org_id, category, month) do update set limit_amount = excluded.limit_amount;
insert into transactions (org_id, type, amount, category)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 90000, 'Minum > Kopi');
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and month = to_char(current_date, 'YYYY-MM')
    and category = 'Minum' and level = 'warn') = 1,
  'T24 warn grup Minum dari subkategori');
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and month = to_char(current_date, 'YYYY-MM')
    and category = 'Minum > Kopi') = 0,
  'T24 tanpa grup sendiri untuk subkategori');

-- ===== T25: negatif (in/transfer tak picu, tulis langsung ditolak, lintas-org kosong) =====
insert into transactions (org_id, type, amount, category)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'in', 90000, 'Makan');
insert into transactions (org_id, type, amount, category)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'transfer', 90000, 'Makan');
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and month = to_char(current_date, 'YYYY-MM')
    and category = 'Makan') = 2,
  'T25 in/transfer tak tambah baris');
do $$
begin
  insert into budget_alerts (org_id, month, category, level, spent, limit_amount)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', to_char(current_date, 'YYYY-MM'), 'Makan', 'warn', 1, 1);
  raise exception 'ASSERT GAGAL: T25 client insert budget_alerts lolos';
exception when sqlstate '42501' then null;
end $$;
set test.user_id = '22222222-2222-4222-8222-222222222222';
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 0,
  'T25 alerts org A tak terbaca org B');
set test.user_id = '11111111-1111-4111-8111-111111111111';

-- ===== T26: fail-open (kategori tanpa budget) =====
insert into transactions (org_id, type, amount, category)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 50000, 'NoBudgetT26');
select t_assert(exists (select 1 from transactions
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1' and category = 'NoBudgetT26' and amount = 50000),
  'T26 insert tanpa budget tetap lolos');
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and month = to_char(current_date, 'YYYY-MM')
    and category = 'NoBudgetT26') = 0,
  'T26 tanpa baris alert untuk kategori tanpa budget');

-- ===== T27: warn_pct custom dihormati =====
insert into budgets (org_id, category, month, limit_amount, warn_pct)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'Jajan', to_char(current_date, 'YYYY-MM'), 100000, 50)
on conflict (org_id, category, month) do update set limit_amount = excluded.limit_amount, warn_pct = excluded.warn_pct;
insert into transactions (org_id, type, amount, category)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 55000, 'Jajan');
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and month = to_char(current_date, 'YYYY-MM')
    and category = 'Jajan' and level = 'warn') = 1,
  'T27 warn custom 50% muncul di 55%');
select t_assert((select count(*) from budget_alerts
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and month = to_char(current_date, 'YYYY-MM')
    and category = 'Jajan' and level = 'breach') = 0,
  'T27 belum breach di 55%');

-- ===== T28: kuota auto-track 150/bln free (migration_17) =====
-- Bersihkan 10 baris T06 dulu (assert-nya sudah lewat) supaya rate limit
-- 10/60 dtk (migration_11) tak ikut menembak: baris uji dimundurkan 1 jam.
reset role;
delete from transactions
where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
  and source_package = 'id.dana';
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';
insert into transactions (org_id, type, amount, source_package, date, created_at)
select 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'in', 1000, 'id.dana',
       current_date, now() - interval '1 hour'
from generate_series(1, 150);
select t_assert((select count(*) from transactions
  where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
    and source_package is not null
    and date >= date_trunc('month', current_date)::date) = 150,
  'T28 150 auto bulan ini tersimpan');
do $$
begin
  insert into transactions (org_id, type, amount, source_package, date, created_at)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'in', 1000, 'id.dana',
          current_date, now() - interval '1 hour');
  raise exception 'ASSERT GAGAL: T28 auto ke-151 lolos';
exception when others then
  if sqlerrm not like '%QUOTA_EXCEEDED%' then raise; end if;
end $$;
-- Manual (tanpa source_package) tetap bebas kuota.
insert into transactions (org_id, type, amount)
values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'in', 1000);
select t_assert(
  (public.check_quota('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'auto')->>'allowed')::boolean = false
  and (public.check_quota('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'auto')->>'used')::int = 150
  and (public.check_quota('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'auto')->>'plan') = 'free',
  'T28 check_quota auto jujur');

-- ===== T29: kuota anggota 3/org free + RPC (migration_17) =====
-- Org A sudah 3 anggota (alice+5555+6666): erin ditolak trigger.
reset role;
insert into auth.users (id) values ('77777777-7777-4777-8777-777777777777')
on conflict (id) do nothing;
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';
do $$
begin
  insert into org_members (org_id, user_id, role)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '77777777-7777-4777-8777-777777777777', 'member');
  raise exception 'ASSERT GAGAL: T29 anggota ke-4 lolos';
exception when others then
  if sqlerrm not like '%QUOTA_EXCEEDED%' then raise; end if;
end $$;
select t_assert(
  (public.check_quota('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'members')->>'allowed')::boolean = false
  and (public.check_quota('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'members')->>'used')::int = 3,
  'T29 check_quota members jujur');
-- Bukan member → NOT_MEMBER; kind asing → fail-closed.
set test.user_id = '77777777-7777-4777-8777-777777777777';
do $$
begin
  perform public.check_quota('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'auto');
  raise exception 'ASSERT GAGAL: T29 non-member bisa check_quota';
exception when others then
  if sqlerrm not like '%NOT_MEMBER%' then raise; end if;
end $$;
set test.user_id = '11111111-1111-4111-8111-111111111111';
do $$
begin
  perform public.check_quota('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'emas');
  raise exception 'ASSERT GAGAL: T29 kind asing lolos';
exception when others then
  if sqlerrm not like '%QUOTA_UNKNOWN_KIND%' then raise; end if;
end $$;
-- Pro bebas: org B naik pro → tambah 2 anggota lolos.
reset role;
update organizations set plan = 'pro'
where id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2';
insert into auth.users (id) values
  ('88888888-8888-4888-8888-888888888888'),
  ('12121212-1212-4121-8121-121212121212')
on conflict (id) do nothing;
set role authenticated;
set test.user_id = '22222222-2222-4222-8222-222222222222';
insert into org_members (org_id, user_id, role) values
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2', '88888888-8888-4888-8888-888888888888', 'member'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2', '12121212-1212-4121-8121-121212121212', 'member');
select t_assert((select count(*) from public.list_org_members(
  'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2')) = 3,
  'T29 org pro boleh 3+ anggota');
select t_assert(
  (public.check_quota('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2', 'members')->>'allowed')::boolean = true,
  'T29 check_quota pro allowed');

-- ===== T30: kuota workspace 2/user free (migration_17) =====
-- alice ikut 1 org (A; C sudah dihapus T14): RPC jujur lalu batas menembak.
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert(
  (public.check_quota('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'workspaces')->>'allowed')::boolean = true
  and (public.check_quota('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'workspaces')->>'used')::int = 1,
  'T30 check_quota workspaces jujur');
insert into organizations (id, name, created_by)
values ('dddddddd-dddd-4ddd-8ddd-ddddddddddd4', 'Org D',
        '11111111-1111-4111-8111-111111111111');
insert into org_members (org_id, user_id, role)
values ('dddddddd-dddd-4ddd-8ddd-ddddddddddd4',
        '11111111-1111-4111-8111-111111111111', 'owner');
select t_assert(
  (public.check_quota('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'workspaces')->>'allowed')::boolean = false,
  'T30 penuh di 2 workspace');
do $$
begin
  insert into organizations (id, name, created_by)
  values ('eeeeeeee-eeee-4eee-8eee-eeeeeeeeee05', 'Org E',
          '11111111-1111-4111-8111-111111111111');
  raise exception 'ASSERT GAGAL: T30 workspace ke-3 lolos';
exception when others then
  if sqlerrm not like '%QUOTA_EXCEEDED%' then raise; end if;
end $$;

-- ===== T31: month_mix agregat eksak + wallet filter (migration_18) =====
-- Bulan fiktif 2020-01 (terisolasi dari fixture lain).
set test.user_id = '11111111-1111-4111-8111-111111111111';
insert into transactions (org_id, type, amount, category, wallet_id, date)
values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'in', 100, 'Gaji', null, '2020-01-15'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 40, 'Makan', 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee01', '2020-01-15'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'out', 10, 'Tabungan', null, '2020-01-20');
select t_assert(
  (public.month_mix('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '2020-01')->>'total_n')::int = 3,
  'T31 total_n 3 baris');
select t_assert(
  (select coalesce(sum((r->>'s')::double precision), 0) from jsonb_array_elements(
    public.month_mix('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '2020-01')->'rows') r
   where r->>'t' = 'in') = 100,
  'T31 in_sum eksak');
select t_assert(
  (select coalesce(sum((r->>'s')::double precision), 0) from jsonb_array_elements(
    public.month_mix('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '2020-01',
      'eeeeeeee-eeee-4eee-8eee-eeeeeeeeee01')->'rows') r) = 40,
  'T31 filter dompet hanya baris cocok');
-- Bukan member → NOT_MEMBER; anon → permission denied; bulan rusak → MIX_BAD_MONTH.
set test.user_id = '77777777-7777-4777-8777-777777777777';
do $$
begin
  perform public.month_mix('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '2020-01');
  raise exception 'ASSERT GAGAL: T31 non-member bisa month_mix';
exception when others then
  if sqlerrm not like '%NOT_MEMBER%' then raise; end if;
end $$;
set role anon;
do $$
begin
  perform public.month_mix('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', '2020-01');
  raise exception 'ASSERT GAGAL: T31 anon bisa month_mix';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';
do $$
begin
  perform public.month_mix('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'bukan-bulan');
  raise exception 'ASSERT GAGAL: T31 bulan rusak lolos';
exception when others then
  if sqlerrm not like '%MIX_BAD_MONTH%' then raise; end if;
end $$;

-- ===== T32: touch_heartbeat tulis + prune + anon ditolak (migration_18) =====
select t_assert(public.touch_heartbeat('t32') is not null,
  'T32 touch kembalikan waktu');
-- heartbeat deny-all untuk client: keberadaan baris dicek superuser.
reset role;
select t_assert(exists (select 1 from heartbeat
  where source = 't32'
    and user_id = '11111111-1111-4111-8111-111111111111'),
  'T32 baris heartbeat tercatat');
-- Baris tua (>30 hari) ikut ter-prune saat touch.
insert into heartbeat (pinged_at, source)
values (now() - interval '40 days', 'tua-t32');
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';
select public.touch_heartbeat('t32b');
reset role;
select t_assert(not exists (select 1 from heartbeat where source = 'tua-t32'),
  'T32 prune baris tua');
set role authenticated;
set role anon;
do $$
begin
  perform public.touch_heartbeat('anon-t32');
  raise exception 'ASSERT GAGAL: T32 anon bisa touch';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';

-- ===== T33: realtime ready (migration_19) =====
-- Replica identity FULL selalu bisa dicek di postgres mana pun.
select t_assert((select relreplident = 'f' from pg_class
  where relname = 'transactions'),
  'T33 replica full transactions');
select t_assert((select relreplident = 'f' from pg_class
  where relname = 'org_members'),
  'T33 replica full org_members');
select t_assert((select relreplident = 'f' from pg_class
  where relname = 'wallets'),
  'T33 replica full wallets');
select t_assert((select relreplident = 'f' from pg_class
  where relname = 'budgets'),
  'T33 replica full budgets');
-- Publication hanya ada di Supabase asli: tak ada = SKIP jujur.
do $$
begin
  if not exists (select 1 from pg_publication
                 where pubname = 'supabase_realtime') then
    raise notice 'SKIP T33 publication (bukan Supabase)';
    return;
  end if;
  if (select count(*) from pg_publication_tables
      where pubname = 'supabase_realtime'
        and tablename in
          ('transactions', 'org_members', 'wallets', 'budgets')) <> 4 then
    raise exception 'ASSERT GAGAL: T33 publication tak lengkap';
  end if;
end $$;

-- ===== T34: entitlement VIP + limit wallet/budget/AI (migration_20) =====
-- Fixture: 2 user + 2 org + 3 kode VIP (superuser; vip_codes RPC-only,
-- client insert langsung pasti 42501 sehingga seed wajib superuser).
reset role;
insert into auth.users (id) values
  ('f0000000-0000-4000-8000-00000000000f'),
  ('60000000-0000-4000-8000-000000000006')
on conflict (id) do nothing;
insert into vip_codes (code_hash, duration_days, max_uses, note) values
  (encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-T34A')), 'UTF8')), 'hex'), 30, 5, 't34 multi'),
  (encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-NORM-34')), 'UTF8')), 'hex'), null, 5, 't34 norm'),
  (encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-ONCE-34')), 'UTF8')), 'hex'), 30, 1, 't34 once')
on conflict (code_hash) do nothing;
set role authenticated;

-- T34b: kode salah → VIP_INVALID (tanpa ubah state).
set test.user_id = '11111111-1111-4111-8111-111111111111';
do $$
begin
  perform public.redeem_vip_code('KODE-SALAH-T34');
  raise exception 'ASSERT GAGAL: T34b kode salah lolos';
exception when others then
  if sqlerrm not like '%VIP_INVALID%' then raise; end if;
end $$;

-- T34a: redeem happy → entitlement ada + plan_status pro via vip.
select public.redeem_vip_code('SSR-VIP-T34A');
-- user_entitlements RPC-only: keberadaan baris dicek superuser (pola T32).
reset role;
select t_assert(
  (select count(*) from user_entitlements
   where user_id = '11111111-1111-4111-8111-111111111111'
     and source = 'vip_code'
     and source_ref = encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-T34A')), 'UTF8')), 'hex')) = 1,
  'T34a entitlement tercatat');
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert(
  (public.plan_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1')->>'plan') = 'pro'
  and (public.plan_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1')->>'source') = 'vip',
  'T34a plan_status pro via vip');
select t_assert(public.org_plan('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') = 'pro',
  'T34a org_plan pro via owner ber-entitlement');

-- T34a2: normalisasi — lowercase + spasi → sukses.
set test.user_id = '22222222-2222-4222-8222-222222222222';
select public.redeem_vip_code('  ssr-vip-norm-34  ');
reset role;
select t_assert(
  (select count(*) from user_entitlements
   where user_id = '22222222-2222-4222-8222-222222222222'
     and source_ref = encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-NORM-34')), 'UTF8')), 'hex')) = 1,
  'T34a2 redeem lowercase+spasi sukses');
set role authenticated;

-- T34c: max_uses=1 dipakai 2 user → kedua VIP_EXHAUSTED.
set test.user_id = '33333333-3333-4333-8333-333333333333';
select public.redeem_vip_code('SSR-VIP-ONCE-34');
set test.user_id = '22222222-2222-4222-8222-222222222222';
do $$
begin
  perform public.redeem_vip_code('SSR-VIP-ONCE-34');
  raise exception 'ASSERT GAGAL: T34c redeem kedua lolos';
exception when others then
  if sqlerrm not like '%VIP_EXHAUSTED%' then raise; end if;
end $$;
reset role;
select t_assert(
  (select used_count from vip_codes
   where code_hash = encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-ONCE-34')), 'UTF8')), 'hex')) = 1,
  'T34c used_count tetap 1');
set role authenticated;
set test.user_id = '22222222-2222-4222-8222-222222222222';

-- T34d: idempoten — redeem sama 2x, used_count tetap 1 + tetap 1 baris.
set test.user_id = '11111111-1111-4111-8111-111111111111';
select public.redeem_vip_code('SSR-VIP-T34A');
reset role;
select t_assert(
  (select used_count from vip_codes
   where code_hash = encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-T34A')), 'UTF8')), 'hex')) = 1,
  'T34d redeem ulang tak increment');
select t_assert(
  (select count(*) from user_entitlements
   where user_id = '11111111-1111-4111-8111-111111111111'
     and source = 'vip_code'
     and source_ref = encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-T34A')), 'UTF8')), 'hex')) = 1,
  'T34d tetap 1 entitlement');
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';

-- T34d2 (F2): double-submit berurutan → baris existing yang sama
-- (expires_at identik), tanpa raise, tanpa increment. Cabang EXCEPTION
-- unique_violation hanya terjangkau via race konkuren sejati (tak bisa
-- direproduksi sekuensial); cakupannya = return baris-sama ini + review kode.
do $$
declare
  e1 timestamptz;
  e2 timestamptz;
begin
  select (public.redeem_vip_code('SSR-VIP-T34A')->>'expires_at')::timestamptz into e1;
  select (public.redeem_vip_code('SSR-VIP-T34A')->>'expires_at')::timestamptz into e2;
  if e1 is distinct from e2 then
    raise exception 'ASSERT GAGAL: T34d2 double-submit expires_at geser';
  end if;
end $$;
reset role;
select t_assert(
  (select used_count from vip_codes
   where code_hash = encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-T34A')), 'UTF8')), 'hex')) = 1,
  'T34d2 double-submit tak increment');
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';

-- T34e: entitlement lampau → plan free (org milik frank, insert expired via superuser).
set test.user_id = 'f0000000-0000-4000-8000-00000000000f';
insert into organizations (id, name, created_by)
values ('f0000000-0000-4000-8000-0000000000f0', 'Org F',
        'f0000000-0000-4000-8000-00000000000f');
insert into org_members (org_id, user_id, role)
values ('f0000000-0000-4000-8000-0000000000f0',
        'f0000000-0000-4000-8000-00000000000f', 'owner');
reset role;
insert into user_entitlements (user_id, plan, expires_at, source, source_ref)
values ('f0000000-0000-4000-8000-00000000000f', 'pro', now() - interval '1 day', 'manual', 't34e');
set role authenticated;
set test.user_id = 'f0000000-0000-4000-8000-00000000000f';
select t_assert(public.org_plan('f0000000-0000-4000-8000-0000000000f0') = 'free',
  'T34e entitlement lampau → org_plan free');
select t_assert(
  (public.plan_status('f0000000-0000-4000-8000-0000000000f0')->>'plan') = 'free',
  'T34e plan_status free saat entitlement lampau');

-- T34k (F1): redeem ulang kode yang entitlement-nya SUDAH expired →
-- renewal jujur: berakhir Pro (expiry baru), tetap 1 baris (UPDATE),
-- used_count +1. Kode fresh EXP-34 + baris expired disiapkan superuser.
reset role;
insert into vip_codes (code_hash, duration_days, max_uses, note) values
  (encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-EXP-34')), 'UTF8')), 'hex'), 30, 5, 't34 expired')
on conflict (code_hash) do nothing;
insert into user_entitlements (user_id, plan, expires_at, source, source_ref)
values ('f0000000-0000-4000-8000-00000000000f', 'pro', now() - interval '1 day', 'vip_code',
  encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-EXP-34')), 'UTF8')), 'hex'));
set role authenticated;
set test.user_id = 'f0000000-0000-4000-8000-00000000000f';
select public.redeem_vip_code('SSR-VIP-EXP-34');
select t_assert(public.org_plan('f0000000-0000-4000-8000-0000000000f0') = 'pro',
  'T34k expired re-redeem → org_plan pro lagi');
select t_assert(
  (public.plan_status('f0000000-0000-4000-8000-0000000000f0')->>'plan') = 'pro',
  'T34k expired re-redeem → plan_status pro');
reset role;
select t_assert(
  (select count(*) from user_entitlements
   where user_id = 'f0000000-0000-4000-8000-00000000000f'
     and source = 'vip_code'
     and source_ref = encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-EXP-34')), 'UTF8')), 'hex')) = 1,
  'T34k renewal tetap 1 baris (UPDATE)');
select t_assert(
  (select expires_at from user_entitlements
   where user_id = 'f0000000-0000-4000-8000-00000000000f'
     and source = 'vip_code'
     and source_ref = encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-EXP-34')), 'UTF8')), 'hex')) > now(),
  'T34k expiry diperbarui ke masa depan');
select t_assert(
  (select used_count from vip_codes
   where code_hash = encode(sha256(convert_to(upper(trim(both from 'SSR-VIP-EXP-34')), 'UTF8')), 'hex')) = 1,
  'T34k renewal increment tepat 1x');
set role authenticated;
set test.user_id = 'f0000000-0000-4000-8000-00000000000f';

-- T34f-setup: org free milik grace (tanpa entitlement) untuk uji blokir g/h/i.
set test.user_id = '60000000-0000-4000-8000-000000000006';
insert into organizations (id, name, created_by)
values ('60000000-0000-4000-8000-00000000060d', 'Org G',
        '60000000-0000-4000-8000-000000000006');
insert into org_members (org_id, user_id, role)
values ('60000000-0000-4000-8000-00000000060d',
        '60000000-0000-4000-8000-000000000006', 'owner');
select t_assert(public.org_plan('60000000-0000-4000-8000-00000000060d') = 'free',
  'T34f org G free sebelum redeem');

-- T34g: wallet ke-8 free → QUOTA_EXCEEDED.
insert into wallets (org_id, name)
select '60000000-0000-4000-8000-00000000060d', 'W' || g
from generate_series(1, 7) g;
select t_assert(
  (public.check_quota('60000000-0000-4000-8000-00000000060d', 'wallets')->>'allowed')::boolean = false
  and (public.check_quota('60000000-0000-4000-8000-00000000060d', 'wallets')->>'used')::int = 7,
  'T34g check_quota wallets jujur di 7');
do $$
begin
  insert into wallets (org_id, name)
  values ('60000000-0000-4000-8000-00000000060d', 'W8');
  raise exception 'ASSERT GAGAL: T34g wallet ke-8 lolos';
exception when others then
  if sqlerrm not like '%QUOTA_EXCEEDED%' then raise; end if;
end $$;

-- T34h: bucket ke-8 baru ditolak, edit existing (UPSERT pola budget_service) lolos.
insert into budgets (org_id, category, month, limit_amount)
select '60000000-0000-4000-8000-00000000060d', 'B' || g, to_char(current_date, 'YYYY-MM'), 10000
from generate_series(1, 7) g;
do $$
begin
  insert into budgets (org_id, category, month, limit_amount)
  values ('60000000-0000-4000-8000-00000000060d', 'B8', to_char(current_date, 'YYYY-MM'), 10000);
  raise exception 'ASSERT GAGAL: T34h bucket ke-8 lolos';
exception when others then
  if sqlerrm not like '%QUOTA_EXCEEDED%' then raise; end if;
end $$;
insert into budgets (org_id, category, month, limit_amount)
values ('60000000-0000-4000-8000-00000000060d', 'B1', to_char(current_date, 'YYYY-MM'), 20000)
on conflict (org_id, category, month) do update set limit_amount = excluded.limit_amount;
select t_assert(
  (select limit_amount from budgets
   where org_id = '60000000-0000-4000-8000-00000000060d'
     and category = 'B1' and month = to_char(current_date, 'YYYY-MM')) = 20000,
  'T34h edit bucket existing lolos');

-- T34i: 30x record_ai_usage → check_quota ai allowed=false.
select t_assert(
  (public.check_quota('60000000-0000-4000-8000-00000000060d', 'ai')->>'allowed')::boolean = true,
  'T34i ai allowed sebelum pakai');
-- +367: RPC dedupe 3 dtk, jadi 30 pemakaian disisipkan langsung
-- dengan timestamp menyebar (bukan lewat RPC beruntun).
reset role;
insert into ai_usage (user_id, org_id, kind, created_at)
select '60000000-0000-4000-8000-000000000006',
       '60000000-0000-4000-8000-00000000060d', 'chat',
       now() - (i * interval '1 minute')
from generate_series(1, 30) as i;
set role authenticated;
select t_assert(
  (public.check_quota('60000000-0000-4000-8000-00000000060d', 'ai')->>'allowed')::boolean = false
  and (public.check_quota('60000000-0000-4000-8000-00000000060d', 'ai')->>'used')::int = 30
  and (public.check_quota('60000000-0000-4000-8000-00000000060d', 'ai')->>'limit')::int = 30,
  'T34i ai mentok di 30');

-- T34j (+367): record_ai_usage dobel dalam 3 dtk = satu baris;
-- kind beda tetap tercatat.
-- Hitung lewat check_quota (security definer): select langsung
-- ai_usage tertutup RLS untuk authenticated.
do $$
declare v_before int; v_after int;
begin
  v_before := (public.check_quota(
    '60000000-0000-4000-8000-00000000060d', 'ai')->>'used')::int;
  perform public.record_ai_usage('60000000-0000-4000-8000-00000000060d', 'receipt');
  perform public.record_ai_usage('60000000-0000-4000-8000-00000000060d', 'receipt');
  v_after := (public.check_quota(
    '60000000-0000-4000-8000-00000000060d', 'ai')->>'used')::int;
  if v_after - v_before <> 1 then
    raise exception 'T34j dedupe gagal: % -> %', v_before, v_after;
  end if;
end $$;
select t_assert(true, 'T34j record_ai_usage dobel 3 dtk jadi satu baris');

-- T34f: owner redeem → org pro; wallet + budget ke-8 lolos (Pro).
select public.redeem_vip_code('SSR-VIP-T34A');
select t_assert(public.org_plan('60000000-0000-4000-8000-00000000060d') = 'pro',
  'T34f org_plan pro via VIP-owner');
select t_assert(
  (public.plan_status('60000000-0000-4000-8000-00000000060d')->>'source') = 'vip',
  'T34f plan_status source vip');
insert into wallets (org_id, name)
values ('60000000-0000-4000-8000-00000000060d', 'W8');
select t_assert(exists (select 1 from wallets
  where org_id = '60000000-0000-4000-8000-00000000060d' and name = 'W8'),
  'T34g Pro lolos wallet ke-8');
insert into budgets (org_id, category, month, limit_amount)
values ('60000000-0000-4000-8000-00000000060d', 'B8', to_char(current_date, 'YYYY-MM'), 10000);
select t_assert(exists (select 1 from budgets
  where org_id = '60000000-0000-4000-8000-00000000060d'
    and category = 'B8' and month = to_char(current_date, 'YYYY-MM')),
  'T34h Pro lolos bucket ke-8');

-- T34j: client-deny — tabel RPC-only tak terbaca client meski baris ada
-- (RLS tanpa policy = 0 baris, pola T10; tulis = 42501, pola T03/T07).
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert((select count(*) from vip_codes) = 0,
  'T34j vip_codes tak terbaca client (RPC-only)');
select t_assert((select count(*) from user_entitlements) = 0,
  'T34j user_entitlements tak terbaca client (RPC-only)');
select t_assert((select count(*) from ai_usage) = 0,
  'T34j ai_usage tak terbaca client (RPC-only)');
do $$
begin
  insert into user_entitlements (user_id, plan, source)
  values ('11111111-1111-4111-8111-111111111111', 'pro', 'vip_code');
  raise exception 'ASSERT GAGAL: T34j client INSERT user_entitlements lolos';
exception when sqlstate '42501' then null;
end $$;
-- Grant: RPC boleh authenticated, anon ditolak; trigger-fn revoke semua.
select t_assert(has_function_privilege('authenticated', 'public.redeem_vip_code(text)', 'execute'),
  'T34j authenticated boleh execute redeem');
select t_assert(not has_function_privilege('anon', 'public.redeem_vip_code(text)', 'execute'),
  'T34j anon tak boleh execute redeem');
select t_assert(not has_function_privilege('authenticated', 'public.enforce_wallet_quota()', 'execute'),
  'T34j trigger-fn revoke authenticated');
-- NULL-kind fail-closed (semantik fix d3480bf).
do $$
begin
  perform public.check_quota('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', null);
  raise exception 'ASSERT GAGAL: T34j kind NULL lolos';
exception when others then
  if sqlerrm not like '%QUOTA_UNKNOWN_KIND%' then raise; end if;
end $$;
-- plan_status fail-closed untuk non-member.
set test.user_id = '77777777-7777-4777-8777-777777777777';
do $$
begin
  perform public.plan_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1');
  raise exception 'ASSERT GAGAL: T34j non-member bisa plan_status';
exception when others then
  if sqlerrm not like '%NOT_MEMBER%' then raise; end if;
end $$;
-- anon: RPC revoke menembak permission denied (pola T09/T15).
set role anon;
set test.user_id = '';
do $$
begin
  perform public.redeem_vip_code('SSR-VIP-T34A');
  raise exception 'ASSERT GAGAL: T34j anon bisa redeem';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
do $$
begin
  perform public.plan_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1');
  raise exception 'ASSERT GAGAL: T34j anon bisa plan_status';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';

-- ===== T35: gamifikasi server (migration_21) =====
-- RPC gamification_status + ack_achievements + tabel RPC-only user_achievements.
-- Fixture user 1111... (alice) sudah punya transaksi created_by pada current_date;
-- assert toleran (>= / cek-anggota / delta) karena fixture bisa memicu unlock awal.
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';

-- T35a: grant — authenticated boleh, anon ditolak (revoke pola T34j).
select t_assert(has_function_privilege('authenticated', 'public.gamification_status(uuid)', 'execute'),
  'T35a authenticated boleh execute gamification_status');
select t_assert(not has_function_privilege('anon', 'public.gamification_status(uuid)', 'execute'),
  'T35a anon tak boleh execute gamification_status');
select t_assert(has_function_privilege('authenticated', 'public.ack_achievements(text[])', 'execute'),
  'T35a authenticated boleh execute ack_achievements');
select t_assert(not has_function_privilege('anon', 'public.ack_achievements(text[])', 'execute'),
  'T35a anon tak boleh execute ack_achievements');
set role anon;
set test.user_id = '';
do $$
begin
  perform public.gamification_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1');
  raise exception 'ASSERT GAGAL: T35a anon bisa gamification_status';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
do $$
begin
  perform public.ack_achievements(array['streak3']);
  raise exception 'ASSERT GAGAL: T35a anon bisa ack_achievements';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
set role authenticated;

-- T35b: user login non-member p_org_id → NOT_MEMBER (pola T31/T34j).
set test.user_id = '77777777-7777-4777-8777-777777777777';
do $$
begin
  perform public.gamification_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1');
  raise exception 'ASSERT GAGAL: T35b non-member bisa gamification_status';
exception when others then
  if sqlerrm not like '%NOT_MEMBER%' then raise; end if;
end $$;

-- T35c: streak benar — 3 hari beruntun berakhir hari ini → streak_days >= 3 + streak3.
set test.user_id = '11111111-1111-4111-8111-111111111111';
insert into transactions (org_id, type, amount, date, created_by)
values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'in', 100, current_date,
   '11111111-1111-4111-8111-111111111111'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'in', 100, current_date - 1,
   '11111111-1111-4111-8111-111111111111'),
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'in', 100, current_date - 2,
   '11111111-1111-4111-8111-111111111111');
select t_assert(
  (public.gamification_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1')->>'streak_days')::int >= 3,
  'T35c streak_days >= 3 setelah 3 hari beruntun');
select t_assert(
  exists (select 1 from jsonb_array_elements(
    public.gamification_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1')->'badges') e
    where e->>'id' = 'streak3'),
  'T35c badge streak3 unlock');

-- T35d: unlock idempoten — panggil 2x lagi → tetap 1 baris (PK + on conflict).
select public.gamification_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1');
select public.gamification_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1');
reset role;
select t_assert(
  (select count(*) from user_achievements
   where user_id = '11111111-1111-4111-8111-111111111111'
     and badge_id = 'streak3') = 1,
  'T35d unlock streak3 idempoten (tepat 1 baris)');
select t_assert(
  (select unlocked_at is not null from user_achievements
   where user_id = '11111111-1111-4111-8111-111111111111'
     and badge_id = 'streak3'),
  'T35d unlocked_at terisi');
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';

-- T35e: new_badges memuat id belum-notified; ack → tak lagi muncul.
select t_assert(
  (public.gamification_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1')->'new_badges')
    @> '["streak3"]'::jsonb,
  'T35e new_badges memuat streak3 sebelum ack');
select public.ack_achievements(array['streak3']);
select t_assert(
  not ((public.gamification_status('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1')->'new_badges')
    @> '["streak3"]'::jsonb),
  'T35e new_badges tak memuat streak3 setelah ack');
reset role;
select t_assert(
  (select notified_at is not null from user_achievements
   where user_id = '11111111-1111-4111-8111-111111111111'
     and badge_id = 'streak3'),
  'T35e notified_at terisi setelah ack');
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';

-- T35f: isolasi antar-user — badge streak3 alice tak muncul di status bob.
set test.user_id = '22222222-2222-4222-8222-222222222222';
select t_assert(
  not exists (select 1 from jsonb_array_elements(
    public.gamification_status('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2')->'badges') e
    where e->>'id' = 'streak3'),
  'T35f streak3 alice tak bocor ke status bob');
reset role;
select t_assert(
  (select count(*) from user_achievements
   where user_id = '22222222-2222-4222-8222-222222222222'
     and badge_id = 'streak3') = 0,
  'T35f bob tak punya baris streak3');
set role authenticated;
set test.user_id = '22222222-2222-4222-8222-222222222222';

-- T35g: client tak bisa akses user_achievements langsung (RPC-only).
select t_assert((select count(*) from user_achievements) = 0,
  'T35g user_achievements tak terbaca client (RLS deny)');
do $$
begin
  insert into user_achievements (user_id, badge_id)
  values ('22222222-2222-4222-8222-222222222222', 'streak3');
  raise exception 'ASSERT GAGAL: T35g client INSERT user_achievements lolos';
exception when sqlstate '42501' then null;
end $$;

-- ===== T36: announcements + roadmap + read state (migration_22) =====
-- Tabel RPC-only (RLS tanpa policy) + 3 RPC list_announcements/ack_announcements/
-- list_roadmap. Seed migration_22 ada (1 pengumuman + 5 rm-*), karena itu assert
-- pakai id spesifik / cek-anggota, bukan asumsi tabel kosong.
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';

-- T36a: grant — authenticated boleh, anon ditolak (revoke pola T34j/T35a).
select t_assert(has_function_privilege('authenticated', 'public.list_announcements()', 'execute'),
  'T36a authenticated boleh execute list_announcements');
select t_assert(not has_function_privilege('anon', 'public.list_announcements()', 'execute'),
  'T36a anon tak boleh execute list_announcements');
select t_assert(has_function_privilege('authenticated', 'public.list_roadmap()', 'execute'),
  'T36a authenticated boleh execute list_roadmap');
select t_assert(not has_function_privilege('anon', 'public.list_roadmap()', 'execute'),
  'T36a anon tak boleh execute list_roadmap');
set role anon;
set test.user_id = '';
do $$
begin
  perform public.list_announcements();
  raise exception 'ASSERT GAGAL: T36a anon bisa list_announcements';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
do $$
begin
  perform public.list_roadmap();
  raise exception 'ASSERT GAGAL: T36a anon bisa list_roadmap';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';

-- T36b: bentuk return + filter aktif (fixture id khusus via superuser).
reset role;
insert into announcements (id, title, body, kind, pinned, published_at, expires_at) values
  ('t36-active', 'Aktif', 'body', 'promo', false, now() - interval '1 hour', now() + interval '1 day'),
  ('t36-future', 'Belum', 'body', 'info', false, now() + interval '1 day', null),
  ('t36-expired', 'Lampau', 'body', 'info', false, now() - interval '2 day', now() - interval '1 day');
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert(
  (select e ?& array['id', 'title', 'body', 'kind', 'pinned', 'published_at', 'read']
   from jsonb_array_elements(public.list_announcements()) e
   where e->>'id' = 't36-active'),
  'T36b bentuk memuat field kunci');
select t_assert(
  exists (select 1 from jsonb_array_elements(public.list_announcements()) e
          where e->>'id' = 't36-active'),
  'T36b pengumuman aktif muncul');
select t_assert(
  not exists (select 1 from jsonb_array_elements(public.list_announcements()) e
              where e->>'id' = 't36-future'),
  'T36b pengumuman published_at masa depan tak muncul');
select t_assert(
  not exists (select 1 from jsonb_array_elements(public.list_announcements()) e
              where e->>'id' = 't36-expired'),
  'T36b pengumuman expires_at lampau tak muncul');

-- T36c: ack idempoten (2x → 1 baris) + flag read per-id.
select public.ack_announcements(array['t36-active']);
select public.ack_announcements(array['t36-active']);
reset role;
select t_assert(
  (select count(*) from announcement_reads
   where user_id = '11111111-1111-4111-8111-111111111111'
     and announcement_id = 't36-active') = 1,
  'T36c ack 2x → tepat 1 baris read');
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert(
  (select (e->>'read')::boolean from jsonb_array_elements(public.list_announcements()) e
   where e->>'id' = 't36-active'),
  'T36c read=true untuk id di-ack');
select t_assert(
  (select not (e->>'read')::boolean from jsonb_array_elements(public.list_announcements()) e
   where e->>'id' = '2026-10-17-selamat-datang'),
  'T36c read=false untuk id belum di-ack');

-- T36d: isolasi antar-user — ack alice tak membuat read=true di list bob.
set test.user_id = '22222222-2222-4222-8222-222222222222';
select t_assert(
  (select not (e->>'read')::boolean from jsonb_array_elements(public.list_announcements()) e
   where e->>'id' = 't36-active'),
  'T36d read=false di user B untuk id di-ack user A');
reset role;
select t_assert(
  (select count(*) from announcement_reads
   where user_id = '22222222-2222-4222-8222-222222222222'
     and announcement_id = 't36-active') = 0,
  'T36d user B tak punya baris read (isolasi per auth.uid())');
-- Bersihkan fixture T36b-d (cascade ikut hapus announcement_reads).
delete from announcements where id in ('t36-active', 't36-future', 't36-expired');

-- T36e: client tak bisa akses langsung (RLS tanpa policy = 0 baris / 42501).
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert((select count(*) from announcements) = 0,
  'T36e announcements tak terbaca client (RLS deny)');
select t_assert((select count(*) from roadmap_items) = 0,
  'T36e roadmap_items tak terbaca client (RLS deny)');
select t_assert((select count(*) from announcement_reads) = 0,
  'T36e announcement_reads tak terbaca client (RLS deny)');
do $$
begin
  insert into announcements (id, title, body) values ('t36-x', 'X', 'x');
  raise exception 'ASSERT GAGAL: T36e client INSERT announcements lolos';
exception when sqlstate '42501' then null;
end $$;
do $$
begin
  insert into roadmap_items (id, title) values ('t36-x', 'X');
  raise exception 'ASSERT GAGAL: T36e client INSERT roadmap_items lolos';
exception when sqlstate '42501' then null;
end $$;
do $$
begin
  insert into announcement_reads (user_id, announcement_id)
  values ('11111111-1111-4111-8111-111111111111', '2026-10-17-selamat-datang');
  raise exception 'ASSERT GAGAL: T36e client INSERT announcement_reads lolos';
exception when sqlstate '42501' then null;
end $$;

-- T36f: list_roadmap urut sort_order naik + status apa adanya.
select t_assert(
  (select coalesce(bool_and(cur >= prev), true) from (
     select (e->>'sort_order')::int as cur,
            lag((e->>'sort_order')::int) over (order by ord) as prev
     from jsonb_array_elements(public.list_roadmap()) with ordinality as t(e, ord)
   ) s),
  'T36f roadmap urut sort_order naik monoton');
select t_assert(
  exists (select 1 from jsonb_array_elements(public.list_roadmap()) e
          where e->>'id' = 'rm-announcements' and e->>'status' = 'done'),
  'T36f status apa adanya (rm-announcements=done)');
select t_assert(
  exists (select 1 from jsonb_array_elements(public.list_roadmap()) e
          where e->>'id' = 'rm-update-log' and e->>'status' = 'in_progress'),
  'T36f status apa adanya (rm-update-log=in_progress)');

-- ===== T37: patch keamanan migration_31 (audit 2026-11-25) =====
reset role;
insert into auth.users (id)
  values ('44444444-4444-4444-8444-444444444444') -- dave (aktor baru)
  on conflict (id) do nothing;
-- bob dijadikan admin Org A (superuser, bypass RLS) utk uji eskalasi.
insert into org_members (org_id, user_id, role)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '22222222-2222-4222-8222-222222222222', 'admin')
  on conflict (org_id, user_id) do update set role = 'admin';

-- T37a [P0]: klien tak bisa membuat org ber-plan='pro'.
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';
do $$
begin
  insert into organizations (id, name, created_by, plan)
  values ('cccccccc-cccc-4ccc-8ccc-ccccccccccc1', 'Sneaky',
          '11111111-1111-4111-8111-111111111111', 'pro');
  raise exception 'ASSERT GAGAL: T37a org plan=pro dari klien lolos';
exception when sqlstate '42501' then null;
end $$;

-- T37c [P1]: CHECK role menolak nilai asing (superuser).
reset role;
do $$
begin
  insert into org_members (org_id, user_id, role)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '44444444-4444-4444-8444-444444444444', 'superuser');
  raise exception 'ASSERT GAGAL: T37c role asing lolos CHECK';
exception when check_violation then null;
end $$;

-- T37d [P1]: admin tak bisa meng-insert anggota ber-role owner.
set role authenticated;
set test.user_id = '22222222-2222-4222-8222-222222222222'; -- bob = admin Org A
do $$
begin
  insert into org_members (org_id, user_id, role)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '44444444-4444-4444-8444-444444444444', 'owner');
  raise exception 'ASSERT GAGAL: T37d admin insert owner lolos';
exception when sqlstate '42501' then null;
end $$;

-- T37e [P1]: admin tetap boleh menambah member biasa.
do $$
begin
  insert into org_members (org_id, user_id, role)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '44444444-4444-4444-8444-444444444444', 'member');
exception when others then
  raise exception 'ASSERT GAGAL: T37e admin insert member gagal (%)', sqlerrm;
end $$;

-- ===== T38: budgets — baca member, tulis ikut mode ruang (migration_32) =====
-- Org A dijadikan "bendahara": hanya owner/admin boleh menulis.
reset role;
update organizations set space_mode = 'bendahara'
  where id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';

set role authenticated;
set test.user_id = '44444444-4444-4444-8444-444444444444'; -- dave = member Org A
select t_assert(
  (select count(*) from budgets
    where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') >= 1,
  'T38 member tetap bisa baca budgets');
do $$
begin
  insert into budgets (org_id, category, month, limit_amount)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'UjiT38', '2030-01', 1000);
  raise exception 'ASSERT GAGAL: T38 member tulis budgets di mode bendahara lolos';
exception when sqlstate '42501' then null;
end $$;

set test.user_id = '22222222-2222-4222-8222-222222222222'; -- bob = admin Org A
do $$
begin
  insert into budgets (org_id, category, month, limit_amount)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'UjiT38', '2030-01', 1000);
exception when others then
  raise exception 'ASSERT GAGAL: T38 admin tulis budgets gagal (%)', sqlerrm;
end $$;

-- Mode bebas: member boleh menulis lagi.
reset role;
update organizations set space_mode = 'bebas'
  where id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
set role authenticated;
set test.user_id = '44444444-4444-4444-8444-444444444444';
do $$
begin
  insert into budgets (org_id, category, month, limit_amount)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'UjiT38', '2030-02', 2000);
exception when others then
  raise exception 'ASSERT GAGAL: T38 member tulis budgets mode bebas gagal (%)', sqlerrm;
end $$;

-- ===== T39: subscriptions read-only untuk anggota (migration_32) =====
select t_assert(
  (select count(*) from subscriptions
    where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1') >= 1,
  'T39 member baca subscriptions');
do $$
begin
  insert into subscriptions (org_id, plan, status)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'pro', 'active');
  raise exception 'ASSERT GAGAL: T39 member insert subscriptions lolos';
exception when sqlstate '42501' then null;
end $$;

reset role;
do $$
begin
  insert into subscriptions (org_id, plan, status)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1', 'free', 'active');
exception when others then
  raise exception 'ASSERT GAGAL: T39 service insert subscriptions gagal (%)', sqlerrm;
end $$;

-- ===== T40: dataset AI wajib keanggotaan org (migration_32) =====
set role authenticated;
set test.user_id = '44444444-4444-4444-8444-444444444444'; -- dave, anggota Org A saja
do $$
begin
  insert into ai_correction_events (org_id, user_id, payload)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '44444444-4444-4444-8444-444444444444', '{}'::jsonb);
  insert into user_merchant_aliases (org_id, user_id, merchant_key)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '44444444-4444-4444-8444-444444444444', 'warung');
  insert into ai_assistant_feedback (org_id, user_id, rating, context)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '44444444-4444-4444-8444-444444444444', 1, 'ok');
exception when others then
  raise exception 'ASSERT GAGAL: T40 insert AI di org sendiri gagal (%)', sqlerrm;
end $$;

do $$
begin
  insert into ai_correction_events (org_id, user_id, payload)
  values ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
          '44444444-4444-4444-8444-444444444444', '{}'::jsonb);
  raise exception 'ASSERT GAGAL: T40 koreksi AI org asing lolos';
exception when sqlstate '42501' then null;
end $$;

do $$
begin
  insert into user_merchant_aliases (org_id, user_id, merchant_key)
  values ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
          '44444444-4444-4444-8444-444444444444', 'asing');
  raise exception 'ASSERT GAGAL: T40 alias org asing lolos';
exception when sqlstate '42501' then null;
end $$;

do $$
begin
  insert into ai_assistant_feedback (org_id, user_id, rating, context)
  values ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
          '44444444-4444-4444-8444-444444444444', 1, 'asing');
  raise exception 'ASSERT GAGAL: T40 feedback org asing lolos';
exception when sqlstate '42501' then null;
end $$;

set test.user_id = '11111111-1111-4111-8111-111111111111'; -- alice
select t_assert(
  (select count(*) from ai_correction_events
    where user_id = '44444444-4444-4444-8444-444444444444') = 0,
  'T40 alice tak melihat event AI milik dave');

-- Bersihkan baris uji T38-T40.
reset role;
delete from budgets where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
  and category = 'UjiT38';
delete from subscriptions where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
  and plan = 'free';
delete from ai_correction_events
  where user_id = '44444444-4444-4444-8444-444444444444';
delete from user_merchant_aliases
  where user_id = '44444444-4444-4444-8444-444444444444';
delete from ai_assistant_feedback
  where user_id = '44444444-4444-4444-8444-444444444444';

-- ===== T41: join_org_by_invite_v2 — kode hasil + rate limit (migration_33) =====
-- Fixture terisolasi: org H baru + hana (owner) + heri (joiner) + husnul
-- (uji rate limit). Org lain (A) sudah pro sehingga tak mau dijadikan
-- sandaran kuota anggota.
reset role;
insert into auth.users (id) values
  ('a1000000-0000-4000-8000-0000000000a1'),  -- hana (owner Org H)
  ('a2000000-0000-4000-8000-0000000000a2'),  -- heri (joiner)
  ('a3000000-0000-4000-8000-0000000000a3')   -- husnul (rate limit)
on conflict (id) do nothing;
insert into organizations (id, name, created_by)
values ('a0000000-0000-4000-8000-0000000000a0', 'Org H',
        'a1000000-0000-4000-8000-0000000000a1');
insert into org_members (org_id, user_id, role)
values ('a0000000-0000-4000-8000-0000000000a0',
        'a1000000-0000-4000-8000-0000000000a1', 'owner');
insert into org_invites (org_id, role, token_hash, created_by, max_uses, expires_at)
values ('a0000000-0000-4000-8000-0000000000a0', 'member',
        encode(sha256(convert_to('T41JOINOK', 'UTF8')), 'hex'),
        'a1000000-0000-4000-8000-0000000000a1', 5, now() + interval '1 day');
set role authenticated;

-- T41a: grant — authenticated boleh, anon ditolak (revoke pola T09/T34j).
select t_assert(has_function_privilege('authenticated',
    'public.join_org_by_invite_v2(text)', 'execute'),
  'T41a authenticated boleh execute join_org_by_invite_v2');
select t_assert(not has_function_privilege('anon',
    'public.join_org_by_invite_v2(text)', 'execute'),
  'T41a anon tak boleh execute join_org_by_invite_v2');

-- T41b: happy path — heri join → code 'ok' + org H yang benar.
-- (Panggilan disimpan sekali via subquery: dua panggilan langsung akan
-- mengubah hasil jadi already_member.)
set test.user_id = 'a2000000-0000-4000-8000-0000000000a2';
select t_assert(
  (select (r->>'code') = 'ok'
      and (r->>'org_id') = 'a0000000-0000-4000-8000-0000000000a0'
   from (select public.join_org_by_invite_v2('T41JOINOK') as r) s),
  'T41b v2 happy path → code ok + org benar');
select t_assert(
  (select count(*) from org_members
   where org_id = 'a0000000-0000-4000-8000-0000000000a0'
     and user_id = 'a2000000-0000-4000-8000-0000000000a2') = 1,
  'T41b heri jadi member Org H');
-- Re-join → already_member (idempoten, tanpa sentuh used_count).
select t_assert(
  (select (r->>'code') = 'already_member'
      and (r->>'org_id') = 'a0000000-0000-4000-8000-0000000000a0'
   from (select public.join_org_by_invite_v2('T41JOINOK') as r) s),
  'T41b re-join → already_member');
reset role;
select t_assert(
  (select used_count from org_invites
   where org_id = 'a0000000-0000-4000-8000-0000000000a0') = 1,
  'T41b used_count idempoten = 1');
set role authenticated;

-- T41c: token asing → invalid (tanpa raise).
set test.user_id = 'a3000000-0000-4000-8000-0000000000a3';
select t_assert(
  (select (r->>'code') = 'invalid'
   from (select public.join_org_by_invite_v2('TIDAK-ADA-T41') as r) s),
  'T41c token asing → code invalid');

-- T41c: rate limit — >= 10 percobaan/10 menit → rate_limited.
-- (husnul sudah 1 percobaan di atas; tambah 10 lebih via superuser.)
reset role;
insert into join_attempts (user_id)
select 'a3000000-0000-4000-8000-0000000000a3' from generate_series(1, 10);
set role authenticated;
set test.user_id = 'a3000000-0000-4000-8000-0000000000a3';
select t_assert(
  (select (r->>'code') = 'rate_limited'
   from (select public.join_org_by_invite_v2('T41JOINOK') as r) s),
  'T41c >10 percobaan/10 menit → rate_limited');

-- T41c: join_attempts RPC-only — client tak bisa baca/tulis.
-- (Grant dicabut penuh, jadi baca naik 42501, bukan sekadar 0 baris.)
set test.user_id = 'a2000000-0000-4000-8000-0000000000a2';
do $$
begin
  perform 1 from join_attempts limit 1;
  raise exception 'ASSERT GAGAL: T41c client baca join_attempts lolos';
exception when sqlstate '42501' then null;
end $$;
do $$
begin
  insert into join_attempts (user_id)
  values ('a2000000-0000-4000-8000-0000000000a2');
  raise exception 'ASSERT GAGAL: T41c client insert join_attempts lolos';
exception when sqlstate '42501' then null;
end $$;

-- T41c: anon tak boleh execute v2 (pola T09).
set role anon;
set test.user_id = '';
do $$
begin
  perform public.join_org_by_invite_v2('T41JOINOK');
  raise exception 'ASSERT GAGAL: T41c anon bisa execute join_org_by_invite_v2';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
set role authenticated;

-- ===== T42: trigger quota tak executable client (migration_33 / P2-8) =====
set test.user_id = '11111111-1111-4111-8111-111111111111';
select t_assert(not has_function_privilege('authenticated',
    'public.enforce_member_quota()', 'execute'),
  'T42 enforce_member_quota revoked dari authenticated');
select t_assert(not has_function_privilege('authenticated',
    'public.enforce_auto_quota()', 'execute'),
  'T42 enforce_auto_quota revoked dari authenticated');
select t_assert(not has_function_privilege('anon',
    'public.enforce_member_quota()', 'execute'),
  'T42 enforce_member_quota revoked dari anon');
select t_assert(not has_function_privilege('anon',
    'public.enforce_auto_quota()', 'execute'),
  'T42 enforce_auto_quota revoked dari anon');
-- Eksekusi langsung sebagai authenticated → permission denied
-- (trigger internal tetap menembak; lihat T06/T28/T34g yang masih hijau).
do $$
begin
  perform public.enforce_auto_quota();
  raise exception 'ASSERT GAGAL: T42 authenticated bisa execute enforce_auto_quota';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
do $$
begin
  perform public.enforce_member_quota();
  raise exception 'ASSERT GAGAL: T42 authenticated bisa execute enforce_member_quota';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;

-- ===== T43: harga skema A + trial Pro 14 hari (migration_37) =====
reset role;
select t_assert(
  (select price_idr from plan_pricing where plan_code = '6bulan') = 30000
  and (select price_idr from plan_pricing where plan_code = '1tahun') = 49900
  and (select price_idr from plan_pricing where plan_code = 'permanen') = 99000,
  'T43 harga skema A 30rb/49.900/99rb');

insert into auth.users (id) values
  ('e1000000-0000-4000-8000-0000000000e1'),
  ('e1000000-0000-4000-8000-0000000000e3')
on conflict (id) do nothing;
insert into organizations (id, name, created_by) values
  ('e1000000-0000-4000-8000-0000000000e2', 'Org Trial',
   'e1000000-0000-4000-8000-0000000000e1')
on conflict (id) do nothing;
insert into org_members (org_id, user_id, role) values
  ('e1000000-0000-4000-8000-0000000000e2',
   'e1000000-0000-4000-8000-0000000000e1', 'owner'),
  ('e1000000-0000-4000-8000-0000000000e2',
   'e1000000-0000-4000-8000-0000000000e3', 'member')
on conflict do nothing;

-- Anggota bukan owner: trial ditolak, jatah tidak hangus.
set role authenticated;
set test.user_id = 'e1000000-0000-4000-8000-0000000000e3';
select t_assert(
  (public.plan_status('e1000000-0000-4000-8000-0000000000e2')
     ->>'trial_available')::boolean = false
  and (public.plan_status('e1000000-0000-4000-8000-0000000000e2')
     ->>'trial_used')::boolean = false,
  'T43 bukan owner belum bisa trial, belum terpakai');
do $$
begin
  perform public.start_pro_trial('e1000000-0000-4000-8000-0000000000e2');
  raise exception 'ASSERT GAGAL: T43 bukan owner bisa mulai trial';
exception when others then
  if sqlerrm not like '%TRIAL_NOT_OWNER%' then raise; end if;
end $$;

-- Owner mulai trial: Pro terbuka, sisa 14 hari, double-tap idempoten.
set test.user_id = 'e1000000-0000-4000-8000-0000000000e1';
select t_assert(
  (public.plan_status('e1000000-0000-4000-8000-0000000000e2')
     ->>'trial_available')::boolean = true,
  'T43 owner baru trial tersedia');
select public.start_pro_trial('e1000000-0000-4000-8000-0000000000e2');
select t_assert(
  (public.plan_status('e1000000-0000-4000-8000-0000000000e2')
     ->>'plan') = 'pro'
  and (public.plan_status('e1000000-0000-4000-8000-0000000000e2')
     ->>'source') = 'trial'
  and (public.plan_status('e1000000-0000-4000-8000-0000000000e2')
     ->>'trial_days_left')::int = 14
  and public.org_plan('e1000000-0000-4000-8000-0000000000e2') = 'pro',
  'T43 trial aktif Pro 14 hari');
select t_assert(
  (public.start_pro_trial('e1000000-0000-4000-8000-0000000000e2')
     ->>'days_left')::int = 14,
  'T43 double-tap trial idempoten');

-- Trial habis: kembali Gratis, data utuh, ulang ditolak.
reset role;
update user_entitlements set expires_at = now() - interval '1 hour'
where user_id = 'e1000000-0000-4000-8000-0000000000e1'
  and source = 'trial';
set role authenticated;
set test.user_id = 'e1000000-0000-4000-8000-0000000000e1';
select t_assert(
  (public.plan_status('e1000000-0000-4000-8000-0000000000e2')
     ->>'plan') = 'free'
  and (public.plan_status('e1000000-0000-4000-8000-0000000000e2')
     ->>'trial_used')::boolean = true
  and (public.plan_status('e1000000-0000-4000-8000-0000000000e2')
     ->>'trial_available')::boolean = false
  and public.org_plan('e1000000-0000-4000-8000-0000000000e2') = 'free',
  'T43 trial habis kembali Gratis');
do $$
begin
  perform public.start_pro_trial('e1000000-0000-4000-8000-0000000000e2');
  raise exception 'ASSERT GAGAL: T43 trial bisa diulang';
exception when others then
  if sqlerrm not like '%TRIAL_USED%' then raise; end if;
end $$;

-- Anon tak boleh execute start_pro_trial.
set role anon;
set test.user_id = '';
do $$
begin
  perform public.start_pro_trial('e1000000-0000-4000-8000-0000000000e2');
  raise exception 'ASSERT GAGAL: T43 anon bisa start_pro_trial';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
set role authenticated;

-- ===== T44 sinkron entitas lokal (migration_38) =====
-- Member workspace bisa CRUD 4 tabel entitas; non-member dan anon
-- ditolak; trigger LWW menolak update lebih tua (tombstone tak bangkit).
reset role;
insert into auth.users (id) values
  ('f1000000-0000-4000-8000-0000000000f1'),
  ('f1000000-0000-4000-8000-0000000000f3')
on conflict (id) do nothing;
insert into organizations (id, name, created_by) values
  ('f1000000-0000-4000-8000-0000000000f2', 'Org Entitas',
   'f1000000-0000-4000-8000-0000000000f1')
on conflict (id) do nothing;
insert into org_members (org_id, user_id, role) values
  ('f1000000-0000-4000-8000-0000000000f2',
   'f1000000-0000-4000-8000-0000000000f1', 'owner')
on conflict do nothing;

-- Member: insert + baca + update keempat tabel.
set role authenticated;
set test.user_id = 'f1000000-0000-4000-8000-0000000000f1';
insert into savings_goals (org_id, id, payload, updated_at) values
  ('f1000000-0000-4000-8000-0000000000f2',
   'f2000000-0000-4000-8000-000000000001',
   '{"id":"f2000000-0000-4000-8000-000000000001","name":"Dana"}'::jsonb,
   '2026-12-18T00:00:00Z');
insert into debt_records (org_id, id, payload, updated_at) values
  ('f1000000-0000-4000-8000-0000000000f2',
   'f2000000-0000-4000-8000-000000000002',
   '{"id":"f2000000-0000-4000-8000-000000000002","name":"Budi"}'::jsonb,
   '2026-12-18T00:00:00Z');
insert into recurring_bills (org_id, id, payload, updated_at) values
  ('f1000000-0000-4000-8000-0000000000f2',
   'f2000000-0000-4000-8000-000000000003',
   '{"id":"f2000000-0000-4000-8000-000000000003","label":"Listrik"}'::jsonb,
   '2026-12-18T00:00:00Z');
insert into bill_splits (org_id, id, payload, updated_at) values
  ('f1000000-0000-4000-8000-0000000000f2',
   'f2000000-0000-4000-8000-000000000004',
   '{"id":"f2000000-0000-4000-8000-000000000004","title":"Makan"}'::jsonb,
   '2026-12-18T00:00:00Z');
select t_assert(
  (select count(*) from savings_goals) = 1
  and (select count(*) from debt_records) = 1
  and (select count(*) from recurring_bills) = 1
  and (select count(*) from bill_splits) = 1,
  'T44 member baca 4 tabel entitas');

-- Upsert idempoten id yang sama (migrasi/restore ulang tak dobel).
insert into savings_goals (org_id, id, payload, updated_at) values
  ('f1000000-0000-4000-8000-0000000000f2',
   'f2000000-0000-4000-8000-000000000001',
   '{"id":"f2000000-0000-4000-8000-000000000001","name":"Dana"}'::jsonb,
   '2026-12-18T00:00:00Z')
on conflict (org_id, id) do update
  set payload = excluded.payload, updated_at = excluded.updated_at;
select t_assert(
  (select count(*) from savings_goals) = 1,
  'T44 upsert id sama tidak mengganda');

-- Tombstone lebih baru menang; update hidup lebih tua ditolak trigger.
update savings_goals
set payload = '{"id":"f2000000-0000-4000-8000-000000000001"}'::jsonb,
    updated_at = '2026-12-19T00:00:00Z',
    deleted_at = '2026-12-19T00:00:00Z'
where id = 'f2000000-0000-4000-8000-000000000001';
insert into savings_goals (org_id, id, payload, updated_at, deleted_at) values
  ('f1000000-0000-4000-8000-0000000000f2',
   'f2000000-0000-4000-8000-000000000001',
   '{"id":"f2000000-0000-4000-8000-000000000001","name":"Bangkit"}'::jsonb,
   '2026-12-18T12:00:00Z', null)
on conflict (org_id, id) do update
  set payload = excluded.payload,
      updated_at = excluded.updated_at,
      deleted_at = excluded.deleted_at;
select t_assert(
  (select deleted_at is not null from savings_goals
   where id = 'f2000000-0000-4000-8000-000000000001'),
  'T44 tombstone tidak bangkit oleh push lebih tua');

-- Non-member: tidak lihat, tidak bisa insert.
set test.user_id = 'f1000000-0000-4000-8000-0000000000f3';
select t_assert(
  (select count(*) from savings_goals) = 0
  and (select count(*) from debt_records) = 0
  and (select count(*) from recurring_bills) = 0
  and (select count(*) from bill_splits) = 0,
  'T44 non-member tidak lihat entitas');
do $$
begin
  insert into debt_records (org_id, id, payload, updated_at) values
    ('f1000000-0000-4000-8000-0000000000f2',
     'f2000000-0000-4000-8000-000000000009',
     '{"id":"f2000000-0000-4000-8000-000000000009"}'::jsonb, now());
  raise exception 'ASSERT GAGAL: T44 non-member bisa insert entitas';
exception when others then
  if sqlerrm not like '%row-level security%' then raise; end if;
end $$;

-- Anon: grant dicabut, ditolak total.
set role anon;
set test.user_id = '';
do $$
begin
  perform count(*) from savings_goals;
  raise exception 'ASSERT GAGAL: T44 anon bisa baca entitas';
exception when others then
  if sqlerrm not like '%permission denied%' then raise; end if;
end $$;
set role authenticated;
reset role;

-- ===== T45: hapus alias merchant milik sendiri (migration_43) =====
reset role;
insert into user_merchant_aliases
  (org_id, user_id, merchant_key, category, wallet_name, use_count)
values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
   '11111111-1111-4111-8111-111111111111', 'indomaret', 'Belanja', 'DANA', 4),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
   '22222222-2222-4222-8222-222222222222', 'indomaret', 'Belanja', 'Kas', 2)
on conflict (org_id, user_id, merchant_key) do nothing;

-- Bob tidak bisa menghapus alias alice (RLS delete own).
set role authenticated;
set test.user_id = '22222222-2222-4222-8222-222222222222';
delete from user_merchant_aliases
where user_id = '11111111-1111-4111-8111-111111111111'
  and merchant_key = 'indomaret';
reset role;
select t_assert(
  (select count(*) from user_merchant_aliases
   where user_id = '11111111-1111-4111-8111-111111111111'
     and merchant_key = 'indomaret') = 1,
  'T45 bob tidak bisa hapus alias alice');

-- Alice menghapus aliasnya sendiri: baris hilang, punya bob utuh.
set role authenticated;
set test.user_id = '11111111-1111-4111-8111-111111111111';
delete from user_merchant_aliases
where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
  and user_id = '11111111-1111-4111-8111-111111111111'
  and merchant_key = 'indomaret';
reset role;
select t_assert(
  (select count(*) from user_merchant_aliases
   where user_id = '11111111-1111-4111-8111-111111111111'
     and merchant_key = 'indomaret') = 0
  and (select count(*) from user_merchant_aliases
   where user_id = '22222222-2222-4222-8222-222222222222'
     and merchant_key = 'indomaret') = 1,
  'T45 alice hapus alias sendiri, alias bob utuh');

-- ===== T46: sinkron memori Mang AI (migration_44) =====
-- Kolom tombstone alias ada; user_ai_memory pribadi per user:
-- bob tak bisa baca/tombstone/insert-atas-nama memori alice,
-- alice menombstone memorinya sendiri, punya bob utuh.
reset role;
select t_assert(
  (select count(*) from information_schema.columns
   where table_name = 'user_merchant_aliases'
     and column_name in ('deleted_at', 'updated_at')) = 2,
  'T46 kolom deleted_at+updated_at alias ada');
insert into user_ai_memory (org_id, user_id, kind, item_key, item_text)
values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
   '11111111-1111-4111-8111-111111111111', 'fact', 'suka kopi', 'suka kopi'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
   '22222222-2222-4222-8222-222222222222', 'fact', 'suka teh', 'suka teh')
on conflict (org_id, user_id, kind, item_key) do nothing;

-- Bob tidak melihat memori alice.
set role authenticated;
set test.user_id = '22222222-2222-4222-8222-222222222222';
select t_assert(
  (select count(*) from user_ai_memory
   where user_id = '11111111-1111-4111-8111-111111111111') = 0
  and (select count(*) from user_ai_memory) = 1,
  'T46 bob tidak bisa baca memori alice');

-- Bob tidak bisa menombstone memori alice (update own saja).
update user_ai_memory
set item_text = '', deleted_at = now()
where user_id = '11111111-1111-4111-8111-111111111111'
  and item_key = 'suka kopi';
reset role;
select t_assert(
  (select deleted_at is null from user_ai_memory
   where user_id = '11111111-1111-4111-8111-111111111111'
     and item_key = 'suka kopi'),
  'T46 bob tidak bisa tombstone memori alice');

-- Bob tidak bisa insert memori atas nama alice.
set role authenticated;
set test.user_id = '22222222-2222-4222-8222-222222222222';
do $$
begin
  insert into user_ai_memory (org_id, user_id, kind, item_key, item_text)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '11111111-1111-4111-8111-111111111111',
          'fact', 'palsu', 'palsu');
  raise exception 'ASSERT GAGAL: T46 bob bisa insert atas nama alice';
exception when others then
  if sqlerrm not like '%row-level security%' then raise; end if;
end $$;

-- Alice menombstone memorinya sendiri: terhapus, punya bob utuh.
set test.user_id = '11111111-1111-4111-8111-111111111111';
update user_ai_memory
set item_text = '', deleted_at = now()
where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
  and user_id = '11111111-1111-4111-8111-111111111111'
  and item_key = 'suka kopi';
reset role;
select t_assert(
  (select deleted_at is not null and item_text = '' from user_ai_memory
   where user_id = '11111111-1111-4111-8111-111111111111'
     and item_key = 'suka kopi')
  and (select deleted_at is null from user_ai_memory
       where user_id = '22222222-2222-4222-8222-222222222222'
         and item_key = 'suka teh'),
  'T46 alice tombstone memori sendiri, memori bob utuh');

-- ===== T47: profil keuangan Mang AI (migration_45) =====
-- kind='profile' sah sesudah constraint dilonggarkan; profil
-- pribadi per user: bob tak bisa baca/tombstone/insert-atas-nama
-- profil alice, alice menombstone profilnya sendiri, bob utuh.
reset role;
insert into user_ai_memory (org_id, user_id, kind, item_key, item_text)
values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
   '11111111-1111-4111-8111-111111111111', 'profile', 'profile',
   '{"paydayDay":25}'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
   '22222222-2222-4222-8222-222222222222', 'profile', 'profile',
   '{"paydayDay":1}')
on conflict (org_id, user_id, kind, item_key) do nothing;

-- Bob hanya melihat profilnya sendiri.
set role authenticated;
set test.user_id = '22222222-2222-4222-8222-222222222222';
select t_assert(
  (select count(*) from user_ai_memory
   where kind = 'profile'
     and user_id = '11111111-1111-4111-8111-111111111111') = 0
  and (select count(*) from user_ai_memory where kind = 'profile') = 1,
  'T47 bob tidak bisa baca profil alice');

-- Bob tidak bisa menombstone profil alice.
update user_ai_memory
set item_text = '', deleted_at = now()
where kind = 'profile'
  and user_id = '11111111-1111-4111-8111-111111111111';
reset role;
select t_assert(
  (select deleted_at is null from user_ai_memory
   where kind = 'profile'
     and user_id = '11111111-1111-4111-8111-111111111111'),
  'T47 bob tidak bisa tombstone profil alice');

-- Bob tidak bisa insert profil atas nama alice.
set role authenticated;
set test.user_id = '22222222-2222-4222-8222-222222222222';
do $$
begin
  insert into user_ai_memory (org_id, user_id, kind, item_key, item_text)
  values ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '11111111-1111-4111-8111-111111111111',
          'profile', 'profile', '{"paydayDay":9}');
  raise exception 'ASSERT GAGAL: T47 bob bisa insert profil atas nama alice';
exception when others then
  if sqlerrm not like '%row-level security%' then raise; end if;
end $$;

-- Alice menombstone profilnya sendiri: terhapus, punya bob utuh.
set test.user_id = '11111111-1111-4111-8111-111111111111';
update user_ai_memory
set item_text = '', deleted_at = now()
where org_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1'
  and user_id = '11111111-1111-4111-8111-111111111111'
  and kind = 'profile';
reset role;
select t_assert(
  (select deleted_at is not null and item_text = '' from user_ai_memory
   where kind = 'profile'
     and user_id = '11111111-1111-4111-8111-111111111111')
  and (select deleted_at is null from user_ai_memory
       where kind = 'profile'
         and user_id = '22222222-2222-4222-8222-222222222222'),
  'T47 alice tombstone profil sendiri, profil bob utuh');

-- ===== Selesai =====
reset role;
select t_assert(true, 'SELESAI semua tes lulus');
