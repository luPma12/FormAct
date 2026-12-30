import SwiftUI
import UniformTypeIdentifiers
import PDFKit
import ServiceManagement

struct RadialMenuItem: Identifiable {
    let id = UUID()
    let title: String
    let icon: String?
}

struct FileDropDelegate: DropDelegate {
    @Binding var isTargeted: Bool
    var onDrop: (URL) -> Void
    
    func dropEntered(info: DropInfo) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { isTargeted = true }
    }
    
    func dropExited(info: DropInfo) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { isTargeted = false }
    }
    
    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .copy)
    }
    
    func performDrop(info: DropInfo) -> Bool {
        withAnimation { isTargeted = false }
        if let provider = info.itemProviders(for: [.fileURL]).first {
            _ = provider.loadObject(ofClass: URL.self) { object, _ in
                if let url = object {
                    DispatchQueue.main.async { onDrop(url) }
                }
            }
            return true
        }
        return false
    }
}

struct ParallelDonutSliceShape: Shape {
    var centerAngle: Angle
    var sliceAngle: Angle
    var innerRadius: CGFloat
    var outerRadius: CGFloat
    var gapWidth: CGFloat

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()

        let halfGap = gapWidth / 2.0
        let safeInner = max(innerRadius, halfGap + 0.1)
        let safeOuter = max(outerRadius, safeInner + 0.1)
        
        let startDeg = centerAngle.degrees - sliceAngle.degrees / 2.0
        let endDeg = centerAngle.degrees + sliceAngle.degrees / 2.0
        
        let innerRatio = min(1.0, max(-1.0, halfGap / safeInner))
        let outerRatio = min(1.0, max(-1.0, halfGap / safeOuter))
        
        let innerOffset = Angle(degrees: asin(innerRatio) * 180.0 / .pi)
        let outerOffset = Angle(degrees: asin(outerRatio) * 180.0 / .pi)
        
        let innerStart = Angle(degrees: startDeg) + innerOffset
        let innerEnd = Angle(degrees: endDeg) - innerOffset
        
        let outerStart = Angle(degrees: startDeg) + outerOffset
        let outerEnd = Angle(degrees: endDeg) - outerOffset
        
        path.addArc(center: center, radius: safeOuter, startAngle: outerStart, endAngle: outerEnd, clockwise: false)
        path.addArc(center: center, radius: safeInner, startAngle: innerEnd, endAngle: innerStart, clockwise: true)
        
        path.closeSubpath()
        return path
    }
}

// MARK: - Ayarlar Ekranı (Settings)
struct SettingsView: View {
    @Binding var accentR: Double
    @Binding var accentG: Double
    @Binding var accentB: Double
    
    @Binding var holdDuration: Double
    @Binding var triggerModifier: String
    @Binding var menuBarIcon: String
    
    var accentColor: Color
    
    // ÇÖZÜM: Butonun görsel olarak değişebilmesi için AppStorage değişkeni kullanıyoruz
    @AppStorage("launchAtLogin") private var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled
    
    let modifiers = ["Option (⌥)", "Command (⌘)", "Control (⌃)", "Shift (⇧)"]
    let menuIcons = [
        ("Turta Grafiği", "chart.pie.fill"),
        ("Sihirli Fare", "cursorarrow.rays"),
        ("Sihirli Yıldızlar", "sparkles"),
        ("Merkez Noktalar", "circle.grid.cross.fill"),
        ("Hızlı Şimşek", "bolt.circle.fill")
    ]
    
    var colorBinding: Binding<Color> {
        Binding<Color>(
            get: { Color(red: accentR, green: accentG, blue: accentB) },
            set: { newColor in
                if let nsColor = NSColor(newColor).usingColorSpace(.deviceRGB) {
                    accentR = Double(nsColor.redComponent)
                    accentG = Double(nsColor.greenComponent)
                    accentB = Double(nsColor.blueComponent)
                }
            }
        )
    }

