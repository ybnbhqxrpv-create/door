import SwiftUI

@main
struct D14iOSApp: App {
    @StateObject private var ble = BLEManager()
    var body: some Scene {
        WindowGroup { ContentView().environmentObject(ble).preferredColorScheme(.dark) }
    }
}
