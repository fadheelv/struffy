import Foundation
import OSLog
import SwiftData
import WidgetKit

/// Penyimpanan bersama antara aplikasi, Share Extension, dan widget.
enum SharedStore {
    static let appGroup = "group.com.fadhil.struffy"

    /// Folder App Group. Tanpa entitlement yang aktif, aplikasi tetap jalan memakai foldernya sendiri.
    static let directory: URL = directory(
        groupURL: FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup))

    static func directory(groupURL: URL?) -> URL {
        if let groupURL { return groupURL }
        Logger(subsystem: "com.fadhil.struffy", category: "storage")
            .warning("App Group tidak aktif, memakai folder Application Support aplikasi.")
        return .applicationSupportDirectory
    }

    static var storeURL: URL { directory.appendingPathComponent("Struffy.store") }

    static func container(inMemory: Bool = false) throws -> ModelContainer {
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        } else {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            configuration = ModelConfiguration(url: storeURL)
        }
        return try ModelContainer(for: Transaction.self, MerchantCategory.self, configurations: configuration)
    }

    /// Share Extension menyimpan langsung ke database yang sama, dari proses lain.
    /// Penanda ini memberi tahu aplikasi supaya daftar transaksinya dibaca ulang.
    private static let changeKey = "lastExternalChange"
    private static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    static func markChanged() { defaults.set(Date().timeIntervalSince1970, forKey: changeKey) }
    /// Widget tidak tahu kalau database berubah. Dipanggil saat aplikasi ditinggalkan, dan setelah Share Extension
    /// atau Shortcut selesai, jadi semua perubahan ikut terbaca tanpa perlu dipanggil di setiap tempat yang menyimpan.
    static func refreshWidget() { WidgetCenter.shared.reloadAllTimelines() }

    static var lastChange: Double { defaults.double(forKey: changeKey) }
}
