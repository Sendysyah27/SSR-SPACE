-- Migration 42 (batch +367, 27 Des 2026): kuota Mang AI jalur
-- server sebelumnya kehitung DOBEL — Edge Function mang-ai-chat
-- mencatat record_ai_usage sesudah sukses DAN klien versi lama
-- mencatat lagi sesudah menerima jawaban (terbukti pasangan
-- baris ai_usage user+org+kind sama berjarak <=2 detik).
-- Klien +367 berhenti mencatat jalur server (EF sumber
-- kebenaran). Migrasi ini menutup dobel untuk app versi lama:
-- record_ai_usage mengabaikan insert bila baris user+org+kind
-- yang sama sudah ada dalam 3 detik terakhir. Panggilan sah
-- berurutan tidak terblokir: catatan panggilan berikutnya baru
-- lahir sesudah jawaban model diterima, jauh di atas 3 detik
-- dari catatan sebelumnya. Advisory lock per user+org+kind
-- menserialkan insert bersamaan. Idempotent (CREATE OR REPLACE).

create or replace function public.record_ai_usage(p_org_id uuid, p_kind text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_kind text := substr(coalesce(p_kind, 'chat'), 1, 32);
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if not exists (select 1 from org_members
                 where org_id = p_org_id and user_id = auth.uid()) then
    raise exception 'NOT_MEMBER';
  end if;
  perform pg_advisory_xact_lock(
    hashtext(auth.uid()::text || ':' || p_org_id::text || ':' || v_kind));
  if exists (select 1 from ai_usage
             where user_id = auth.uid()
               and org_id = p_org_id
               and kind = v_kind
               and created_at > now() - interval '3 seconds') then
    return;
  end if;
  insert into ai_usage (user_id, org_id, kind)
  values (auth.uid(), p_org_id, v_kind);
end $$;

revoke all on function public.record_ai_usage(uuid, text) from public, anon;
grant execute on function public.record_ai_usage(uuid, text) to authenticated;

insert into announcements (id, title, body, kind, pinned, published_at)
values (
  '2026-12-27-kuota-mang-ai-satu-catatan',
  'Kuota Mang AI kini dihitung tepat satu kali',
  'Sebelumnya satu panggilan Mang AI Server bisa terhitung dua kali sehingga kuota bulanan terkuras lebih cepat. Kini satu panggilan tepat satu catatan: Gratis 30 panggilan/bulan, Pro 1.000 panggilan/bulan, reset tiap tanggal 1.',
  'update', false, '2026-12-27T00:00:00Z'
)
on conflict (id) do nothing;
