import SwiftUI
import UniformTypeIdentifiers

struct CompressView: View {
    var fileURL: URL
    @Binding var isPresented: Bool

    @State private var originalImage: NSImage?
    @State private var previewImage: NSImage? // YENİ: Canlı kalite kaybını gösterecek görsel
    @State private var quality: Double = 0.8
    @State private var originalSizeText: String = ""
    @State private var newSizeText: String = "Hesaplanıyor..."
    @State private var compressedData: Data?

    var body: some View {
        VStack(spacing: 20) {
            Text("Görseli Sıkıştır")
                .font(.headline)
                .padding(.top)

            // YENİ: Sıkıştırılmış görselin canlı önizlemesi
            if let img = previewImage ?? originalImage {
                ZStack(alignment: .topTrailing) {
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 250)
                        .cornerRadius(8)
                        .shadow(radius: 3)
                    
                    // Önizleme Etiketi
                    Text("Canlı Önizleme")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 6))
                        .padding(8)
                }
                .padding(.horizontal)
            }

            // Kontrol Paneli ve Boyut Bilgileri
            VStack(spacing: 16) {
                // Kalite Kaydırıcısı
                VStack(spacing: 8) {
                    Text("Sıkıştırma Oranı: %\(Int(quality * 100))")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    HStack {
                        Text("Düşük").font(.caption).foregroundColor(.secondary)
                        // Daha hassas kalite ayarı için step 0.01 yapıldı
                        Slider(value: $quality, in: 0.01...1.0, step: 0.01)
                            .onChange(of: quality) { _ in
                                calculateNewSize()
                            }
                        Text("Yüksek").font(.caption).foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 30)

                Divider()

                // Boyut Karşılaştırması
                HStack(spacing: 50) {
                    VStack(spacing: 4) {
                        Text("Orijinal Boyut").font(.caption).foregroundColor(.secondary)
                        Text(originalSizeText).font(.headline)
                    }
                    
                    Image(systemName: "arrow.right")
                        .foregroundColor(.secondary)
                    
                    VStack(spacing: 4) {
                        Text("Yeni Boyut").font(.caption).foregroundColor(.secondary)
                        Text(newSizeText)
                            .font(.headline)
                            .foregroundColor(compressedData != nil ? .green : .secondary)
                    }
                }
            }
            .padding(.vertical, 16)
            .background(Color.black.opacity(0.05))
            .cornerRadius(12)
            .padding(.horizontal)

            // Aksiyon Butonları
            HStack(spacing: 16) {
                Button("İptal") {
                    isPresented = false
                }
                .keyboardShortcut(.escape, modifiers: [])

                Button("Sıkıştır ve Kaydet") {
                    saveCompressedImage()
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
                .disabled(compressedData == nil)
            }
            .padding(.bottom)
        }
        .frame(width: 450, height: 520)
        .onAppear {
            loadInitialData()
        }
    }

    private func loadInitialData() {
        originalImage = NSImage(contentsOf: fileURL)
        
        do {
            let resources = try fileURL.resourceValues(forKeys: [.fileSizeKey])
            if let fileSize = resources.fileSize {
                originalSizeText = formatBytes(fileSize)
            }
        } catch {
            originalSizeText = "Bilinmiyor"
        }
        
        calculateNewSize()
    }

    // YENİ: Slider değiştikçe sıkıştırılmış veriden ekrana yeni görsel çizer
    private func calculateNewSize() {
        guard let img = originalImage,
              let tiffData = img.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffData) else { return }

        if let jpegData = bitmapImage.representation(using: .jpeg, properties: [.compressionFactor: quality]) {
            self.compressedData = jpegData
            self.newSizeText = formatBytes(jpegData.count)
            
            // Hesaplanan bu düşük kaliteli veriyi önizleme için tekrar NSImage'e çevirir
            self.previewImage = NSImage(data: jpegData)
        }
    }

    private func formatBytes(_ bytes: Int) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: Int64(bytes))
    }

    private func saveCompressedImage() {
        guard let data = compressedData else { return }

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.jpeg]
        savePanel.nameFieldStringValue = fileURL.deletingPathExtension().lastPathComponent + "_Compressed.jpg"

        savePanel.begin { response in
            if response == .OK, let url = savePanel.url {
                try? data.write(to: url)
                isPresented = false
            }
        }
    }
}

