# 🎥 Hotspot Onboarding & Experience Module

This module handles the **Onboarding** and **Experience** flow for the **Hotspot App** — where new hosts answer onboarding questions through **text**, **audio**, or **video** responses.  
It combines rich **UI animations**, **state management**, **recording capabilities**, and **API integration** to deliver a dynamic and personalized experience.

---

## 🚀 Features

### 🧩 Onboarding Flow
- **Multi-step interactive onboarding** guiding users through creative and personal questions.
- Smooth navigation between onboarding steps with progress indicators.

### 🧠 State Management (Riverpod)
- Uses **Riverpod** for robust and reactive state handling.
- Tracks:
  - Text input
  - Recording status (`idle`, `recording`, `recorded`)
  - Audio and video files
  - Recording durations
  - Progress indicators

---

### 🎙️ Audio Recording
- Built using the **Record** plugin.
- Real-time **amplitude visualization** via a live waveform animation.
- Handles:
  - Start / Stop / Cancel / Delete actions.
  - File creation and storage in temporary directories.
- Integrated **permission handling** via `permission_handler`.

---

### 🎥 Video Recording
- Uses the **Camera** plugin for high-quality video capture.
- Real-time **CameraPreview** while recording.
- **Audio + Video** captured simultaneously.
- File preview implemented using **Video Player** plugin.
- Deletion and re-recording supported.

---

### 💾 API Integration
- Integrated with backend APIs to:
  - **Recieve Images** for stamp card.
- Implemented using **`dio` package** with proper error handling and async/await structure.


---

### 🧰 Technologies Used

| Package | Purpose |
|----------|----------|
| **Flutter** | Core framework |
| **Riverpod** | State management |
| **Record** | Audio recording |
| **Camera** | Video recording |
| **Video Player** | Media playback |
| **Permission Handler** | Runtime permissions |
| **Path Provider** | File directory management |
| **dio** | API calls |

---

### 🎨 UI & Animation Highlights
- **Animated text transitions** using `AnimatedDefaultTextStyle` for smooth font/style changes.
- **Custom waveform painter** visualizing real-time amplitude levels.
- **Custom progress bar** drawn with `CustomPainter` to indicate onboarding steps.



## 🗂️ Folder Structure
lib/
├── providers/
│ └── onboarding_providers.dart # Riverpod state management
│
├── screens/
│ ├── onboarding_question_screen.dart # Main onboarding question UI
│ └── experience_selection_screen.dart # Experience flow UI
│
├── services/
│ └── api_services.dart # API integration and backend communication
│
├── utils/
│ └── text_styles.dart # Centralized text style definitions
│
├── widgets/
│ └── stamp_clipper.dart # Custom shape widgets for UI

