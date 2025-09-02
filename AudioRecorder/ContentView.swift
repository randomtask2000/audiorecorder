import SwiftUI
import AVFoundation

struct ContentView: View {
    @StateObject private var recorder = AudioRecorderModel()
    
    var body: some View {
        VStack(spacing: 30) {
            Text("System Audio Recorder")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            if let errorMessage = recorder.errorMessage {
                VStack(spacing: 10) {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                    
                    if errorMessage.contains("Screen Recording permission") {
                        Button(action: {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
                        }) {
                            HStack {
                                Image(systemName: "gear")
                                Text("Open System Settings")
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 8)
                            .background(Color.blue)
                            .cornerRadius(6)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding()
                .background(Color.red.opacity(0.1))
                .cornerRadius(8)
            }
            
            VStack(spacing: 15) {
                if recorder.isRecording {
                    HStack {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 12, height: 12)
                            .overlay(
                                Circle()
                                    .stroke(Color.red.opacity(0.3), lineWidth: 2)
                                    .scaleEffect(1.5)
                                    .opacity(0.5)
                                    .animation(.easeInOut(duration: 1).repeatForever(autoreverses: true), value: recorder.isRecording)
                            )
                        Text("Recording...")
                            .foregroundColor(.red)
                            .fontWeight(.medium)
                    }
                    
                    Text(timeString(from: recorder.recordingTime))
                        .font(.system(size: 24, weight: .medium, design: .monospaced))
                        .foregroundColor(.primary)
                    
                    // Live recording waveform
                    LiveWaveformView(isRecording: recorder.isRecording)
                        .padding(.horizontal)
                }
                
                HStack(spacing: 20) {
                    Button(action: {
                        Task {
                            if recorder.isRecording {
                                await recorder.stopRecording()
                            } else {
                                await recorder.startRecording()
                            }
                        }
                    }) {
                        HStack {
                            Image(systemName: recorder.isRecording ? "stop.circle.fill" : "record.circle")
                                .font(.title2)
                            Text(recorder.isRecording ? "Stop Recording" : "Start Recording")
                                .fontWeight(.medium)
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(recorder.isRecording ? Color.red : Color.blue)
                        .cornerRadius(8)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .disabled(recorder.isPlaying)
                    
                    if recorder.lastRecordingURL != nil && !recorder.isRecording {
                        Button(action: {
                            recorder.openRecordingFolder()
                        }) {
                            HStack {
                                Image(systemName: "folder")
                                    .font(.title2)
                                Text("Open Folder")
                                    .fontWeight(.medium)
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(Color.green)
                            .cornerRadius(8)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                
                if recorder.lastRecordingURL != nil && !recorder.isRecording {
                    Divider()
                        .padding(.vertical, 10)
                    
                    VStack(spacing: 15) {
                        Text("Playback Controls")
                            .font(.headline)
                        
                        // Audio Waveform Visualization
                        WaveformView(
                            audioURL: recorder.lastRecordingURL,
                            currentTime: recorder.playbackTime,
                            duration: recorder.playbackDuration
                        )
                        .padding(.horizontal)
                        
                        if recorder.playbackDuration > 0 {
                            VStack(spacing: 5) {
                                Slider(value: Binding(
                                    get: { recorder.playbackTime },
                                    set: { recorder.seekPlayback(to: $0) }
                                ), in: 0...recorder.playbackDuration)
                                .disabled(!recorder.isPlaying)
                                
                                HStack {
                                    Text(timeString(from: recorder.playbackTime))
                                        .font(.system(size: 12, design: .monospaced))
                                    Spacer()
                                    Text(timeString(from: recorder.playbackDuration))
                                        .font(.system(size: 12, design: .monospaced))
                                }
                                .foregroundColor(.secondary)
                            }
                        }
                        
                        HStack(spacing: 20) {
                            Button(action: {
                                if recorder.isPlaying {
                                    recorder.pausePlayback()
                                } else if recorder.playbackTime > 0 {
                                    recorder.resumePlayback()
                                } else {
                                    recorder.playRecording()
                                }
                            }) {
                                HStack {
                                    Image(systemName: recorder.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                        .font(.title2)
                                    Text(recorder.isPlaying ? "Pause" : "Play")
                                        .fontWeight(.medium)
                                }
                                .foregroundColor(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(Color.purple)
                                .cornerRadius(8)
                            }
                            .buttonStyle(PlainButtonStyle())
                            
                            if recorder.isPlaying || recorder.playbackTime > 0 {
                                Button(action: {
                                    recorder.stopPlayback()
                                }) {
                                    HStack {
                                        Image(systemName: "stop.circle.fill")
                                            .font(.title2)
                                        Text("Stop")
                                            .fontWeight(.medium)
                                    }
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 10)
                                    .background(Color.orange)
                                    .cornerRadius(8)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                }
            }
            
            VStack(alignment: .leading, spacing: 10) {
                Text("Instructions:")
                    .font(.headline)
                
                VStack(alignment: .leading, spacing: 5) {
                    Text("1. Grant screen recording permission when prompted")
                    Text("2. Click 'Start Recording' to capture system audio")
                    Text("3. Play any audio (Spotify, YouTube, etc.)")
                    Text("4. Click 'Stop Recording' when done")
                    Text("5. Recording saved to Documents folder")
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
            .padding()
            .background(Color.gray.opacity(0.1))
            .cornerRadius(8)
            
            Spacer()
        }
        .padding(30)
        .frame(minWidth: 650, minHeight: 600)
    }
    
    func timeString(from timeInterval: TimeInterval) -> String {
        let minutes = Int(timeInterval) / 60
        let seconds = Int(timeInterval) % 60
        let milliseconds = Int((timeInterval.truncatingRemainder(dividingBy: 1)) * 100)
        return String(format: "%02d:%02d.%02d", minutes, seconds, milliseconds)
    }
}