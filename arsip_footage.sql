-- ============================================================
-- ARSIP FOOTAGE untuk Dashboard Admin
-- Jalankan sekali di Supabase (project UTAMA, yang dipakai `db`)
-- > SQL Editor. Aman dijalankan ulang.
--
-- Berbeda dari schema.sql versi Next.js: dashboard ini memakai login
-- kustom (localStorage) dan kunci anon, bukan Supabase Auth, jadi tabel
-- profiles / my_role() / auth.uid() tidak dipakai. Semua tabel diberi
-- prefix af_ agar tidak bentrok dengan tabel dashboard yang sudah ada.
-- ============================================================

create table if not exists af_sumber      (id bigint generated always as identity primary key, nama text unique not null);
create table if not exists af_produk      (id bigint generated always as identity primary key, nama text unique not null);
create table if not exists af_jenis_lahan (id bigint generated always as identity primary key, nama text unique not null);

create table if not exists af_footage (
  id bigint generated always as identity primary key,
  nama_file text unique not null,
  tanggal date not null,
  sumber_id      bigint not null references af_sumber,
  produk_id      bigint not null references af_produk,
  jenis_lahan_id bigint not null references af_jenis_lahan,
  lokasi text, path_server text,
  durasi_menit numeric not null default 0,
  ukuran_gb    numeric not null default 0,
  thumbnail_path text, kameramen text, tag text, catatan text,
  status text not null default 'belum diedit'
    check (status in ('belum diedit','sedang diedit','sudah dipakai')),
  created_by text,
  created_at timestamptz default now()
);
create index if not exists af_footage_tanggal_idx on af_footage (tanggal desc);

alter table af_sumber      enable row level security;
alter table af_produk      enable row level security;
alter table af_jenis_lahan enable row level security;
alter table af_footage     enable row level security;

-- Akses untuk kunci anon (sama seperti tabel dashboard lain).
-- Pembatasan admin dilakukan di sisi dashboard (role di data_user).
drop policy if exists "af akses" on af_sumber;
drop policy if exists "af akses" on af_produk;
drop policy if exists "af akses" on af_jenis_lahan;
drop policy if exists "af akses" on af_footage;
create policy "af akses" on af_sumber      for all to anon, authenticated using (true) with check (true);
create policy "af akses" on af_produk      for all to anon, authenticated using (true) with check (true);
create policy "af akses" on af_jenis_lahan for all to anon, authenticated using (true) with check (true);
create policy "af akses" on af_footage     for all to anon, authenticated using (true) with check (true);

create or replace view af_rekap_footage with (security_invoker = true) as
select extract(year  from f.tanggal)::int tahun,
       extract(month from f.tanggal)::int bulan,
       p.nama produk, l.nama lahan, s.nama sumber,
       count(*)::int jumlah,
       coalesce(sum(f.durasi_menit),0) durasi_menit,
       coalesce(sum(f.ukuran_gb),0)    ukuran_gb
from af_footage f
join af_produk p      on p.id = f.produk_id
join af_jenis_lahan l on l.id = f.jenis_lahan_id
join af_sumber s      on s.id = f.sumber_id
group by 1,2,3,4,5;

grant select on af_rekap_footage to anon, authenticated;

-- Bucket thumbnail (privat; dashboard memakai signed URL 1 jam)
insert into storage.buckets (id, name, public)
values ('af-thumbnails', 'af-thumbnails', false)
on conflict (id) do nothing;

drop policy if exists "af thumb lihat"  on storage.objects;
drop policy if exists "af thumb unggah" on storage.objects;
drop policy if exists "af thumb hapus"  on storage.objects;
create policy "af thumb lihat"  on storage.objects for select to anon, authenticated using (bucket_id = 'af-thumbnails');
create policy "af thumb unggah" on storage.objects for insert to anon, authenticated with check (bucket_id = 'af-thumbnails');
create policy "af thumb hapus"  on storage.objects for delete to anon, authenticated using (bucket_id = 'af-thumbnails');
