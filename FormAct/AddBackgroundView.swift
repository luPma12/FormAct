import SwiftUI
import UniformTypeIdentifiers

struct AddBackgroundView: View {
    var fileURL: URL
    @Binding var isPresented: Bool

    @State private var originalImage: NSImage?
    @State private var padding: CGFloat = 80.0
    @State private var cornerRadius: CGFloat = 20.0
    @State private var shadowRadius: CGFloat = 15.0
    @State private var selectedColor: Color = .orange

    // Kaydedilecek ve önizlenecek asıl tasarım katmanı
    private var renderCanvas: some View {
        ZStack {
            selectedColor
            
            if let img = originalImage {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFit()
                    .cornerRadius(cornerRadius)
                    .shadow(color: .black.opacity(shadowRadius > 0 ? 0.4 : 0.0), radius: shadowRadius, x: 0, y: shadowRadius * 0.5)
                    .padding(padding)
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Üst Kısım: Önizleme Alanı
            ZStack {
                Color.black.opacity(0.8) // Arka planla kontrast yaratması için koyu zemin
                
                renderCanvas
                    .aspectRatio(contentMode: .fit)
                    .padding(20)
            }
            .frame(height: 350)

            // Alt Kısım: Kontrol Paneli
            VStack(spacing: 20) {
                
                // Ayar Çubukları ve YENİ Renk Seçici (ColorPicker)
                VStack(spacing: 16) {
                    HStack {
                        Text("Arka Plan").frame(width: 80, alignment: .leading)
                        
                        // Sınırsız RGB ve Renk Skalası sunan araç
                        ColorPicker("Renk Seç", selection: $selectedColor, supportsOpacity: false)
                            .labelsHidden() // Sadece renk kutucuğunu gösterir
                        
                        Spacer()
                    }
                    
                    HStack {
                        Text("Boşluk").frame(width: 80, alignment: .leading)
                        Slider(value: $padding, in: 0...200)
                        Text("\(Int(padding))").frame(width: 40, alignment: .trailing)
                    }
                    HStack {
                        Text("Köşeler").frame(width: 80, alignment: .leading)
                        Slider(value: $cornerRadius, in: 0...100)
                        Text("\(Int(cornerRadius))").frame(width: 40, alignment: .trailing)
                    }
                    HStack {
                        Text("Gölge").frame(width: 80, alignment: .leading)
                        Slider(value: $shadowRadius, in: 0...50)
                        Text("\(Int(shadowRadius))").frame(width: 40, alignment: .trailing)
                    }
                }
                .padding(.horizontal, 24)

                // Aksiyon Butonları
                HStack(spacing: 16) {
                    Button("İptal") {
                        isPresented = false
                    }
                    .keyboardShortcut(.escape, modifiers: [])

                    Button("Arka Planla Kaydet") {
                        saveImageWithBackground()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.purple)
                }
                .padding(.top, 10)
            }
            .padding(.vertical, 24)
            .background(Color(NSColor.windowBackgroundColor))
        }
        .frame(width: 500, height: 600)
        .onAppear {
            originalImage = NSImage(contentsOf: fileURL)
        }
    }

    // ImageRenderer ile yüksek çözünürlüklü kayıt fonksiyonu
    @MainActor
    private func saveImageWithBackground() {
        guard let img = originalImage else { return }

        // Görsel kalitesini düşürmemek için export boyutunu orijinal görselin piksel sayısına göre hesapla
        let targetSize = CGSize(width: img.size.width + (padding * 2), height: img.size.height + (padding * 2))
        
        let renderer = ImageRenderer(content: renderCanvas.frame(width: targetSize.width, height: targetSize.height))
        renderer.scale = 1.0 // Ölçeklemeyi birebir tut

        guard let cgImage = renderer.cgImage else { return }
        let finalImage = NSImage(cgImage: cgImage, size: targetSize)

        guard let tiffData = finalImage.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffData),
              let pngData = bitmapImage.representation(using: .png, properties: [:]) else { return }

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.png]
        savePanel.nameFieldStringValue = fileURL.deletingPathExtension().lastPathComponent + "_Background.png"

        savePanel.begin { response in
            if response == .OK, let url = savePanel.url {
                try? pngData.write(to: url)
                isPresented = false
            }
        }
    }
}

