# Product Requirements Document (PRD)
## Aplikasi Mobile Trainer Lari — "PaceKeong" *(Nama Sementara)*

**Versi:** 1.1  
**Target Platform:** Android (Prioritas Utama) & iOS (Cross-Platform)  
**Target Penggunaan Awal:** Personal / Indie MVP (Persiapan Half Marathon JAKIM 2027 — 13 Juni 2027)

---

## 1. Latar Belakang & Visi Produk

Pelari pemula–menengah yang menargetkan **Half Marathon (21,1 km)** sering kesulitan menghubungkan tiga hal secara otomatis:
1. **Jadwal latihan terstruktur** yang adaptif terhadap kondisi tubuh (bukan sekadar tabel statis).
2. **Analisis performa nyata** dari jam tangan pintar (misalnya **Huawei Watch Fit 5**): mendeteksi *cardiac drift*, titik kelelahan (*run-walk*), *surge* pace yang tidak perlu, serta tren *cadence* dan VO2Max.
3. **Manajemen rotasi sepatu** (*mileage tracking* untuk beberapa sepatu seperti ASICS Novablast 5, Dynafish Xiaonian, dan 910 Hiroshi 2.0) agar busa sepatu tetap optimal hingga hari perlombaan.

**Visi:** Membangun aplikasi mobile *running trainer* yang **otomatis menyinkronkan data lari dari Huawei Watch Fit 5** (tanpa input manual), membandingkan hasil lari dengan target latihan harian, memberikan *post-run review* yang mudah dipahami, serta memandu progres mingguan secara aman menuju hari perlombaan.

---

## 2. Target Pengguna (User Persona)

* **Persona Utama (Primary):** Pelari rekreasional / *aspiring half-marathoner* (usia 20–40 tahun) yang menggunakan perangkat Android dan smartwatch non-Garmin (seperti Huawei Watch Fit 5).
* **Kebutuhan Utama:**
  * Tidak mau repot input data lari manual setelah selesai latihan.
  * Ingin tahu apakah larinya terlalu cepat (*overpacing*), kapan HR mulai naik drastis (*cardiac drift*), dan apakah siap menaikkan jarak *long run*.
  * Ingin memantau total kilometer tiap sepatu lari dan menentukan sepatu terbaik untuk *race day*.

---

## 3. Ruang Lingkup Fitur (Feature Scope)

### A. Fase 1 — MVP (Minimum Viable Product)
Fokus agar aplikasi bisa langsung dipakai harian untuk latihan menuju HM.

