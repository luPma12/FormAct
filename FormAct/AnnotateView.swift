import SwiftUI
import UniformTypeIdentifiers

// Çizgi Veri Modeli
struct AnnotationLine: Identifiable {
    let id = UUID()
    var points: [CGPoint] // 0.0 ile 1.0 arası orantısal koordinatlar
    var color: Color
    var lineWidth: CGFloat
}

struct AnnotateView: View {
    var fileURL: URL
    @Binding var isPresented: Bool

    @State private var originalImage: NSImage?
    @State private var lines: [AnnotationLine] = []
    @State private var currentLinePoints: [CGPoint] = []
    
    // YENİ: Varsayılan renk kırmızı olarak başlıyor ama artık ColorPicker'a bağlı
    @State private var selectedColor: Color = .red
    @State private var selectedLineWidth: CGFloat = 4.0

    // Ana çizim motoru (Hem ekranda gösterirken hem arka planda kaydederken kullanılır)
    private func drawingCanvas(size: CGSize) -> some View {
        Canvas { context, canvasSize in
            // 1. Önceden çizilmiş tüm çizgileri çiz
            for line in lines {
                var path = Path()
                let scaledPoints = line.points.map { CGPoint(x: $0.x * canvasSize.width, y: $0.y * canvasSize.height) }
                if !scaledPoints.isEmpty {
                    path.move(to: scaledPoints.first!)
                    path.addLines(scaledPoints)
                    context.stroke(path, with: .color(line.color), style: StrokeStyle(lineWidth: line.lineWidth, lineCap: .round, lineJoin: .round))
                }
            }
            // 2. Farenin basılı olduğu (şu an çizilmekte olan) güncel çizgiyi çiz
            if !currentLinePoints.isEmpty {
                var path = Path()
                let scaledPoints = currentLinePoints.map { CGPoint(x: $0.x * canvasSize.width, y: $0.y * canvasSize.height) }
                path.move(to: scaledPoints.first!)
                path.addLines(scaledPoints)
                context.stroke(path, with: .color(selectedColor), style: StrokeStyle(lineWidth: selectedLineWidth, lineCap: .round, lineJoin: .round))
            }
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            Text("Görsel Üzerine Çizim Yap")
                .font(.headline)
                .padding(.top)

            if let img = originalImage {
                // Görsel ve Üzerindeki Şeffaf Çizim Katmanı
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .overlay(
                        GeometryReader { geo in
                            drawingCanvas(size: geo.size)
                                .contentShape(Rectangle()) // Tüm alanı fırça darbesine duyarlı yap
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { value in
                                            // Farenin konumunu görselin boyutuna bölerek 0-1 arası orantısal değere dönüştür
                                            let normX = value.location.x / geo.size.width
                                            let normY = value.location.y / geo.size.height
                                            
                                            // Çizimin görsel dışına taşmasını engelle
                                            let clampedX = max(0, min(1, normX))
                                            let clampedY = max(0, min(1, normY))
                                            currentLinePoints.append(CGPoint(x: clampedX, y: clampedY))
                                        }
                                        .onEnded { _ in
                                            // Fare bırakıldığında çizgiyi kalıcı listeye ekle
                                            let newLine = AnnotationLine(points: currentLinePoints, color: selectedColor, lineWidth: selectedLineWidth)
                                            lines.append(newLine)
                                            currentLinePoints = []
                                        }
                                )
                        }
                    )
                    .frame(height: 350)
                    .background(Color.black.opacity(0.1))
                    .cornerRadius(8)
                    .padding(.horizontal)
            }

            // Kontrol Paneli (Renk Seçici ve Kalınlık)
            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    Text("Renk:")
                    
                    // YENİ: Sabit renk yuvarlakları yerine Apple'ın ColorPicker aracı eklendi
                    ColorPicker("Renk Seç", selection: $selectedColor, supportsOpacity: false)
                        .labelsHidden() // Yanındaki "Renk Seç" yazısını gizleyip sadece renk kutusunu gösterir
                    
                    Spacer()
                    
                    Button("Geri Al") {
                        if !lines.isEmpty { lines.removeLast() }
                    }
                    .disabled(lines.isEmpty)
                    
                    Button("Tümünü Temizle") {
                        lines.removeAll()
                    }
                    .foregroundColor(.red)
                    .disabled(lines.isEmpty)
                }
                
                HStack {
                    Text("Kalınlık:")
                    Slider(value: $selectedLineWidth, in: 1...20)
                    Text("\(Int(selectedLineWidth))")
                        .frame(width: 30, alignment: .trailing)
                }
            }
            .padding(.horizontal, 30)

            // Alt Butonlar
            HStack(spacing: 16) {
                Button("İptal") { isPresented = false }
                    .keyboardShortcut(.escape, modifiers: [])

                Button("Çizimi Kaydet") {
                    saveAnnotatedImage()
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
            }
            .padding(.bottom)
        }
        .frame(width: 550, height: 600)
        .onAppear {
            originalImage = NSImage(contentsOf: fileURL)
        }
    }

    // MARK: - Çizimi Orijinal Çözünürlükte Kaydetme
    @MainActor
    private func saveAnnotatedImage() {
        guard let img = originalImage else { return }
        
        let targetSize = img.size
        
        // Görseli ve çizimleri arka planda "orijinal çözünürlükte" devasa bir ZStack içinde birleştir
        let renderView = ZStack {
            Image(nsImage: img)
                .resizable()
                .frame(width: targetSize.width, height: targetSize.height)
            
            drawingCanvas(size: targetSize)
                .frame(width: targetSize.width, height: targetSize.height)
        }
        
        // ImageRenderer ile bu devasa ZStack'in yüksek kaliteli bir ekran görüntüsünü (render) al
        let renderer = ImageRenderer(content: renderView)
        renderer.scale = 1.0

        guard let cgImage = renderer.cgImage else { return }
        let finalImage = NSImage(cgImage: cgImage, size: targetSize)

        guard let tiffData = finalImage.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffData),
              let jpgData = bitmapImage.representation(using: .jpeg, properties: [.compressionFactor: 1.0]) else { return }

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.jpeg]
        savePanel.nameFieldStringValue = fileURL.deletingPathExtension().lastPathComponent + "_Annotated.jpg"

        savePanel.begin { response in
            if response == .OK, let url = savePanel.url {
                try? jpgData.write(to: url)
                isPresented = false
            }
        }
    }
}

