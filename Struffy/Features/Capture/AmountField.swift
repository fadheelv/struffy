import SwiftUI

/// Isian nominal dengan titik ribuan yang muncul sambil diketik.
/// Memakai UITextField, karena TextField SwiftUI baru menerima teks yang diformat setelah layarnya digambar ulang.
/// Digit yang diketik sebelum itu hilang. Di sini formatnya dipasang saat itu juga, sebelum ketikan berikutnya diproses.
struct AmountField: View {
    enum Style { case total, row }

    let title: String
    let placeholder: String
    let style: Style
    @Binding var amount: Int?

    @ScaledMetric(relativeTo: .largeTitle) private var totalSize: CGFloat = 76
    @ScaledMetric(relativeTo: .body) private var rowSize: CGFloat = 17

    var body: some View {
        AmountTextField(title: title, placeholder: placeholder, font: font,
                        alignment: style == .total ? .left : .right, amount: $amount)
    }

    private var font: UIFont {
        let base = style == .total
            ? UIFont.systemFont(ofSize: totalSize, weight: .heavy, width: .compressed)
            : UIFont.systemFont(ofSize: rowSize, weight: .medium)
        let digits: [UIFontDescriptor.FeatureKey: Int] = [
            .type: kNumberSpacingType, .selector: kMonospacedNumbersSelector,
        ]
        return UIFont(descriptor: base.fontDescriptor.addingAttributes([.featureSettings: [digits]]), size: 0)
    }
}

private struct AmountTextField: UIViewRepresentable {
    let title: String
    let placeholder: String
    let font: UIFont
    let alignment: NSTextAlignment
    @Binding var amount: Int?

    func makeCoordinator() -> Coordinator { Coordinator(amount: $amount) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.keyboardType = .numberPad
        field.textColor = UIColor(Theme.ink)
        field.tintColor = UIColor(Theme.accent)
        field.textAlignment = alignment
        field.adjustsFontSizeToFitWidth = true
        field.accessibilityLabel = title
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.amount = $amount
        field.font = font
        field.minimumFontSize = font.pointSize / 2
        field.attributedPlaceholder = NSAttributedString(
            string: placeholder, attributes: [.foregroundColor: UIColor(Theme.fadedInk), .font: font])
        // Total juga bisa berubah dari tombol pilihan di bawahnya.
        let text = Rupiah.typed(amount)
        if field.text != text { field.text = text }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextField, context: Context) -> CGSize? {
        CGSize(width: proposal.replacingUnspecifiedDimensions().width, height: ceil(font.lineHeight))
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var amount: Binding<Int?>

        init(amount: Binding<Int?>) { self.amount = amount }

        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
            guard let result = Rupiah.edit(field.text ?? "", range: range, with: string) else { return false }
            field.text = result.text
            if let caret = field.position(from: field.beginningOfDocument, offset: result.caret) {
                field.selectedTextRange = field.textRange(from: caret, to: caret)
            }
            amount.wrappedValue = Rupiah.amount(from: result.text)
            return false
        }
    }
}
