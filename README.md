# 🎬 Modern Flutter Desktop Video Player (VPlayer)

A premium, state-of-the-art desktop video player application built with Flutter. It features high-performance video rendering, Picture-in-Picture (PiP) mode, video thumbnail caching, playlist management, and dynamic online stream resolution (YouTube, Vimeo, etc.).

---

## ✨ Features

*   **⚡ High Performance Playback:** Powered by `media_kit` (using hardware-accelerated native `mpv` libraries).
*   **🖼️ Dynamic Thumbnail Generation:** Auto-extracts frames from local video files to show preview thumbnails using low-overhead background workers.
*   **📺 Picture-in-Picture (PiP):** Minimize video into a floating widget while navigating through library lists and settings.
*   **🔗 Universal URL Streamer:** Seamlessly stream direct raw link formats or extract stream links from sites like YouTube, Instagram, Facebook, and Vimeo using dynamic local `yt-dlp` integration.
*   **📂 Library & Collections:** Manage playback history, "Watch Later", and "Favorites" lists with automatic resume-from-last-position support.
*   **🎨 Premium Material 3 Design:** Smooth animations, glassmorphism aesthetics, modern HSL-inspired dark/light modes, and custom interactive widgets.

---

## 🛠️ Prerequisites

To run or build this application on **Windows**, you must install the following tools:

### 1. Flutter SDK
*   **Version:** `>= 3.20.0` (Dart SDK `>= 3.2.0 < 4.0.0`)
*   **Installation:** Follow the [Flutter SDK Installation Guide](https://docs.flutter.dev/get-started/install/windows).
*   **Verification:** Run `flutter doctor` in your terminal to ensure the setup is healthy.

### 2. C++ Desktop Build Tools (Visual Studio 2022)
Flutter Desktop requires a C++ compiler to generate the native Windows executable.
*   **Download:** Install [Visual Studio Community 2022](https://visualstudio.microsoft.com/downloads/).
*   **Workload:** During installation, select **Desktop development with C++** (which installs MSVC, CMake, and Windows SDK).

### 3. VS Code Extensions (Visual Studio Code)
If developing in VS Code, install the following extensions:
1.  **Dart** (`dart-code.dart-code`) - Full Dart IDE features.
2.  **Flutter** (`dart-code.flutter`) - Run, build, hot-reload, and debug Flutter apps.
3.  **Pubspec Assist** (`jeroen-meijer.pubspec-assist`) *(Recommended)* - Manage packages directly.

---

## 🚀 Execution Guide (Step-by-Step)

Follow these clear steps to run the application on your machine:

### Step 1: Open the Project
Open VS Code (or your preferred editor) and select the project folder:
```bash
cd c:\Vplayer
```

### Step 2: Restore Dependencies
Download the required packages defined in `pubspec.yaml`:
```bash
flutter pub get
```

### Step 3: Run the Application (Debug Mode)
Ensure you have Windows Desktop target active and run the project:
*   **Option A: Command Line**
    ```bash
    flutter run -d windows
    ```
*   **Option B: VS Code UI**
    1. Open `lib/main.dart`.
    2. Press **F5** or go to `Run` -> `Start Debugging`.
    3. Make sure the target device indicator at the bottom status bar is set to **Windows (desktop)**.

### Step 4: Build for Production
To package the app into a standalone Windows executable:
```bash
flutter build windows
```
The output executable and native assets will be located in:
`build\windows\x64\runner\Release\`

---

## 📁 Project Structure

*   [`lib/main.dart`](file:///c:/Vplayer/lib/main.dart) - Application entrypoint, core theme config, navigation, and global state (History, Favorites, Watch Later).
*   [`lib/screens/`](file:///c:/Vplayer/lib/screens) - Individual app UI screens:
    *   [`home_screen.dart`](file:///c:/Vplayer/lib/screens/home_screen.dart) - Main dashboard.
    *   [`player_screen.dart`](file:///c:/Vplayer/lib/screens/player_screen.dart) - Custom overlay player controls, volume, seeking, aspect ratio, and metadata widgets.
    *   [`settings_screen.dart`](file:///c:/Vplayer/lib/screens/settings_screen.dart) - Cache managers, theme selectors, and system resolution settings.
*   [`lib/services/`](file:///c:/Vplayer/lib/services) - Native integrations and helpers:
    *   [`thumbnail_service.dart`](file:///c:/Vplayer/lib/services/thumbnail_service.dart) - Performance-optimized image frame extraction.
    *   [`network_video_resolver.dart`](file:///c:/Vplayer/lib/services/network_video_resolver.dart) - Dynamically downloads and binds `yt-dlp` for streaming web URLs.

---

## 🔍 Troubleshooting

#### ❌ Error: Visual Studio is not installed or missing workloads
*   **Fix:** Open Visual Studio Installer, click *Modify* next to Visual Studio 2022, and confirm that **Desktop development with C++** is checked and fully installed. Run `flutter doctor` again to verify.

#### ❌ Video playback fails or displays a blank screen
*   **Fix:** This application relies on `media_kit_libs_video` to supply precompiled DLLs of MPV. If you run into native system linkage errors, clean the build cache and fetch packages again:
    ```bash
    flutter clean
    flutter pub get
    ```

#### ❌ YouTube or Network URL resolution fails
*   **Fix:** The player uses a local helper tool (`yt-dlp`) to scrape web stream feeds. Ensure your internet connection is active. When you first attempt to play a streaming URL, the application will automatically download the binary file (`yt-dlp.exe` on Windows) to its application support directory.
---

## AI Multilingual Audio Track Generator

This project now includes an optional local backend for generating Tamil, Hindi, and English AI audio tracks for local videos. The original player, library, history, favorites, watch later, network playback, PiP, and existing controls continue to work without starting the backend.

### Pipeline

```text
Video
-> FFmpeg audio extraction
-> Whisper large-v3 transcription
-> facebook/nllb-200-distilled-600M translation
-> Edge-TTS neural voice
-> Generated MP3
-> media_kit external audio track switcher
```

### Voices

* Tamil: `ta-IN-PallaviNeural`
* Hindi: `hi-IN-SwaraNeural`
* English: `en-US-JennyNeural`

### Backend Setup

Install Python 3.10+ and FFmpeg, then start the backend:

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\activate
pip install -r requirements.txt
uvicorn app:app --host 127.0.0.1 --port 8000
```

The first run downloads the Whisper and NLLB models, so it requires internet access. No OpenAI API, Google Cloud API, or paid API is used.

### Flutter Usage

1. Open a local video as usual.
2. Click **Generate Audio Track** from the Actions panel or the audio-track menu in the player controls.
3. Choose Tamil, Hindi, or English.
4. Wait for progress stages: Generating Audio, Transcribing, Translating, Generating Voice, Complete.
5. Switch between **Original Audio** and generated AI tracks from the player audio menu.

Generated tracks are stored in `backend/generated/` and reused when the same video/language track already exists.

### Troubleshooting

* Backend not responding: start `uvicorn app:app --host 127.0.0.1 --port 8000` from the `backend` folder.
* Missing FFmpeg: install FFmpeg and verify `ffmpeg -version` works in the backend terminal.
* Model download failure: check internet connectivity and disk space for first-time model downloads.
* Invalid video file: confirm the selected file is local and playable by FFmpeg.
