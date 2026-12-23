import SwiftUI

/// CarPlay ekranında sistem klavyesi açılmadığı için kullanılan Türkçe Q klavye.
/// Dokunuşlar önce WebView'daki odaklı alana, odak yoksa yerleşik adres çubuğuna iletilir.
struct CarKeyboardView: View {
    var onText: (String) -> Void
    var onBackspace: () -> Void
    var onSubmit: () -> Void

    @State private var mode: KeyboardMode = .letters
    @State private var shifted = false

    private enum KeyboardMode {
        case letters
        case symbols
    }

    private enum KeyStyle {
        case normal
        case special
        case accent

        var background: Color {
            switch self {
            case .normal: return Color(red: 0.118, green: 0.157, blue: 0.247)
            case .special: return Color(red: 0.192, green: 0.251, blue: 0.376)
            case .accent: return Color(red: 0.282, green: 0.902, blue: 0.671)
            }
        }

        var foreground: Color {
            switch self {
            case .normal, .special: return .white
            case .accent: return Color(red: 0.024, green: 0.071, blue: 0.110)
            }
        }
    }

    private struct KeyButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .opacity(configuration.isPressed ? 0.55 : 1.0)
                .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
        }
    }

    // MARK: Tuş dizilimleri

    private static let letterRow1: [(lower: String, upper: String)] = [
        ("q", "Q"), ("w", "W"), ("e", "E"), ("r", "R"), ("t", "T"), ("y", "Y"),
        ("u", "U"), ("ı", "I"), ("o", "O"), ("p", "P"), ("ğ", "Ğ")
    ]

    private static let letterRow2: [(lower: String, upper: String)] = [
        ("a", "A"), ("s", "S"), ("d", "D"), ("f", "F"), ("g", "G"),
        ("h", "H"), ("j", "J"), ("k", "K"), ("l", "L"), ("ş", "Ş")
    ]

    private static let letterRow3: [(lower: String, upper: String)] = [
        ("z", "Z"), ("x", "X"), ("c", "C"), ("v", "V"), ("b", "B"),
        ("n", "N"), ("m", "M"), ("ö", "Ö"), ("ç", "Ç"), ("ü", "Ü")
    ]

    private static let symbolRow1 = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
    private static let symbolRow2 = ["-", "_", ":", "?", "!", "@", "#", "%", "&", "*"]
    private static let symbolRow3 = ["(", ")", "[", "]", "\"", "'", "+", "=", "/", "$"]

    // MARK: Görünüm

    var body: some View {
        VStack(spacing: 5) {
            if mode == .letters {
                lettersLayout
            } else {
                symbolsLayout
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.030, green: 0.042, blue: 0.078))
    }

    private var lettersLayout: some View {
        VStack(spacing: 5) {
            letterRow(Self.letterRow1)
            letterRow(Self.letterRow2).padding(.horizontal, 14)

            HStack(spacing: 5) {
                keyView(title: "⇧", width: 58, style: shifted ? .accent : .special) {
                    shifted.toggle()
                }
                ForEach(0..<Self.letterRow3.count, id: \.self) { index in
                    let pair = Self.letterRow3[index]
                    keyView(title: shifted ? pair.upper : pair.lower) {
                        type(pair)
                    }
                }
                keyView(title: "⌫", width: 60, style: .special) {
                    onBackspace()
                }
            }
            .frame(maxHeight: .infinity)

            HStack(spacing: 5) {
                keyView(title: "123", width: 68, style: .special) { mode = .symbols }
                keyView(title: ".com", width: 68, style: .special) { onText(".com") }
                keyView(title: "/", width: 46, style: .special) { onText("/") }
                keyView(title: "boşluk") { onText(" ") }
                keyView(title: "Git", width: 92, style: .accent) { onSubmit() }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private var symbolsLayout: some View {
        VStack(spacing: 5) {
            symbolRow(Self.symbolRow1)
            symbolRow(Self.symbolRow2)
            symbolRow(Self.symbolRow3)

            HStack(spacing: 5) {
                keyView(title: "ABC", width: 68, style: .special) { mode = .letters }
                keyView(title: ".com", width: 68, style: .special) { onText(".com") }
                keyView(title: ".", width: 46, style: .special) { onText(".") }
                keyView(title: "boşluk") { onText(" ") }
                keyView(title: "Git", width: 92, style: .accent) { onSubmit() }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func letterRow(_ row: [(lower: String, upper: String)]) -> some View {
        HStack(spacing: 5) {
            ForEach(0..<row.count, id: \.self) { index in
                let pair = row[index]
                keyView(title: shifted ? pair.upper : pair.lower) {
                    type(pair)
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func symbolRow(_ row: [String]) -> some View {
        HStack(spacing: 5) {
            ForEach(0..<row.count, id: \.self) { index in
                let symbol = row[index]
                keyView(title: symbol) {
                    onText(symbol)
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func type(_ pair: (lower: String, upper: String)) {
        onText(shifted ? pair.upper : pair.lower)
        if shifted {
            shifted = false
        }
    }

    private func keyView(
        title: String,
        width: CGFloat? = nil,
        style: KeyStyle = .normal,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Group {
                if let width = width {
                    keyText(title: title, style: style)
                        .frame(width: width)
                        .frame(maxHeight: .infinity)
                } else {
                    keyText(title: title, style: style)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(style.background)
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(KeyButtonStyle())
    }

    private func keyText(title: String, style: KeyStyle) -> some View {
        Text(title)
            .font(.system(size: title.count > 1 ? 17 : 21, weight: style == .accent ? .heavy : .semibold, design: .rounded))
            .foregroundColor(style.foreground)
            .lineLimit(1)
            .minimumScaleFactor(0.55)
    }
}
