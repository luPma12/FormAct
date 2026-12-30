import Cocoa
import SwiftUI

class BackgroundEngine: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var overlayPanel: NSPanel!
    
    // YENİ: Ayarlar penceresini hafızada tutacak özel değişken
    var settingsWindow: NSWindow?
    
    var eventMonitor: Any?
    var timer: Timer?
    var isModifierHeld = false
    var isPanelVisible = false
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        setupOverlayPanel()
        setupEventMonitor()
        
        NotificationCenter.default.addObserver(self, selector: #selector(hidePanel), name: NSNotification.Name("CloseFloatingPanel"), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(updateMenuBarIcon), name: UserDefaults.didChangeNotification, object: nil)
    }
    
    func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateMenuBarIcon()
        
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Ayarları Aç", action: #selector(showSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Çıkış", action: #selector(quitApp), keyEquivalent: "q"))
        statusItem.menu = menu
    }
    
    @objc func updateMenuBarIcon() {
        let iconName = UserDefaults.standard.string(forKey: "menuBarIcon") ?? "chart.pie.fill"
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: iconName, accessibilityDescription: "Menu")
        }
    }
    
    // ÇÖZÜM: SwiftUI'ın bozuk Settings komutu yerine, %100 bizim kontrolümüzde olan manuel bir Mac Penceresi açıyoruz.
    @objc func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 450, height: 350),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.title = "Ayarlar"
            window.center()
            // ContentView'i (Ayarlar arayüzümüzü) bu pencerenin içine zorla gömüyoruz
            window.contentView = NSHostingView(rootView: ContentView())
            window.isReleasedWhenClosed = false // Kapatıldığında hafızadan silinmesini önler
            settingsWindow = window
        }
        
        // Uygulamayı ve ayarlar penceresini diğer her şeyin önüne zorla getir
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
    
    @objc func quitApp() {
        NSApplication.shared.terminate(nil)
    }
    
    func setupOverlayPanel() {
        overlayPanel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 800),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        overlayPanel.isOpaque = false
        overlayPanel.backgroundColor = .clear
        overlayPanel.level = .popUpMenu
        overlayPanel.hasShadow = false
        overlayPanel.ignoresMouseEvents = false
        overlayPanel.acceptsMouseMovedEvents = true
        overlayPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        overlayPanel.contentView = NSHostingView(rootView: FloatingDropZoneContainer())
    }
    
    func setupEventMonitor() {
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.handleFlagsChanged(event)
        }
        NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.handleFlagsChanged(event)
            return event
        }
    }
    
    func handleFlagsChanged(_ event: NSEvent) {
        let triggerStr = UserDefaults.standard.string(forKey: "triggerModifier") ?? "Option (⌥)"
        var targetFlag: NSEvent.ModifierFlags = .option
        if triggerStr.contains("Command") { targetFlag = .command }
        else if triggerStr.contains("Control") { targetFlag = .control }
        else if triggerStr.contains("Shift") { targetFlag = .shift }
        
        let isPressed = event.modifierFlags.contains(targetFlag)
        
        if isPressed && !isModifierHeld {
            isModifierHeld = true
            let duration = UserDefaults.standard.double(forKey: "holdDuration")
            let safeDuration = duration > 0 ? duration : 0.2
            
            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval: safeDuration, repeats: false) { [weak self] _ in
                self?.showPanel()
            }
        } else if !isPressed && isModifierHeld {
            isModifierHeld = false
            timer?.invalidate()
            
            if let isDropped = UserDefaults.standard.object(forKey: "isFileDropped") as? Bool, isDropped {
                // Menüyü açık tut
            } else {
                hidePanel()
            }
        }
    }
    
    func showPanel() {
        guard !isPanelVisible else { return }
        let mouseLoc = NSEvent.mouseLocation
        let panelSize = overlayPanel.frame.size
        let newOrigin = NSPoint(x: mouseLoc.x - panelSize.width/2, y: mouseLoc.y - panelSize.height/2)
        
        overlayPanel.setFrameOrigin(newOrigin)
        overlayPanel.orderFront(nil)
        isPanelVisible = true
        UserDefaults.standard.set(false, forKey: "isFileDropped")
    }
    
    @objc func hidePanel() {
        overlayPanel.orderOut(nil)
        isPanelVisible = false
        UserDefaults.standard.set(false, forKey: "isFileDropped")
    }
}

struct FloatingDropZoneContainer: View {
    @AppStorage("accentR") private var accentR: Double = 0.68
    @AppStorage("accentG") private var accentG: Double = 0.32
    @AppStorage("accentB") private var accentB: Double = 0.87
    
    var body: some View {
        DropZoneView(accentColor: Color(red: accentR, green: accentG, blue: accentB))
    }
}

