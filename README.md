# ESJZone Client

[正體中文](#正體中文) | [English](#english)

---

## 正體中文 

**ESJ Zone 的第三方客戶端**（基於 Flutter 開發，Android）。

### 主要功能

- **瀏覽與搜尋**：首頁推薦、分類瀏覽、關鍵字搜尋、小說詳情與章節閱讀。
- **帳號與互動**：支援登入、個人頁面管理、收藏、評論區瀏覽與互動。
- **離線下載**：支援小說章節離線快取下載，並透過系統通知顯示下載進度。
- **評論功能**：已實現評論與留言功能。
- **偏好與外觀設定**：
  - 介面語言切換（臺灣正體 / 大陸簡體）。
  - 網站網域切換（`.cc` / `.one`）。
  - 主題模式（跟隨系統 / 淺色 / 深色）。
  - 底部導覽列樣式（原樣式 / 懸浮 / 液態玻璃 Shader）。
  - 內容篩選：低流量模式（停用圖片載入）。
- **檢查更新**：內建 GitHub Releases 更新檢查，發現新版本時可一鍵跳轉至下載頁面。

### 開發與建置

**環境需求**
- Flutter SDK（Dart `^3.12.2`）
- Android SDK / JDK 17

**安裝相依與執行**
```bash
flutter pub get
flutter run
```

**Release 簽名打包**
基於安全考量，`android/key.properties` 與簽名金鑰（`*.jks` / `*.keystore`）皆已加入 `.gitignore`，不會上傳至儲存庫。若需自行打包 Release APK/AAB，請先建立 `android/key.properties`：

```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
```

並將對應的 `upload-keystore.jks` 放置於 `android/app/` 後執行：

```bash
flutter build apk --release
# 或
flutter build appbundle --release
```

### 下載

可前往 [Releases](https://github.com/surfacevx-dotcom/ESJZone-Client/releases/latest) 頁面下載最新安裝包。

### 社群

- [Follow@ESJZone Client Dev](https://t.me/+jInYMIL8S8MxOWRl)
- [Join@Esjzone Client Chat](https://t.me/+xwNv02sS3jw5NDc1)

### 免責聲明

本專案為非官方第三方客戶端，僅供學習與交流使用，與 ESJ Zone 官方無任何關聯。所有小說內容版權均歸原網站與原作者所有。

---

## English

A **third-party client for ESJ Zone** built with Flutter (Android).

### Features

- **Browse & Search**: Home feed, category browsing (with optional R18 categories), keyword search, novel details, and chapter reader.
- **Account & Interaction**: Login support, profile management, favorites/bookshelf, and comment section.
- **Offline Downloads**: Cache novel chapters for offline reading with Android notification progress updates.
- **Preferences & Appearance**:
  - Interface language switch (Traditional Chinese / Simplified Chinese).
  - Domain switch (`.cc` / `.one`).
  - Theme mode (System / Light / Dark).
  - Bottom navigation bar styles (Classic / Floating / Liquid Glass shader).
  - Content filters: and Data Saver mode (disables cover/illustration loading).
- **Update Check**: Built-in GitHub Releases update checker with a direct link to the latest release page.

### Development & Build

**Prerequisites**
- Flutter SDK (Dart `^3.12.2`)
- Android SDK / JDK 17

**Setup & Run**
```bash
flutter pub get
flutter run
```

**Release Signing & Build**
For security reasons, `android/key.properties` and keystore files (`*.jks` / `*.keystore`) are excluded via `.gitignore`. To build a signed release APK/AAB, create `android/key.properties`:

```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=upload
storeFile=upload-keystore.jks
```

Place your `upload-keystore.jks` under `android/app/`, then run:

```bash
flutter build apk --release
# or
flutter build appbundle --release
```

### Download

Download the latest release from the [Releases](https://github.com/surfacevx-dotcom/ESJZone-Client/releases/latest) page.

### Community

- [Follow@ESJZone Client Dev](https://t.me/+jInYMIL8S8MxOWRl)
- [Join@Esjzone Client Chat](https://t.me/+xwNv02sS3jw5NDc1)

### Disclaimer

This is an unofficial third-party client intended for educational and personal use only. It is not affiliated with ESJ Zone. All novel content belongs to the original website and its respective authors.
