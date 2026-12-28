import AVFoundation
import CoreAudio

private func defaultInput() -> AudioDeviceID {
  var device = AudioDeviceID(kAudioObjectUnknown)
  var size = UInt32(MemoryLayout.size(ofValue: device))
  var address = AudioObjectPropertyAddress(
    mSelector: kAudioHardwarePropertyDefaultInputDevice,
    mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
  guard
    AudioObjectGetPropertyData(
      AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr
  else { return kAudioObjectUnknown }
  return device
}

private let permissionError = "Allow anywhere-input in Privacy & Security → Microphone."
private let interrupted =
  "Microphone changed or disconnected. Check Sound → Input and record again."

final class AudioCapture {
  static func requestPermission(_ completion: @escaping (String?) -> Void) {
    AVCaptureDevice.requestAccess(for: .audio) { allowed in
      DispatchQueue.main.async { completion(allowed ? nil : permissionError) }
    }
  }

  static let minutes = 5
  static let rate = 16000
  static let frameLimit = rate * minutes * 60
  static func expired(_ seconds: Double) -> Bool { seconds >= Double(minutes * 60) }
  private var start = 0.0, heard = 0.0
  private var frames = 0
  private var device = AudioDeviceID(kAudioObjectUnknown)
  private var engine: AVAudioEngine?
  private var timer: Timer?

  func startCapture(
    onSamples: @escaping (UnsafePointer<Float>, Int32) -> Void, onEnd: @escaping (String?) -> Void
  ) -> String? {
    device = defaultInput()
    guard device != kAudioObjectUnknown else {
      return interrupted
    }
    let audio = AVAudioEngine()
    let input = audio.inputNode
    let format = input.outputFormat(forBus: 0)
    guard format.sampleRate > 0, format.channelCount > 0,
      let mono = AVAudioFormat(standardFormatWithSampleRate: Double(Self.rate), channels: 1),
      let converter = AVAudioConverter(from: format, to: mono)
    else {
      return "No usable microphone. Check Sound → Input."
    }
    engine = audio
    input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
      let size =
        AVAudioFrameCount(ceil(Double(buffer.frameLength) * mono.sampleRate / format.sampleRate))
        + 64
      let output = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: size)!
      var supplied = false
      let status = converter.convert(to: output, error: nil) { _, flag in
        if supplied {
          flag.pointee = .noDataNow
          return nil
        }
        supplied = true
        flag.pointee = .haveData
        return buffer
      }
      DispatchQueue.main.async {
        guard let self, self.engine != nil else { return }
        guard status != .error else {
          onEnd("Microphone conversion failed. Record again.")
          return
        }
        let n = min(Int(output.frameLength), Self.frameLimit - self.frames)
        if n > 0 {
          onSamples(output.floatChannelData![0], Int32(n))
          self.frames += n
          self.heard = clock()
        }
        if self.frames == Self.frameLimit { onEnd(nil) }
      }
    }
    do { try audio.start() } catch {
      stop()
      return "Microphone failed. " + error.localizedDescription
    }
    start = clock()
    heard = start

    timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
      guard let self, self.engine != nil else { return }
      if let issue = self.captureIssue() {
        onEnd(issue)
      } else if Self.expired(clock() - self.start) {
        onEnd(nil)
      }
    }
    RunLoop.main.add(timer!, forMode: .common)
    return nil
  }
  func stop() {
    timer?.invalidate()
    timer = nil
    engine?.inputNode.removeTap(onBus: 0)
    engine?.stop()
    engine = nil
  }
  func captureIssue() -> String? {
    guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
      return permissionError
    }
    guard engine?.isRunning == true, clock() - heard <= 2, defaultInput() == device else {
      return interrupted
    }
    return nil
  }
}
