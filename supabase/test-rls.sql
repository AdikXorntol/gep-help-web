-- =====================================================================
-- GEP Help: ujian keselamatan pangkalan data
-- Cara guna: Supabase > SQL Editor > New query > tampal fail ini > Run.
-- Ujian mencipta pengguna dan data sementara, kemudian membatalkan
-- semuanya. Tiada apa-apa yang kekal dalam pangkalan data anda.
-- Hasil: jadual dengan lajur "keputusan". Semua baris patut LULUS.
-- =====================================================================

drop table if exists pg_temp.hasil_ujian;
create temp table hasil_ujian (no serial primary key, ujian text not null, keputusan text not null);

do $ujian$
declare
  hasil   text[] := '{}';
  u_admin uuid := gen_random_uuid();
  u_edit  uuid := gen_random_uuid();
  u_staf  uuid := gen_random_uuid();
  u_lain  uuid := gen_random_uuid();
  p_id    uuid := gen_random_uuid();
  t_pub   uuid := gen_random_uuid();
  t_draf  uuid := gen_random_uuid();
  t_staf  uuid := gen_random_uuid();
  r       text;
  v       text;
  wajib   boolean;
  i       int;

  -- semak(nama ujian, dapat, jangka)
begin
  begin
    -- Fungsi pembantu sementara: jalankan SQL sebagai pengguna tertentu (null = tetamu)
    create function pg_temp.sebagai(u uuid, q text) returns text language plpgsql as $f$
    declare n bigint;
    begin
      if u is null then
        perform set_config('request.jwt.claims', '{"role":"anon"}', true);
        perform set_config('request.jwt.claim.sub', '', true);
        execute 'set local role anon';
      else
        perform set_config('request.jwt.claims', json_build_object('sub', u, 'role', 'authenticated')::text, true);
        perform set_config('request.jwt.claim.sub', u::text, true);
        execute 'set local role authenticated';
      end if;
      begin
        execute q;
        get diagnostics n = row_count;
        execute 'reset role';
        perform set_config('request.jwt.claims', '', true);
        perform set_config('request.jwt.claim.sub', '', true);
        return 'ok:' || n;
      exception when others then
        execute 'reset role';
        perform set_config('request.jwt.claims', '', true);
        perform set_config('request.jwt.claim.sub', '', true);
        return 'ralat:' || sqlstate;
      end;
    end;
    $f$;

    -- Pengguna ujian
    insert into auth.users (instance_id, id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
    values
      ('00000000-0000-0000-0000-000000000000', u_admin, 'authenticated', 'authenticated', 'ujian-admin-' || u_admin || '@gep.test', '{}', '{"nama":"Ujian Admin"}', now(), now()),
      ('00000000-0000-0000-0000-000000000000', u_edit,  'authenticated', 'authenticated', 'ujian-editor-' || u_edit || '@gep.test', '{}', '{"nama":"Ujian Editor"}', now(), now()),
      ('00000000-0000-0000-0000-000000000000', u_staf,  'authenticated', 'authenticated', 'ujian-staf-' || u_staf || '@gep.test', '{}', '{"nama":"Ujian Staf"}', now(), now()),
      ('00000000-0000-0000-0000-000000000000', u_lain,  'authenticated', 'authenticated', 'ujian-lain-' || u_lain || '@gep.test', '{}', '{"nama":"Ujian Lain"}', now(), now());

    hasil := hasil || array['Profil dicipta automatik semasa daftar',
      case when (select count(*) from public.profiles where id in (u_admin, u_edit, u_staf, u_lain)) = 4 then 'LULUS' else 'GAGAL' end];
    hasil := hasil || array['Pengguna baharu menjadi staf',
      case when (select role from public.profiles where id = u_staf) = 'staf' then 'LULUS' else 'GAGAL' end];

    update public.profiles set role = 'admin' where id = u_admin;
    update public.profiles set role = 'staf' where id = u_staf;

    -- Data ujian
    insert into public.products (id, code, name_ms, sort_order) values (p_id, 'UJI', 'Produk Ujian', 99);
    insert into public.tutorials (id, product_id, title_ms, status) values (t_pub, p_id, 'Tutorial terbit ujian', 'terbit');
    insert into public.tutorials (id, product_id, title_ms, status) values (t_draf, p_id, 'Tutorial draf ujian', 'draf');
    insert into public.steps (tutorial_id, sort_order, text_ms) values (t_pub, 1, 'Langkah ujian');
    insert into public.tutorials (id, product_id, title_ms, status, audience) values (t_staf, p_id, 'Tutorial staf sahaja', 'terbit', 'staf');
    insert into public.steps (tutorial_id, sort_order, text_ms) values (t_staf, 1, 'Langkah staf sahaja');
    insert into public.questions (tutorial_id, user_id, text) values (t_staf, u_staf, 'Soalan dalam tutorial staf');
    insert into public.notes (user_id, tutorial_id, text) values (u_lain, t_pub, 'Nota peribadi orang lain');

    select require_sign_in into wajib from public.settings where id = 1;
    update public.settings set require_sign_in = false where id = 1;

    -- ---------------- Tetamu (tidak log masuk) ----------------
    r := pg_temp.sebagai(null, format('select 1 from public.tutorials where id = %L', t_pub));
    hasil := hasil || array['Tetamu boleh lihat tutorial terbit', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(null, format('select 1 from public.tutorials where id = %L', t_draf));
    hasil := hasil || array['Tetamu tidak nampak draf', case when r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(null, format('select 1 from public.steps where tutorial_id = %L', t_pub));
    hasil := hasil || array['Tetamu boleh lihat langkah tutorial terbit', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(null, format('select 1 from public.tutorials where id = %L', t_staf));
    hasil := hasil || array['Tetamu tidak nampak tutorial staf sahaja', case when r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(null, format('select 1 from public.steps where tutorial_id = %L', t_staf));
    hasil := hasil || array['Tetamu tidak nampak langkah tutorial staf', case when r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(null, format('insert into public.tutorials (product_id, title_ms) values (%L, %L)', p_id, 'Cubaan tetamu'));
    hasil := hasil || array['Tetamu tidak boleh tambah tutorial', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(null, 'select 1 from public.profiles');
    hasil := hasil || array['Tetamu tidak boleh baca profil', case when r like 'ralat:%' or r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(null, 'select 1 from public.notes');
    hasil := hasil || array['Tetamu tidak boleh baca nota', case when r like 'ralat:%' or r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];

    -- ---------------- Pengguna lain (u_lain, staf) ----------------
    r := pg_temp.sebagai(u_lain, format('select 1 from public.tutorials where id = %L', t_pub));
    hasil := hasil || array['Pengguna log masuk nampak tutorial untuk semua', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_lain, format('update public.profiles set role = %L where id = %L', 'admin', u_lain));
    hasil := hasil || array['Staf tidak boleh jadikan diri admin', case when (select role from public.profiles where id = u_lain) = 'staf' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_lain, format('insert into public.completions (tutorial_id) values (%L)', t_pub));
    hasil := hasil || array['Staf boleh tanda tutorial dah faham', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];

    -- ---------------- Staf ----------------
    r := pg_temp.sebagai(u_staf, format('select 1 from public.tutorials where id = %L', t_staf));
    hasil := hasil || array['Staf nampak tutorial staf sahaja', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('select 1 from public.steps where tutorial_id = %L', t_staf));
    hasil := hasil || array['Staf nampak langkah tutorial staf', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('update public.tutorials set title_ms = %L where id = %L', 'Diubah staf', t_pub));
    hasil := hasil || array['Staf tidak boleh edit tutorial', case when (r = 'ok:0' or r like 'ralat:%') and (select title_ms from public.tutorials where id = t_pub) = 'Tutorial terbit ujian' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('select 1 from public.tutorials where id = %L', t_draf));
    hasil := hasil || array['Staf tidak nampak draf', case when r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('delete from public.products where id = %L', p_id));
    hasil := hasil || array['Staf tidak boleh padam produk', case when exists (select 1 from public.products where id = p_id) then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('update public.profiles set role = %L where id = %L', 'admin', u_staf));
    hasil := hasil || array['Staf tidak boleh jadikan diri admin', case when (select role from public.profiles where id = u_staf) = 'staf' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('update public.profiles set language = %L where id = %L', 'en', u_staf));
    hasil := hasil || array['Staf boleh tukar bahasa sendiri', case when r = 'ok:1' and (select language from public.profiles where id = u_staf) = 'en' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('update public.profiles set language = %L where id = %L', 'en', u_lain));
    hasil := hasil || array['Staf tidak boleh ubah profil orang lain', case when (select language from public.profiles where id = u_lain) = 'ms' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, 'select 1 from public.profiles');
    hasil := hasil || array['Staf hanya nampak profil sendiri', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('insert into public.notes (tutorial_id, text) values (%L, %L)', t_pub, 'Nota saya'));
    hasil := hasil || array['Staf boleh simpan nota sendiri', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('select 1 from public.notes where user_id = %L', u_lain));
    hasil := hasil || array['Staf tidak boleh baca nota orang lain', case when r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('insert into public.notes (user_id, tutorial_id, text) values (%L, %L, %L)', u_lain, t_draf, 'Menyamar'));
    hasil := hasil || array['Staf tidak boleh tulis nota atas nama orang lain', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('insert into public.favourites (tutorial_id) values (%L)', t_pub));
    hasil := hasil || array['Staf boleh tanda kegemaran', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('insert into public.questions (tutorial_id, text, answer) values (%L, %L, %L)', t_pub, 'Soalan staf', 'Jawapan palsu'));
    hasil := hasil || array['Staf boleh bertanya tetapi tidak boleh menjawab',
      case when r = 'ok:1' and (select answer from public.questions where tutorial_id = t_pub and user_id = u_staf) = '' then 'LULUS' else 'GAGAL (' || r || ')' end];
    hasil := hasil || array['Nama penanya diisi automatik',
      case when (select name from public.questions where tutorial_id = t_pub and user_id = u_staf) = 'Ujian Staf' then 'LULUS' else 'GAGAL' end];
    r := pg_temp.sebagai(u_staf, format('insert into public.suggestions (title, status) values (%L, %L)', 'Cadangan staf', 'selesai'));
    hasil := hasil || array['Staf boleh hantar cadangan (status kekal baru)',
      case when r = 'ok:1' and (select status from public.suggestions where user_id = u_staf) = 'baru' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_lain, 'select 1 from public.suggestions');
    hasil := hasil || array['Pengguna lain tidak nampak cadangan orang lain', case when r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('insert into public.reports (tutorial_id, type, details) values (%L, %L, %L)', t_pub, 'video', 'Video tak main'));
    hasil := hasil || array['Staf boleh laporkan masalah', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, 'update public.settings set require_sign_in = true where id = 1');
    hasil := hasil || array['Staf tidak boleh ubah tetapan', case when (select require_sign_in from public.settings where id = 1) = false then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('insert into storage.objects (bucket_id, name) values (%L, %L)', 'langkah', 'ujian/staf.jpg'));
    hasil := hasil || array['Staf tidak boleh muat naik gambar', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];

    -- ---------------- Intern kedua (u_edit): tiada lagi peranan editor ----------------
    r := pg_temp.sebagai(u_edit, format('delete from public.products where id = %L', p_id));
    hasil := hasil || array['Intern tidak boleh padam produk', case when exists (select 1 from public.products where id = p_id) then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_edit, format('select 1 from public.tutorials where id = %L', t_draf));
    hasil := hasil || array['Intern tidak nampak draf', case when r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_edit, format('insert into public.tutorials (product_id, title_ms, status) values (%L, %L, %L)', p_id, 'Tutorial intern', 'draf'));
    hasil := hasil || array['Intern tidak boleh tambah tutorial', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_edit, format('update public.tutorials set title_ms = %L where id = %L', 'Diubah intern', t_pub));
    hasil := hasil || array['Intern tidak boleh ubah tutorial', case when (select title_ms from public.tutorials where id = t_pub) <> 'Diubah intern' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, format('update public.profiles set role = %L where id = %L', 'editor', u_edit));
    hasil := hasil || array['Peranan editor tidak wujud lagi', case when r like 'ralat:%' and (select role from public.profiles where id = u_edit) = 'staf' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, format('insert into public.steps (tutorial_id, sort_order, text_ms, image_path) values (%L, 9, %L, %L)', t_draf, 'Gambar luar', 'https://contoh.test/x.png'));
    hasil := hasil || array['Pautan gambar luar ditolak', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, format('update public.tutorials set download_url_ms = %L where id = %L', 'https://drive.google.com/file/d/1AbCdEfGhIjKlMn/view', t_pub));
    hasil := hasil || array['Admin boleh simpan pautan muat turun Google Drive', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, format('update public.tutorials set download_url_en = %L where id = %L', 'https://contoh.test/video.mp4', t_pub));
    hasil := hasil || array['Pautan muat turun bukan Google Drive ditolak', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_edit, format('update public.tutorials set download_url_ms = %L where id = %L', '', t_pub));
    hasil := hasil || array['Intern tidak boleh ubah pautan muat turun', case when (select download_url_ms from public.tutorials where id = t_pub) <> '' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, format('insert into storage.objects (bucket_id, name) values (%L, %L)', 'langkah', 'ujian/admin.jpg'));
    hasil := hasil || array['Admin boleh muat naik gambar', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];

    -- ---------------- Permohonan peranan ----------------
    r := pg_temp.sebagai(u_lain, format('insert into public.role_requests (role, reason) values (%L, %L)', 'editor', 'Cubaan'));
    hasil := hasil || array['Tidak boleh mohon peranan editor', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_lain, format('insert into public.role_requests (role, reason, status) values (%L, %L, %L)', 'admin', 'Saya tulis tutorial', 'diluluskan'));
    hasil := hasil || array['Intern boleh mohon jadi admin (status kekal baru)',
      case when r = 'ok:1' and (select string_agg(status || '|' || from_role || '|' || name, ',') from public.role_requests where user_id = u_lain) = 'baru|staf|Ujian Lain'
           and (select role from public.profiles where id = u_lain) = 'staf' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_lain, format('insert into public.role_requests (role) values (%L)', 'admin'));
    hasil := hasil || array['Hanya satu permohonan menunggu pada satu masa', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_lain, format('update public.role_requests set status = %L where user_id = %L', 'diluluskan', u_lain));
    hasil := hasil || array['Pemohon tidak boleh meluluskan permohonan sendiri',
      case when (select string_agg(status, ',' order by created_at) from public.role_requests where user_id = u_lain) = 'baru' and (select role from public.profiles where id = u_lain) = 'staf' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_lain, format('insert into public.role_requests (user_id, role) values (%L, %L)', u_staf, 'admin'));
    hasil := hasil || array['Tidak boleh memohon atas nama orang lain',
      case when not exists (select 1 from public.role_requests where user_id = u_staf) then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('insert into public.role_requests (role) values (%L)', 'staf'));
    hasil := hasil || array['Tidak boleh mohon peranan yang sudah dimiliki', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, 'select 1 from public.role_requests');
    hasil := hasil || array['Pengguna tidak nampak permohonan orang lain', case when r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('insert into public.role_requests (role, reason) values (%L, %L)', 'admin', 'Mohon admin'));
    hasil := hasil || array['Intern lain juga boleh mohon jadi admin', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('delete from public.role_requests where user_id = %L', u_staf));
    hasil := hasil || array['Pemohon boleh batalkan permohonan yang menunggu',
      case when r = 'ok:1' and not exists (select 1 from public.role_requests where user_id = u_staf) then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_edit, format('update public.role_requests set status = %L where user_id = %L', 'diluluskan', u_lain));
    hasil := hasil || array['Intern tidak boleh meluluskan permohonan',
      case when (select string_agg(status, ',' order by created_at) from public.role_requests where user_id = u_lain) = 'baru' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, 'select 1 from public.role_requests');
    hasil := hasil || array['Admin nampak semua permohonan', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, format('update public.role_requests set status = %L where user_id = %L', 'diluluskan', u_lain));
    hasil := hasil || array['Admin meluluskan: peranan pemohon dinaikkan',
      case when r = 'ok:1' and (select role from public.profiles where id = u_lain) = 'admin'
           and (select bool_and(processed_at is not null) from public.role_requests where user_id = u_lain) then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, format('update public.role_requests set status = %L where user_id = %L', 'ditolak', u_lain));
    hasil := hasil || array['Permohonan yang sudah diproses tidak boleh diubah', case when r like 'ralat:%' and (select string_agg(status, ',' order by created_at) from public.role_requests where user_id = u_lain) = 'diluluskan' then 'LULUS' else 'GAGAL (' || r || ')' end];
    update public.profiles set role = 'staf' where id = u_lain;
    delete from public.role_requests where user_id = u_lain;
    r := pg_temp.sebagai(u_edit, format('insert into public.role_requests (role) values (%L)', 'admin'));
    r := pg_temp.sebagai(u_admin, format('update public.role_requests set status = %L where user_id = %L and status = %L', 'ditolak', u_edit, 'baru'));
    hasil := hasil || array['Admin menolak: peranan kekal',
      case when r = 'ok:1' and (select role from public.profiles where id = u_edit) = 'staf' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_lain, format('insert into public.role_requests (role) values (%L)', 'admin'));
    update public.profiles set role = 'admin' where id = u_lain;
    r := pg_temp.sebagai(u_admin, format('update public.role_requests set status = %L where user_id = %L and status = %L', 'diluluskan', u_lain, 'baru'));
    hasil := hasil || array['Kelulusan tidak menurunkan pengguna yang sudah lebih tinggi',
      case when r = 'ok:1' and (select role from public.profiles where id = u_lain) = 'admin' then 'LULUS' else 'GAGAL (' || r || ')' end];
    update public.profiles set role = 'staf' where id = u_lain;

    -- ---------------- Admin ----------------
    r := pg_temp.sebagai(u_admin, format('update public.tutorials set status = %L where id = %L', 'terbit', t_draf));
    hasil := hasil || array['Admin boleh menerbitkan', case when (select status from public.tutorials where id = t_draf) = 'terbit' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, format('update public.questions set answer = %L where tutorial_id = %L', 'Ini jawapannya', t_pub));
    hasil := hasil || array['Admin boleh menjawab soalan',
      case when (select answered_at is not null from public.questions where tutorial_id = t_pub and user_id = u_staf) then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, 'select 1 from public.suggestions');
    hasil := hasil || array['Admin nampak semua cadangan', case when r <> 'ok:0' and r like 'ok:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, format('update public.profiles set role = %L where id = %L', 'admin', u_lain));
    hasil := hasil || array['Admin boleh tukar peranan pengguna', case when (select role from public.profiles where id = u_lain) = 'admin' then 'LULUS' else 'GAGAL (' || r || ')' end];
    update public.profiles set role = 'staf' where id = u_lain;
    r := pg_temp.sebagai(u_admin, 'update public.settings set whatsapp = ''60123456789'' where id = 1');
    hasil := hasil || array['Admin boleh ubah tetapan', case when (select whatsapp from public.settings where id = 1) = '60123456789' then 'LULUS' else 'GAGAL (' || r || ')' end];

    -- ---------------- Teks boleh ubah + soalan lazim ----------------
    r := pg_temp.sebagai(u_admin, 'update public.settings set texts = ''{"home.title": {"ms": "Hai intern!", "en": "Hi interns!"}}''::jsonb where id = 1');
    hasil := hasil || array['Admin boleh ubah teks laman utama', case when (select texts->'home.title'->>'ms' from public.settings where id = 1) = 'Hai intern!' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, 'update public.settings set texts = ''{}''::jsonb where id = 1');
    hasil := hasil || array['Intern tidak boleh ubah teks laman utama', case when (select texts->'home.title'->>'ms' from public.settings where id = 1) = 'Hai intern!' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, 'update public.settings set texts = ''[1,2]''::jsonb where id = 1');
    hasil := hasil || array['Teks mesti objek JSON', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(null, 'select 1 from public.faqs');
    hasil := hasil || array['Tetamu nampak soalan lazim permulaan', case when r = 'ok:4' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, 'insert into public.faqs (question_ms, answer_ms, sort_order) values (''Soalan ujian?'', ''Jawapan ujian.'', 9)');
    hasil := hasil || array['Admin boleh tambah soalan lazim', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_edit, 'insert into public.faqs (question_ms, answer_ms) values (''Cubaan?'', ''Tidak.'')');
    hasil := hasil || array['Intern tidak boleh tambah soalan lazim', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, 'update public.faqs set question_ms = ''Diubah'' where question_ms = ''Soalan ujian?''');
    hasil := hasil || array['Intern tidak boleh ubah soalan lazim', case when (select count(*) from public.faqs where question_ms = 'Diubah') = 0 then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, 'delete from public.faqs');
    hasil := hasil || array['Intern tidak boleh padam soalan lazim', case when (select count(*) from public.faqs) = 5 then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, 'delete from public.faqs where question_ms = ''Soalan ujian?''');
    hasil := hasil || array['Admin boleh padam soalan lazim', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];

    -- ---------------- Wajib log masuk ----------------
    update public.settings set require_sign_in = true where id = 1;
    r := pg_temp.sebagai(null, 'select 1 from public.faqs');
    hasil := hasil || array['Bila log masuk diwajibkan, tetamu tidak nampak soalan lazim', case when r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(null, format('select 1 from public.tutorials where id = %L', t_pub));
    hasil := hasil || array['Bila log masuk diwajibkan, tetamu tidak nampak tutorial', case when r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('select 1 from public.tutorials where id = %L', t_pub));
    hasil := hasil || array['Bila log masuk diwajibkan, staf masih nampak tutorial', case when r = 'ok:1' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, format('update public.profiles set role = %L where id = %L', 'pengawal', u_lain));
    hasil := hasil || array['Peranan pengawal tidak wujud lagi', case when r like 'ralat:%' and (select role from public.profiles where id = u_lain) <> 'pengawal' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(null, format('select 1 from public.tutorials where id = %L', t_staf));
    hasil := hasil || array['Bila log masuk diwajibkan, tetamu tetap tidak nampak tutorial staf', case when r = 'ok:0' then 'LULUS' else 'GAGAL (' || r || ')' end];
    update public.settings set require_sign_in = coalesce(wajib, false) where id = 1;

    -- ---------------- Padam akaun ----------------
    insert into public.notes (tutorial_id, user_id, text) values (t_pub, u_edit, 'Nota yang akan hilang');
    r := pg_temp.sebagai(null, 'select public.padam_akaun()');
    hasil := hasil || array['Tetamu tidak boleh padam akaun', case when r like 'ralat:%' then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_staf, format('select public.padam_akaun(%L)', u_edit));
    hasil := hasil || array['Intern tidak boleh padam akaun orang lain', case when r like 'ralat:%' and exists (select 1 from public.profiles where id = u_edit) then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, 'select public.padam_akaun()');
    hasil := hasil || array['Admin terakhir tidak boleh padam akaun sendiri', case when r like 'ralat:%' and exists (select 1 from public.profiles where id = u_admin) then 'LULUS' else 'GAGAL (' || r || ')' end];
    update public.profiles set role = 'admin' where id = u_lain;
    r := pg_temp.sebagai(u_admin, format('select public.padam_akaun(%L)', u_lain));
    hasil := hasil || array['Admin tidak boleh padam akaun admin lain', case when r like 'ralat:%' and exists (select 1 from public.profiles where id = u_lain) then 'LULUS' else 'GAGAL (' || r || ')' end];
    update public.profiles set role = 'staf' where id = u_lain;
    r := pg_temp.sebagai(u_edit, 'select public.padam_akaun()');
    hasil := hasil || array['Pengguna boleh padam akaun sendiri (data peribadi ikut dipadam)',
      case when r like 'ok:%' and not exists (select 1 from auth.users where id = u_edit) and not exists (select 1 from public.profiles where id = u_edit)
           and not exists (select 1 from public.notes where user_id = u_edit) then 'LULUS' else 'GAGAL (' || r || ')' end];
    r := pg_temp.sebagai(u_admin, format('select public.padam_akaun(%L)', u_lain));
    hasil := hasil || array['Admin boleh padam akaun intern', case when r like 'ok:%' and not exists (select 1 from public.profiles where id = u_lain) then 'LULUS' else 'GAGAL (' || r || ')' end];

    -- Batalkan semua perubahan ujian
    raise exception using errcode = 'P0001', message = '__batal_ujian__';
  exception when sqlstate 'P0001' then
    if sqlerrm <> '__batal_ujian__' then
      raise;
    end if;
  end;

  i := 1;
  while i < array_length(hasil, 1) loop
    insert into hasil_ujian (ujian, keputusan) values (hasil[i], hasil[i + 1]);
    i := i + 2;
  end loop;
end;
$ujian$;

select no, ujian, keputusan from hasil_ujian order by no;
