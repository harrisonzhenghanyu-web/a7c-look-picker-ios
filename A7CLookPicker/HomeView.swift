import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @State private var goGallery = false
    @State private var goWatermark = false
    @State private var goLut = false

    var body: some View {
        NavigationStack {
            ZStack {
                Palette.paper.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        // Hero handwritten Scheme A logo
                        Image("LogoA7C")
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .frame(height: 176)
                            .padding(.horizontal, 10)
                            .padding(.top, 36)

                        // Subtle designer signature under logo corner
                        HStack(spacing: 6) {
                            Spacer()
                            Rectangle()
                                .fill(Palette.line)
                                .frame(width: 18, height: 1)
                            Text("Designed by 郑星星儿")
                                .font(.system(size: 12))
                                .foregroundColor(Palette.inkMute)
                        }
                        .padding(.top, 4)

                        // Minimal status row
                        HStack(spacing: 8) {
                            Circle()
                                .fill(store.wifiOnline ? Palette.green : Palette.amber)
                                .frame(width: 8, height: 8)
                            Text(store.wifiOnline ? "相机 Wi-Fi 已连接" : "相机 Wi-Fi 未连接")
                                .font(.system(size: 13))
                                .foregroundColor(Palette.inkDim)
                            Spacer()
                        }
                        .padding(.top, 26)

                        Rectangle()
                            .fill(Palette.line)
                            .frame(height: 1)
                            .padding(.top, 16)
                            .padding(.bottom, 24)

                        // 3 ultra-clean pure feature cards
                        VStack(spacing: 16) {
                            homeCard(title: "导图", icon: "photo.on.rectangle.angled", tint: Palette.green, circleBg: Palette.greenSoft, chevronTint: Palette.green) {
                                Haptics.tap()
                                goGallery = true
                            }
                            homeCard(title: "加水印", icon: "photo.artframe", tint: Palette.ink, circleBg: Palette.alt, chevronTint: Palette.inkMute) {
                                Haptics.tap()
                                goWatermark = true
                            }
                            homeCard(title: "导入 LUT", icon: "square.3.layers.3d", tint: Palette.ink, circleBg: Palette.alt, chevronTint: Palette.inkMute) {
                                Haptics.tap()
                                goLut = true
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 32)
                }
            }
            .onAppear { store.refreshWifiStatus() }
            .onChange(of: store.navigateToWatermark) { val in
                if val {
                    store.navigateToWatermark = false
                    goWatermark = true
                }
            }
            .navigationDestination(isPresented: $goGallery) { GalleryPickerView() }
            .navigationDestination(isPresented: $goWatermark) { WatermarkEditorView() }
            .navigationDestination(isPresented: $goLut) { LutManagerView() }
        }
        .tint(Palette.ink)
    }

    private func homeCard(title: String, icon: String, tint: Color, circleBg: Color, chevronTint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 18) {
                ZStack {
                    Circle().fill(circleBg).frame(width: 52, height: 52)
                    Image(systemName: icon)
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundColor(tint)
                }
                Text(title)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Palette.ink)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(chevronTint)
            }
            .padding(.horizontal, 20)
            .frame(height: 94)
            .background(Palette.white)
            .cornerRadius(24)
            .shadow(color: .black.opacity(0.03), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }
}
