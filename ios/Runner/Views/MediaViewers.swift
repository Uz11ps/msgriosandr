import SwiftUI
import AVKit
import PDFKit

// Просмотрщик изображений с зумом
struct ImageViewer: View {
    let imageURL: URL
    @Environment(\.dismiss) var dismiss
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            AsyncImage(url: imageURL) { phase in
                switch phase {
                case .empty:
                    ProgressView()
                        .tint(.white)
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .scaleEffect(scale)
                        .offset(offset)
                        .gesture(
                            MagnificationGesture()
                                .onChanged { value in
                                    scale = lastScale * value
                                }
                                .onEnded { _ in
                                    lastScale = scale
                                    if scale < 1.0 {
                                        withAnimation {
                                            scale = 1.0
                                            lastScale = 1.0
                                            offset = .zero
                                            lastOffset = .zero
                                        }
                                    }
                                }
                        )
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    offset = CGSize(
                                        width: lastOffset.width + value.translation.width,
                                        height: lastOffset.height + value.translation.height
                                    )
                                }
                                .onEnded { _ in
                                    lastOffset = offset
                                }
                        )
                case .failure:
                    VStack {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundColor(.white)
                        Text("Ошибка загрузки изображения")
                            .foregroundColor(.white)
                    }
                @unknown default:
                    EmptyView()
                }
            }
            
            VStack {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title)
                            .foregroundColor(.white)
                            .background(Color.black.opacity(0.5))
                            .clipShape(Circle())
                    }
                    .padding()
                    
                    Spacer()
                }
                
                Spacer()
            }
        }
    }
}

// Просмотрщик видео
struct VideoPlayerView: View {
    let videoURL: URL
    @Environment(\.dismiss) var dismiss
    @State private var player: AVPlayer?
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            if let player = player {
                VideoPlayer(player: player)
                    .onAppear {
                        player.play()
                    }
                    .onDisappear {
                        player.pause()
                    }
            } else {
                ProgressView()
                    .tint(.white)
            }
            
            VStack {
                HStack {
                    Button {
                        player?.pause()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title)
                            .foregroundColor(.white)
                            .background(Color.black.opacity(0.5))
                            .clipShape(Circle())
                    }
                    .padding()
                    
                    Spacer()
                }
                
                Spacer()
            }
        }
        .onAppear {
            player = AVPlayer(url: videoURL)
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }
}

// Просмотрщик PDF
struct PDFViewer: View {
    let pdfURL: URL
    @Environment(\.dismiss) var dismiss
    @State private var pdfDocument: PDFDocument?
    
    var body: some View {
        NavigationView {
            ZStack {
                if let pdfDocument = pdfDocument {
                    PDFKitView(document: pdfDocument)
                } else {
                    ProgressView("Загрузка PDF...")
                }
            }
            .navigationTitle("PDF")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Закрыть") {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            loadPDF()
        }
    }
    
    private func loadPDF() {
        Task {
            do {
                let data = try Data(contentsOf: pdfURL)
                await MainActor.run {
                    pdfDocument = PDFDocument(data: data)
                }
            } catch {
                print("Error loading PDF: \(error)")
            }
        }
    }
}

struct PDFKitView: UIViewRepresentable {
    let document: PDFDocument
    
    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.document = document
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        return pdfView
    }
    
    func updateUIView(_ pdfView: PDFView, context: Context) {
        pdfView.document = document
    }
}

// Просмотрщик аудио
struct AudioPlayerView: View {
    let audioURL: URL
    @Environment(\.dismiss) var dismiss
    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var currentTime: TimeInterval = 0
    @State private var duration: TimeInterval = 0
    @State private var timeObserver: Any?
    
    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Button {
                    player?.pause()
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title)
                }
                Spacer()
            }
            .padding()
            
            Spacer()
            
            Image(systemName: "waveform")
                .font(.system(size: 80))
                .foregroundColor(.blue)
            
            Text(formatTime(currentTime))
                .font(.title2)
                .monospacedDigit()
            
            Slider(value: Binding(
                get: { currentTime },
                set: { newValue in
                    currentTime = newValue
                    player?.seek(to: CMTime(seconds: newValue, preferredTimescale: 600))
                }
            ), in: 0...max(duration, 1))
            
            Text(formatTime(duration))
                .font(.caption)
                .foregroundColor(.secondary)
                .monospacedDigit()
            
            HStack(spacing: 40) {
                Button {
                    if let player = player {
                        let newTime = max(0, currentTime - 10)
                        player.seek(to: CMTime(seconds: newTime, preferredTimescale: 600))
                    }
                } label: {
                    Image(systemName: "gobackward.10")
                        .font(.title)
                }
                
                Button {
                    if isPlaying {
                        player?.pause()
                    } else {
                        player?.play()
                    }
                    isPlaying.toggle()
                } label: {
                    Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 60))
                }
                
                Button {
                    if let player = player {
                        let newTime = min(duration, currentTime + 10)
                        player.seek(to: CMTime(seconds: newTime, preferredTimescale: 600))
                    }
                } label: {
                    Image(systemName: "goforward.10")
                        .font(.title)
                }
            }
            
            Spacer()
        }
        .padding()
        .onAppear {
            setupPlayer()
        }
        .onDisappear {
            cleanup()
        }
    }
    
    private func setupPlayer() {
        player = AVPlayer(url: audioURL)
        
        // Увеличиваем громкость в 2 раза
        let systemVolume = AVAudioSession.sharedInstance().outputVolume
        player?.volume = min(1.0, systemVolume * 2.0)
        if systemVolume < 0.5 {
            player?.volume = 1.0
        }
        
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Error setting audio session: \(error)")
        }
        
        player?.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main) { [weak player] time in
            currentTime = time.seconds
            if let duration = player?.currentItem?.duration.seconds, duration.isFinite {
                self.duration = duration
            }
        }
        
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player?.currentItem,
            queue: .main
        ) { _ in
            isPlaying = false
            currentTime = 0
            player?.seek(to: .zero)
        }
    }
    
    private func cleanup() {
        player?.pause()
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
        }
        player = nil
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// Просмотрщик файлов
struct FileViewer: View {
    let fileURL: URL
    let fileName: String
    @Environment(\.dismiss) var dismiss
    @State private var fileData: Data?
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    if let errorMessage = errorMessage {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .padding()
                    } else if let fileData = fileData {
                        if fileName.lowercased().hasSuffix(".pdf") {
                            if let pdfDocument = PDFDocument(data: fileData) {
                                PDFKitView(document: pdfDocument)
                                    .frame(height: UIScreen.main.bounds.height * 0.8)
                            } else {
                                Text("Не удалось загрузить PDF")
                            }
                        } else if let text = String(data: fileData, encoding: .utf8) {
                            Text(text)
                                .font(.system(.body, design: .monospaced))
                                .padding()
                        } else {
                            VStack {
                                Image(systemName: "doc.fill")
                                    .font(.system(size: 60))
                                Text(fileName)
                                Text("Размер: \(formatFileSize(fileData.count))")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding()
                        }
                    } else {
                        ProgressView("Загрузка файла...")
                    }
                }
                .padding()
            }
            .navigationTitle(fileName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Закрыть") {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            loadFile()
        }
    }
    
    private func loadFile() {
        Task {
            do {
                let data = try Data(contentsOf: fileURL)
                await MainActor.run {
                    fileData = data
                }
            } catch {
                await MainActor.run {
                    errorMessage = "Ошибка загрузки файла: \(error.localizedDescription)"
                }
            }
        }
    }
    
    private func formatFileSize(_ bytes: Int) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }
}
