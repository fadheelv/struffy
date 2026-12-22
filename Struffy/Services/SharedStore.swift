import Foundation
import OSLog
import SwiftData

/// Penyimpanan bersama antara aplikasi dan Share Extension.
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

    static func container(inMemory: Bool = false) throws -> ModelContainer {
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        } else {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            configuration = ModelConfiguration(url: directory.appendingPathComponent("Struffy.store"))
        }
        return try ModelContainer(for: Transaction.self, MerchantCategory.self, configurations: configuration)
    }
}
