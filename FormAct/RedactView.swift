import SwiftUI
import UniformTypeIdentifiers
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins

// Sansürlenecek kutuların modeli (Normalize edilmiş 0.0 - 1.0 arası sol-üst referanslı koordinatlar)
struct RedactionBox: Identifiable {
    let id = UUID()
    var normalizedRect: CGRect
}

enum RedactStyle: String, CaseIterable {
    case blackBar = "Siyah Bant"
    case pixelate = "Pikselleştir (Mozaik)"
}

struct RedactView: View {
    var fileURL: URL
    @Binding var isPresented: Bool

    @State private var originalImage: NSImage?
    @State private var previewImage: NSImage?
    @State private var redactionBoxes: [RedactionBox] = []
    @State private var selectedStyle: RedactStyle = .blackBar
    @State private var isScanning = false

    // Manuel çizim için geçici değişkenler
    @State private var currentDragStart: CGPoint? = nil
    @State private var currentDragRect: CGRect? = nil

    let ciContext = CIContext()

    var body: some View {
        VStack(spacing: 16) {
            Text("Hassas Bilgileri Gizle (Redact)")
                .font(.headline)
                .padding(.top)

            // Üst Kontrol Çubuğu: Yapay Zeka Taraması ve Stil Seçimi
            HStack(spacing: 12) {
                Button(action: detectFaces) {
                    Label("Yüzleri Bul", systemImage: "face.smiling")
                }
                .disabled(isScanning)

                Button(action: detectText) {
                    Label("Metinleri Bul", systemImage: "doc.text.viewfinder")
                }
                .disabled(isScanning)

                Divider().frame(height: 20)

                Picker("Stil:", selection: $selectedStyle) {
                    ForEach(RedactStyle.allCases, id: \.self) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 240)
                .onChange(of: selectedStyle) { _ in
                    renderPreview()
                }

                Button("Temizle") {
                    redactionBoxes.removeAll()
                    renderPreview()
                }
                .foregroundColor(.red)
                .disabled(redactionBoxes.isEmpty)
            }
            .padding(.horizontal)

            // Görsel ve Manuel Seçim Alanı
            if let img = previewImage ?? originalImage {
                GeometryReader { geometry in
                    let imageSize = img.size
                    let viewSize = geometry.size

                    let scale = min(viewSize.width / imageSize.width, viewSize.height / imageSize.height)
                    let displayWidth = imageSize.width * scale
                    let displayHeight = imageSize.height * scale
                    let offsetX = (viewSize.width - displayWidth) / 2
                    let offsetY = (viewSize.height - displayHeight) / 2

                    ZStack(alignment: .topLeading) {
                        Image(nsImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: viewSize.width, height: viewSize.height)

                        // Kullanıcının fareyle çizdiği anlık seçim kutusu
                        if let dragRect = currentDragRect {
                            Rectangle()
                                .stroke(Color.purple, style: StrokeStyle(lineWidth: 2, dash: [5]))
                                .background(Color.purple.opacity(0.2))
                                .frame(width: dragRect.width, height: dragRect.height)
                                .offset(x: dragRect.minX, y: dragRect.minY)
                        }

                        // Eklenmiş kutuları silmek için üzerlerinde küçük çarpı butonları
                        ForEach(redactionBoxes) { box in
                            let boxX = offsetX + (box.normalizedRect.minX * displayWidth)
                            let boxY = offsetY + (box.normalizedRect.minY * displayHeight)
                            let boxW = box.normalizedRect.width * displayWidth
                            let boxH = box.normalizedRect.height * displayHeight

                            ZStack(alignment: .topTrailing) {
                                Rectangle()
                                    .stroke(Color.white.opacity(0.4), lineWidth: 1)
                                    .background(Color.clear)
                                    .frame(width: boxW, height: boxH)

                                Button(action: {
                                    redactionBoxes.removeAll { $0.id == box.id }
                                    renderPreview()
                                }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.red)
                                        .background(Circle().fill(Color.white))
                                }
                                .buttonStyle(.plain)
                                .offset(x: 6, y: -6)
                            }
                            .offset(x: boxX, y: boxY)
                        }
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 5)
                            .onChanged { value in
                                if currentDragStart == nil {
                                    currentDragStart = value.startLocation
                                }
                                guard let start = currentDragStart else { return }

                                // Çizimi görsel sınırları içinde tut
                                let clampedStartX = max(offsetX, min(start.x, offsetX + displayWidth))
                                let clampedStartY = max(offsetY, min(start.y, offsetY + displayHeight))
                                let clampedCurrX = max(offsetX, min(value.location.x, offsetX + displayWidth))
                                let clampedCurrY = max(offsetY, min(value.location.y, offsetY + displayHeight))

                                let minX = min(clampedStartX, clampedCurrX)
                                let minY = min(clampedStartY, clampedCurrY)
                                let width = abs(clampedCurrX - clampedStartX)
                                let height = abs(clampedCurrY - clampedStartY)

                                currentDragRect = CGRect(x: minX, y: minY, width: width, height: height)
                            }
                            .onEnded { _ in
                                if let rect = currentDragRect, rect.width > 10, rect.height > 10 {
                                    // Ekran koordinatlarını (0.0 - 1.0) normalize edilmiş koordinatlara çevir
                                    let normX = (rect.minX - offsetX) / displayWidth
                                    let normY = (rect.minY - offsetY) / displayHeight
                                    let normW = rect.width / displayWidth
                                    let normH = rect.height / displayHeight

                                    let newBox = RedactionBox(normalizedRect: CGRect(x: normX, y: normY, width: normW, height: normH))
                                    redactionBoxes.append(newBox)
                                    renderPreview()
                                }
                                currentDragStart = nil
                                currentDragRect = nil
                            }
                    )
                }
                .frame(width: 550, height: 380)
                .background(Color.black.opacity(0.05))
                .cornerRadius(8)
            }

