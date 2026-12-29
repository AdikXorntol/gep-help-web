#!/usr/bin/env bash
# Migration check for the English table and column names (December 2026).
#   1. An "old" project: schema_before_english.sql (Malay names) plus sample data in every table.
#   2. Run the current schema.sql twice on it.
#   3. Every row must still be there, under the new names, with the same values.
#   4. Its structure must match a fresh install of schema.sql, and the RLS tests must pass on it.
# Usage: PGHOST=... PGPORT=... PGUSER=postgres tests/db/test_migration.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
old="gep_lama_$$"
new="gep_baru_$$"
for d in "$old" "$new"; do psql -X -q -v ON_ERROR_STOP=1 -d postgres -c "create database $d" >/dev/null; done
trap 'for d in '"$old $new"'; do psql -X -q -d postgres -c "drop database if exists $d" >/dev/null; done' EXIT
run() { local d="$1"; shift; psql -X -q -v ON_ERROR_STOP=1 -d "$d" "$@"; }
fail=0
check() { if [ "$2" = "$3" ]; then echo "LULUS  $1"; else echo "GAGAL  $1"; echo "  dapat:  $2"; echo "  jangka: $3"; fail=1; fi; }

# ---- 1. old project with data ----
run "$old" -f "$here/supabase_stub.sql" >/dev/null
run "$old" -f "$here/schema_before_english.sql" >/dev/null
run "$old" >/dev/null <<'SQL'
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-4111-8111-111111111111', 'aina@gep.test', '{"nama": "Aina", "bahasa": "en"}'),
  ('22222222-2222-4222-8222-222222222222', 'kumar@gep.test', '{"nama": "Kumar", "bahasa": "ms"}');
update public.profiles set peranan = 'admin' where emel = 'aina@gep.test';
update public.tetapan set whatsapp = '60123456789', wajib_log_masuk = true,
  teks = '{"home.title": {"ms": "Hai", "en": "Hi"}}' where id = 1;
insert into public.soalan_lazim (soalan_ms, soalan_en, jawapan_ms, jawapan_en, susunan)
  values ('Soalan saya?', 'My question?', 'Jawapan saya.', 'My answer.', 9);
insert into public.produk (id, kod, nama_ms, nama_en, keterangan_ms, warna, susunan)
  values ('c0000000-0000-4000-8000-000000000001', 'HR', 'Cara padam kehadiran', '', 'Langkah padam kehadiran', '#123456', 4);
insert into public.tutorial (id, produk_id, tajuk_ms, ringkasan_ms, video_url_ms, status, audiens, susunan)
  values ('d0000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000001',
          'Padam kehadiran tersilap', 'Ringkasan', 'https://youtu.be/abc', 'terbit', 'staf', 2);
insert into public.langkah (tutorial_id, susunan, teks_ms, gambar_path, gambar_lebar, gambar_tinggi, penanda)
  values ('d0000000-0000-4000-8000-000000000001', 1, 'Tekan butang Padam.',
          'd0000000-0000-4000-8000-000000000001/abc.webp', 1080, 1920, '[{"t":"o","x":40,"y":60,"r":12}]');
insert into public.nota (user_id, tutorial_id, teks) values ('22222222-2222-4222-8222-222222222222', 'd0000000-0000-4000-8000-000000000001', 'Nota Kumar');
insert into public.kegemaran (user_id, tutorial_id) values ('22222222-2222-4222-8222-222222222222', 'd0000000-0000-4000-8000-000000000001');
insert into public.ditonton (user_id, tutorial_id) values ('22222222-2222-4222-8222-222222222222', 'd0000000-0000-4000-8000-000000000001');
insert into public.soalan (tutorial_id, user_id, nama, teks, jawapan)
  values ('d0000000-0000-4000-8000-000000000001', '22222222-2222-4222-8222-222222222222', 'Kumar', 'Boleh offline?', 'Boleh.');
