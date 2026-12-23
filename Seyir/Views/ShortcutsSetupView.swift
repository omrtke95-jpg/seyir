import SwiftUI
import UIKit

struct ShortcutsSetupView: View {
    @State private var copiedURL: String?

    private let connectURL = "seyir://carplay/connected"
    private let disconnectURL = "seyir://carplay/disconnected"

    var body: some View {
        ZStack {
            Theme.backgroundGradient.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    InfoBanner(
                        icon: "bolt.fill",
                        title: "Neden iki otomasyon?",
                        message: "iOS, üçüncü taraf uygulamalara CarPlay bağlantısını arka planda doğrudan bildirmez. Bu iki Kısayol otomasyonu, CarPlay bağlanınca ve ayrılınca Seyir'e haber verir. Böylece araç ekranında uygulamayı açmanıza gerek kalmadan kayıt otomatik başlar ve biter.",
                        tint: Theme.purple
                    )

                    stepCard(
                        number: 1,
                        title: "CarPlay otomasyonunu oluştur",
                        detail: "Kısayollar uygulamasını açın → Otomasyon sekmesi → sağ üstteki + → CarPlay'i seçin."
                    )

                    stepCard(
                        number: 2,
                        title: "\"Bağlandığında\" için ayarla",
                        detail: "\"Bağlandığında\" seçeneğini işaretleyin, \"Hemen Çalıştır\"ı seçin (Onay İste kapalı) ve \"Yeni Boş Otomasyon\"a dokunun."
                    )

                    stepCard(
                        number: 3,
                        title: "\"URL'yi Aç\" eylemini ekleyin",
                        detail: "Eylem ekle → \"URL'yi Aç\" → aşağıdaki bağlanma adresini yapıştırın ve otomasyonu kaydedin.",
                        url: connectURL
                    )

                    stepCard(
                        number: 4,
                        title: "\"Ayrıldığında\" için tekrarlayın",
                        detail: "Aynı adımlarla ikinci bir otomasyon oluşturun; CarPlay için \"Ayrıldığında\" seçeneğini işaretleyip aşağıdaki ayrılma adresini kullanın.",
                        url: disconnectURL
                    )

                    Button {
                        open("shortcuts://")
                    } label: {
                        Label("Kısayollar'ı Aç", systemImage: "arrow.up.forward.app.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())

                    VStack(alignment: .leading, spacing: 8) {
                        Text("İpuçları")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)
                        tipRow("Otomasyonun \"Çalıştırmadan Önce Sor\" seçeneği kapalı olmalı.")
                        tipRow("iOS, arka planda URL açma isteğini kısa bir bildirimle gösterebilir; bu normaldir.")
                        tipRow("Otomasyonları kurmasanız bile araç ekranında Seyir'i açtığınızda kayıt otomatik başlar ve ayrıldığınızda biter.")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()

                    simulationCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("Kısayol Kurulumu")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(Theme.bg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    // MARK: Adım kartları

    private func stepCard(number: Int, title: String, detail: String, url: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Text("\(number)")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(red: 0.03, green: 0.10, blue: 0.08))
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Theme.accent))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Text(detail)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let url {
                urlBox(url)
                    .padding(.leading, 38)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func urlBox(_ url: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "link")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.accent)
            Text(url)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Spacer(minLength: 4)
            Button {
                copy(url)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: copiedURL == url ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11, weight: .bold))
                    Text(copiedURL == url ? "Kopyalandı" : "Kopyala")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                }
                .foregroundStyle(copiedURL == url ? Theme.accent : Theme.blue)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.white.opacity(0.07)))
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.bgElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
    }

    private func tipRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(Theme.accent.opacity(0.6))
                .frame(width: 5, height: 5)
                .padding(.top, 6)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Simülasyon

    private var simulationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Simülasyon", subtitle: "CarPlay olmadan akışı test edin")

            Text("Bağlanmayı simüle edince kayıt başlar. Ayrılmayı simüle edince kayıt biter; 50 m üzerindeki yolculuk kaydedilir ve bildirim gönderilir. Konum izni ve konum servisleri açık olmalıdır.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                Button {
                    open(connectURL)
                } label: {
                    Label("Bağlanmayı Simüle Et (Kaydı Başlat)", systemImage: "car.fill")
                }
                .buttonStyle(SoftButtonStyle(tint: Theme.accent))

                Button {
                    open(disconnectURL)
                } label: {
                    Label("Ayrılmayı Simüle Et (Kaydı Bitir)", systemImage: "stop.fill")
                }
                .buttonStyle(SoftButtonStyle(tint: Theme.amber))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    // MARK: Eylemler

    private func copy(_ url: String) {
        UIPasteboard.general.string = url
        copiedURL = url
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            if copiedURL == url { copiedURL = nil }
        }
    }

    private func open(_ string: String) {
        guard let url = URL(string: string) else { return }
        UIApplication.shared.open(url)
    }
}
