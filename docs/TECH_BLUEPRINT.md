# Technical Blueprint & Development Guide
## Aplikasi Mobile Trainer Lari — "PaceKeong"

Dokumen ini berisi seluruh spesifikasi teknis yang dibutuhkan sebelum memulai proses coding: pilihan *tech stack*, bahasa pemrograman, arsitektur auto-sync untuk **Huawei Watch Fit 5**, desain database, kontrak API, dan tahapan development.

---

## 1. Rekomendasi Tech Stack & Bahasa Pemrograman

Dipilih agar **cepat dikembangkan oleh solo developer**, mendukung **Android & iOS** dari satu basis kode, modern, dan **gratis (*free tier*)** untuk skala personal/MVP.

| Layer | Teknologi Pilihan | Bahasa | Alasan Pemilihan |
| :--- | :--- | :--- | :--- |
| **Mobile App** | **Flutter** *(Rekomendasi Utama)* | **Dart** | Performa 60–120fps mulus untuk grafik lari, ekosistem UI kaya (`fl_chart`), dukungan plugin Android/iOS matang, dan satu codebase. *(Alternatif: **React Native + Expo** dengan **TypeScript** jika kamu sudah terbiasa dengan ekosistem JS/TS).* |
| **State Management** | **Riverpod** (Flutter) | Dart | Type-safe, mudah di-test, cocok untuk caching & async API calls. |
| **Backend API & Sync** | **Supabase** (PostgreSQL + Auth + Edge Functions) | **TypeScript (Deno)** & **SQL** | Gratis untuk MVP, sudah termasuk database Postgres, autentikasi (Google/Email), penyimpanan kredensial aman, dan *Edge Functions* untuk menarik data dari **Intervals.icu API** (atau menerima webhook) tanpa sewa VPS. |
| **Database** | **PostgreSQL** (via Supabase) | SQL | Relasional, kuat untuk menyimpan data *splits*, *wellness*, relasi sepatu-aktivitas, dan mendukung tipe data `JSONB` untuk *HR/Pace streams* serta *GPS polyline*. |
| **Local Cache (Offline)** | **Drift** (SQLite) atau **Hive** | Dart | Memungkinkan jadwal latihan, riwayat lari, dan preset *Run Share Studio* tetap terbaca saat offline. |
| **Run Share Studio (Client-Side)** | `RepaintBoundary` + `CustomPainter` + `image_picker` + `share_plus` + `gal` + `google_fonts` | Dart | Render foto lari + rute GPS vector + teks statistik langsung di HP (100% lokal, tajam 3x DPR, mendukung PNG transparan untuk stiker IG Story, tanpa biaya server). |
| **Push Notification** | **Firebase Cloud Messaging (FCM)** | — | Gratis, mengirim notifikasi begitu aktivitas lari selesai dianalisis oleh backend. |
| **AI Coach (Fase 2)** | **Gemini API** (`gemini-2.5-flash`) | TypeScript | Murah & gratis (*free tier*) untuk menghasilkan evaluasi naratif pasca-lari dari JSON splits, HR, dan prediksi model ML. |

> [!TIP]
> **Alternatif Full-TypeScript:** Jika kamu ingin **1 bahasa saja (TypeScript)** dari mobile sampai backend, ganti Flutter dengan **React Native (Expo)** + **NativeWind**. Semua arsitektur backend, database, dan API di bawah ini tetap **100% sama**.

---

## 2. Arsitektur Sistem & Alur Auto-Sync Huawei Watch Fit 5

Karena **Huawei Health Kit API** mensyaratkan verifikasi badan usaha (*enterprise*) dan **Strava API** kini mewajibkan langganan berbayar, jalur terbaik yang **100% gratis, native ke Huawei Health, dan lebih kaya data** adalah **Intervals.icu API**.

```mermaid
sequenceDiagram
    participant Watch as Huawei Watch Fit 5
    participant HH as Huawei Health App
    participant ICU as Intervals.icu Cloud
    participant Edge as Supabase Edge Function
    participant DB as PostgreSQL (Supabase)
    participant App as Mobile App (Flutter)

    Watch->>HH: Sync aktivitas & wellness via Bluetooth
    HH->>ICU: Auto-upload native (Huawei Health Service Kit)
    Note over ICU,Edge: Trigger via Auto-Sync saat buka app / Cron / Webhook
    Edge->>DB: Ambil athlete_id & API Key terenkripsi
    Edge->>ICU: GET /api/v1/athlete/{id}/activities, /streams, /wellness
    ICU-->>Edge: Detail splits, HR, cadence, GPS coords, sleep, RHR, VO2Max
    Edge->>Edge: Hitung Cardiac Drift, Surge, & Match Training Plan
    Edge->>DB: Simpan ke activities, wellness_logs & update shoe mileage
    Edge->>App: Kirim Push Notification (FCM)
    App->>DB: Fetch Post-Run Review & GPS Route (untuk Share Studio)
```

