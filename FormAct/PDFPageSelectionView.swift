import SwiftUI
import PDFKit
import UniformTypeIdentifiers

// YENİ: Hangi formatta dışa aktarım yapılacağını belirleyen model
enum ExportFormat: String {
    case png = "PNG"
    case jpg = "JPG"
}

struct PDFPageSelectionView: View {
    var fileURL: URL
    var exportFormat: ExportFormat // YENİ: ContentView'dan gelen format bilgisi
    @Binding var isPresented: Bool

    @State private var pdfDocument: PDFDocument?
    @State private var pageCount: Int = 0
    @State private var selectedPages: Set<Int> = []
    @State private var pageThumbnails: [Int: NSImage] = [:]

    var body: some View {
        VStack(spacing: 16) {
            Text("Dönüştürülecek Sayfaları Seçin (\(exportFormat.rawValue))")
                .font(.headline)
                .padding(.top)

            if pageCount > 0 {
                HStack {
                    Button("Tümünü Seç") {
                        selectedPages = Set(0..<pageCount)
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.purple)
                    
                    Text("|").foregroundColor(.secondary)
                    
                    Button("Temizle") {
                        selectedPages.removeAll()
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.red)
                    
                    Spacer()
                    
                    Text("\(selectedPages.count) Sayfa Seçildi")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 24)

                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 120))], spacing: 20) {
                        ForEach(0..<pageCount, id: \.self) { index in
                            let isSelected = selectedPages.contains(index)
                            
                            VStack(spacing: 8) {
                                ZStack(alignment: .topTrailing) {
                                    if let thumbnail = pageThumbnails[index] {
                                        Image(nsImage: thumbnail)
                                            .resizable()
                                            .aspectRatio(contentMode: .fit)
                                            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                                    } else {
                                        Rectangle()
                                            .fill(Color.white)
                                            .aspectRatio(0.7, contentMode: .fit)
                                            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                                            .overlay(ProgressView().scaleEffect(0.5))
                                    }
                                    
                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.purple)
                                            .background(Circle().fill(Color.white))
                                            .offset(x: 8, y: -8)
                                    }
                                }
                                
                                Text("Sayfa \(index + 1)")
                                    .font(.caption)
                                    .fontWeight(isSelected ? .bold : .regular)
                            }
                            .padding(8)
                            .background(isSelected ? Color.purple.opacity(0.1) : Color.clear)
                            .cornerRadius(8)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(isSelected ? Color.purple : Color.clear, lineWidth: 2)
                            )
                            .onTapGesture {
                                if isSelected {
                                    selectedPages.remove(index)
                                } else {
                                    selectedPages.insert(index)
                                }
                            }
                        }
                    }
                    .padding(24)
                }
                .background(Color.black.opacity(0.05))
                .cornerRadius(12)
                .padding(.horizontal)
            } else {
                Text("PDF yükleniyor veya geçersiz...")
                    .foregroundColor(.secondary)
                    .frame(maxHeight: .infinity)
            }

            HStack(spacing: 16) {
                Button("İptal") {
                    isPresented = false
                }
                .keyboardShortcut(.escape, modifiers: [])

                // YENİ: Buton ismi seçilen formata göre değişir
                Button("Seçilenleri \(exportFormat.rawValue) Olarak Dışa Aktar") {
                    exportSelectedPages()
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
                .disabled(selectedPages.isEmpty)
            }
            .padding(.bottom)
        }
        .frame(width: 650, height: 550)
        .onAppear {
            loadPDFAndThumbnails()
        }
    }

    private func loadPDFAndThumbnails() {
        if let document = PDFDocument(url: fileURL) {
            self.pdfDocument = document
            self.pageCount = document.pageCount
            generateThumbnails(for: document)
        }
    }
    
    private func generateThumbnails(for document: PDFDocument) {
        DispatchQueue.global(qos: .userInitiated).async {
            for i in 0..<document.pageCount {
                if let page = document.page(at: i) {
                    let thumbnailSize = CGSize(width: 200, height: 280)
                    let thumbnail = page.thumbnail(of: thumbnailSize, for: .mediaBox)
                    DispatchQueue.main.async {
                        self.pageThumbnails[i] = thumbnail
                    }
                }
            }
        }
    }

    // YENİ: Hem PNG hem JPG destekleyen ortak dönüştürme motoru
    private func exportSelectedPages() {
        guard let document = pdfDocument, !selectedPages.isEmpty else { return }

        let openPanel = NSOpenPanel()
        openPanel.message = "\(exportFormat.rawValue) dosyalarının kaydedileceği klasörü seçin:"
        openPanel.prompt = "Buraya Çıkar"
        openPanel.canChooseFiles = false
        openPanel.canChooseDirectories = true
        openPanel.canCreateDirectories = true

        openPanel.begin { response in
            if response == .OK, let folderURL = openPanel.url {
                let baseName = fileURL.deletingPathExtension().lastPathComponent

                for pageIndex in selectedPages {
                    guard let page = document.page(at: pageIndex) else { continue }
                    
                    let pageRect = page.bounds(for: .mediaBox)
                    let image = NSImage(size: pageRect.size)

                    image.lockFocus()
                    if let context = NSGraphicsContext.current?.cgContext {
                        // JPG için arka planı zorla beyaza boya, yoksa şeffaf yerler siyah çıkar
                        if exportFormat == .jpg {
                            context.setFillColor(NSColor.white.cgColor)
                            context.fill(pageRect)
                        }
                        page.draw(with: .mediaBox, to: context)
                    }
                    image.unlockFocus()

                    if let tiffData = image.tiffRepresentation,
                       let bitmapImage = NSBitmapImageRep(data: tiffData) {
                        
                        let data: Data?
                        let ext: String
                        
                        // Formata göre veriyi işle
                        if exportFormat == .jpg {
                            data = bitmapImage.representation(using: .jpeg, properties: [.compressionFactor: 1.0])
                            ext = "jpg"
                        } else {
                            data = bitmapImage.representation(using: .png, properties: [:])
                            ext = "png"
                        }
                        
                        if let finalData = data {
                            let fileName = "\(baseName)_Sayfa_\(pageIndex + 1).\(ext)"
                            let destinationURL = folderURL.appendingPathComponent(fileName)
                            try? finalData.write(to: destinationURL)
                        }
                    }
                }
                
                DispatchQueue.main.async {
                    isPresented = false
                }
            }
        }
    }
}

