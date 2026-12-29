-- =====================================================================
-- GEP Guide: pangkalan data untuk Supabase
-- Cara guna: Supabase > SQL Editor > New query > tampal SEMUA isi fail
-- ini > tekan Run. Selamat dijalankan semula (tiada data hilang).
-- =====================================================================

set client_min_messages = warning;

-- ---------------------------------------------------------------------
-- 0. NAMA ENGLISH (Disember 2026)
-- Jadual dan lajur kini bernama dalam bahasa Inggeris (contoh: produk -> products,
-- tajuk_ms -> title_ms). Bagi projek lama, blok ini menukar nama yang sedia ada
-- TANPA membuang data. Projek baharu: blok ini tidak buat apa-apa.
-- Fungsi, dasar RLS dan nilai (contoh 'staf', 'draf', 'terbit') tidak ditukar.
-- ---------------------------------------------------------------------

do $$
declare
  m record;
  c record;
  rest text;
  col record;
begin
  -- Jadual
  for m in select * from (values
      ('tetapan', 'settings'),
      ('soalan_lazim', 'faqs'),
      ('produk', 'products'),
      ('tutorial', 'tutorials'),
      ('langkah', 'steps'),
      ('nota', 'notes'),
      ('kegemaran', 'favourites'),
      ('ditonton', 'completions'),
      ('soalan', 'questions'),
      ('cadangan', 'suggestions'),
      ('laporan', 'reports'),
      ('permohonan_peranan', 'role_requests')
    ) as v(old_name, new_name)
  loop
    if to_regclass('public.' || m.old_name) is not null and to_regclass('public.' || m.new_name) is null then
      execute format('alter table public.%I rename to %I', m.old_name, m.new_name);
    end if;
  end loop;

  -- Lajur
  for m in select * from (values
      ('completions', 'dicipta', 'created_at'),
      ('faqs', 'dicipta', 'created_at'),
      ('faqs', 'dikemas_kini', 'updated_at'),
      ('faqs', 'jawapan_en', 'answer_en'),
      ('faqs', 'jawapan_ms', 'answer_ms'),
      ('faqs', 'soalan_en', 'question_en'),
      ('faqs', 'soalan_ms', 'question_ms'),
      ('faqs', 'susunan', 'sort_order'),
      ('favourites', 'dicipta', 'created_at'),
      ('notes', 'dikemas_kini', 'updated_at'),
      ('notes', 'teks', 'text'),
      ('products', 'dicipta', 'created_at'),
      ('products', 'dikemas_kini', 'updated_at'),
      ('products', 'keterangan_en', 'description_en'),
      ('products', 'keterangan_ms', 'description_ms'),
      ('products', 'kod', 'code'),
      ('products', 'nama_en', 'name_en'),
      ('products', 'nama_ms', 'name_ms'),
      ('products', 'susunan', 'sort_order'),
      ('products', 'warna', 'color'),
      ('profiles', 'bahasa', 'language'),
      ('profiles', 'dicipta', 'created_at'),
      ('profiles', 'dikemas_kini', 'updated_at'),
      ('profiles', 'emel', 'email'),
      ('profiles', 'nama', 'name'),
      ('profiles', 'peranan', 'role'),
      ('questions', 'dicipta', 'created_at'),
      ('questions', 'dijawab_pada', 'answered_at'),
      ('questions', 'dikemas_kini', 'updated_at'),
      ('questions', 'jawapan', 'answer'),
      ('questions', 'nama', 'name'),
      ('questions', 'teks', 'text'),
      ('reports', 'butiran', 'details'),
      ('reports', 'dicipta', 'created_at'),
      ('reports', 'dikemas_kini', 'updated_at'),
      ('reports', 'jenis', 'type'),
      ('reports', 'nama', 'name'),
      ('role_requests', 'dicipta', 'created_at'),
      ('role_requests', 'dikemas_kini', 'updated_at'),
      ('role_requests', 'diproses_pada', 'processed_at'),
      ('role_requests', 'emel', 'email'),
      ('role_requests', 'nama', 'name'),
      ('role_requests', 'peranan', 'role'),
      ('role_requests', 'peranan_semasa', 'from_role'),
      ('role_requests', 'sebab', 'reason'),
      ('settings', 'dikemas_kini', 'updated_at'),
      ('settings', 'teks', 'texts'),
      ('settings', 'wajib_log_masuk', 'require_sign_in'),
      ('steps', 'dicipta', 'created_at'),
      ('steps', 'dikemas_kini', 'updated_at'),
      ('steps', 'gambar_lebar', 'image_width'),
      ('steps', 'gambar_path', 'image_path'),
      ('steps', 'gambar_tinggi', 'image_height'),
      ('steps', 'penanda', 'markers'),
      ('steps', 'susunan', 'sort_order'),
      ('steps', 'teks_en', 'text_en'),
      ('steps', 'teks_ms', 'text_ms'),
      ('suggestions', 'butiran', 'details'),
      ('suggestions', 'dicipta', 'created_at'),
      ('suggestions', 'dikemas_kini', 'updated_at'),
      ('suggestions', 'nama', 'name'),
      ('suggestions', 'produk_id', 'product_id'),
      ('suggestions', 'tajuk', 'title'),
      ('tutorials', 'audiens', 'audience'),
      ('tutorials', 'dicipta', 'created_at'),
      ('tutorials', 'dicipta_oleh', 'created_by'),
      ('tutorials', 'dikemas_kini', 'updated_at'),
      ('tutorials', 'diterbit_pada', 'published_at'),
      ('tutorials', 'produk_id', 'product_id'),
      ('tutorials', 'ringkasan_en', 'summary_en'),
      ('tutorials', 'ringkasan_ms', 'summary_ms'),
      ('tutorials', 'susunan', 'sort_order'),
      ('tutorials', 'tajuk_en', 'title_en'),
      ('tutorials', 'tajuk_ms', 'title_ms')
    ) as v(tbl, old_name, new_name)
  loop
    if exists (select 1 from information_schema.columns
               where table_schema = 'public' and table_name = m.tbl and column_name = m.old_name)
       and not exists (select 1 from information_schema.columns
               where table_schema = 'public' and table_name = m.tbl and column_name = m.new_name) then
      execute format('alter table public.%I rename column %I to %I', m.tbl, m.old_name, m.new_name);
    end if;
  end loop;

  -- Indeks yang dinamakan sendiri
  for m in select * from (values
      ('tutorial_produk_idx', 'tutorials_product_idx'),
      ('langkah_tutorial_idx', 'steps_tutorial_idx'),
      ('soalan_tutorial_idx', 'questions_tutorial_idx'),
      ('permohonan_satu_menunggu', 'role_requests_one_pending'),
      ('permohonan_status_idx', 'role_requests_status_idx')
    ) as v(old_name, new_name)
  loop
    if to_regclass('public.' || m.old_name) is not null and to_regclass('public.' || m.new_name) is null then
      execute format('alter index public.%I rename to %I', m.old_name, m.new_name);
    end if;
  end loop;

  -- Kekangan (contoh produk_nama_ms_check -> products_name_ms_check), supaya sama dengan projek baharu
  for m in select * from (values
      ('profiles', 'profiles'),
      ('tetapan', 'settings'),
      ('soalan_lazim', 'faqs'),
      ('produk', 'products'),
      ('tutorial', 'tutorials'),
      ('langkah', 'steps'),
      ('nota', 'notes'),
      ('kegemaran', 'favourites'),
      ('ditonton', 'completions'),
      ('soalan', 'questions'),
      ('cadangan', 'suggestions'),
      ('laporan', 'reports'),
      ('permohonan_peranan', 'role_requests')
    ) as v(old_name, new_name)
  loop
    if to_regclass('public.' || m.new_name) is null then
      continue;
    end if;
    for c in
      select con.conname from pg_constraint con
      where con.conrelid = ('public.' || m.new_name)::regclass
        and left(con.conname, length(m.old_name) + 1) = m.old_name || '_'
    loop
      rest := substr(c.conname, length(m.old_name) + 2);
      for col in select * from (values
          ('completions', 'dicipta', 'created_at'),
      ('faqs', 'dicipta', 'created_at'),
      ('faqs', 'dikemas_kini', 'updated_at'),
      ('faqs', 'jawapan_en', 'answer_en'),
      ('faqs', 'jawapan_ms', 'answer_ms'),
      ('faqs', 'soalan_en', 'question_en'),
      ('faqs', 'soalan_ms', 'question_ms'),
      ('faqs', 'susunan', 'sort_order'),
      ('favourites', 'dicipta', 'created_at'),
      ('notes', 'dikemas_kini', 'updated_at'),
      ('notes', 'teks', 'text'),
      ('products', 'dicipta', 'created_at'),
      ('products', 'dikemas_kini', 'updated_at'),
      ('products', 'keterangan_en', 'description_en'),
      ('products', 'keterangan_ms', 'description_ms'),
      ('products', 'kod', 'code'),
      ('products', 'nama_en', 'name_en'),
      ('products', 'nama_ms', 'name_ms'),
      ('products', 'susunan', 'sort_order'),
      ('products', 'warna', 'color'),
      ('profiles', 'bahasa', 'language'),
      ('profiles', 'dicipta', 'created_at'),
      ('profiles', 'dikemas_kini', 'updated_at'),
      ('profiles', 'emel', 'email'),
      ('profiles', 'nama', 'name'),
      ('profiles', 'peranan', 'role'),
      ('questions', 'dicipta', 'created_at'),
      ('questions', 'dijawab_pada', 'answered_at'),
      ('questions', 'dikemas_kini', 'updated_at'),
      ('questions', 'jawapan', 'answer'),
      ('questions', 'nama', 'name'),
      ('questions', 'teks', 'text'),
      ('reports', 'butiran', 'details'),
      ('reports', 'dicipta', 'created_at'),
      ('reports', 'dikemas_kini', 'updated_at'),
      ('reports', 'jenis', 'type'),
      ('reports', 'nama', 'name'),
      ('role_requests', 'dicipta', 'created_at'),
      ('role_requests', 'dikemas_kini', 'updated_at'),
      ('role_requests', 'diproses_pada', 'processed_at'),
      ('role_requests', 'emel', 'email'),
      ('role_requests', 'nama', 'name'),
      ('role_requests', 'peranan', 'role'),
      ('role_requests', 'peranan_semasa', 'from_role'),
      ('role_requests', 'sebab', 'reason'),
      ('settings', 'dikemas_kini', 'updated_at'),
      ('settings', 'teks', 'texts'),
      ('settings', 'wajib_log_masuk', 'require_sign_in'),
      ('steps', 'dicipta', 'created_at'),
      ('steps', 'dikemas_kini', 'updated_at'),
      ('steps', 'gambar_lebar', 'image_width'),
      ('steps', 'gambar_path', 'image_path'),
      ('steps', 'gambar_tinggi', 'image_height'),
      ('steps', 'penanda', 'markers'),
      ('steps', 'susunan', 'sort_order'),
      ('steps', 'teks_en', 'text_en'),
      ('steps', 'teks_ms', 'text_ms'),
      ('suggestions', 'butiran', 'details'),
      ('suggestions', 'dicipta', 'created_at'),
      ('suggestions', 'dikemas_kini', 'updated_at'),
      ('suggestions', 'nama', 'name'),
      ('suggestions', 'produk_id', 'product_id'),
      ('suggestions', 'tajuk', 'title'),
      ('tutorials', 'audiens', 'audience'),
      ('tutorials', 'dicipta', 'created_at'),
      ('tutorials', 'dicipta_oleh', 'created_by'),
      ('tutorials', 'dikemas_kini', 'updated_at'),
      ('tutorials', 'diterbit_pada', 'published_at'),
      ('tutorials', 'produk_id', 'product_id'),
      ('tutorials', 'ringkasan_en', 'summary_en'),
      ('tutorials', 'ringkasan_ms', 'summary_ms'),
      ('tutorials', 'susunan', 'sort_order'),
      ('tutorials', 'tajuk_en', 'title_en'),
      ('tutorials', 'tajuk_ms', 'title_ms')
        ) as v(tbl, old_name, new_name)
        where v.tbl = m.new_name
        order by length(v.old_name) desc
      loop
        if left(rest, length(col.old_name) + 1) = col.old_name || '_' then
          rest := col.new_name || substr(rest, length(col.old_name) + 1);
          exit;
        end if;
      end loop;
      if m.new_name || '_' || rest <> c.conname
         and not exists (select 1 from pg_constraint x where x.conrelid = ('public.' || m.new_name)::regclass
                         and x.conname = m.new_name || '_' || rest) then
        execute format('alter table public.%I rename constraint %I to %I', m.new_name, c.conname, m.new_name || '_' || rest);
      end if;
    end loop;
  end loop;