### Prasyarat Integrasi Intervals.icu API (100% Gratis)
1. **Setup Huawei Health → Intervals.icu (Native):**
   * Di HP: buka **Huawei Health → Me → Privacy Management / 3rd Party Services** → aktifkan **Health Service Kit** & cloud sync.
   * Di web [intervals.icu](https://intervals.icu): buka **Settings → Connections** → hubungkan **Huawei Health**.
2. **Generate Personal API Key (Gratis, Limit 5.000 req/hari):**
   * Di **Intervals.icu → Settings → Developer Settings** → buat **API Key** dan catat `Athlete ID` (mis. `i12345`).
3. **Autentikasi Super Simpel (HTTP Basic Auth):**
   * Gunakan Basic Auth dengan username literal `API_KEY` dan password = API key pengguna (tidak perlu repot refresh OAuth token tiap 6 jam).
   * *(Catatan: Jika nanti aplikasi dibuka untuk banyak pengguna publik, bisa upgrade ke Intervals.icu OAuth App + Webhook).*
4. **Bonus 2-Way Sync (Fase 2):** Endpoint `POST /api/v1/athlete/{id}/events` di Intervals.icu memungkinkan PaceKeong mendorong jadwal latihan terstruktur langsung ke **Huawei Watch Fit 5**.

---

## 3. Desain Database (ERD & Schema Utama)

```mermaid
erDiagram
    USERS ||--o| INTERVALS_CONNECTIONS : has
    USERS ||--o{ RACE_GOALS : sets
    USERS ||--o{ SHOES : owns
    USERS ||--o{ TRAINING_SESSIONS : follows
    USERS ||--o{ ACTIVITIES : records
    USERS ||--o{ WELLNESS_LOGS : tracks
    USERS ||--o{ SHARE_PRESETS : saves
    RACE_GOALS ||--o{ TRAINING_SESSIONS : generates
    SHOES ||--o{ ACTIVITIES : worn_in
    TRAINING_SESSIONS ||--o| ACTIVITIES : matched_with

    USERS {
        uuid id PK
        string email
        string full_name
        int max_hr
        int resting_hr
        float vo2max_latest
        timestamp created_at
    }

    INTERVALS_CONNECTIONS {
        uuid user_id PK, FK
        string athlete_id
        text api_key_encrypted
        timestamp last_synced_at
    }

    WELLNESS_LOGS {
        uuid id PK
        uuid user_id FK
        date log_date
        int resting_hr
        float sleep_hours
        float vo2max
        float ctl_fitness
        float atl_fatigue
    }

    SHARE_PRESETS {
        uuid id PK
        uuid user_id FK
        string preset_name
        jsonb layout_config_json
    }

    RACE_GOALS {
        uuid id PK
        uuid user_id FK
        string race_name
        date race_date
        float target_distance_km
        int target_time_sec
        int weekly_run_days
    }

    SHOES {
        uuid id PK
        uuid user_id FK
        string brand
        string model
        string role
        float current_km
        float max_km
        boolean is_active
    }

    TRAINING_SESSIONS {
        uuid id PK
        uuid user_id FK
        uuid goal_id FK
        date scheduled_date
        string phase
        string session_type
        float target_distance_km
        int target_hr_min
        int target_hr_max
        string status
    }

    ACTIVITIES {
        uuid id PK
        uuid user_id FK
        uuid shoe_id FK
        uuid session_id FK
        string external_activity_id
        timestamp started_at
        float distance_km
        int duration_sec
        int avg_pace_sec_km
        int avg_hr
        int max_hr
        int avg_cadence
        float elevation_gain_m
        float cardiac_drift_pct
        text route_polyline
        jsonb splits_json
        jsonb anomalies_json
        int rpe
    }
```

---

## 4. Logika Analisis Lari & Arsitektur Run Share Studio

### A. Analytics Engine (Backend Edge Function)
Logika inti ini dijalankan di backend (*Edge Function*) setiap kali aktivitas baru masuk:

1. **Cardiac Drift (%):**
   * Bandingkan rata-rata HR paruh pertama lari vs paruh kedua lari pada pace yang relatif sama.
   * Jika HR naik > 8–10% saat pace tetap/melambat → tandai sebagai *High Cardiac Drift* (indikasi perlu memperkuat *aerobic base* / hidrasi).
2. **Deteksi *Run-Walk* / Kelelahan:**
   * Dari data `splits_json` per km, jika *avg cadence* turun > 10–15 spm dibanding rata-rata KM 1–5 → tandai kilometer tersebut sebagai titik awal *run-walk*.
3. **Deteksi *Pace Surge*:**
   * Jika pace pada 1 km lebih cepat > 10% dari rata-rata pace keseluruhan (seperti KM 9 pada data 10,53 km kamu) → berikan *flag* peringatan konsistensi pacing.
4. **Workout Matching:**
   * Cocokkan aktivitas dengan `TRAINING_SESSIONS` pada tanggal yang sama (±1 hari), hitung skor kepatuhan berdasarkan selisih jarak dan zona HR, lalu ubah status sesi menjadi `completed`.

### B. Arsitektur Run Share Studio (100% Client-Side Rendering)
Agar pengguna bisa membuat kartu foto lari bergaya Strava dengan **kustomisasi bebas, tanpa watermark wajib, dan 100% gratis** (tanpa biaya pemrosesan gambar di server), seluruh rendering dilakukan lokal di HP menggunakan arsitektur layer berbasis **Canvas/Widget Stack**:

1. **Struktur Layer Kanvas (`RepaintBoundary` → `Stack`):**
   * **Layer 1 — Background:** Foto dari galeri/kamera (mendukung *pinch-to-zoom* & *pan* untuk atur *crop*), warna solid/gradient, atau **Transparan** (`Colors.transparent` dengan pola *checkerboard* di preview agar bisa diekspor jadi stiker PNG untuk IG Story).
   * **Layer 2 — Readability Scrim:** *Linear gradient* halus (atas/bawah) yang tingkat kegelapannya bisa diatur lewat slider supaya teks putih tetap kontras di atas foto terang.
   * **Layer 3 — GPS Route Overlay (`CustomPainter`):** Decode `route_polyline` (atau array lat/lng dari Intervals.icu) → normalisasi ke bounding box → gambar garis vektor mulus dengan kustomisasi ketebalan, warna (mis. oranye `#FC4C02` ala Strava, putih, neon), dan *drop shadow*.
   * **Layer 4 — Stat Blocks (Draggable & Toggleable):** Setiap blok metrik (Distance, Pace, Time, Avg HR, Cadence, Elevation, Shoe Name, Date/Location, Splits Mini-Chart) dibungkus `GestureDetector` (`onPanUpdate`) untuk *drag & drop* posisi bebas + opsi *snap-to-grid* / alignment preset.
   * **Layer 5 — Brand Badge (Opsional):** Logo/teks `PaceKeong` yang bisa di-toggle on/off.
2. **State Model (`ShareCardConfig` JSON):**
   * Menyimpan `aspectRatio` (`9:16`, `1:1`, `4:5`, `transparent`), `templateId`, `visibleMetrics[]`, `elementPositions{}`, `fontFamily`, `textColor`, `accentColor`, `scrimOpacity`, `showRoute`, `routeColor`, `routeStrokeWidth`. Format JSON ini juga bisa disimpan ke tabel `SHARE_PRESETS`.
3. **High-Res Export Pipeline:**
   * Saat klik **Save / Share**, panggil `RenderRepaintBoundary.toImage(pixelRatio: 3.0)` → encode ke `ImageByteFormat.png` (tetap menjaga kanal alpha untuk mode *Transparent Sticker*) → simpan ke galeri via `gal` atau kirim langsung ke Instagram Story / WhatsApp via `share_plus`.

---

## 5. Kontrak API / Edge Functions Utama

| Method & Endpoint | Fungsi |
| :--- | :--- |
| `POST /functions/v1/intervals-connect` | Memvalidasi `athlete_id` & `api_key` ke Intervals.icu, lalu menyimpannya terenkripsi di `intervals_connections`. |
| `POST /functions/v1/intervals-sync` | Menarik aktivitas terbaru (`activities` + `streams` + `route_polyline`) dan data `wellness` (sleep, RHR, VO2Max) dari Intervals.icu, lalu menjalankan Analytics Engine. Dipanggil otomatis saat buka app, tombol *Sync Now*, atau *scheduled cron*. |
| `POST /functions/v1/intervals-webhook` *(Opsional)* | Menerima push event `ACTIVITY_UPLOADED` real-time jika nanti memakai Intervals.icu OAuth App. |
| `POST /functions/v1/plan-generate` | Menghasilkan jadwal latihan 4 fase dari tanggal sekarang hingga `race_date` (dan opsional push ke Intervals.icu di Fase 2). |
| `POST /functions/v1/ai-review` *(Fase 2)* | Mengirim ringkasan splits, HR, wellness & output model ML ke Gemini API untuk membuat evaluasi pelatih. |

*(Untuk operasi CRUD standar seperti daftar sepatu, edit profil, baca kalender, dan baca riwayat lari, aplikasi mobile berkomunikasi langsung dengan Supabase PostgREST yang dilindungi **Row Level Security / RLS**).*

---

## 6. Struktur Folder Proyek (Jika Memakai Flutter + Supabase)

```text
PaceKeong/
├── mobile/                        # Aplikasi Flutter
│   ├── lib/
│   │   ├── core/                  # Theme, constants, router (GoRouter), Supabase client
│   │   ├── features/
│   │   │   ├── auth/              # Login & setup koneksi Intervals.icu
│   │   │   ├── dashboard/         # Home, countdown, weekly progress
│   │   │   ├── training_plan/     # Kalender, fase, detail sesi
│   │   │   ├── activities/        # Daftar lari, splits, grafik HR/Pace
│   │   │   ├── share_studio/      # Editor kartu foto lari ala Strava (Canvas, Route Painter, Export)
│   │   │   └── shoes/             # Shoe rotation & mileage tracker
│   │   └── main.dart
│   └── pubspec.yaml
└── supabase/                      # Backend & Database
    ├── migrations/                # SQL schema & RLS policies
    └── functions/
        ├── intervals-connect/
        ├── intervals-sync/
        └── plan-generate/
```

---

## 7. Kebutuhan Akun & Tools Sebelum Mulai Coding

* **Tools Lokal:** Flutter SDK (atau Node.js + Expo jika pilih React Native), Android Studio / VS Code, Git, Supabase CLI.
* **Akun Gratis yang Perlu Disiapkan:**
  1. **Supabase** (Database, Auth, Edge Functions — Free Tier: 500 MB DB, 500k invocations/bulan).
  2. **Intervals.icu** (Akun + Personal API Key — 100% Gratis, limit 5.000 req/hari).
  3. **Firebase** (Hanya untuk Push Notification / FCM — Gratis).
  4. **Google AI Studio** *(opsional, Fase 2)* untuk Gemini API key (Free Tier).
* **Setup di HP Kamu:** Pastikan aplikasi **Huawei Health** sudah mengaktifkan **Health Service Kit** (*Me → Privacy Management / 3rd Party Services*) dan terhubung ke **Intervals.icu** (*Settings → Connections → Huawei Health*).

---

## 8. Custom ML Model & Training Pipeline (Hybrid AI)

Untuk membuat penyesuaian jadwal latihan dan prediksi progres benar-benar berbasis data (bukan sekadar aturan statis), aplikasi ini menggunakan arsitektur **Hybrid AI**:
1. **Custom Tabular ML Model (LightGBM / XGBoost → ONNX):** Dilatih sendiri dengan Python untuk memprediksi angka/keputusan latihan secara akurat, lalu dijalankan gratis di backend (ONNX Runtime) atau lokal di HP Android (LiteRT/ONNX).
2. **LLM (Gemini API Free Tier / Cloudflare Workers AI):** Membaca output prediksi JSON dari model ML dan mengubahnya menjadi evaluasi pelatih dalam bahasa natural.

### A. Dua Model Utama yang Dilatih

| Model | Algoritma | Output (Target Label) | Kegunaan di Aplikasi |
| :--- | :--- | :--- | :--- |
| **1. Race Time Predictor** | `LightGBM Regressor` | Estimasi waktu finish 21,1 km (detik) | Memantau progres realistis menuju target HM JAKIM 2027 setiap minggu. |
| **2. Plan Adjustment / Readiness Classifier** | `LightGBM Classifier` | 3 Kelas: `PROGRESS` (+10% volume), `MAINTAIN` (ulang minggu), `DELOAD` (kurangi 20–30%) | Menentukan otomatis apakah minggu depan siap naik jarak *long run* atau perlu pemulihan. |

### B. Feature Engineering (Input dari Huawei Watch Fit 5 → Intervals.icu)
Dari tabel `activities` dan `wellness_logs`, fitur-fitur berikut dihitung setiap selesai lari:
* **Rolling Volume & Beban:** `weekly_km_7d`, `weekly_km_28d`, `acwr` (*Acute:Chronic Workload Ratio* = beban 7 hari / rata-rata 28 hari), `ctl_fitness`, `atl_fatigue`.
* **Efisiensi Aerobik:** `avg_pace_sec`, `avg_hr`, `efficiency_factor` (kecepatan / Avg HR), `cardiac_drift_pct`.
* **Stamina, Form & Pemulihan:** `longest_run_30d`, `avg_cadence`, `cadence_drop_flag` (indikasi *run-walk*), `rpe_avg_7d`, `resting_hr`, `sleep_hours`.

### C. Strategi Dataset (Mengatasi *Cold Start*)
1. **Tahap 1 — Pre-Training (Sebelum Data Pribadi Banyak):**
   * Gabungkan **dataset publik lari** (misal dataset latihan marathon/Strava di Kaggle) + **data sintetis** yang dibangkitkan dari rumus *sports science* (Banister TRIMP & Jack Daniels VDOT) untuk melatih *baseline model*.
2. **Tahap 2 — Personalisasi (*Fine-Tuning / Re-Training*):**
   * Setelah terkumpul **30–50 sesi lari pribadi** dari Huawei Watch Fit 5, lakukan *re-training* berkala (misal tiap 1 bulan sekali lewat notebook Python / GitHub Actions) dengan memberi bobot (*sample weight*) lebih besar pada data pribadimu.

### D. Alur Training & Deployment Model (100% Gratis)

```mermaid
flowchart LR
    A["Export Data CSV/JSON\ndari Supabase + Dataset Publik"] --> B["Feature Engineering\n(Python / Pandas)"]
    B --> C["Train & Validasi\n(LightGBM + TimeSeriesSplit)"]
    C --> D["Export ke ONNX\n(model.onnx < 2 MB)"]
    D --> E["Upload ke Backend /\nBundle di Mobile App"]
    E --> F["Inference Otomatis saat\nSync Intervals.icu Masuk"]
```

* **Tools Training:** Python 3.11+, `pandas`, `scikit-learn`, `lightgbm`, `onnxmltools` / `skl2onnx` (bisa jalan di laptop biasa atau Google Colab gratis dalam < 1 menit).
* **Validasi Penting:** Gunakan **`TimeSeriesSplit`** (bukan *random train-test split*) agar data masa depan tidak bocor ke masa lalu (*no data leakage*).
* **Metrik Evaluasi:**
  * *Race Predictor:* **MAE (Mean Absolute Error)** dalam menit (target error < 3–5 menit untuk HM).
  * *Readiness Classifier:* **F1-Score & Recall** pada kelas `DELOAD` (lebih baik model berhati-hati menyarankan istirahat daripada memaksa naik jarak saat lelah).

---

## 9. Roadmap Development (Estimasi 6–8 Minggu untuk MVP)

| Minggu | Target Deliverable |
| :--- | :--- |
| **Minggu 1** | Setup repo, project Supabase, migrasi tabel database + RLS, dan autentikasi Google/Email di mobile. |
| **Minggu 2** | Implementasi **Intervals.icu API Sync** (`intervals-connect` & `intervals-sync` untuk aktivitas + rute GPS + wellness) dan uji coba langsung dengan data lari Huawei Watch Fit 5. |
| **Minggu 3** | Membangun **Analytics Engine** (splits, cardiac drift, deteksi surge/run-walk) dan halaman **Activity Detail + Charts**. |
| **Minggu 4** | Membangun **Training Plan Generator** (4 fase menuju HM) dan tampilan kalender mingguan + *auto-matching* aktivitas. |
| **Minggu 5** | Membangun **Run Share Studio** (editor foto lari ala Strava: preset template, *GPS Route Painter*, drag/toggle metrik, mode stiker PNG transparan, & export/share HD) + **Shoe Rotation Tracker** & **Home Dashboard**. |
| **Minggu 6** | **ML Training Pipeline (Python):** Siapkan dataset baseline, train model LightGBM (Race Predictor & Readiness Classifier), validasi, dan export ke `.onnx`. |
| **Minggu 7** | Integrasi **ONNX Inference + LLM Narasi (Gemini Free Tier)** di backend serta **Push Notification (FCM)**. |
| **Minggu 8** | *Offline caching*, testing langsung dipakai lari di luar ruangan, dan build APK rilis personal (atau deploy PWA di Vercel). |