| Modul | Fitur Utama | Deskripsi & Kriteria Sukses |
| :--- | :--- | :--- |
| **1. Onboarding & Race Goal** | Setup Profil & Target Race | Input tanggal race (mis. 13 Juni 2027), jarak target (10K / 21,1K / 42,2K), target waktu/COT, *resting/max HR*, serta hari latihan yang tersedia per minggu (3–4 hari). |
| **2. Auto-Sync Wearable** | Integrasi Intervals.icu (Native Huawei Health) | Menghubungkan akun **Intervals.icu** yang tersinkronisasi secara *native* dari Huawei Health (100% gratis tanpa langganan Strava API). Setiap selesai lari, aktivitas (splits, HR, cadence, rute GPS) serta data *wellness* (tidur, Resting HR, VO2Max) masuk otomatis ke aplikasi. |
| **3. Training Plan Generator** | Rencana Latihan Berbasis Fase | Menghasilkan jadwal mingguan otomatis dalam 4 fase (*Base Building, Endurance & Speed, Peak, Tapering*) dengan aturan kenaikan volume aman ($\le 10\%$/minggu) dan *cutback week* tiap minggu ke-4. |
| **4. Post-Run Analytics** | Analisis Splits, HR & Cardiac Drift | Menampilkan grafik & tabel per-km (Pace, Avg HR, Cadence), menandai otomatis anomali (misal: *pace surge* > 10% lebih cepat dari rata-rata, atau indikasi *run-walk* saat cadence turun drastis), serta mencocokkan hasil lari dengan jadwal hari itu (*Compliance Score*). |
| **5. Shoe Rotation Tracker** | Manajemen Sepatu & Mileage | Daftar sepatu aktif/pensiun, menandai sepatu yang dipakai pada setiap sesi lari, tracking total km vs batas umur busa (mis. 500–700 km), dan rekomendasi sepatu per jenis sesi (*Easy / Tempo / Long Run*). |
| **6. Dashboard Progress** | Countdown & Weekly Load | Hitung mundur menuju Race Day, total jarak mingguan vs target, tren pace & HR rata-rata, serta status fase latihan saat ini. |
| **7. Run Share Studio** | Editor Foto & Kartu Statistik Ala Strava | Membuat kartu *share* lari di atas foto galeri/kamera atau PNG transparan (stiker IG Story) bergaya Strava dengan kustomisasi bebas 100% gratis: pilih preset template (9:16 Story, 1:1 Feed, 4:5 Portrait, Transparent Sticker), toggle metrik bebas (jarak, pace, waktu, HR, elevasi, sepatu, garis rute GPS), ubah posisi (*drag & drop*), font, warna, dan *gradient overlay*, lalu simpan/share HD langsung ke Instagram/WhatsApp. |

### B. Fase 2 — Enhancement (Setelah MVP Stabil)
* **AI Coach Review & Custom ML:** Model ML tabular (*LightGBM → ONNX*) untuk prediksi waktu finish HM & keputusan `PROGRESS / MAINTAIN / DELOAD`, dipadukan dengan narasi pelatih otomatis (Gemini API Free Tier).
* **Push Workout ke Jam (2-Way Sync):** Mengirim jadwal latihan terstruktur dari PaceKeong ke **Intervals.icu** agar otomatis muncul di **Huawei Watch Fit 5**.
* **Android Health Connect Fallback:** Membaca data langsung di perangkat Android (via *Health Sync* → *Health Connect*) sebagai cadangan.
* **Custom Share Presets Library:** Menyimpan gaya/layout *share card* buatan sendiri sebagai preset reusable dan ekspor animasi rute GPS singkat (*video/GIF*).
* **Fueling & Hydration Reminder:** Kalkulator kebutuhan gel/elektrolit untuk *long run* > 75 menit dan simulasi *race strategy* per 5 km.
* **Strength & Mobility Checklist:** Daftar latihan *single-leg strength* (misal untuk memperbaiki *balance* kiri/kanan) yang bisa dicentang di hari non-lari.

---

## 4. Alur Pengguna Utama (Core User Flow)

```mermaid
flowchart LR
    A["Lari pakai Huawei Watch Fit 5"] --> B["Sync ke Huawei Health"]
    B --> C["Auto-sync Native ke Intervals.icu"]
    C --> D["Backend PaceKeong tarik data via Intervals.icu API"]
    D --> E["Analisis Splits, HR, Wellness & Match Plan"]
    E --> F["Push Notification ke Mobile App"]
    F --> G["User buka Post-Run Review, pilih Sepatu & Share Foto Lari"]
```

---

## 5. Daftar Layar Utama (Screen Inventory — MVP)

1. **Splash & Auth Screen:** Login (Google Sign-In / Email) dan status koneksi **Intervals.icu**.
2. **Onboarding Wizard (3 Langkah):** Profil fisik & HR → Target Race (tanggal, jarak, target waktu) → Koneksi **Intervals.icu** (`Athlete ID` & `API Key`) & input sepatu awal.
3. **Home / Dashboard:**
   * Countdown menuju Race Day (mis. `187 hari menuju JAKIM 2027`).
   * Kartu **Latihan Hari Ini / Berikutnya** (jenis sesi, target jarak, target zona HR/pace, rekomendasi sepatu).
   * Ringkasan mingguan (km tercapai vs target minggu ini).
   * Aktivitas lari terakhir yang baru tersinkronisasi.
