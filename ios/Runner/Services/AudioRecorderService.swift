import Foundation
import AVFoundation

class AudioRecorderService: NSObject, ObservableObject {
    @Published var isRecording = false
    @Published var recordingDuration: TimeInterval = 0
    
    private var audioRecorder: AVAudioRecorder?
    private var recordingTimer: Timer?
    private var recordingURL: URL?
    private var recordingCompletion: ((URL?) -> Void)?
    
    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }
    
    func startRecording() async throws -> URL {
        guard await requestPermission() else {
            throw NSError(domain: "AudioRecorder", code: 1, userInfo: [NSLocalizedDescriptionKey: "Нет доступа к микрофону"])
        }
        
        // Настраиваем аудио сессию перед записью
        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .default, options: [])
            try audioSession.setActive(true)
        } catch {
            print("AudioRecorderService: Error setting audio session: \(error)")
        }
        
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let audioFilename = documentsPath.appendingPathComponent("audio_\(Date().timeIntervalSince1970).m4a")
        
        // Удаляем файл если он существует
        if FileManager.default.fileExists(atPath: audioFilename.path) {
            try? FileManager.default.removeItem(at: audioFilename)
        }
        
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 1, // Используем моно для меньшего размера файла
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue, // Среднее качество для быстрой записи
            AVEncoderBitRateKey: 64000 // Фиксированный битрейт для стабильности
        ]
        
        audioRecorder = try AVAudioRecorder(url: audioFilename, settings: settings)
        audioRecorder?.delegate = self
        audioRecorder?.prepareToRecord() // Подготавливаем запись
        
        await MainActor.run {
            recordingURL = audioFilename
            isRecording = true
            recordingDuration = 0
            
            // Создаем таймер на главном потоке
            recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] timer in
                guard let self = self, self.isRecording else {
                    timer.invalidate()
                    return
                }
                self.recordingDuration += 0.1
            }
            RunLoop.current.add(recordingTimer!, forMode: .common)
        }
        
        // Запускаем запись
        let started = audioRecorder?.record() ?? false
        if !started {
            throw NSError(domain: "AudioRecorder", code: 2, userInfo: [NSLocalizedDescriptionKey: "Не удалось начать запись"])
        }
        
        print("AudioRecorderService: Recording started to \(audioFilename.path)")
        
        return audioFilename
    }
    
    func stopRecording(completion: @escaping (URL?) -> Void) {
        guard let recorder = audioRecorder else {
            completion(nil)
            return
        }
        
        let url = recordingURL
        recordingCompletion = completion
        
        // Убеждаемся, что запись активна перед остановкой
        guard recorder.isRecording else {
            print("AudioRecorderService: Recorder is not recording")
            completion(nil)
            return
        }
        
        // Останавливаем запись
        recorder.stop()
        
        // Принудительно завершаем аудио сессию
        do {
            try AVAudioSession.sharedInstance().setActive(false)
        } catch {
            print("AudioRecorderService: Error deactivating audio session: \(error)")
        }
        
        Task { @MainActor in
            recordingTimer?.invalidate()
            recordingTimer = nil
            isRecording = false
        }
        
        // URL будет возвращен через delegate когда запись завершится
    }
    
    func cancelRecording() {
        let url = recordingURL
        stopRecording { _ in
            // Просто отменяем запись, не отправляем файл
        }
        if let url = url {
            try? FileManager.default.removeItem(at: url)
        }
    }
}

extension AudioRecorderService: AVAudioRecorderDelegate {
    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        print("AudioRecorderService: audioRecorderDidFinishRecording called, successfully: \(flag)")
        
        Task { @MainActor in
            isRecording = false
            recordingTimer?.invalidate()
            recordingTimer = nil
            
            // Возвращаем URL через completion когда запись завершена
            let url = recordingURL
            recordingURL = nil
            
            if flag, let finalUrl = url {
                // Ждем немного, чтобы файл точно был записан на диск
                try? await Task.sleep(nanoseconds: 300_000_000) // 0.3 секунды
                
                // Проверяем что файл действительно записан
                if FileManager.default.fileExists(atPath: finalUrl.path) {
                    // Проверяем размер файла несколько раз с задержкой
                    var fileSize: Int64 = 0
                    var attempts = 0
                    
                    while attempts < 10 { // Увеличиваем количество попыток
                        if let attributes = try? FileManager.default.attributesOfItem(atPath: finalUrl.path),
                           let size = attributes[.size] as? Int64 {
                            fileSize = size
                            print("AudioRecorderService: Attempt \(attempts + 1) - File size: \(fileSize) bytes")
                            
                            // Принимаем файл даже если он маленький (для коротких записей)
                            if fileSize > 0 {
                                // Файл существует и имеет данные, можно отправлять
                                break
                            }
                        }
                        
                        attempts += 1
                        if attempts < 10 {
                            // Ждем еще немного
                            try? await Task.sleep(nanoseconds: 200_000_000) // 0.2 секунды
                        }
                    }
                    
                    if fileSize > 0 {
                        print("AudioRecorderService: Recording finished successfully, file size: \(fileSize) bytes")
                        recordingCompletion?(finalUrl)
                    } else {
                        print("AudioRecorderService: Recording finished but file is empty (\(fileSize) bytes)")
                        recordingCompletion?(nil)
                    }
                } else {
                    print("AudioRecorderService: Recording finished but file doesn't exist")
                    recordingCompletion?(nil)
                }
            } else {
                print("AudioRecorderService: Recording failed or was cancelled (flag: \(flag))")
                recordingCompletion?(nil)
            }
            
            recordingCompletion = nil
        }
    }
}
