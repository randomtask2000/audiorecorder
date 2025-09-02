import Foundation
import AVFoundation
import ScreenCaptureKit
import Combine
import CoreGraphics

@MainActor
class AudioRecorderModel: ObservableObject {
    @Published var isRecording = false
    @Published var isPlaying = false
    @Published var recordingTime: TimeInterval = 0
    @Published var playbackTime: TimeInterval = 0
    @Published var playbackDuration: TimeInterval = 0
    @Published var lastRecordingURL: URL?
    @Published var errorMessage: String?
    
    private var stream: SCStream?
    private var audioFile: AVAudioFile?
    private var audioFileURL: URL?
    private var startTime: Date?
    private var timer: Timer?
    private var audioPlayer: AVAudioPlayer?
    private var playbackTimer: Timer?
    private var audioStreamOutput: AudioStreamOutput?
    private var cachedContent: SCShareableContent?
    private var hasAttemptedPermission = false
    private var permissionCheckCount = 0
    
    init() {
        // Check permissions on startup without triggering dialog
        Task {
            await checkPermissionsSilently()
        }
    }
    
    func checkPermissionsSilently() async {
        // Use CGWindowListCopyWindowInfo to check if we can access window information
        // This is a good proxy for screen recording permission and doesn't trigger dialogs
        let windowList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        
        if windowList != nil {
            // We likely have permission, try to cache content
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
                await MainActor.run {
                    self.cachedContent = content
                    self.hasAttemptedPermission = false
                    self.permissionCheckCount = 0
                }
            } catch {
                // Failed to get content despite having window access
                print("Failed to cache content on startup")
            }
        }
    }
    
    func startRecording() async {
        // If we've already successfully cached content, use it
        if let content = cachedContent, let display = content.displays.first {
            await performRecording(with: display)
            return
        }
        
        // Check if we have permission using CGPreflightScreenCaptureAccess
        // This doesn't trigger a dialog, just checks current state
        if CGPreflightScreenCaptureAccess() {
            // We have permission, try to get content
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
                cachedContent = content
                
                if let display = content.displays.first {
                    await performRecording(with: display)
                } else {
                    errorMessage = "No display found"
                }
            } catch {
                errorMessage = "Unable to access screen content. Please restart the app."
            }
            return
        }
        
        // We don't have permission yet
        if hasAttemptedPermission {
            errorMessage = "Screen Recording permission required. Please grant permission in System Settings > Privacy & Security > Screen Recording, then restart the app."
            return
        }
        
        // This is our first attempt without permission
        hasAttemptedPermission = true
        
        // Try to request permission (this will trigger the dialog)
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            
            // If we get here, permission was granted
            cachedContent = content
            hasAttemptedPermission = false // Reset for next session
            
            if let display = content.displays.first {
                await performRecording(with: display)
            } else {
                errorMessage = "No display found"
            }
        } catch {
            // Permission denied
            errorMessage = "Screen Recording permission required. After granting permission, please restart the app."
        }
    }
    
    private func performRecording(with display: SCDisplay) async {
        do {
            let filter = SCContentFilter(display: display, excludingApplications: [], exceptingWindows: [])
            
            let configuration = SCStreamConfiguration()
            configuration.capturesAudio = true
            configuration.sampleRate = 48000
            configuration.channelCount = 2
            configuration.excludesCurrentProcessAudio = true
            configuration.minimumFrameInterval = CMTime(value: 1, timescale: 60)
            
            let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
            let fileName = "Recording_\(dateFormatter.string(from: Date())).m4a"
            audioFileURL = documentsPath.appendingPathComponent(fileName)
            
            let audioSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 48000,
                AVNumberOfChannelsKey: 2,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            
            audioFile = try AVAudioFile(forWriting: audioFileURL!, settings: audioSettings)
            
            stream = SCStream(filter: filter, configuration: configuration, delegate: nil)
            
            audioStreamOutput = AudioStreamOutput(audioFile: audioFile!)
            try stream?.addStreamOutput(audioStreamOutput!, type: .audio, sampleHandlerQueue: DispatchQueue(label: "com.audiorecorder.audioqueue"))
            
            try await stream?.startCapture()
            
            isRecording = true
            startTime = Date()
            lastRecordingURL = audioFileURL
            errorMessage = nil
            
            timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                guard let self = self, let startTime = self.startTime else { return }
                Task { @MainActor in
                    self.recordingTime = Date().timeIntervalSince(startTime)
                }
            }
            
        } catch {
            errorMessage = "Failed to start recording: \(error.localizedDescription)"
        }
    }
    
    func stopRecording() async {
        timer?.invalidate()
        timer = nil
        
        if let stream = stream {
            do {
                try await stream.stopCapture()
            } catch {
                print("Error stopping stream: \(error)")
            }
        }
        
        audioStreamOutput = nil
        audioFile = nil
        stream = nil
        
        isRecording = false
        recordingTime = 0
    }
    
    func openRecordingFolder() {
        if let url = audioFileURL?.deletingLastPathComponent() {
            NSWorkspace.shared.open(url)
        }
    }
    
    func playRecording() {
        guard let url = lastRecordingURL else {
            errorMessage = "No recording available to play"
            return
        }
        
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.prepareToPlay()
            audioPlayer?.play()
            
            isPlaying = true
            playbackDuration = audioPlayer?.duration ?? 0
            playbackTime = 0
            
            playbackTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                guard let self = self, let player = self.audioPlayer else { return }
                Task { @MainActor in
                    self.playbackTime = player.currentTime
                    
                    if !player.isPlaying {
                        self.stopPlayback()
                    }
                }
            }
        } catch {
            errorMessage = "Failed to play recording: \(error.localizedDescription)"
        }
    }
    
    func pausePlayback() {
        audioPlayer?.pause()
        isPlaying = false
        playbackTimer?.invalidate()
        playbackTimer = nil
    }
    
    func resumePlayback() {
        audioPlayer?.play()
        isPlaying = true
        
        playbackTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, let player = self.audioPlayer else { return }
            Task { @MainActor in
                self.playbackTime = player.currentTime
                
                if !player.isPlaying {
                    self.stopPlayback()
                }
            }
        }
    }
    
    func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        isPlaying = false
        playbackTime = 0
        playbackTimer?.invalidate()
        playbackTimer = nil
    }
    
    func seekPlayback(to time: TimeInterval) {
        audioPlayer?.currentTime = time
        playbackTime = time
    }
}