            Text("İpucu: Otomatik tarama butonlarını kullanabilir veya görsel üzerinde fareyle dikdörtgen çizerek istediğiniz alanı gizleyebilirsiniz.")
                .font(.caption)
                .foregroundColor(.secondary)

            // Alt Butonlar
            HStack(spacing: 16) {
                Button("İptal") {
                    isPresented = false
                }
                .keyboardShortcut(.escape, modifiers: [])

                Button("Gizle ve Kaydet") {
                    saveRedactedImage()
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
                .disabled(redactionBoxes.isEmpty)
            }
            .padding(.bottom)
        }
        .frame(width: 620, height: 560)
        .onAppear {
            originalImage = NSImage(contentsOf: fileURL)
            previewImage = originalImage
        }
    }

    // MARK: - Vision Framework ile Otomatik Yüz Tespiti
    private func detectFaces() {
        guard let img = originalImage,
              let cgImage = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }

        isScanning = true
        let request = VNDetectFaceRectanglesRequest { request, error in
            DispatchQueue.main.async {
                self.isScanning = false
                guard let results = request.results as? [VNFaceObservation] else { return }

                for face in results {
                    let bBox = face.boundingBox
                    // Vision (Sol-Alt orijin) -> SwiftUI (Sol-Üst orijin) dönüşümü
                    let normRect = CGRect(x: bBox.minX, y: 1.0 - bBox.maxY, width: bBox.width, height: bBox.height)
                    self.redactionBoxes.append(RedactionBox(normalizedRect: normRect))
                }
                self.renderPreview()
            }
        }

        DispatchQueue.global(qos: .userInitiated).async {
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }

    // MARK: - Vision Framework ile Otomatik Metin Tespiti
    private func detectText() {
        guard let img = originalImage,
              let cgImage = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }

        isScanning = true
        let request = VNRecognizeTextRequest { request, error in
            DispatchQueue.main.async {
                self.isScanning = false
                guard let results = request.results as? [VNRecognizedTextObservation] else { return }

                for textObs in results {
                    let bBox = textObs.boundingBox
                    // Vision (Sol-Alt orijin) -> SwiftUI (Sol-Üst orijin) dönüşümü
                    let normRect = CGRect(x: bBox.minX, y: 1.0 - bBox.maxY, width: bBox.width, height: bBox.height)
                    self.redactionBoxes.append(RedactionBox(normalizedRect: normRect))
                }
                self.renderPreview()
            }
        }
        request.recognitionLevel = .accurate

        DispatchQueue.global(qos: .userInitiated).async {
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }

    // MARK: - Sansürleri Görsel Üzerine İşleme (Siyah Bant veya Mozaik)
    private func renderPreview() {
        guard let orig = originalImage else { return }
        if redactionBoxes.isEmpty {
            previewImage = orig
            return
        }

        let imgSize = orig.size

        if selectedStyle == .blackBar {
            // CoreGraphics ile Siyah Bant Çizimi
            let newImage = NSImage(size: imgSize)
            newImage.lockFocus()
            orig.draw(in: CGRect(origin: .zero, size: imgSize))

            NSColor.black.setFill()
            for box in redactionBoxes {
                // NSGraphicsContext sol-alt orijinli olduğu için Y eksenini ters çeviriyoruz
                let rectX = box.normalizedRect.minX * imgSize.width
                let rectW = box.normalizedRect.width * imgSize.width
                let rectH = box.normalizedRect.height * imgSize.height
                let rectY = (1.0 - box.normalizedRect.maxY) * imgSize.height

                let drawRect = CGRect(x: rectX, y: rectY, width: rectW, height: rectH)
                NSBezierPath(roundedRect: drawRect, xRadius: 4, yRadius: 4).fill()
            }
            newImage.unlockFocus()
            self.previewImage = newImage

        } else {
            // CoreImage ile Pikselleştirme (Mozaik) Filtresi
            guard let tiffData = orig.tiffRepresentation,
                  let bitmap = NSBitmapImageRep(data: tiffData),
                  let baseCIImage = CIImage(bitmapImageRep: bitmap) else { return }

            let pixelFilter = CIFilter.pixellate()
            pixelFilter.inputImage = baseCIImage
            pixelFilter.scale = Float(max(imgSize.width, imgSize.height) / 45.0) // Dinamik mozaik boyutu

            guard let pixelatedCIImage = pixelFilter.outputImage?.cropped(to: baseCIImage.extent) else { return }

            var currentImage = baseCIImage

            // Sadece seçili kutuların içini mozaikle değiştir
            for box in redactionBoxes {
                let ciX = box.normalizedRect.minX * baseCIImage.extent.width
                let ciW = box.normalizedRect.width * baseCIImage.extent.width
                let ciH = box.normalizedRect.height * baseCIImage.extent.height
                let ciY = (1.0 - box.normalizedRect.maxY) * baseCIImage.extent.height

                let cropRect = CGRect(x: ciX, y: ciY, width: ciW, height: ciH)
                let croppedPatch = pixelatedCIImage.cropped(to: cropRect)
                currentImage = croppedPatch.composited(over: currentImage)
            }

            if let cgImg = ciContext.createCGImage(currentImage, from: baseCIImage.extent) {
                self.previewImage = NSImage(cgImage: cgImg, size: imgSize)
            }
        }
    }

    // MARK: - Kaydetme
    private func saveRedactedImage() {
        guard let finalImg = previewImage,
              let tiffData = finalImg.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let jpgData = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 1.0]) else { return }

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.jpeg]
        savePanel.nameFieldStringValue = fileURL.deletingPathExtension().lastPathComponent + "_Redacted.jpg"

        savePanel.begin { response in
            if response == .OK, let url = savePanel.url {
                try? jpgData.write(to: url)
                isPresented = false
            }
        }
    }
}

