import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers

struct EditView: View {
    var fileURL: URL
    @Binding var isPresented: Bool

    @State private var originalCIImage: CIImage?
    @State private var previewImage: NSImage?
    
    @State private var brightness: Double = 0.0
    @State private var contrast: Double = 1.0
    @State private var saturation: Double = 1.0
    
    let context = CIContext()

    var body: some View {
        VStack(spacing: 20) {
            Text("Görseli Düzenle")
                .font(.headline)
                .padding(.top)

            // Canlı Önizleme Alanı
            if let img = previewImage {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 280)
                    .cornerRadius(8)
                    .shadow(radius: 3)
                    .padding(.horizontal)
            }

            // CoreImage Kontrol Paneli
            VStack(spacing: 16) {
                HStack {
                    Text("Parlaklık").frame(width: 80, alignment: .leading)
                    Slider(value: $brightness, in: -0.5...0.5)
                        .onChange(of: brightness) { _ in applyFilters() }
                }
                HStack {
                    Text("Kontrast").frame(width: 80, alignment: .leading)
                    Slider(value: $contrast, in: 0.5...2.0)
                        .onChange(of: contrast) { _ in applyFilters() }
                }
                HStack {
                    Text("Doygunluk").frame(width: 80, alignment: .leading)
                    Slider(value: $saturation, in: 0.0...2.0)
                        .onChange(of: saturation) { _ in applyFilters() }
                }
                
                Button("Sıfırla") {
                    brightness = 0.0
                    contrast = 1.0
                    saturation = 1.0
                    applyFilters()
                }
                .font(.caption)
                .buttonStyle(.plain)
                .foregroundColor(.purple)
            }
            .padding(24)
            .background(Color.black.opacity(0.05))
            .cornerRadius(12)
            .padding(.horizontal)

            // Aksiyon Butonları
            HStack(spacing: 16) {
                Button("İptal") {
                    isPresented = false
                }
                .keyboardShortcut(.escape, modifiers: [])

                Button("Değişiklikleri Kaydet") {
                    saveEditedImage()
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
            }
            .padding(.bottom)
        }
        .frame(width: 450, height: 580)
        .onAppear {
            loadImage()
        }
    }

    // Görseli CoreImage (CIImage) formatında belleğe al
    private func loadImage() {
        guard let nsImage = NSImage(contentsOf: fileURL),
              let tiffData = nsImage.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let ciImage = CIImage(bitmapImageRep: bitmap) else { return }
        
        self.originalCIImage = ciImage
        self.previewImage = nsImage
    }

    // Kaydırıcılar değiştikçe filtreleri gerçek zamanlı uygula
    private func applyFilters() {
        guard let beginImage = originalCIImage else { return }
        
        let filter = CIFilter.colorControls()
        filter.inputImage = beginImage
        filter.brightness = Float(brightness)
        filter.contrast = Float(contrast)
        filter.saturation = Float(saturation)
        
        guard let outputImage = filter.outputImage,
              let cgimg = context.createCGImage(outputImage, from: outputImage.extent) else { return }
        
        self.previewImage = NSImage(cgImage: cgimg, size: NSSize(width: outputImage.extent.width, height: outputImage.extent.height))
    }

    // İşlenmiş görseli masaüstüne kaydet
    private func saveEditedImage() {
        guard let img = previewImage,
              let tiffData = img.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let jpegData = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 1.0]) else { return }

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.jpeg]
        savePanel.nameFieldStringValue = fileURL.deletingPathExtension().lastPathComponent + "_Edited.jpg"

        savePanel.begin { response in
            if response == .OK, let url = savePanel.url {
                try? jpegData.write(to: url)
                isPresented = false
            }
        }
    }
}

