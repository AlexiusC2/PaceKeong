# Product Requirements Document (PRD)
## Aplikasi Mobile Trainer Lari — "PaceKeong" *(Nama Sementara)*

**Versi:** 1.3 *(Huawei-First Sync & Shoe Rotation Revision)*  
**Target Platform:** Android (Prioritas Utama) & iOS (Cross-Platform)  
**Target Penggunaan Awal:** Personal & Komunitas Teman Lari (Persiapan Half Marathon JAKIM 2027 — 13 Juni 2027)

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
| **4. Post-Run Analytics & Quick Check-in** | Splits, HR Drift & Input Data Non-Huawei | Menampilkan grafik & tabel per-km (Pace, Avg HR, Cadence), menandai anomali (*pace surge*, *run-walk*, *cardiac drift*), serta kartu **Post-Run Quick Check-in (< 5 detik)** untuk melengkapi data yang tidak dikirim Huawei Health: **ganti sepatu per lari**, edit **judul & lokasi**, **RPE 1–10**, **tag kondisi/cuaca** (`Segar`, `Panas/Lembab`, `Kaki Berat`, `Perut Sakit`), dan input opsional **Running Form IMU** (*GCT, Osc, L/R Balance*). |
| **5. Shoe Rotation Tracker** | Default Shoe, Per-Run Switcher & Auto-Mileage | Karena **Huawei Health tidak memiliki fitur tracking sepatu**, PaceKeong mengelola sepatu secara penuh: simpan *initial km* (km sebelum pakai PaceKeong), atur **1 Default Shoe** (+ opsional *default per tipe sesi*), otomatis memasangkan default shoe hanya pada aktivitas bertipe lari (`run`/`trail_run`/`treadmill`) saat sync, serta **1-tap ganti sepatu di tiap lari** dengan trigger database yang otomatis menghitung ulang `current_km` sepatu lama & baru. |
| **6. Dashboard Progress** | Countdown, Readiness & Weekly Load | Hitung mundur menuju Race Day, skor **Daily Readiness** (Sleep, Resting HR, HRV, Form), kartu latihan hari ini (+ tombol *Push to Watch*), total jarak mingguan, dan tren aktivitas terakhir. |
| **7. Run Share Studio** | Editor Foto & Stiker PNG Ala Strava | Membuat kartu *share* lari di atas foto galeri/kamera atau **PNG transparan** (stiker IG Story) bergaya Strava dengan kustomisasi bebas 100% gratis: pilih preset template (9:16 Story, 1:1 Feed, 4:5 Portrait, Transparent Sticker), toggle metrik bebas (jarak, pace, waktu, HR, elevasi, sepatu, garis rute GPS), ubah posisi (*drag & drop*), font, warna, *gradient overlay*, dan watermark **Logo 2 PaceKeong**, lalu simpan/share HD. |
| **8. Fitness & Recovery Lab** | CTL/ATL Load, Wellness & Running Form | Grafik Fitness vs Fatigue (*CTL/ATL/TSB* dari Intervals.icu), tren **VO2Max & Prediksi Waktu HM** (Custom ML), tren **Sleep, Resting HR, & HRV** dari Huawei Watch Fit 5, serta pelacak *Running Form* (*GCT, Vertical Oscillation, L/R Balance*). |
| **9. Race Tools & Strength** | Kalkulator Pace/Fueling & Checklist Strength | Strategi *pacing* & jadwal gel/hidrasi per 5 km menuju target finish/COT, serta checklist latihan **Single-Leg Strength & Mobility** di hari non-lari untuk koreksi *imbalance* kiri/kanan. |

### Matriks Data Huawei Watch Fit 5 → Intervals.icu

| Kategori Data | Metrik Spesifik | Sumber / Ketersediaan |
| :--- | :--- | :--- |
| **Aktivitas & Streams** | GPS 1 detik (rute polyline, elevasi), Pace/Splits per km, Heart Rate (5 detik), Zona HR (Z1–Z5), Cadence (spm), Kalori; klasifikasi otomatis `activity_type` (`run`/`trail_run`/`treadmill`/`walk`/`strength`) agar `walk`/`strength` tidak merusak pace & mileage sepatu lari | **Auto-sync otomatis** saat buka app (>15 mnt) / *Pull-to-Refresh* via Huawei Health → Intervals.icu API |
| **Training Load & Efisiensi** | TRIMP/Load, Fitness (`CTL` 42d), Fatigue (`ATL` 7d), Form (`TSB`), Aerobic Decoupling (*Cardiac Drift*), Efficiency Factor | **Auto-computed** langsung oleh Intervals.icu & PaceKeong Engine |
| **Daily Wellness (TruSense)** | Resting HR, Sleep Duration & Score (TruSleep), VO2Max, HRV *(tergantung firmware/region)*, Steps, Berat Badan | **Auto-sync otomatis** (riwayat hingga 1 tahun) via Intervals.icu Wellness API |
| **Running Form (IMU 6-axis)** | Ground Contact Time (`ms`), Vertical Oscillation (`cm`), L/R Balance (`%`) | Direkam native di Huawei Health; opsional input cepat/import catatan di PaceKeong |
| **Reverse 2-Way Sync** | Structured Run Workouts (Warmup, Z2 Main, Cooldown, Interval) | **Push balik** dari PaceKeong → Intervals.icu → Huawei Watch Fit 5 (*Custom Courses*) |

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

