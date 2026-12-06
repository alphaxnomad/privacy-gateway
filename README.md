# Privacy Gateway 🛡️

[![Live Demo](https://img.shields.io/badge/Live%20Demo-privacy.axnomad.com-0ea5e9?style=for-the-badge&logo=firebase)](https://privacy.axnomad.com)
[![License: MIT](https://img.shields.io/badge/License-MIT-10b981?style=for-the-badge)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Web%20%7C%20iOS%2018%2B%20%7C%20Share%20Extension-6366f1?style=for-the-badge)]()
[![Privacy](https://img.shields.io/badge/Privacy-100%25%20On--Device%20%2F%20Zero%20Uploads-emerald?style=for-the-badge)]()

**Privacy Gateway** is a high-performance, client-side media anonymizer designed to protect your identity, location, and hardware fingerprints before posting or sharing photos online.

Everything executes **100% locally in your browser memory or on-device**—not a single byte of your photos or metadata is ever transmitted to a server.

---

## ✨ Features

- **📍 Strip EXIF & GPS Location Data**: Wipes latitude, longitude, altitude, and timestamp dictionaries to prevent doxxing your home, workplace, or travel routes.
- **📷 Device Fingerprint Scrubbing**: Strips camera manufacturer, lens serial numbers, software tags, and TIFF/IPTC blocks that form persistent hardware signatures.
- **👤 Real-Time Face Blurring**:
  - **Web**: Interactive canvas brush applying local Gaussian downscale/interpolation blurring to detected faces, license plates, and sensitive documents.
  - **iOS**: Apple Vision framework (`VNDetectFaceRectanglesRequest`) + Core Image filters.
- **💧 Anti-Scrape Watermarking**: Add customizable privacy watermarks with adjustable opacity, position, and text.
- **⚡ 100% Offline Capable**: Disconnect your Wi-Fi or turn on Airplane Mode—the entire scrubbing engine runs in sandboxed memory.
- **🔒 Zero-Knowledge Guarantee**: Enforced by strict Content Security Policies (`connect-src 'self'`). Zero server uploads.

---

## 🏗️ Architecture

```
privacy/
├── web/                             # Standalone Web Application (Firebase Hosting)
│   ├── index.html                   # Semantic HTML5 UI with SEO & Schema.org JSON-LD
│   ├── styles.css                   # Cyber-glassmorphism dark UI system
│   ├── app.js                       # Binary EXIF parser, typed array scrubber, canvas blur
│   ├── favicon.svg                  # Brand vector shield icon
│   ├── og-preview.png               # Social share preview image (1200x630)
│   ├── robots.txt                   # Crawler indexing policy
│   └── sitemap.xml                  # Canonical sitemap
├── PrivacyGateway/                  # Native iOS Main Application (SwiftUI)
│   ├── PrivacyGatewayApp.swift      # App entry point
│   ├── MainTabView.swift            # Primary tab navigation
│   ├── LibraryView.swift            # Processed media library
│   ├── MediaDetailView.swift        # Metadata inspection & comparison
│   └── CameraCaptureView.swift      # Privacy-preserving camera
├── PrivacyGatewayShare/             # iOS System Share Extension
│   ├── ShareViewController.swift    # Share sheet hosting controller
│   ├── ShareViewModel.swift         # Extension state & media ingestion
│   └── ShareView.swift              # SwiftUI side-by-side scrub preview
├── Shared/                          # Shared Swift Framework
│   ├── MetadataExtractor.swift      # ImageIO & CGImageSource metadata parsing
│   ├── MediaProcessor.swift         # EXIF stripping & Core Image pipeline
│   ├── VideoProcessor.swift         # AVAssetReader / AVAssetWriter frame processor
│   └── WatermarkEngine.swift        # Text watermark overlay engine
├── firebase.json                    # Firebase Hosting config & strict CSP security headers
└── .firebaserc                      # Firebase project binding (privacy-gateway-web)
```

---

## 🚀 Quick Start

### 1. Web Application (Local Development)
No build steps or dependencies required—pure modern vanilla JavaScript:

```bash
# Serve locally using any static web server
npx serve web
# or python
python3 -m http.server 8000 --directory web
```
Then open `http://localhost:8000` in your browser.

### 2. Deploying to Firebase Hosting
```bash
firebase deploy --only hosting
```
Live production: [https://privacy.axnomad.com](https://privacy.axnomad.com) (or [https://privacy-gateway-web.web.app](https://privacy-gateway-web.web.app))

### 3. iOS App & Share Extension
1. Open `PrivacyGateway.xcodeproj` in Xcode 16+.
2. Select target `PrivacyGateway` or `PrivacyGatewayShare`.
3. Choose an iOS Simulator (iOS 18+) or a connected Apple device and press **Run** (Cmd + R).

---

## 🛡️ Security & Privacy Model

- **No Remote Processing**: All image buffers are held in temporary typed arrays (`ArrayBuffer`, `Uint8Array`) and garbage-collected upon browser session discard.
- **Content Security Policy**:
  ```http
  Content-Security-Policy: default-src 'self'; font-src 'self' https://fonts.gstatic.com; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; img-src 'self' data: blob:; script-src 'self' 'unsafe-inline'; connect-src 'self';
  ```
- **Air-Gapped Operation**: Designed to function seamlessly in offline environments.

---

## 📄 License

Licensed under the [MIT License](LICENSE).