class AudioStreamOutput: NSObject, SCStreamOutput {
    private let audioFile: AVAudioFile
    private let fileWriteQueue = DispatchQueue(label: "com.audiorecorder.filewrite")
    
    init(audioFile: AVAudioFile) {
        self.audioFile = audioFile
        super.init()
    }
    
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio else { return }
        
        fileWriteQueue.async { [weak self] in
            guard let self = self else { return }
            
            do {
                let audioBuffer = try self.createAudioBuffer(from: sampleBuffer)
                try self.audioFile.write(from: audioBuffer)
            } catch {
                print("Error processing audio: \(error)")
            }
        }
    }
    
    private func createAudioBuffer(from sampleBuffer: CMSampleBuffer) throws -> AVAudioPCMBuffer {
        guard let formatDescription = CMSampleBufferGetFormatDescription(sampleBuffer) else {
            throw NSError(domain: "AudioRecorder", code: -1, userInfo: [NSLocalizedDescriptionKey: "No format description"])
        }
        
        let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(formatDescription)!.pointee
        let frameCount = CMSampleBufferGetNumSamples(sampleBuffer)
        
        let format = AVAudioFormat(commonFormat: .pcmFormatFloat32,
                                  sampleRate: asbd.mSampleRate,
                                  channels: asbd.mChannelsPerFrame,
                                  interleaved: asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved == 0)!
        
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frameCount)) else {
            throw NSError(domain: "AudioRecorder", code: -2, userInfo: [NSLocalizedDescriptionKey: "Cannot create PCM buffer"])
        }
        
        buffer.frameLength = AVAudioFrameCount(frameCount)
        
        try CMSampleBufferCopyPCMDataIntoAudioBufferList(
            sampleBuffer,
            at: 0,
            frameCount: Int32(frameCount),
            into: buffer.mutableAudioBufferList
        )
        
        // Convert to file format if needed
        if buffer.format != self.audioFile.processingFormat {
            guard let converter = AVAudioConverter(from: buffer.format, to: self.audioFile.processingFormat) else {
                throw NSError(domain: "AudioRecorder", code: -3, userInfo: [NSLocalizedDescriptionKey: "Cannot create converter"])
            }
            
            guard let convertedBuffer = AVAudioPCMBuffer(pcmFormat: self.audioFile.processingFormat, 
                                                         frameCapacity: AVAudioFrameCount(frameCount)) else {
                throw NSError(domain: "AudioRecorder", code: -4, userInfo: [NSLocalizedDescriptionKey: "Cannot create converted buffer"])
            }
            
            var error: NSError?
            let inputBlock: AVAudioConverterInputBlock = { inNumPackets, outStatus in
                outStatus.pointee = .haveData
                return buffer
            }
            
            converter.convert(to: convertedBuffer, error: &error, withInputFrom: inputBlock)
            
            if let error = error {
                throw error
            }
            
            return convertedBuffer
        }
        
        return buffer
    }
}