    var body: some View {
        Form {
            Section(header: Text("Sistem Ayarları").font(.headline).foregroundColor(accentColor)) {
                // Şalteri doğrudan state değişkenine bağlıyoruz ki animasyon ve renk anında değişsin
                Toggle("Mac açıldığında otomatik başlat", isOn: $launchAtLogin)
                    .tint(accentColor)
                    .onChange(of: launchAtLogin) { newValue in
                        do {
                            if newValue {
                                if SMAppService.mainApp.status != .enabled {
                                    try SMAppService.mainApp.register()
                                }
                            } else {
                                if SMAppService.mainApp.status == .enabled {
                                    try SMAppService.mainApp.unregister()
                                }
                            }
                        } catch {
                            print("Otomatik başlatma hatası: \(error)")
                            // Eğer sistem izin vermezse butonu eski haline geri çek
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
            }
            .padding(.bottom, 20)
            
            Section(header: Text("Arayüz Kişiselleştirme").font(.headline).foregroundColor(accentColor)) {
                ColorPicker("Uygulama Vurgu Rengi", selection: colorBinding)
                
                Picker("Menü Çubuğu İkonu", selection: $menuBarIcon) {
                    ForEach(menuIcons, id: \.1) { name, icon in
                        HStack {
                            Image(systemName: icon)
                            Text(name)
                        }.tag(icon)
                    }
                }
                .pickerStyle(.menu)
            }
            .padding(.bottom, 20)
            
            Section(header: Text("Tetikleyici Ayarları").font(.headline).foregroundColor(accentColor)) {
                Picker("Basılı Tutulacak Tuş", selection: $triggerModifier) {
                    ForEach(modifiers, id: \.self) { mod in
                        Text(mod).tag(mod)
                    }
                }
                .pickerStyle(.menu)
                .padding(.bottom, 10)
                
                VStack(alignment: .leading, spacing: 5) {
                    Text("Tetikleme Süresi: \(holdDuration, specifier: "%.1f") Saniye")
                    Slider(value: $holdDuration, in: 0.1...2.0, step: 0.1)
                        .tint(accentColor)
                }
            }
        }
        .padding(40)
    }
}

// MARK: - Sihirli Şeffaf Sürükle Bırak Ekranı
struct DropZoneView: View {
    var accentColor: Color
    
    @State private var isTargeted = false
    @State private var droppedFileURL: URL?
    @State private var hoveredItem: String?
    @State private var showRadialMenu = false
    @State private var selectedActionMessage: String = ""
    
    @State private var showCropSheet = false
    @State private var showAddBgSheet = false
    @State private var showCompressSheet = false
    @State private var showEditSheet = false
    @State private var showRedactSheet = false
    @State private var showMetadataSheet = false
    @State private var showAnnotateSheet = false
    @State private var showPDFPageSheet = false
    @State private var pdfExportFormat: ExportFormat = .png

    let pdfMenuItems: [RadialMenuItem] = [
        RadialMenuItem(title: "DOCX", icon: nil),
        RadialMenuItem(title: "JPG", icon: nil),
        RadialMenuItem(title: "PNG", icon: nil),
        RadialMenuItem(title: "TXT", icon: nil)
    ]
    let pptxMenuItems: [RadialMenuItem] = [
        RadialMenuItem(title: "PDF", icon: "doc.text.fill")
    ]
    let imageMenuItems: [RadialMenuItem] = [
        RadialMenuItem(title: "COMPRESS", icon: "arrow.down.right.and.arrow.up.left"),
        RadialMenuItem(title: "METADATA", icon: "info.circle"),
        RadialMenuItem(title: "EDIT", icon: "slider.horizontal.3"),
        RadialMenuItem(title: "ANNOTATE", icon: "pencil.tip.crop.circle"),
        RadialMenuItem(title: "ADD BG", icon: "photo.fill"),
        RadialMenuItem(title: "CROP", icon: "crop"),
        RadialMenuItem(title: "REDACT", icon: "eye.slash")
    ]

    var activeMenuItems: [RadialMenuItem] {
        guard let ext = droppedFileURL?.pathExtension.lowercased() else { return [] }
        if ext == "pdf" { return pdfMenuItems }
        else if ext == "pptx" { return pptxMenuItems }
        else { return imageMenuItems }
    }
    
    private func closeFloatingMenu() {
        showRadialMenu = false
        droppedFileURL = nil
        selectedActionMessage = ""
        hoveredItem = nil
        NotificationCenter.default.post(name: NSNotification.Name("CloseFloatingPanel"), object: nil)
    }
    
    private func handleDrop(url: URL) {
        self.selectedActionMessage = ""
        self.hoveredItem = nil
        self.droppedFileURL = url
        UserDefaults.standard.set(true, forKey: "isFileDropped")
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { self.showRadialMenu = true }
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.02)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    closeFloatingMenu()
                }

            if droppedFileURL == nil {
                VStack(spacing: 15) {
                    Image(systemName: "arrow.down.doc.fill")
                        .font(.system(size: 60))
                        .foregroundColor(isTargeted ? accentColor : .secondary)
                    Text(isTargeted ? "Bırakın!" : "Buraya Bırakın")
                        .font(.headline)
                        .foregroundColor(isTargeted ? accentColor : .primary)
                }
                .padding(40)
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color(NSColor.windowBackgroundColor).opacity(0.95))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(isTargeted ? accentColor : Color.clear, lineWidth: 4)
                )
                .shadow(color: isTargeted ? accentColor.opacity(0.5) : Color.black.opacity(0.15), radius: isTargeted ? 20 : 10)
                .scaleEffect(isTargeted ? 1.05 : 1.0)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isTargeted)
            }

            if let url = droppedFileURL, showRadialMenu {
                VStack(spacing: 24) {
                    ZStack {
                        let items = activeMenuItems
                        let count = Double(items.count)
                        let sliceAngle = 360.0 / count
                        
                        let strokeWidth: CGFloat = (count > 5) ? 20.0 : 40.0
                        let trueOuterRadius: CGFloat = 150.0
                        let trueInnerRadius: CGFloat = 43.0
                        
                        let targetGap: CGFloat = (count == 1) ? -strokeWidth : ((count > 5) ? 10.0 : 16.0)
                        let shapeGapWidth = targetGap + strokeWidth
                        
                        let drawOuterRadius = trueOuterRadius - (strokeWidth / 2.0)
                        let drawInnerRadius = trueInnerRadius + (strokeWidth / 2.0)

                        Circle()
                            .fill(.ultraThinMaterial)
                            .frame(width: 300, height: 300)
                            .shadow(color: .black.opacity(0.15), radius: 15, x: 0, y: 8)

                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            let midDeg = (Double(index) * sliceAngle) - 90.0
                            let isHovered = (hoveredItem == item.title)

                            ZStack {
                                ZStack {
                                    ParallelDonutSliceShape(centerAngle: .degrees(midDeg), sliceAngle: .degrees(sliceAngle), innerRadius: drawInnerRadius, outerRadius: drawOuterRadius, gapWidth: shapeGapWidth)
                                        .fill(isHovered ? accentColor : Color.white)
                                    
                                    ParallelDonutSliceShape(centerAngle: .degrees(midDeg), sliceAngle: .degrees(sliceAngle), innerRadius: drawInnerRadius, outerRadius: drawOuterRadius, gapWidth: shapeGapWidth)
                                        .stroke(isHovered ? accentColor : Color.white, style: StrokeStyle(lineWidth: strokeWidth, lineJoin: .round))
                                }
                                .compositingGroup()
                                .opacity(isHovered ? 1.0 : 0.95)
                                .shadow(color: .black.opacity(isHovered ? 0.25 : 0.08), radius: isHovered ? 8 : 3, x: 0, y: isHovered ? 4 : 1)
                                .scaleEffect(isHovered ? 1.03 : 1.0)
                                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isHovered)

                                let labelRadius: CGFloat = 96.5
                                let rad = midDeg * .pi / 180.0
                                VStack(spacing: 3) {
                                    if let iconName = item.icon { Image(systemName: iconName).font(.system(size: 15, weight: .semibold)) }
                                    Text(item.title)
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.6)
                                        .frame(maxWidth: 85)
                                }
                                .foregroundColor(isHovered ? .white : .black.opacity(0.8))
                                .offset(x: labelRadius * cos(rad), y: labelRadius * sin(rad))
                                .scaleEffect(isHovered ? 1.05 : 1.0)
                                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isHovered)
                            }.allowsHitTesting(false)
                        }

                        Circle()
                            .fill(Color.white)
                            .frame(width: 86, height: 86)
                            .shadow(color: .black.opacity(0.12), radius: 6)
                            .overlay(
                                Text(hoveredItem ?? url.pathExtension.uppercased())
                                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.5)
                                    .frame(width: 70)
                                    .multilineTextAlignment(.center)
                                    .foregroundColor(accentColor.opacity(0.9))
                            )
                            .allowsHitTesting(false)
                    }
                    .frame(width: 300, height: 300)
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            let hovered = detectHoveredSlice(at: location, in: CGSize(width: 300, height: 300), items: activeMenuItems)
                            if hoveredItem != hovered { withAnimation(.easeInOut(duration: 0.12)) { hoveredItem = hovered } }
                        case .ended:
                            withAnimation(.easeInOut(duration: 0.12)) { hoveredItem = nil }
                        }
                    }
                    .onTapGesture {
                        if let selected = hoveredItem { handleMenuSelection(selected, for: url) }
                    }
                    .scaleEffect(showRadialMenu ? 1.0 : 0.4)
                    .opacity(showRadialMenu ? 1.0 : 0.0)
                    .animation(.spring(response: 0.4, dampingFraction: 0.65), value: showRadialMenu)

                    HStack(spacing: 12) {
                        Text(url.lastPathComponent).font(.subheadline).fontWeight(.medium).padding(.horizontal, 12).padding(.vertical, 6).background(.ultraThinMaterial, in: Capsule())
                        Button("İptal") {
                            withAnimation { closeFloatingMenu() }
                        }.buttonStyle(.borderedProminent).tint(accentColor)
                    }

                    if !selectedActionMessage.isEmpty {
                        Text(selectedActionMessage).font(.callout).fontWeight(.semibold).foregroundColor(.primary).padding(8).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                    }
                }
                .onDrop(of: [UTType.fileURL], delegate: FileDropDelegate(isTargeted: $isTargeted, onDrop: { url in
                    handleDrop(url: url)
                }))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDrop(of: [.fileURL], delegate: FileDropDelegate(isTargeted: $isTargeted, onDrop: { url in
            handleDrop(url: url)
        }))
        .onChange(of: showCropSheet) { val in if !val { closeFloatingMenu() } }
        .onChange(of: showAddBgSheet) { val in if !val { closeFloatingMenu() } }
        .onChange(of: showCompressSheet) { val in if !val { closeFloatingMenu() } }
        .onChange(of: showEditSheet) { val in if !val { closeFloatingMenu() } }
        .onChange(of: showRedactSheet) { val in if !val { closeFloatingMenu() } }
        .onChange(of: showMetadataSheet) { val in if !val { closeFloatingMenu() } }
        .onChange(of: showAnnotateSheet) { val in if !val { closeFloatingMenu() } }
        .onChange(of: showPDFPageSheet) { val in if !val { closeFloatingMenu() } }
        .sheet(isPresented: $showCropSheet) { if let url = droppedFileURL { CropView(fileURL: url, isPresented: $showCropSheet) } }
        .sheet(isPresented: $showAddBgSheet) { if let url = droppedFileURL { AddBackgroundView(fileURL: url, isPresented: $showAddBgSheet) } }
        .sheet(isPresented: $showCompressSheet) { if let url = droppedFileURL { CompressView(fileURL: url, isPresented: $showCompressSheet) } }
        .sheet(isPresented: $showEditSheet) { if let url = droppedFileURL { EditView(fileURL: url, isPresented: $showEditSheet) } }
        .sheet(isPresented: $showRedactSheet) { if let url = droppedFileURL { RedactView(fileURL: url, isPresented: $showRedactSheet) } }
        .sheet(isPresented: $showMetadataSheet) { if let url = droppedFileURL { MetadataView(fileURL: url, isPresented: $showMetadataSheet) } }
        .sheet(isPresented: $showAnnotateSheet) { if let url = droppedFileURL { AnnotateView(fileURL: url, isPresented: $showAnnotateSheet) } }
        .sheet(isPresented: $showPDFPageSheet) { if let url = droppedFileURL { PDFPageSelectionView(fileURL: url, exportFormat: pdfExportFormat, isPresented: $showPDFPageSheet) } }
    }

    private func detectHoveredSlice(at point: CGPoint, in size: CGSize, items: [RadialMenuItem]) -> String? {
        guard !items.isEmpty else { return nil }
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let dx = point.x - center.x; let dy = point.y - center.y
        let distance = sqrt(dx * dx + dy * dy)
        let outerRadius: CGFloat = 150.0
        let innerRadius: CGFloat = 43.0
        guard distance >= innerRadius && distance <= outerRadius else { return nil }
        
        var angle = atan2(dy, dx) * 180.0 / .pi
        angle += 90.0; if angle < 0 { angle += 360.0 }
        
        let sliceAngle = 360.0 / Double(items.count)
        let index = Int((angle + (sliceAngle / 2.0)).truncatingRemainder(dividingBy: 360.0) / sliceAngle)
        return (index >= 0 && index < items.count) ? items[index].title : nil
    }

    private func handleMenuSelection(_ action: String, for fileURL: URL) {
        selectedActionMessage = "İşleniyor: \(action)..."
        if fileURL.pathExtension.lowercased() == "pdf" {
            if action == "JPG" { pdfExportFormat = .jpg; showPDFPageSheet = true }
            else if action == "PNG" { pdfExportFormat = .png; showPDFPageSheet = true }
            else if action == "TXT" { convertPDFToTXT(pdfURL: fileURL) }
            else if action == "DOCX" { convertPDFToDOCX(pdfURL: fileURL) }
        }
        else if fileURL.pathExtension.lowercased() == "pptx" {
            if action == "PDF" { convertPPTXToPDF(pptxURL: fileURL) }
        }
        else {
            if action == "CROP" { showCropSheet = true }
            else if action == "ADD BG" { showAddBgSheet = true }
            else if action == "COMPRESS" { showCompressSheet = true }
            else if action == "EDIT" { showEditSheet = true }
            else if action == "REDACT" { showRedactSheet = true }
            else if action == "METADATA" { showMetadataSheet = true }
            else if action == "ANNOTATE" { showAnnotateSheet = true }
        }
    }

    private func convertPPTXToPDF(pptxURL: URL) {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.pdf]
        savePanel.nameFieldStringValue = pptxURL.deletingPathExtension().lastPathComponent + ".pdf"
        
        savePanel.begin { response in
            if response == .OK, let saveURL = savePanel.url {
                self.selectedActionMessage = "Keynote üzerinden PDF'e dönüştürülüyor..."
                let scriptSource = """
                set pptxPath to POSIX file "\(pptxURL.path)"
                set pdfPath to POSIX file "\(saveURL.path)"
                tell application "Keynote"
                    activate
                    open pptxPath
                    delay 2
                    set myDoc to document 1
                    export myDoc to pdfPath as PDF
                    close myDoc saving no
                    try
                        close every window saving no
                    end try
                    quit
                end tell
                """
                DispatchQueue.global(qos: .userInitiated).async {
                    var error: NSDictionary?
                    if let scriptObject = NSAppleScript(source: scriptSource) {
                        scriptObject.executeAndReturnError(&error)
                        DispatchQueue.main.async {
                            if error == nil {
                                self.selectedActionMessage = "Başarılı: PPTX dosyası PDF yapıldı."
                                self.closeFloatingMenu()
                            } else {
                                self.selectedActionMessage = "Hata: Keynote başarısız oldu."
                            }
                        }
                    }
                }
            } else { self.closeFloatingMenu() }
        }
    }

    private func convertPDFToTXT(pdfURL: URL) {
        guard let pdfDocument = PDFDocument(url: pdfURL) else { return }
        let extractedText = pdfDocument.string ?? ""
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.plainText]
        savePanel.nameFieldStringValue = pdfURL.deletingPathExtension().lastPathComponent + ".txt"
        savePanel.begin { response in
            if response == .OK, let saveURL = savePanel.url {
                try? extractedText.write(to: saveURL, atomically: true, encoding: .utf8)
                DispatchQueue.main.async { self.closeFloatingMenu() }
            } else { self.closeFloatingMenu() }
        }
    }

    private func convertPDFToDOCX(pdfURL: URL) {
        guard let pdfDocument = PDFDocument(url: pdfURL) else { return }
        let extractedText = pdfDocument.string ?? ""
        let attributedString = NSAttributedString(string: extractedText)
        let savePanel = NSSavePanel()
        if let docxType = UTType(filenameExtension: "docx") { savePanel.allowedContentTypes = [docxType] }
        savePanel.nameFieldStringValue = pdfURL.deletingPathExtension().lastPathComponent + ".docx"
        savePanel.begin { response in
            if response == .OK, let saveURL = savePanel.url {
                do {
                    let docxData = try attributedString.data(from: NSRange(location: 0, length: attributedString.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.officeOpenXML])
                    try docxData.write(to: saveURL)
                    DispatchQueue.main.async { self.closeFloatingMenu() }
                } catch { DispatchQueue.main.async { self.selectedActionMessage = "Hata: DOCX oluşturulamadı." } }
            } else { self.closeFloatingMenu() }
        }
    }
}

// MARK: - Ana Ayarlar Penceresi (Settings)
struct ContentView: View {
    @AppStorage("accentR") private var accentR: Double = 0.68
    @AppStorage("accentG") private var accentG: Double = 0.32
    @AppStorage("accentB") private var accentB: Double = 0.87
    
    @AppStorage("holdDuration") private var holdDuration: Double = 0.2
    @AppStorage("triggerModifier") private var triggerModifier: String = "Option (⌥)"
    @AppStorage("menuBarIcon") private var menuBarIcon: String = "chart.pie.fill"
    
    var accentColor: Color { Color(red: accentR, green: accentG, blue: accentB) }
    
    var body: some View {
        SettingsView(accentR: $accentR, accentG: $accentG, accentB: $accentB, holdDuration: $holdDuration, triggerModifier: $triggerModifier, menuBarIcon: $menuBarIcon, accentColor: accentColor)
            .frame(width: 450, height: 420)
            .tint(accentColor)
    }
}

