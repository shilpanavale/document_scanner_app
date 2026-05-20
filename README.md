# DocScan — Flutter Document Scanner App

A production-ready document scanner using **ML Kit Document Scanner** (Android) and **VisionKit** (iOS) via the [`flutter_doc_scanner`](https://pub.dev/packages/flutter_doc_scanner) plugin.

---

## Features

- 📷 **Native ML-powered scanner** — auto edge detection, perspective correction, finger/stain removal, filters
- 📄 **Multi-page documents** — scan multiple pages per session or add more later
- 💾 **PDF export** — pages assembled into an A4 PDF saved to app documents
- 👁️ **Document viewer** — full-screen viewer with thumbnail strip & pinch-to-zoom
- 📤 **Share PDF** — system share sheet
- 🗑️ **Page & document management** — remove individual pages, delete documents

---

## Project Structure

```
lib/
├── main.dart
├── models/
│   └── scanned_document.dart
├── screens/
│   ├── home_screen.dart            # Document list
│   ├── scanner_screen.dart         # Scan flow using flutter_doc_scanner
│   └── document_viewer_screen.dart # Viewer + PDF open/share
└── utils/
    └── pdf_generator.dart          # pdf package → A4 PDF
```

---

## Setup

### 1. Install dependencies
```bash
flutter pub get
```

### 2. Android — `android/app/build.gradle`
```gradle
android {
    defaultConfig {
        minSdkVersion 21   // required by ML Kit
        targetSdkVersion 34
    }
}
```
> ⚠️ ML Kit Document Scanner requires **Google Play Services**. It will NOT work on Huawei HMS, Amazon Fire, or AOSP-only devices.

### 3. iOS — `ios/Podfile`
```ruby
platform :ios, '13.0'
```
`Info.plist` already contains `NSCameraUsageDescription`.

### 4. Run

**Mobile**
```bash
flutter run
```

**Web** (uses [flutter_doc_scanner_web](https://pub.dev/packages/flutter_doc_scanner_web))
```bash
flutter run -d chrome
```

On web, after scanning use **Crop & PDF** for the same PDF flow as Android, or **Crop & Save** for image pages.

---

## Key Dependency

| Package | Role |
|---------|------|
| `flutter_doc_scanner ^0.0.18` | ML Kit (Android) + VisionKit (iOS) native scanning |
| `pdf ^3.10.8` | Assemble scanned images into a PDF |
| `open_filex` | Open PDF in system viewer |
| `share_plus` | Share PDF |
| `path_provider` | Save PDF to app documents directory |
| `uuid` | Unique IDs for documents/pages |

---

## How It Works

```
Home  →  [Scan Document]
             ↓
     flutter_doc_scanner
     (native ML Kit / VisionKit UI)
     — auto edge detect
     — crop / filter / clean
     — capture 1–N pages
             ↓
     ScannerScreen  (page thumbnails)
       ├─ [Add More Pages]  → scanner again
       └─ [Save]  → name dialog → PDF generated
             ↓
     Home (document card)
       └─ Tap  → DocumentViewer
                  ├─ Open PDF
                  └─ Share PDF
```