insert into public.cadangan (user_id, nama, produk_id, tajuk, butiran)
  values ('22222222-2222-4222-8222-222222222222', 'Kumar', 'c0000000-0000-4000-8000-000000000001', 'Tutorial cuti', 'Cara mohon cuti');
insert into public.laporan (user_id, nama, tutorial_id, jenis, butiran)
  values ('22222222-2222-4222-8222-222222222222', 'Kumar', 'd0000000-0000-4000-8000-000000000001', 'gambar', 'Gambar kabur');
insert into public.permohonan_peranan (user_id, nama, emel, peranan_semasa, peranan, sebab)
  values ('22222222-2222-4222-8222-222222222222', 'Kumar', 'kumar@gep.test', 'staf', 'admin', 'Nak bantu');
SQL

declare -A before
for t in profiles tetapan soalan_lazim produk tutorial langkah nota kegemaran ditonton soalan cadangan laporan permohonan_peranan; do
  before[$t]=$(run "$old" -At -c "select count(*) from public.$t")
done

# ---- 2. new schema.sql, twice ----
run "$old" -f "$root/supabase/schema.sql" >/dev/null && echo "schema.sql on the old project, pass 1: OK"
run "$old" -f "$root/supabase/schema.sql" >/dev/null && echo "schema.sql on the old project, pass 2: OK"

# ---- 3. data kept under the new names ----
declare -A map=( [profiles]=profiles [tetapan]=settings [soalan_lazim]=faqs [produk]=products [tutorial]=tutorials
  [langkah]=steps [nota]=notes [kegemaran]=favourites [ditonton]=completions [soalan]=questions
  [cadangan]=suggestions [laporan]=reports [permohonan_peranan]=role_requests )
for t in "${!map[@]}"; do
  check "Bilangan baris $t -> ${map[$t]}" "$(run "$old" -At -c "select count(*) from public.${map[$t]}")" "${before[$t]}"
  [ "$t" = profiles ] || check "Jadual lama $t sudah tiada" "$(run "$old" -At -c "select to_regclass('public.$t') is null")" "t"
done
q() { run "$old" -At -c "$1"; }
check "profiles: email, name, role, language" "$(q "select email||'|'||name||'|'||role||'|'||language from public.profiles where email='aina@gep.test'")" "aina@gep.test|Aina|admin|en"
check "settings: whatsapp, require_sign_in, texts" "$(q "select whatsapp||'|'||require_sign_in||'|'||(texts->'home.title'->>'en') from public.settings")" "60123456789|true|Hi"
check "faqs: question, answer, sort_order" "$(q "select question_ms||'|'||question_en||'|'||answer_ms||'|'||sort_order from public.faqs where sort_order=9")" "Soalan saya?|My question?|Jawapan saya.|9"
check "products: code, name, description, color" "$(q "select code||'|'||name_ms||'|'||description_ms||'|'||color from public.products where code='HR'")" "HR|Cara padam kehadiran|Langkah padam kehadiran|#123456"
check "tutorials: title, summary, video, status, audience, product_id" "$(q "select title_ms||'|'||summary_ms||'|'||video_url_ms||'|'||status||'|'||audience||'|'||(product_id='c0000000-0000-4000-8000-000000000001') from public.tutorials where id='d0000000-0000-4000-8000-000000000001'")" "Padam kehadiran tersilap|Ringkasan|https://youtu.be/abc|terbit|staf|true"
check "tutorials: published_at kept" "$(q "select published_at is not null from public.tutorials where id='d0000000-0000-4000-8000-000000000001'")" "t"
check "tutorials: new download columns added, empty" "$(q "select download_url_ms||'|'||download_url_en||'|' from public.tutorials where id='d0000000-0000-4000-8000-000000000001'")" "||"
check "steps: text, image, size, markers" "$(q "select text_ms||'|'||image_path||'|'||image_width||'x'||image_height||'|'||(markers->0->>'r') from public.steps where tutorial_id='d0000000-0000-4000-8000-000000000001'")" "Tekan butang Padam.|d0000000-0000-4000-8000-000000000001/abc.webp|1080x1920|12"
check "notes: text" "$(q "select text from public.notes")" "Nota Kumar"
check "questions: name, text, answer, answered_at" "$(q "select name||'|'||text||'|'||answer||'|'||(answered_at is not null) from public.questions")" "Kumar|Boleh offline?|Boleh.|true"
check "suggestions: title, details, product_id" "$(q "select title||'|'||details||'|'||(product_id is not null) from public.suggestions")" "Tutorial cuti|Cara mohon cuti|true"
check "reports: type, details" "$(q "select type||'|'||details from public.reports")" "gambar|Gambar kabur"
check "role_requests: from_role, role, reason, status" "$(q "select from_role||'|'||role||'|'||reason||'|'||status from public.role_requests")" "staf|admin|Nak bantu|baru"

