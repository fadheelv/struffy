import SwiftUI

/// Panduan memasang Ketuk Bagian Belakang. iOS tidak mengizinkan aplikasi memasangnya sendiri.
struct BackTapGuide: View {
    @Environment(\.openURL) private var openURL

    /// Nama menu mengikuti bahasa iPhone, bukan bahasa aplikasi, supaya sama dengan yang dilihat pengguna.
    private struct Names {
        let shortcuts, takeScreenshot, settings: String

        static var current: Names {
            Locale.preferredLanguages.first?.hasPrefix("id") == true
                ? Names(shortcuts: "Pintasan", takeScreenshot: "Ambil Tangkapan Layar",
                        settings: "Pengaturan > Aksesibilitas > Sentuh > Ketuk Bagian Belakang > Ketuk Dua Kali")
                : Names(shortcuts: "Shortcuts", takeScreenshot: "Take Screenshot",
                        settings: "Settings > Accessibility > Touch > Back Tap > Double Tap")
        }
    }

    var body: some View {
        let names = Names.current
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 16) {
                    Mascot(height: 84)
                    Text("Ketuk punggung iPhone dua kali di layar bukti bayar. Struffy langsung membacanya.")
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                step(1, "Buat pintasan", "Di aplikasi \(names.shortcuts), tambahkan dua tindakan berurutan: **\(names.takeScreenshot)**, lalu **Catat Screenshot** dari Struffy.") {
                    Button("Buka \(names.shortcuts)") { openURL(URL(string: "shortcuts://create-shortcut")!) }
                        .buttonStyle(PrimaryButtonStyle())
                }
                step(2, "Pasang ke ketukan", "Buka **\(names.settings)**, lalu pilih pintasan tadi.") {}
                step(3, "Coba", "Buka bukti bayar, lalu ketuk punggung iPhone dua kali. Kalau muncul permintaan izin, pilih yang mengizinkan. Hasilnya menunggu dicek saat kamu membuka Struffy.") {}
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 30)
            .paper()
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.hidden)
        .counterScreen()
        .navigationTitle("Ketuk dua kali")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func step(_ number: Int, _ title: String, _ text: LocalizedStringKey, @ViewBuilder button: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            DashedRule()
            Text("\(number). \(title)").font(.headline).padding(.top, 8).accessibilityAddTraits(.isHeader)
            Text(text).font(.subheadline).foregroundStyle(Theme.fadedInk).fixedSize(horizontal: false, vertical: true)
            button()
        }
    }
}
