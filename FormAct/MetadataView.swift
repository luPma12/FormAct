import SwiftUI
import UniformTypeIdentifiers
import ImageIO

struct MetadataView: View {
    var fileURL: URL
    @Binding var isPresented: Bool

    @State private var metadataText: String = "Meta veriler okunuyor..."

    var body: some View {
        VStack(spacing: 20) {
            Text("Görsel Bilgileri (EXIF, GPS, Kamera)")
                .font(.headline)
                .padding(.top)

            // Okunan verileri gösterecek kaydırılabilir alan
            ScrollView {
                Text(metadataText)
                    .font(.system(.footnote, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .background(Color.black.opacity(0.05))
            .cornerRadius(8)
            .padding(.horizontal)

            // Aksiyon Butonları
            HStack(spacing: 16) {
                Button("İptal") {
                    isPresented = false
                }
                .keyboardShortcut(.escape, modifiers: [])

                Button("Meta Verileri Temizle ve Kaydet") {
                    stripMetadataAndSave()
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
            }
            .padding(.bottom)
        }
        .frame(width: 500, height: 500)
        .onAppear {
            loadMetadata()
        }
    }

    // Görselin içine gömülü sözlük (dictionary) verilerini ImageIO ile okur
    private func loadMetadata() {
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] else {
            metadataText = "Bu görselde okunabilir meta veri bulunamadı."
            return
        }
        
        // HATA ÇÖZÜMÜ: JSONSerialization yerine güvenli String iterasyonu kullanıyoruz
        var formattedText = ""
        for (key, value) in properties {
            formattedText += "--- \(key) ---\n\(String(describing: value))\n\n"
        }
        
        metadataText = formattedText.isEmpty ? "Veri bulunamadı." : formattedText
    }

    // Görseli saf piksel verisine çevirip EXIF/GPS bağlarından kopararak kaydeder
    private func stripMetadataAndSave() {
        guard let nsImage = NSImage(contentsOf: fileURL),
              let tiffData = nsImage.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let cleanJpgData = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 1.0]) else { return }

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.jpeg]
        savePanel.nameFieldStringValue = fileURL.deletingPathExtension().lastPathComponent + "_Cleaned.jpg"

        savePanel.begin { response in
            if response == .OK, let url = savePanel.url {
                try? cleanJpgData.write(to: url)
                isPresented = false
            }
        }
    }
}