end;
$$;

-- ---------------------------------------------------------------------
-- 1. JADUAL
-- ---------------------------------------------------------------------

create table if not exists public.profiles (
  id            uuid primary key references auth.users (id) on delete cascade,
  email          text not null default '',
  name          text not null default '' check (char_length(name) <= 80),
  role       text not null default 'staf' check (role in ('admin', 'staf')),
  language        text not null default 'ms' check (language in ('ms', 'en')),
  created_at       timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists public.settings (
  id               smallint primary key default 1 check (id = 1),
  whatsapp         text not null default '' check (whatsapp ~ '^[0-9]{0,15}$'),
  require_sign_in  boolean not null default false,
  updated_at     timestamptz not null default now()
);

-- Teks laman utama dan skrin pembuka yang admin boleh ubah. Kosong = guna teks asal website.
-- Bentuk: {"home.title": {"ms": "...", "en": "..."}, "welcome.1.title": {...}, ...}
alter table public.settings add column if not exists texts jsonb not null default '{}'::jsonb;
alter table public.settings drop constraint if exists settings_texts_check;
alter table public.settings add constraint settings_texts_check
  check (jsonb_typeof(texts) = 'object' and pg_column_size(texts) < 16000);

-- Soalan lazim (FAQ) di laman utama; admin urus dalam Panel admin -> Tetapan.
create table if not exists public.faqs (
  id          uuid primary key default gen_random_uuid(),
  question_ms   text not null check (char_length(question_ms) between 1 and 200),
  question_en   text not null default '' check (char_length(question_en) <= 200),
  answer_ms  text not null check (char_length(answer_ms) between 1 and 1500),
  answer_en  text not null default '' check (char_length(answer_en) <= 1500),
  sort_order     integer not null default 0,
  created_at     timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.products (
  id             uuid primary key default gen_random_uuid(),
  code            text not null check (code ~ '^[A-Z0-9]{1,6}$'),
  name_ms        text not null check (char_length(name_ms) between 1 and 60),
  name_en        text not null default '' check (char_length(name_en) <= 60),
  description_ms  text not null default '' check (char_length(description_ms) <= 200),
  description_en  text not null default '' check (char_length(description_en) <= 200),
  color          text not null default '#FFC20E' check (color ~ '^#[0-9A-Fa-f]{6}$'),
  sort_order        integer not null default 0,
  created_at        timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create table if not exists public.tutorials (
  id             uuid primary key default gen_random_uuid(),
  product_id      uuid not null references public.products (id) on delete cascade,
  title_ms       text not null check (char_length(title_ms) between 1 and 120),
  title_en       text not null default '' check (char_length(title_en) <= 120),
  summary_ms   text not null default '' check (char_length(summary_ms) <= 400),
  summary_en   text not null default '' check (char_length(summary_en) <= 400),
  video_url_ms   text not null default '' check (video_url_ms = '' or video_url_ms ~ '^https://(www\.|m\.)?(youtube\.com|youtu\.be)/[A-Za-z0-9_?=&/.%-]{1,200}$'),
  video_url_en   text not null default '' check (video_url_en = '' or video_url_en ~ '^https://(www\.|m\.)?(youtube\.com|youtu\.be)/[A-Za-z0-9_?=&/.%-]{1,200}$'),
  download_url_ms text not null default '' check (download_url_ms = '' or download_url_ms ~ '^https://drive\.google\.com/file/d/[A-Za-z0-9_-]{10,100}/view$'),
  download_url_en text not null default '' check (download_url_en = '' or download_url_en ~ '^https://drive\.google\.com/file/d/[A-Za-z0-9_-]{10,100}/view$'),
  status         text not null default 'draf' check (status in ('draf', 'terbit')),
  audience        text not null default 'semua' check (audience in ('semua', 'staf')),
  sort_order        integer not null default 0,
  created_by   uuid references auth.users (id) on delete set null,
  published_at  timestamptz,
  created_at        timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
-- Kemas kini untuk projek sedia ada (selamat dijalankan semula):
-- Peranan 'pengawal' dan 'editor' dibuang: pengguna sedia ada menjadi staf (dipaparkan sebagai "Intern"),
-- dan pendaftaran baharu menjadi staf. Hanya admin yang menulis kandungan.
-- Tutorial 'staf sahaja' kini bermaksud: hanya untuk pengguna yang log masuk.
alter table public.profiles drop constraint if exists profiles_role_check;
update public.profiles set role = 'staf' where role not in ('admin', 'staf');
alter table public.profiles add constraint profiles_role_check check (role in ('admin', 'staf'));
alter table public.profiles alter column role set default 'staf';
alter table public.tutorials add column if not exists audience text not null default 'semua';
alter table public.tutorials drop constraint if exists tutorials_audience_check;
alter table public.tutorials add constraint tutorials_audience_check check (audience in ('semua', 'staf'));
-- Pautan Google Drive untuk muat turun fail video (Disember 2026).
alter table public.tutorials add column if not exists download_url_ms text not null default '';
alter table public.tutorials add column if not exists download_url_en text not null default '';
alter table public.tutorials drop constraint if exists tutorials_download_url_ms_check;
alter table public.tutorials add constraint tutorials_download_url_ms_check
  check (download_url_ms = '' or download_url_ms ~ '^https://drive\.google\.com/file/d/[A-Za-z0-9_-]{10,100}/view$');
alter table public.tutorials drop constraint if exists tutorials_download_url_en_check;
alter table public.tutorials add constraint tutorials_download_url_en_check
  check (download_url_en = '' or download_url_en ~ '^https://drive\.google\.com/file/d/[A-Za-z0-9_-]{10,100}/view$');

create index if not exists tutorials_product_idx on public.tutorials (product_id, sort_order);

create table if not exists public.steps (
  id            uuid primary key default gen_random_uuid(),
  tutorial_id   uuid not null references public.tutorials (id) on delete cascade,
  sort_order       integer not null default 0,
  text_ms       text not null check (char_length(text_ms) between 1 and 500),
  text_en       text not null default '' check (char_length(text_en) <= 500),
  image_path   text not null default ''
                check (image_path ~ '^(img/contoh/[a-z0-9-]{1,40}\.(jpg|png|webp)|[0-9a-f-]{36}/[A-Za-z0-9._-]{1,80})?$'),
  image_width  integer check (image_width between 1 and 20000),
  image_height integer check (image_height between 1 and 20000),
  markers       jsonb not null default '[]'::jsonb
                check (jsonb_typeof(markers) = 'array' and jsonb_array_length(markers) <= 20),
  created_at       timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
-- Saiz gambar (piksel) supaya ruang gambar dikhaskan sebelum ia dimuatkan.
alter table public.steps add column if not exists image_width integer check (image_width between 1 and 20000);
alter table public.steps add column if not exists image_height integer check (image_height between 1 and 20000);
create index if not exists steps_tutorial_idx on public.steps (tutorial_id, sort_order);

create table if not exists public.notes (
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  tutorial_id   uuid not null references public.tutorials (id) on delete cascade,
  text          text not null check (char_length(text) between 1 and 2000),
  updated_at  timestamptz not null default now(),
  primary key (user_id, tutorial_id)
);

create table if not exists public.favourites (
  user_id      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  tutorial_id  uuid not null references public.tutorials (id) on delete cascade,
  created_at      timestamptz not null default now(),
  primary key (user_id, tutorial_id)
);

create table if not exists public.completions (
  user_id      uuid not null default auth.uid() references auth.users (id) on delete cascade,
  tutorial_id  uuid not null references public.tutorials (id) on delete cascade,
  created_at      timestamptz not null default now(),
  primary key (user_id, tutorial_id)
);

create table if not exists public.questions (
  id            uuid primary key default gen_random_uuid(),
  tutorial_id   uuid not null references public.tutorials (id) on delete cascade,
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name          text not null default '',
  text          text not null check (char_length(text) between 1 and 1000),
  answer       text not null default '' check (char_length(answer) <= 2000),
  answered_at  timestamptz,
  created_at       timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index if not exists questions_tutorial_idx on public.questions (tutorial_id, created_at);

create table if not exists public.suggestions (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name          text not null default '',
  product_id     uuid references public.products (id) on delete set null,
  title         text not null check (char_length(title) between 1 and 120),
  details       text not null default '' check (char_length(details) <= 1000),
  status        text not null default 'baru' check (status in ('baru', 'selesai', 'ditolak')),
  created_at       timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists public.reports (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name          text not null default '',
  tutorial_id   uuid not null references public.tutorials (id) on delete cascade,
  type         text not null default 'lain' check (type in ('video', 'gambar', 'langkah', 'lain')),
  details       text not null default '' check (char_length(details) <= 1000),
  status        text not null default 'baru' check (status in ('baru', 'selesai')),
  created_at       timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- Permohonan peranan: pengguna minta menjadi admin; admin meluluskan atau menolak.
create table if not exists public.role_requests (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name            text not null default '',
  email            text not null default '',
  from_role  text not null default '',
  role         text not null check (role in ('staf', 'editor', 'admin')),
  reason           text not null default '' check (char_length(reason) <= 500),
  status          text not null default 'baru' check (status in ('baru', 'diluluskan', 'ditolak')),
  processed_at   timestamptz,
  created_at         timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
-- Seorang pengguna hanya boleh ada satu permohonan yang menunggu pada satu masa.
create unique index if not exists role_requests_one_pending on public.role_requests (user_id) where status = 'baru';
create index if not exists role_requests_status_idx on public.role_requests (status, created_at);
-- Hanya peranan admin boleh dimohon sekarang; permohonan lain yang masih menunggu tidak diperlukan lagi.
delete from public.role_requests where status = 'baru' and role <> 'admin';

-- ---------------------------------------------------------------------
-- 2. FUNGSI PEMBANTU (semak peranan tanpa terkena RLS)
-- ---------------------------------------------------------------------

create or replace function public.peranan_saya()
returns text language sql stable security definer set search_path = ''
as $$
  select coalesce((select p.role from public.profiles p where p.id = auth.uid()), 'tetamu');
$$;

create or replace function public.ialah_admin()
returns boolean language sql stable security definer set search_path = ''
as $$ select public.peranan_saya() = 'admin'; $$;

create or replace function public.ialah_penyunting()
returns boolean language sql stable security definer set search_path = ''
as $$ select public.peranan_saya() in ('admin', 'editor'); $$;

-- Boleh lihat tutorial 'staf sahaja': staf dan admin (iaitu semua yang log masuk, bukan tetamu)
create or replace function public.ialah_staf()
returns boolean language sql stable security definer set search_path = ''
as $$ select public.peranan_saya() in ('admin', 'editor', 'staf'); $$;

-- Tahap peranan untuk perbandingan (lebih tinggi = lebih banyak kuasa)
create or replace function public.tahap_peranan(p text)
returns integer language sql immutable set search_path = ''
as $$ select case p when 'admin' then 3 when 'staf' then 1 else 0 end; $$;

create or replace function public.wajib_log_masuk()
returns boolean language sql stable security definer set search_path = ''
as $$ select coalesce((select t.require_sign_in from public.settings t where t.id = 1), false); $$;

create or replace function public.nama_saya()
returns text language sql stable security definer set search_path = ''
as $$
  select coalesce(
    (select coalesce(nullif(p.name, ''), split_part(p.email, '@', 1)) from public.profiles p where p.id = auth.uid()),
    '');
$$;

-- ---------------------------------------------------------------------
-- 3. TRIGGER
-- ---------------------------------------------------------------------

-- 3a. Cap masa dikemas_kini
create or replace function public.set_dikemas_kini()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

do $$
declare t text;
begin
  foreach t in array array['profiles', 'settings', 'products', 'tutorials', 'steps', 'notes', 'questions', 'suggestions', 'reports', 'role_requests', 'faqs']
  loop
    execute format('drop trigger if exists set_dikemas_kini on public.%I', t);
    execute format('create trigger set_dikemas_kini before update on public.%I
                    for each row execute function public.set_dikemas_kini()', t);
  end loop;
end;
$$;

-- 3b. Profil dicipta automatik bila pengguna mendaftar
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, email, name, language)
  values (
    new.id,
    lower(coalesce(new.email, '')),
    left(coalesce(new.raw_user_meta_data ->> 'nama', ''), 80),
    case when new.raw_user_meta_data ->> 'bahasa' in ('ms', 'en')
         then new.raw_user_meta_data ->> 'bahasa' else 'ms' end
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Pengguna yang mendaftar sebelum fail ini dijalankan juga dapat profil.
insert into public.profiles (id, email)
select u.id, lower(coalesce(u.email, '')) from auth.users u
on conflict (id) do nothing;

-- 3c. Lindungi peranan: hanya admin boleh mengubah peranan; mesti kekal sekurang-kurangnya seorang admin
create or replace function public.lindungi_profil()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is not null and not public.ialah_admin() then
    if new.role is distinct from old.role or new.email is distinct from old.email or new.id is distinct from old.id then
      raise exception 'Anda tiada kebenaran mengubah peranan atau e-mel.' using errcode = '42501';
    end if;
  end if;
  if old.role = 'admin' and new.role <> 'admin'
     and (select count(*) from public.profiles where role = 'admin') <= 1 then
    raise exception 'Mesti ada sekurang-kurangnya seorang admin.' using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists lindungi_profil on public.profiles;
create trigger lindungi_profil before update on public.profiles
  for each row execute function public.lindungi_profil();

-- 3d. Tutorial: editor hanya boleh menulis draf; admin yang menerbitkan
create or replace function public.kawal_tutorial()
returns trigger language plpgsql set search_path = ''
as $$
declare
  admin boolean := auth.uid() is null or public.ialah_admin();
begin
  if tg_op = 'INSERT' then
    new.created_by := coalesce(auth.uid(), new.created_by);
    if not admin then
      new.status := 'draf';
    end if;
  else
    new.created_by := old.created_by;
    if not admin then
      if new.status = 'terbit' and old.status <> 'terbit' then
        new.status := old.status;
      end if;
      if new.title_ms is distinct from old.title_ms or new.title_en is distinct from old.title_en
         or new.summary_ms is distinct from old.summary_ms or new.summary_en is distinct from old.summary_en
         or new.video_url_ms is distinct from old.video_url_ms or new.video_url_en is distinct from old.video_url_en
         or new.download_url_ms is distinct from old.download_url_ms or new.download_url_en is distinct from old.download_url_en
         or new.product_id is distinct from old.product_id or new.audience is distinct from old.audience then
        new.status := 'draf';
      end if;
    end if;
  end if;
  if new.status = 'terbit' then
    if tg_op = 'INSERT' then
      new.published_at := now();
    elsif old.status <> 'terbit' then
      new.published_at := now();
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists kawal_tutorial on public.tutorials;
create trigger kawal_tutorial before insert or update on public.tutorials
  for each row execute function public.kawal_tutorial();

-- 3e. Bila editor mengubah langkah, tutorial kembali menjadi draf untuk kelulusan admin
create or replace function public.langkah_diubah()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is not null and not public.ialah_admin() then
    if tg_op in ('INSERT', 'UPDATE') then
      update public.tutorials set status = 'draf' where id = new.tutorial_id and status <> 'draf';
    end if;
    if tg_op in ('UPDATE', 'DELETE') then
      update public.tutorials set status = 'draf' where id = old.tutorial_id and status <> 'draf';
    end if;
  end if;
  return null;
end;
$$;

drop trigger if exists langkah_diubah on public.steps;
create trigger langkah_diubah after insert or update or delete on public.steps
  for each row execute function public.langkah_diubah();

-- 3f. Soalan: nama penanya diisi automatik; hanya admin boleh menjawab
create or replace function public.kawal_soalan()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare admin boolean := auth.uid() is null or public.ialah_admin();
begin
  if tg_op = 'INSERT' then
    if auth.uid() is not null then
      new.user_id := auth.uid();
      new.name := public.nama_saya();
    end if;
    if not admin then
      new.answer := '';
      new.answered_at := null;
    end if;
  else
    new.user_id := old.user_id;
    new.tutorial_id := old.tutorial_id;
    new.name := old.name;
    if not admin then
      new.answer := old.answer;
      new.answered_at := old.answered_at;
    end if;
    -- Hanya pemilik boleh menukar soalannya sendiri
    if auth.uid() is not null and auth.uid() <> old.user_id then
      new.text := old.text;
    end if;
  end if;
  if new.answer = '' then
    new.answered_at := null;
  elsif tg_op = 'INSERT' then
    new.answered_at := now();
  elsif new.answer is distinct from old.answer then
    new.answered_at := now();
  end if;
  return new;
end;
$$;

drop trigger if exists kawal_soalan on public.questions;
create trigger kawal_soalan before insert or update on public.questions
  for each row execute function public.kawal_soalan();

-- 3g. Cadangan dan laporan: pemilik dan nama diisi automatik; hanya admin menukar status
create or replace function public.kawal_maklum_balas()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare admin boolean := auth.uid() is null or public.ialah_admin();
begin
  if tg_op = 'INSERT' then
    if auth.uid() is not null then
      new.user_id := auth.uid();
      new.name := public.nama_saya();
    end if;
    if not admin then
      new.status := 'baru';
    end if;
  else
    new.user_id := old.user_id;
    new.name := old.name;
    if not admin then
      new.status := old.status;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists kawal_maklum_balas on public.suggestions;
create trigger kawal_maklum_balas before insert or update on public.suggestions
  for each row execute function public.kawal_maklum_balas();
drop trigger if exists kawal_maklum_balas on public.reports;
create trigger kawal_maklum_balas before insert or update on public.reports
  for each row execute function public.kawal_maklum_balas();

-- 3h. Permohonan peranan: butiran pemohon diisi automatik; hanya admin menukar status;
--     bila diluluskan, peranan pengguna dinaikkan dalam transaksi yang sama.
create or replace function public.kawal_permohonan()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare admin boolean := auth.uid() is null or public.ialah_admin();
begin
  if tg_op = 'INSERT' then
    if auth.uid() is not null then
      new.user_id := auth.uid();
      new.name := public.nama_saya();
      new.email := coalesce((select p.email from public.profiles p where p.id = auth.uid()), '');
      new.from_role := public.peranan_saya();
    end if;
    new.status := 'baru';
    new.processed_at := null;
    if new.role <> 'admin' then
      raise exception 'Peranan ini tidak boleh dimohon.' using errcode = '23514';
    end if;
    if public.tahap_peranan(new.role) <= public.tahap_peranan(new.from_role) then
      raise exception 'Anda sudah mempunyai peranan ini atau lebih tinggi.' using errcode = '23514';
    end if;
  else
    new.user_id := old.user_id;
    new.name := old.name;
    new.email := old.email;
    new.from_role := old.from_role;
    new.role := old.role;
    new.reason := old.reason;
    if not admin then
      new.status := old.status;
      new.processed_at := old.processed_at;
    elsif new.status is distinct from old.status then
      if old.status <> 'baru' then
        raise exception 'Permohonan ini sudah diproses.' using errcode = '23514';
      end if;
      new.processed_at := now();
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists kawal_permohonan on public.role_requests;
create trigger kawal_permohonan before insert or update on public.role_requests
  for each row execute function public.kawal_permohonan();

create or replace function public.permohonan_diluluskan()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.status = 'diluluskan' and old.status = 'baru' then
    -- Naikkan sahaja; jangan turunkan pengguna yang sudah dinaikkan lebih tinggi oleh admin.
    update public.profiles set role = new.role
    where id = new.user_id and public.tahap_peranan(role) < public.tahap_peranan(new.role);
  end if;
  return null;
end;
$$;

drop trigger if exists permohonan_diluluskan on public.role_requests;
create trigger permohonan_diluluskan after update on public.role_requests
  for each row execute function public.permohonan_diluluskan();

-- ---------------------------------------------------------------------
-- 4. KEBENARAN ASAS (RLS di bawah menentukan baris mana yang dibenarkan)
-- ---------------------------------------------------------------------

grant usage on schema public to anon, authenticated;

revoke all on public.profiles, public.settings, public.products, public.tutorials, public.steps,
  public.notes, public.favourites, public.completions, public.questions, public.suggestions, public.reports,
  public.role_requests, public.faqs
  from anon, authenticated;

grant select on public.settings, public.products, public.tutorials, public.steps, public.faqs to anon, authenticated;
grant insert, update, delete on public.faqs to authenticated;
grant update on public.settings to authenticated;
grant insert, update, delete on public.products, public.tutorials, public.steps to authenticated;
grant select, update on public.profiles to authenticated;
grant select, insert, update, delete on public.notes, public.favourites, public.completions,
  public.questions, public.suggestions, public.reports, public.role_requests to authenticated;

-- Padam akaun: pengguna padam akaun sendiri, atau admin padam akaun pengguna lain (bukan admin).
-- Admin terakhir tidak boleh memadam akaunnya supaya projek tidak tinggal tanpa admin.
-- Nota, kegemaran, soalan, cadangan, laporan dan permohonan pengguna itu dipadam bersama (on delete cascade).
create or replace function public.padam_akaun(sasaran uuid default null)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  saya uuid := auth.uid();
  akaun uuid := coalesce(sasaran, auth.uid());
  peranan_akaun text;
begin
  if saya is null then
    raise exception 'Sila log masuk dahulu.' using errcode = '42501';
  end if;
  select p.role into peranan_akaun from public.profiles p where p.id = akaun;
  if peranan_akaun is null then
    raise exception 'Akaun tidak dijumpai.' using errcode = 'P0002';
  end if;
  if akaun <> saya then
    if not public.ialah_admin() then
      raise exception 'Hanya admin boleh memadam akaun orang lain.' using errcode = '42501';
    end if;
    if peranan_akaun = 'admin' then
      raise exception 'Tukar peranan admin ini dahulu sebelum memadam akaunnya.' using errcode = '42501';
    end if;
  elsif peranan_akaun = 'admin' and (select count(*) from public.profiles p where p.role = 'admin') <= 1 then
    raise exception 'Anda satu-satunya admin. Lantik admin lain dahulu.' using errcode = '42501';
  end if;
  -- Gambar dalam Storage tidak dipadam; lepaskan pemiliknya supaya akaun boleh dipadam.
  begin
    execute 'update storage.objects set owner = null where owner = $1' using akaun;
  exception when others then null;
  end;
  delete from auth.users u where u.id = akaun;
end;
$$;
revoke execute on function public.padam_akaun(uuid) from public, anon;
grant execute on function public.padam_akaun(uuid) to authenticated;

revoke execute on function public.peranan_saya(), public.ialah_admin(), public.ialah_penyunting(),
  public.ialah_staf(), public.wajib_log_masuk(), public.nama_saya(), public.tahap_peranan(text) from public;
grant execute on function public.peranan_saya(), public.ialah_admin(), public.ialah_penyunting(),
  public.ialah_staf(), public.wajib_log_masuk(), public.nama_saya(), public.tahap_peranan(text) to anon, authenticated, service_role;

-- ---------------------------------------------------------------------
-- 5. ROW LEVEL SECURITY
-- ---------------------------------------------------------------------

alter table public.profiles  enable row level security;
alter table public.settings   enable row level security;
alter table public.products    enable row level security;
alter table public.tutorials  enable row level security;
alter table public.steps   enable row level security;
alter table public.notes      enable row level security;
alter table public.favourites enable row level security;
alter table public.completions  enable row level security;
alter table public.questions    enable row level security;
alter table public.suggestions  enable row level security;
alter table public.reports   enable row level security;
alter table public.role_requests enable row level security;
alter table public.faqs enable row level security;

-- Buang dasar lama supaya fail ini boleh dijalankan semula
do $$
declare r record;
begin
  for r in
    select policyname, tablename from pg_policies
    where schemaname = 'public'
      and tablename in ('profiles', 'settings', 'products', 'tutorials', 'steps', 'notes', 'favourites',
                        'completions', 'questions', 'suggestions', 'reports', 'role_requests', 'faqs')
  loop
    execute format('drop policy if exists %I on public.%I', r.policyname, r.tablename);
  end loop;
end;
$$;

-- profiles: lihat dan ubah profil sendiri; admin lihat dan ubah semua
create policy profil_baca on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select public.ialah_admin()));
create policy profil_ubah on public.profiles for update to authenticated
  using (id = (select auth.uid()) or (select public.ialah_admin()))
  with check (id = (select auth.uid()) or (select public.ialah_admin()));

-- tetapan: semua boleh baca; admin sahaja ubah
create policy tetapan_baca on public.settings for select to anon, authenticated using (true);
create policy tetapan_ubah on public.settings for update to authenticated
  using ((select public.ialah_admin())) with check ((select public.ialah_admin()));

-- soalan_lazim: dibaca semua (kecuali tetamu bila log masuk diwajibkan); admin sahaja tulis
create policy faq_baca on public.faqs for select to anon, authenticated
  using ((select auth.uid()) is not null or not (select public.wajib_log_masuk()));
create policy faq_tambah on public.faqs for insert to authenticated
  with check ((select public.ialah_admin()));
create policy faq_ubah on public.faqs for update to authenticated
  using ((select public.ialah_admin())) with check ((select public.ialah_admin()));
create policy faq_padam on public.faqs for delete to authenticated
  using ((select public.ialah_admin()));

-- produk: dibaca semua (kecuali tetamu bila log masuk diwajibkan); admin sahaja tulis
create policy produk_baca on public.products for select to anon, authenticated
  using ((select auth.uid()) is not null or not (select public.wajib_log_masuk()));
create policy produk_tambah on public.products for insert to authenticated
  with check ((select public.ialah_admin()));
create policy produk_ubah on public.products for update to authenticated
  using ((select public.ialah_admin())) with check ((select public.ialah_admin()));
create policy produk_padam on public.products for delete to authenticated
  using ((select public.ialah_admin()));

-- tutorial: yang terbit dibaca semua; 'staf sahaja' untuk staf/editor/admin; draf hanya untuk admin/editor
-- (langkah, soalan dan laporan menyemak tutorial melalui dasar ini, jadi sekatan yang sama terpakai)
create policy tutorial_baca on public.tutorials for select to anon, authenticated
  using (
    (status = 'terbit'
      and ((select auth.uid()) is not null or not (select public.wajib_log_masuk()))
      and (audience = 'semua' or (select public.ialah_staf())))
    or (select public.ialah_penyunting())
  );
create policy tutorial_tambah on public.tutorials for insert to authenticated
  with check ((select public.ialah_penyunting()));
create policy tutorial_ubah on public.tutorials for update to authenticated
  using ((select public.ialah_penyunting())) with check ((select public.ialah_penyunting()));
create policy tutorial_padam on public.tutorials for delete to authenticated
  using (
    (select public.ialah_admin())
    or ((select public.peranan_saya()) = 'editor' and status = 'draf' and created_by = (select auth.uid()))
  );

-- langkah: ikut keterlihatan tutorial; admin/editor menulis
create policy langkah_baca on public.steps for select to anon, authenticated
  using (exists (select 1 from public.tutorials t where t.id = tutorial_id));
create policy langkah_tambah on public.steps for insert to authenticated
  with check ((select public.ialah_penyunting()) and exists (select 1 from public.tutorials t where t.id = tutorial_id));
create policy langkah_ubah on public.steps for update to authenticated
  using ((select public.ialah_penyunting()))
  with check ((select public.ialah_penyunting()) and exists (select 1 from public.tutorials t where t.id = tutorial_id));
create policy langkah_padam on public.steps for delete to authenticated
  using ((select public.ialah_penyunting()));

-- nota, kegemaran, ditonton: milik sendiri sahaja, dan hanya untuk tutorial yang boleh dilihat
create policy nota_sendiri on public.notes for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and exists (select 1 from public.tutorials t where t.id = tutorial_id));
create policy kegemaran_sendiri on public.favourites for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and exists (select 1 from public.tutorials t where t.id = tutorial_id));
create policy ditonton_sendiri on public.completions for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and exists (select 1 from public.tutorials t where t.id = tutorial_id));

-- soalan: pengguna log masuk boleh baca soalan bagi tutorial yang mereka boleh lihat;
-- tulis soalan sendiri; admin boleh jawab dan padam
create policy soalan_baca on public.questions for select to authenticated
  using (exists (select 1 from public.tutorials t where t.id = tutorial_id));
create policy soalan_tambah on public.questions for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (select 1 from public.tutorials t where t.id = tutorial_id));
create policy soalan_ubah on public.questions for update to authenticated
  using (user_id = (select auth.uid()) or (select public.ialah_admin()))
  with check (user_id = (select auth.uid()) or (select public.ialah_admin()));
create policy soalan_padam on public.questions for delete to authenticated
  using (user_id = (select auth.uid()) or (select public.ialah_admin()));

-- cadangan dan laporan: pengguna lihat milik sendiri; admin lihat semua dan menukar status
create policy cadangan_baca on public.suggestions for select to authenticated
  using (user_id = (select auth.uid()) or (select public.ialah_admin()));
create policy cadangan_tambah on public.suggestions for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy cadangan_ubah on public.suggestions for update to authenticated
  using ((select public.ialah_admin())) with check ((select public.ialah_admin()));
create policy cadangan_padam on public.suggestions for delete to authenticated
  using ((user_id = (select auth.uid()) and status = 'baru') or (select public.ialah_admin()));

create policy laporan_baca on public.reports for select to authenticated
  using (user_id = (select auth.uid()) or (select public.ialah_admin()));
create policy laporan_tambah on public.reports for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (select 1 from public.tutorials t where t.id = tutorial_id));
create policy laporan_ubah on public.reports for update to authenticated
  using ((select public.ialah_admin())) with check ((select public.ialah_admin()));
create policy laporan_padam on public.reports for delete to authenticated
  using ((user_id = (select auth.uid()) and status = 'baru') or (select public.ialah_admin()));

-- permohonan peranan: pengguna lihat, hantar dan batalkan (bila masih menunggu) milik sendiri;
-- admin lihat semua dan meluluskan/menolak
create policy permohonan_baca on public.role_requests for select to authenticated
  using (user_id = (select auth.uid()) or (select public.ialah_admin()));
create policy permohonan_tambah on public.role_requests for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy permohonan_ubah on public.role_requests for update to authenticated
  using ((select public.ialah_admin())) with check ((select public.ialah_admin()));
create policy permohonan_padam on public.role_requests for delete to authenticated
  using ((user_id = (select auth.uid()) and status = 'baru') or (select public.ialah_admin()));

-- ---------------------------------------------------------------------
-- 6. STORAN GAMBAR (bucket 'langkah')
-- Fail boleh dibaca melalui pautan awam. Hanya admin/editor boleh muat naik,
-- senarai, tukar atau padam fail.
-- ---------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('langkah', 'langkah', true, 3145728, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists gep_langkah_baca on storage.objects;
drop policy if exists gep_langkah_tambah on storage.objects;
drop policy if exists gep_langkah_ubah on storage.objects;
drop policy if exists gep_langkah_padam on storage.objects;

create policy gep_langkah_baca on storage.objects for select to authenticated
  using (bucket_id = 'langkah' and (select public.ialah_penyunting()));
create policy gep_langkah_tambah on storage.objects for insert to authenticated
  with check (bucket_id = 'langkah' and (select public.ialah_penyunting()));
create policy gep_langkah_ubah on storage.objects for update to authenticated
  using (bucket_id = 'langkah' and (select public.ialah_penyunting()))
  with check (bucket_id = 'langkah' and (select public.ialah_penyunting()));
create policy gep_langkah_padam on storage.objects for delete to authenticated
  using (bucket_id = 'langkah' and (select public.ialah_penyunting()));

-- ---------------------------------------------------------------------
-- 7. DATA PERMULAAN (hanya bila pangkalan data masih kosong)
-- Gambar contoh disimpan dalam website (img/contoh/...), bukan dalam storan.
-- ---------------------------------------------------------------------

insert into public.settings (id) values (1) on conflict (id) do nothing;

-- Soalan lazim permulaan (sekali sahaja; admin boleh ubah atau padam kemudian).
insert into public.faqs (question_ms, question_en, answer_ms, answer_en, sort_order)
select v.* from (values
  ('Perlu log masuk ke untuk tengok tutorial?', 'Do I need to sign in to view tutorials?',
   'Kebanyakan tutorial boleh dibuka tanpa log masuk. Log masuk untuk simpan kegemaran, nota dan tanda "Dah faham", dan untuk tengok tutorial intern sahaja.',
   'Most tutorials open without signing in. Sign in to keep favourites, notes and "Got it" marks, and to see intern-only tutorials.', 1),
  ('Boleh guna bila tiada internet?', 'Can I use it without internet?',
   'Boleh. Tutorial yang pernah dibuka disimpan dalam telefon dan boleh dibuka semula tanpa internet. Video perlukan internet.',
   'Yes. Tutorials you have opened are kept on your phone and open again without internet. Videos need internet.', 2),
  ('Video tak keluar, kenapa?', 'Why won''t a video play?',
   'Video dimainkan dari YouTube. Semak sambungan internet, atau buka video terus di YouTube.',
   'Videos play from YouTube. Check your internet connection, or open the video in YouTube directly.', 3),
  ('Macam mana nak minta tutorial baru?', 'How do I ask for a new tutorial?',
   'Tekan "Cadang tutorial" di bawah halaman ini, atau hubungi support melalui WhatsApp.',
   'Tap "Suggest a tutorial" at the bottom of this page, or contact support on WhatsApp.', 4)
) as v(question_ms, question_en, answer_ms, answer_en, sort_order)
where not exists (select 1 from public.faqs);

do $$
declare
  p_app  uuid := 'a0000000-0000-4000-8000-000000000001';
  p_ops  uuid := 'a0000000-0000-4000-8000-000000000002';
  p_lite uuid := 'a0000000-0000-4000-8000-000000000003';
  t_app  uuid := 'b0000000-0000-4000-8000-000000000001';
  t_ops  uuid := 'b0000000-0000-4000-8000-000000000002';
  t_lite uuid := 'b0000000-0000-4000-8000-000000000003';
begin
  if exists (select 1 from public.products) then
    return;
  end if;

  insert into public.products (id, code, name_ms, name_en, description_ms, description_en, color, sort_order) values
    (p_app,  'APP',  'GEP APP',  'GEP APP',
     'App pengawal: pasang, log masuk dan buat rondaan.', 'The guard app: install, sign in and patrol.', '#FFC20E', 1),
    (p_ops,  'OPS',  'GEP OPS',  'GEP OPS',
     'Konsol penyelia untuk pantau pengawal dan buat laporan.', 'The supervisor console to monitor guards and build reports.', '#2563B8', 2),
    (p_lite, 'LITE', 'GEP LITE', 'GEP LITE',
     'Versi ringan untuk daftar masuk dengan cepat.', 'A lighter version for quick check-ins.', '#2E9A63', 3);

  insert into public.tutorials (id, product_id, title_ms, title_en, summary_ms, summary_en, status, sort_order) values
    (t_app, p_app, 'Pasang & log masuk GEP APP', 'Install & sign in to GEP APP',
     'Muat turun GEP APP, log masuk dengan akaun syarikat dan sampai ke skrin utama.',
     'Download GEP APP, sign in with your company account and reach the home screen.', 'terbit', 1),
    (t_ops, p_ops, 'Log masuk ke konsol GEP OPS', 'Sign in to the GEP OPS console',
     'Masuk ke papan pemuka GEP OPS dengan akaun penyelia.',
     'Open the GEP OPS dashboard with your supervisor account.', 'terbit', 1),
    (t_lite, p_lite, 'Pasang & log masuk GEP LITE', 'Install & sign in to GEP LITE',
     'Muat turun GEP LITE dan log masuk dengan akaun anda.',
     'Download GEP LITE and sign in with your account.', 'terbit', 1);

  insert into public.steps (tutorial_id, sort_order, text_ms, text_en, image_path, markers) values
    (t_app, 1, 'Buka Play Store, cari "GEP APP" dan tekan Pasang.', 'Open the Play Store, search for "GEP APP" and tap Install.',
     'img/contoh/app-1.jpg', '[{"t":"o","x":50,"y":50,"r":14}]'),
    (t_app, 2, 'Buka app dan masukkan e-mel serta kata laluan syarikat anda.', 'Open the app and enter your company email and password.',
     'img/contoh/app-2.jpg', '[]'),
    (t_app, 3, 'Tekan Log Masuk. Skrin utama akan muncul.', 'Tap Sign in. The home screen appears.',
     'img/contoh/app-3.jpg', '[{"t":"a","x":50,"y":70,"d":135}]'),
    (t_ops, 1, 'Buka pautan konsol GEP OPS dalam pelayar.', 'Open the GEP OPS console link in your browser.',
     'img/contoh/ops-1.jpg', '[]'),
    (t_ops, 2, 'Masukkan ID penyelia dan kata laluan.', 'Enter your supervisor ID and password.',
     'img/contoh/ops-2.jpg', '[{"t":"o","x":50,"y":45,"r":16}]'),
    (t_ops, 3, 'Papan pemuka dibuka. Anda sedia memantau.', 'The dashboard opens. You are ready to monitor.',
     'img/contoh/ops-3.jpg', '[]'),
    (t_lite, 1, 'Pasang GEP LITE dari Play Store.', 'Install GEP LITE from the Play Store.',
     'img/contoh/lite-1.jpg', '[]'),
    (t_lite, 2, 'Buka app dan pilih Log Masuk.', 'Open the app and choose Sign in.',
     'img/contoh/lite-2.jpg', '[{"t":"a","x":50,"y":60,"d":45}]'),
    (t_lite, 3, 'Masukkan butiran akaun dan tekan Teruskan.', 'Enter your account details and tap Continue.',
     'img/contoh/lite-3.jpg', '[]');

  update public.steps set image_width = 720, image_height = 1280 where image_path like 'img/contoh/%';
end;
$$;

-- Siap. Langkah seterusnya: daftar akaun di website, kemudian jalankan make-admin.sql.