# Triggers still work after the rename: approving the request makes Kumar an admin.
q "update public.role_requests set status = 'diluluskan'" >/dev/null
check "Trigger: permohonan diluluskan menaikkan peranan" "$(q "select role from public.profiles where email='kumar@gep.test'")" "admin"
q "update public.products set name_en = 'Delete attendance' where code = 'HR'" >/dev/null
check "Trigger: updated_at dikemas kini" "$(q "select updated_at > created_at from public.products where code='HR'")" "t"

# ---- 4. same structure as a fresh install, and RLS tests pass ----
run "$new" -f "$here/supabase_stub.sql" >/dev/null
run "$new" -f "$root/supabase/schema.sql" >/dev/null
structure() { run "$1" -At -c "
  select 'col '||table_name||'.'||column_name||' '||data_type||' null='||is_nullable||' def='||coalesce(column_default,'')
    from information_schema.columns where table_schema='public'
  union all select 'con '||conrelid::regclass||' '||conname||' '||pg_get_constraintdef(oid)
    from pg_constraint where connamespace='public'::regnamespace
  union all select 'idx '||indexname||' '||indexdef from pg_indexes where schemaname='public'
  union all select 'pol '||tablename||' '||policyname||' '||cmd||' '||coalesce(qual,'')||' '||coalesce(with_check,'')
    from pg_policies where schemaname='public'
  union all select 'trg '||event_object_table||' '||trigger_name||' '||event_manipulation
    from information_schema.triggers where trigger_schema='public'
  union all select 'fun '||p.proname||' '||md5(pg_get_functiondef(p.oid))
    from pg_proc p where p.pronamespace='public'::regnamespace and p.prokind='f'
  order by 1"; }
diff <(structure "$old") <(structure "$new") > /tmp/gep_structure.diff && check "Struktur sama dengan pemasangan baharu" same same \
  || { check "Struktur sama dengan pemasangan baharu" "lain (lihat bawah)" same; cat /tmp/gep_structure.diff; }

# The RLS tests expect an empty project (one admin, the four starter FAQs): remove the sample data first.
q "delete from auth.users where email in ('aina@gep.test', 'kumar@gep.test');
   delete from public.products where code = 'HR'; delete from public.faqs where sort_order = 9;
   update public.settings set whatsapp = '', require_sign_in = false, texts = '{}'" >/dev/null
out="$(run "$old" -At -F ' | ' -f "$root/supabase/test-rls.sql" 2>/dev/null)"
total=$(echo "$out" | grep -c ' | ' || true)
lulus=$(echo "$out" | grep -c '| LULUS$' || true)
check "Ujian RLS pada projek yang dimigrasi ($lulus/$total)" "$lulus" "$total" || true
[ "$lulus" = "$total" ] || echo "$out" | grep -v '| LULUS$' 

[ "$fail" -eq 0 ] && echo "Migrasi: SEMUA LULUS"
exit "$fail"
