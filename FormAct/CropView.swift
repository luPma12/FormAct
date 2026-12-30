import SwiftUI
import UniformTypeIdentifiers

struct CropView: View {
    var fileURL: URL
    @Binding var isPresented: Bool

    @State private var originalImage: NSImage?
    @State private var cropRect: CGRect = CGRect(x: 50, y: 50, width: 250, height: 250)
    
    @State private var dragStartOrigin: CGPoint? = nil
    @State private var initialCropSize: CGSize? = nil

    var body: some View {
        VStack(spacing: 20) {
            Text("Görseli Kırp")
                .font(.headline)
                .padding(.top)

            if let img = originalImage {
                GeometryReader { geometry in
                    let imageSize = img.size
                    let viewSize = geometry.size
                    
                    let scale = min(viewSize.width / imageSize.width, viewSize.height / imageSize.height)
                    let displayWidth = imageSize.width * scale
                    let displayHeight = imageSize.height * scale
                    let offsetX = (viewSize.width - displayWidth) / 2
                    let offsetY = (viewSize.height - displayHeight) / 2

                    ZStack(alignment: .topLeading) {
                        // 1. Katman: Arka plan soluk görsel
                        Image(nsImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: viewSize.width, height: viewSize.height)
                            .opacity(0.3)

                        // 2. Katman: Parlak maske alanı
                        Image(nsImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: viewSize.width, height: viewSize.height)
                            .mask(
                                Color.clear
                                    .overlay(
                                        Rectangle()
                                            .frame(width: cropRect.width, height: cropRect.height)
                                            .offset(x: cropRect.minX, y: cropRect.minY),
                                        alignment: .topLeading
                                    )
                            )

                        // 3. Katman: Çerçeve ve Kulp
                        ZStack(alignment: .bottomTrailing) {
                            // Çerçeve ve taşıma alanı
                            Rectangle()
                                .stroke(Color.purple, lineWidth: 3)
                                .background(Color.white.opacity(0.01))
                                .gesture(
                                    DragGesture()
                                        .onChanged { value in
                                            if dragStartOrigin == nil {
                                                dragStartOrigin = cropRect.origin
                                            }
                                            if let startPos = dragStartOrigin {
                                                let newX = max(offsetX, min(startPos.x + value.translation.width, offsetX + displayWidth - cropRect.width))
                                                let newY = max(offsetY, min(startPos.y + value.translation.height, offsetY + displayHeight - cropRect.height))
                                                cropRect.origin = CGPoint(x: newX, y: newY)
                                            }
                                        }
                                        .onEnded { _ in
                                            dragStartOrigin = nil
                                        }
                                )
                            
                            // HIZLI SÜRÜKLEME ÇÖZÜMÜ: Görünmez genişletilmiş hit-box alanı
                            Rectangle()
                                .fill(Color.white.opacity(0.001)) // Neredeyse görünmez ama farenin tutunabileceği kadar büyük alan
                                .frame(width: 60, height: 60)
                                .overlay(
                                    Circle()
                                        .fill(Color.purple)
                                        .frame(width: 16, height: 16)
                                )
                                .offset(x: 30, y: 30) // Merkezini çerçevenin sağ alt köşesine kusursuz hizalamak için offset
                                .gesture(
                                    DragGesture()
                                        .onChanged { value in
                                            if initialCropSize == nil {
                                                initialCropSize = cropRect.size
                                            }
                                            if let startSize = initialCropSize {
                                                let newWidth = max(50, startSize.width + value.translation.width)
                                                let newHeight = max(50, startSize.height + value.translation.height)
                                                
                                                let boundedWidth = min(newWidth, offsetX + displayWidth - cropRect.minX)
                                                let boundedHeight = min(newHeight, offsetY + displayHeight - cropRect.minY)
                                                
                                                cropRect.size = CGSize(width: boundedWidth, height: boundedHeight)
                                            }
                                        }
                                        .onEnded { _ in
                                            initialCropSize = nil
                                        }
                                )
                        }
                        .frame(width: cropRect.width, height: cropRect.height)
                        .offset(x: cropRect.minX, y: cropRect.minY)
                    }
                }
                .frame(width: 500, height: 400)
                .background(Color.black.opacity(0.05))
                .cornerRadius(8)
            }

            HStack(spacing: 16) {
                Button("İptal") {
                    isPresented = false
                }
                .keyboardShortcut(.escape, modifiers: [])

                Button("Kırp ve Kaydet") {
                    processAndSaveCrop()
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
            }
            .padding(.bottom)
        }
        .frame(width: 550, height: 520)
        .onAppear {
            originalImage = NSImage(contentsOf: fileURL)
        }
    }

    private func processAndSaveCrop() {
        guard let img = originalImage else { return }

        let viewSize = CGSize(width: 500, height: 400)
        let scale = min(viewSize.width / img.size.width, viewSize.height / img.size.height)
        let displayWidth = img.size.width * scale
        let displayHeight = img.size.height * scale
        let offsetX = (viewSize.width - displayWidth) / 2
        let offsetY = (viewSize.height - displayHeight) / 2

        let realX = max(0, (cropRect.minX - offsetX) / scale)
        let realY = max(0, (cropRect.minY - offsetY) / scale)
        let realWidth = cropRect.width / scale
        let realHeight = cropRect.height / scale

        let targetRect = CGRect(x: realX, y: realY, width: realWidth, height: realHeight)

        guard let cgImage = img.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let croppedCgImage = cgImage.cropping(to: targetRect) else { return }

        let croppedImage = NSImage(cgImage: croppedCgImage, size: targetRect.size)

        guard let tiffData = croppedImage.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffData),
              let jpgData = bitmapImage.representation(using: .jpeg, properties: [.compressionFactor: 1.0]) else { return }

        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.jpeg]
        savePanel.nameFieldStringValue = fileURL.deletingPathExtension().lastPathComponent + "_Cropped.jpg"

        savePanel.begin { response in
            if response == .OK, let url = savePanel.url {
                try? jpgData.write(to: url)
                isPresented = false
            }
        }
    }
}