4. **Training Plan Screen:** Tampilan kalender mingguan & timeline 4 fase; klik sesi untuk melihat detail target dan status (Selesai / Terlewat / Mendatang).
5. **Activity Detail & Review Screen:**
   * Metrik utama (Jarak, Durasi, Avg Pace, Avg/Max HR, Avg Cadence, Elevasi).
   * Tabel Splits per KM + highlight anomali (*surge*, *cardiac drift*, *walk break*).
   * Grafik Pace vs Heart Rate.
   * Pemilih Sepatu (*Assign Shoe*), catatan subjektif (*RPE / Effort 1–10*), dan tombol **"Share Run"** menuju *Run Share Studio*.
6. **Run Share Studio Screen (Strava-Style Customizable Editor):**
   * **Kanvas Preview Live** (rasio `9:16` Story, `1:1` Square, `4:5` Portrait, atau *Transparent PNG Sticker*).
   * **Sumber Background:** Foto galeri, kamera, transparan, atau warna solid/gradient + peta rute.
   * **Preset Template Gratis:** *Strava Classic Minimal*, *Bold Story*, *Route + Stats*, *Splits Breakdown*, *Transparent Sticker*.
   * **Kustomisasi Bebas:** Toggle metrik (Distance, Pace, Time, Avg HR, Cadence, Elevation, Shoe, Date/Location, GPS Polyline), *drag & drop* posisi elemen, atur font, ukuran teks, warna teks/rute (oranye ala Strava, putih, neon, custom), intensitas *shadow/gradient overlay*, dan toggle logo **PaceKeong**.
   * **Aksi:** Simpan HD ke Galeri atau *Share* langsung ke Instagram Story / WhatsApp / media sosial lain.
7. **Shoe Closet Screen:** Daftar sepatu, progress bar kilometer (mis. `185 / 600 km`), dan tombol tambah/arsipkan sepatu.
8. **Profile & Settings Screen:** Pengaturan zona HR, status sinkronisasi **Intervals.icu** (tombol *Sync Now*), dan pengaturan notifikasi.

---

## 6. Kebutuhan Non-Fungsional (Non-Functional Requirements)

* **Kecepatan Sinkronisasi:** Aktivitas baru dari **Intervals.icu** harus diproses dan muncul di aplikasi dalam < 60 detik setelah webhook diterima atau saat pengguna membuka aplikasi (*pull-to-refresh* / auto-sync).
* **Offline-First Read & Render:** Pengguna tetap bisa melihat jadwal latihan, riwayat lari terakhir, dan merender foto di **Run Share Studio** 100% di perangkat (tanpa butuh upload foto ke server).
* **Biaya Operasional Rendah:** Arsitektur harus bisa berjalan nyaman di **free tier** (termasuk **Intervals.icu API gratis**) untuk penggunaan personal hingga ratusan pengguna awal.
* **Privasi & Keamanan:** Kredensial **Intervals.icu** (`API Key` / token OAuth) disimpan terenkripsi di sisi server, tidak pernah di-hardcode di aplikasi mobile. Foto pribadi di *Run Share Studio* diproses lokal di HP dan tidak pernah diunggah ke server.

---

## 7. Metrik Keberhasilan (Success Metrics)

* **Sync Reliability:** $\ge 98\%$ aktivitas lari dari Huawei Watch Fit 5 berhasil masuk otomatis tanpa input manual.
* **Plan Adherence:** Pengguna dapat menyelesaikan $\ge 80\%$ sesi latihan mingguan yang direncanakan.
* **Actionable Insight:** Setiap lari > 5 km menghasilkan metrik *cardiac drift* dan *pacing consistency* yang akurat dibanding data Huawei Health.

