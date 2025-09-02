import SwiftUI
import AVFoundation

struct WaveformView: View {
    let audioURL: URL?
    let currentTime: TimeInterval
    let duration: TimeInterval
    @State private var samples: [Float] = []
    @State private var isProcessing = false
    
    private let numberOfSamples = 100
    private let barWidth: CGFloat = 3
    private let barSpacing: CGFloat = 2
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Background
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.gray.opacity(0.1))
                
                if isProcessing {
                    HStack {
                        Spacer()
                        ProgressView()
                            .scaleEffect(0.8)
                        Spacer()
                    }
                } else if !samples.isEmpty {
                    // Waveform bars
                    HStack(spacing: barSpacing) {
                        ForEach(0..<samples.count, id: \.self) { index in
                            WaveformBar(
                                amplitude: CGFloat(samples[index]),
                                isPlayed: isBarPlayed(index: index),
                                height: geometry.size.height
                            )
                        }
                    }
                    .padding(.horizontal, 10)
                    
                    // Playhead
                    if duration > 0 {
                        Rectangle()
                            .fill(Color.blue)
                            .frame(width: 2)
                            .offset(x: playheadOffset(in: geometry.size.width))
                    }
                }
            }
        }
        .frame(height: 60)
        .onAppear {
            if audioURL != nil {
                Task {
                    await loadWaveform()
                }
            }
        }
        .onChange(of: audioURL) { _ in
            Task {
                await loadWaveform()
            }
        }
    }
    
    private func isBarPlayed(index: Int) -> Bool {
        guard duration > 0, samples.count > 0 else { return false }
        let barProgress = Double(index) / Double(samples.count)
        let currentProgress = currentTime / duration
        return barProgress <= currentProgress
    }
    
    private func playheadOffset(in width: CGFloat) -> CGFloat {
        guard duration > 0 else { return 0 }
        let progress = currentTime / duration
        return width * CGFloat(progress)
    }
    
    @MainActor
    private func loadWaveform() async {
        guard let url = audioURL else { return }
        
        isProcessing = true
        samples = []
        
        do {
            let file = try AVAudioFile(forReading: url)
            let format = file.processingFormat
            let frameCount = UInt32(file.length)
            
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
                isProcessing = false
                return
            }
            
            try file.read(into: buffer)
            
            guard let floatData = buffer.floatChannelData else {
                isProcessing = false
                return
            }
            
            let channelData = floatData[0]
            let sampleCount = Int(buffer.frameLength)
            
            // Downsample to numberOfSamples
            let samplesPerPixel = sampleCount / numberOfSamples
            var processedSamples: [Float] = []
            
            for i in 0..<numberOfSamples {
                let startIndex = i * samplesPerPixel
                let endIndex = min(startIndex + samplesPerPixel, sampleCount)
                
                var maxAmplitude: Float = 0
                for j in startIndex..<endIndex {
                    let amplitude = abs(channelData[j])
                    if amplitude > maxAmplitude {
                        maxAmplitude = amplitude
                    }
                }
                
                processedSamples.append(maxAmplitude)
            }
            
            // Normalize
            if let maxSample = processedSamples.max(), maxSample > 0 {
                processedSamples = processedSamples.map { $0 / maxSample }
            }
            
            samples = processedSamples
            isProcessing = false
            
        } catch {
            print("Error loading waveform: \(error)")
            isProcessing = false
        }
    }
}

struct WaveformBar: View {
    let amplitude: CGFloat
    let isPlayed: Bool
    let height: CGFloat
    
    var body: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(isPlayed ? Color.blue : Color.gray.opacity(0.5))
            .frame(width: 3, height: max(4, amplitude * height * 0.8))
    }
}

struct LiveWaveformView: View {
    let isRecording: Bool
    @State private var amplitudes: [CGFloat] = Array(repeating: 0.1, count: 50)
    @State private var timer: Timer?
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.gray.opacity(0.1))
                
                HStack(spacing: 2) {
                    ForEach(0..<amplitudes.count, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 1)
                            .fill(Color.red.opacity(0.8))
                            .frame(width: 3, height: amplitudes[index] * geometry.size.height)
                            .animation(.easeInOut(duration: 0.1), value: amplitudes[index])
                    }
                }
                .padding(.horizontal, 10)
            }
        }
        .frame(height: 60)
        .onAppear {
            startAnimating()
        }
        .onDisappear {
            stopAnimating()
        }
        .onChange(of: isRecording) { newValue in
            if newValue {
                startAnimating()
            } else {
                stopAnimating()
            }
        }
    }
    
    private func startAnimating() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            // Generate random amplitudes to simulate recording
            var newAmplitudes = amplitudes
            newAmplitudes.removeFirst()
            let newAmplitude = CGFloat.random(in: 0.1...0.9)
            newAmplitudes.append(newAmplitude)
            amplitudes = newAmplitudes
        }
    }
    
    private func stopAnimating() {
        timer?.invalidate()
        timer = nil
        // Reset to flat line
        withAnimation(.easeOut(duration: 0.3)) {
            amplitudes = Array(repeating: 0.1, count: 50)
        }
    }
}