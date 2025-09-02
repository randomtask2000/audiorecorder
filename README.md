# macOS System Audio Recorder

A native macOS app that records system audio from any application (Spotify, YouTube, etc.) to audio files.

## Features
- Record system audio from any app playing on your Mac
- Simple, clean UI with recording timer
- Saves recordings as M4A files to Documents folder
- No external dependencies or virtual audio devices needed

## Requirements
- macOS 13.0 (Ventura) or later
- Xcode 15.0 or later (for building)

## Building and Running

### Option 1: Using the build script
```bash
./build.sh
```

### Option 2: Using Xcode
1. Open `AudioRecorder/AudioRecorder.xcodeproj` in Xcode
2. Click the Run button or press Cmd+R

### Option 3: Command line
```bash
xcodebuild -project AudioRecorder/AudioRecorder.xcodeproj -scheme AudioRecorder -configuration Release build
```

## First Run Setup

When you first run the app:

1. **Grant Screen Recording Permission**: 
   - You'll be prompted to grant screen recording permission
   - Go to System Settings > Privacy & Security > Screen Recording
   - Enable permission for AudioRecorder

2. **Start Recording**:
   - Click "Start Recording" button
   - Play any audio on your Mac (Spotify, YouTube, etc.)
   - The app will capture all system audio

3. **Stop and Save**:
   - Click "Stop Recording" when done
   - Recording is automatically saved to Documents folder
   - Click "Open Folder" to see your recording

## How It Works

The app uses macOS's ScreenCaptureKit framework to capture system audio. This is the same technology used by screen recording apps and doesn't require any virtual audio devices or kernel extensions.

## File Format

Recordings are saved as:
- Format: M4A (MPEG-4 Audio)
- Quality: High
- Sample Rate: 48kHz
- Channels: Stereo

## Troubleshooting

If you see permission errors:
1. Open System Settings
2. Go to Privacy & Security > Screen Recording
3. Make sure AudioRecorder is enabled
4. Restart the app

## Privacy

This app only captures audio when you explicitly start recording. It doesn't run in the background or collect any data.