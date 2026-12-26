import Photos
import PhotosUI
import SwiftUI

struct WatermarkEditorView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var items: [PhotoItem] = []
    @State private var curIdx = 0
    @State private var config = WatermarkConfig()
    @State private var previewCache: [UUID: UIImage] = [:]
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var showEditTag = false
    @State private var editPack = ""
    @State private var editLook = ""
    @State private var editStrength = "100"
    @State private var alertMsg: String? = nil
    @State private var isExporting = false
    @State private var exportProgress: Double = 0

    var body: some View {
        ZStack {
            Palette.paper.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top bar
                HStack(spacing: 8) {
                    Button { Haptics.tap(); dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(Palette.ink)
                            .frame(width: 36, height: 36)
                    }
                    Text("加水印")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Palette.ink)
                    Text(items.isEmpty ? "0 / 0" : "\(curIdx + 1) / \(items.count)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Palette.inkDim)
                        .padding(.horizontal, 10)
                        .frame(height: 24)
                        .background(Palette.alt)
                        .cornerRadius(12)
                    Spacer()

                    if !items.isEmpty {
                        Button("改标注") {
                            Haptics.tap()
                            let e = items[curIdx].entry
                            editPack = e?.pack ?? ""
                            editLook = e?.lookName ?? ""
                            editStrength = "\(e?.strength ?? 100)"
                            showEditTag = true
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Palette.ink)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(Palette.alt)
                        .cornerRadius(16)
                    }

                    PhotosPicker(selection: $pickerItems, maxSelectionCount: 30, matching: .images) {
                        Text("相册导入")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Palette.ink)
                            .padding(.horizontal, 14)
                            .frame(height: 32)
                            .background(Palette.white)
                            .cornerRadius(16)
                            .shadow(color: .black.opacity(0.04), radius: 3, y: 1)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                if isExporting {
                    ProgressView(value: exportProgress)
                        .tint(Palette.green)
                        .padding(.horizontal, 16)
                }

                // Swipeable Preview
                if items.isEmpty {
                    Spacer()
                    Text("尚未导入照片\n点击右上角「相册导入」选择原图\n（保留 EXIF 滤镜参数）")
                        .font(.system(size: 14))
                        .foregroundColor(Palette.inkMute)
                        .multilineTextAlignment(.center)
                    Spacer()
                } else {
                    TabView(selection: $curIdx) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                            ZStack {
                                if let img = previewCache[item.id] ?? item.thumbImage {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFit()
                                        .cornerRadius(4)
                                        .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 6)
                                } else {
                                    ProgressView()
                                }
                            }
                            .tag(idx)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .onChange(of: curIdx) { _ in renderCurrent() }

                    // Filmstrip thumbnail switcher
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                                let active = idx == curIdx
                                ZStack {
                                    if let t = item.thumbImage {
                                        Image(uiImage: t)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 44, height: 52)
                                            .clipped()
                                            .cornerRadius(7)
                                            .opacity(active ? 1.0 : 0.5)
                                    } else {
                                        RoundedRectangle(cornerRadius: 7)
                                            .fill(Palette.alt)
                                            .frame(width: 44, height: 52)
                                    }
                                    if active {
                                        RoundedRectangle(cornerRadius: 7)
                                            .stroke(Palette.ink, lineWidth: 2.5)
                                    }
                                }
                                .onTapGesture {
                                    Haptics.tap()
                                    curIdx = idx
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                    }
                }

                // Style pills
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(WatermarkStyle.allCases) { st in
                            let active = config.style == st
                            Button {
                                Haptics.tap()
                                config.style = st
                            } label: {
                                Text(st.rawValue)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(active ? .white : Palette.ink)
                                    .padding(.horizontal, 14)
                                    .frame(height: 30)
                                    .background(active ? Palette.ink : Palette.white)
                                    .cornerRadius(15)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                }

                // Display Info Toggle Card
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("展示信息")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(Palette.inkDim)
                        Spacer()
                        Toggle("浅底", isOn: $config.lightTheme)
                            .labelsHidden()
                            .tint(Palette.ink)
                            .scaleEffect(0.8)
                        Text("浅底")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(Palette.ink)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            infoChip("前缀", isOn: $config.showPrefix)
                            infoChip("SONY", isOn: $config.showLogo)
                            infoChip("滤镜包", isOn: $config.showPack)
                            infoChip("槽位#", isOn: $config.showSlot)
                            infoChip("强度%", isOn: $config.showStrength)
                            infoChip("参数", isOn: $config.showExif)
                            infoChip("时间", isOn: $config.showTime)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Palette.white)
                .cornerRadius(16)
                .padding(.horizontal, 16)
                .padding(.top, 4)

                // Export Buttons
                HStack(spacing: 12) {
                    Button {
                        Haptics.confirm()
                        exportPhotos(single: true)
                    } label: {
                        Text("导出当前张")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Palette.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(Palette.alt)
                            .cornerRadius(23)
                    }
                    .disabled(items.isEmpty || isExporting)

                    Button {
                        Haptics.confirm()
                        exportPhotos(single: false)
                    } label: {
                        Text(items.count > 1 ? "批量导出 (\(items.count))" : "批量导出")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Palette.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(Palette.amber)
                            .cornerRadius(23)
                    }
                    .disabled(items.isEmpty || isExporting)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            if !store.handoffItems.isEmpty {
                items = store.handoffItems
                store.handoffItems = []
                curIdx = 0
                renderCurrent()
            }
        }
        .onChange(of: config) { _ in renderCurrent() }
        .onChange(of: pickerItems) { newItems in
            guard !newItems.isEmpty else { return }
            importFromPhotosPicker(newItems)
        }
        .sheet(isPresented: $showEditTag) {
            VStack(spacing: 14) {
                Text("修改滤镜标注")
                    .font(.system(size: 18, weight: .bold))
                TextField("滤镜包名", text: $editPack)
                    .textFieldStyle(.roundedBorder)
                TextField("滤镜名", text: $editLook)
                    .textFieldStyle(.roundedBorder)
                TextField("强度 (0-100)", text: $editStrength)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                HStack(spacing: 12) {
                    Button("标为原片") {
                        items[curIdx].entry = LookEvent(pack: "", slot: 0, lookName: "Stock", strength: 0, isOff: true)
                        items[curIdx].status = "原片"
                        renderCurrent()
                        showEditTag = false
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Palette.alt)
                    .cornerRadius(22)
                    Button("应用") {
                        let st = min(100, max(0, Int(editStrength) ?? 100))
                        items[curIdx].entry = LookEvent(pack: editPack, slot: 0, lookName: editLook.isEmpty ? "未知滤镜" : editLook, strength: st)
                        items[curIdx].status = "手动"
                        renderCurrent()
                        showEditTag = false
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Palette.ink)
                    .cornerRadius(22)
                }
            }
            .padding(24)
            .background(Palette.paper.ignoresSafeArea())
            .presentationDetents([.height(300)])
        }
        .alert("提示", isPresented: Binding(get: { alertMsg != nil }, set: { if !$0 { alertMsg = nil } })) {
            Button("好", role: .cancel) {}
        } message: { Text(alertMsg ?? "") }
    }

    private func infoChip(_ label: String, isOn: Binding<Bool>) -> some View {
        Button {
            Haptics.tap()
            isOn.wrappedValue.toggle()
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(isOn.wrappedValue ? Palette.green : Color.clear)
                    .overlay(Circle().stroke(isOn.wrappedValue ? Palette.green : Palette.inkMute, lineWidth: 1))
                    .frame(width: 9, height: 9)
                Text(label)
                    .font(.system(size: 11, weight: isOn.wrappedValue ? .bold : .regular))
                    .foregroundColor(isOn.wrappedValue ? Palette.ink : Palette.inkDim)
            }
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(isOn.wrappedValue ? Palette.greenSoft : Palette.alt)
            .cornerRadius(13)
        }
        .buttonStyle(.plain)
    }

    private func importFromPhotosPicker(_ picked: [PhotosPickerItem]) {
        Task {
            let tmpDir = CameraWifiClient.cacheDir(sub: "album_imports")
            var loaded: [PhotoItem] = []
            for p in picked {
                if let data = try? await p.loadTransferable(type: Data.self) {
                    let url = tmpDir.appendingPathComponent("imp_\(UUID().uuidString.prefix(8)).jpg")
                    try? data.write(to: url)
                    let parsed = ExifAndThumb.parseHead(data: data, filename: url.lastPathComponent)
                    let thumb = parsed.thumb ?? ExifAndThumb.decodeOrientedImage(url: url, maxPixel: 240)
                    loaded.append(PhotoItem(fileURL: url, thumbImage: thumb, meta: parsed.meta, entry: parsed.entry, status: parsed.entry != nil ? "EXIF直读" : "未标注"))
                }
            }
            pickerItems = []
            if !loaded.isEmpty {
                items = loaded
                previewCache.removeAll()
                curIdx = 0
                renderCurrent()
            }
        }
    }

    private func renderCurrent() {
        guard curIdx < items.count else { return }
        let item = items[curIdx]
        let cfg = config
        Task.detached(priority: .userInitiated) {
            guard let src = ExifAndThumb.decodeOrientedImage(url: item.fileURL, maxPixel: 1440) else { return }
            let rendered = WatermarkRenderer.render(src: src, entry: item.entry, meta: item.meta, config: cfg)
            await MainActor.run {
                previewCache[item.id] = rendered
            }
        }
    }

    private func exportPhotos(single: Bool) {
        let targets = single ? [items[curIdx]] : items
        let cfg = config
        isExporting = true
        exportProgress = 0
        Task {
            var okCount = 0
            for (i, item) in targets.enumerated() {
                do {
                    let outData: Data
                    if cfg.style == .none {
                        outData = try Data(contentsOf: item.fileURL)
                    } else if let src = ExifAndThumb.decodeOrientedImage(url: item.fileURL, maxPixel: 4000),
                              let jpg = WatermarkRenderer.render(src: src, entry: item.entry, meta: item.meta, config: cfg).jpegData(compressionQuality: 0.95) {
                        outData = jpg
                    } else { continue }

                    try await PHPhotoLibrary.shared().performChanges {
                        let req = PHAssetCreationRequest.forAsset()
                        req.addResource(with: .photo, data: outData, options: nil)
                    }
                    okCount += 1
                } catch { }
                exportProgress = Double(i + 1) / Double(targets.count)
            }
            isExporting = false
            Haptics.success()
            alertMsg = "已导出 \(okCount)/\(targets.count) 张到系统相册！"
        }
    }
}
