import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import AVFoundation

class MediaPickerService: ObservableObject {
    @Published var selectedImage: UIImage?
    @Published var selectedVideoURL: URL?
    @Published var selectedFileURL: URL?
    
    func pickImage(from source: UIImagePickerController.SourceType) async -> UIImage? {
        return await withCheckedContinuation { continuation in
            let picker = UIImagePickerController()
            picker.sourceType = source
            picker.allowsEditing = false
            
            // Нужно использовать UIViewController для показа
            // Это будет обработано в View
            continuation.resume(returning: nil)
        }
    }
    
    func pickFile() async -> URL? {
        // Используется через UIDocumentPickerViewController
        return nil
    }
}

enum MediaType {
    case image
    case video
    case file
    case audio
}
