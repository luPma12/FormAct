import SwiftUI

@main
struct MyAppApp: App {
    // Arka plan motorunu uygulamaya entegre et
    @NSApplicationDelegateAdaptor(BackgroundEngine.self) var appDelegate

    var body: some Scene {
        // Sadece Ayarlar penceresi macOS sistemine kaydedilir
        Settings {
            ContentView()
        }
    }
}