## 5. Daftar Layar Lengkap (14-Screen Information Architecture)

### Flow A — Onboarding & Setup (2 Layar)
1. **A1 · Welcome & Auth Screen:** Branding **Logo 2 (Forward Speedster)**, Google Sign-In / Email, dan pengenalan alur *auto-sync* jam tangan.
2. **A2 · Race Goal & Watch Setup Wizard:** Input target race (nama, tanggal, jarak, target waktu/COT), kalkulasi zona HR, dan koneksi **Intervals.icu** (*Huawei, Garmin, Coros, Amazfit*).

### Flow B — 5 Tab Utama & Lab Analitik (6 Layar)
3. **B1 · Home Dashboard:** Logo PaceKeong + status sync, **Race Countdown Hero**, **Daily Readiness & Wellness Strip** (Sleep, RHR, HRV, Form), **Today's Workout** (+ tombol *Push to Watch*), dan **Weekly Volume 7-Day Bar**.
4. **B2 · Training Plan & Calendar:** Selector 4 fase (*Base / Endurance / Peak / Taper*), banner adaptasi plan ML (`PROGRESS / MAINTAIN / DELOAD`), jadwal mingguan harian, dan kartu sesi *Strength & Mobility*.
5. **B3 · Runs Feed (Activity History):** Ringkasan bulanan (khusus lari), filter tipe (`All Runs / Easy / Long / Tempo / Indoor / Walk & Strength`), daftar aktivitas dengan mini-rute GPS (atau *badge* `Indoor/Treadmill` bila tanpa GPS), pace, HR, badge *drift*, **chip sepatu yang bisa diganti 1-tap**, dan *Pull-to-Refresh* auto-sync.
6. **B4 · Shoe Closet & Rotation:** Total kilometer rotasi, input `initial_km` (pemakaian sebelum pakai PaceKeong), **tombol/badge `★ Default Shoe`** (dan *default per tipe sesi*), progress bar umur busa otomatis, dan peringatan keausan ($\ge 80\%$).
7. **B5 · Fitness & Recovery Lab:** Grafik **Fitness vs Fatigue (CTL/ATL/TSB)**, **VO2Max & ML Race Time Predictor**, tren **Sleep / RHR / HRV** 7 hari, serta **Running Form Monitor** (*GCT, Vertical Oscillation, L/R Balance*).
8. **B6 · Profile, Zones & Sync:** Status sinkronisasi **Intervals.icu** (*Sync Now*), konfigurasi 5 Zona HR (Z1–Z5), pemilih tema (*System / Light / Dark*), dan unit jarak.

### Flow C — Detail, Coaching, Tools & Share Studio (6 Layar)
9. **C1 · Run Detail & Splits Analytics:** Peta rute (atau ringkasan *Indoor/Treadmill*), metrik 2×2, bar distribusi **Zona HR (Z1–Z5)**, **Post-Run Quick Check-in** (edit judul & lokasi, **ganti sepatu per lari**, slider *RPE 1–10*, tag kondisi/cuaca, input opsional Huawei Form *GCT/Osc/Balance*), **AI Coach Post-Run Review**, dan tabel Splits per KM.
10. **C2 · Workout Detail & Push to Watch:** Breakdown interval terstruktur (*Warmup → Main Set → Cooldown*), tips hidrasi/gel, rekomendasi sepatu, dan tombol **Send to Huawei Watch** *(khusus sesi lari, disertai petunjuk buka Huawei Health → Exercise → Courses)*.
11. **C3 · Run Share Studio (Photo & Route Editor):** Kanvas preview 9:16 / 1:1 / 4:5 dengan foto/gradient, rute GPS vektor (atau fallback otomatis *Splits/HR Curve* untuk lari treadmill tanpa GPS), edit judul/lokasi bebas, statistik tebal ala Strava, pilihan template gratis, toggle metrik, dan tombol **Share HD**.
12. **C4 · Run Share Studio (Transparent PNG Sticker Mode):** Kanvas transparan (*checkerboard preview*) khusus mengekspor stiker statistik + rute GPS + logo PaceKeong untuk langsung ditempel di Instagram Story.
13. **C5 · Race Strategy & Fueling Calculator:** Simulasi *negative split* per 5 km, margin aman COT, dan jadwal konsumsi gel/elektrolit (*KM 7, KM 14*).
14. **C6 · Strength & Mobility Checklist:** Daftar latihan *single-leg strength* & mobilitas pinggul/betis yang bisa dicentang di hari non-lari untuk koreksi *balance* kiri/kanan.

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

