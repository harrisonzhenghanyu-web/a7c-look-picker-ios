import Photos
import SwiftUI
import UniformTypeIdentifiers

struct GalleryPickerView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var isWifiMode = true
    @State private var entries: [GalleryEntry] = []
    @State private var selectedFilters: Set<String> = []
    @State private var unsavedOnly = false
    @State private var isLoading = false
    @State private var statusHint = "长按查看原图与滤镜信息"
    @State private var showFilterSheet = false
    @State private var showFileImporter = false
    @State private var previewIndex: Int? = nil
    @State private var showPreview = false
    @State private var goWatermark = false
    @State private var busyProgress: Double = 0
    @State private var showProgress = false
    @State private var alertMsg: String? = nil

    private let columns = [
        GridItem(.flexible(), spacing: 2),
        GridItem(.flexible(), spacing: 2),
        GridItem(.flexible(), spacing: 2)
    ]

    private var shownEntries: [GalleryEntry] {
        entries.filter { e in
            if unsavedOnly && store.savedNames.contains(e.name) { return false }
            if !selectedFilters.isEmpty && !selectedFilters.contains(e.filterLabel) { return false }
            return true
        }
    }

    private var selectedEntries: [GalleryEntry] {
        shownEntries.filter { $0.selected }
    }

    private var filterSummary: String {
        if selectedFilters.isEmpty && !unsavedOnly { return "滤镜：全部" }
        if selectedFilters.isEmpty && unsavedOnly { return "仅看未保存" }
        if selectedFilters.count == 1, let first = selectedFilters.first { return "滤镜：\(first)" }
        return "滤镜：\(selectedFilters.first ?? "") 等 \(selectedFilters.count) 项"
    }

    var body: some View {
        ZStack {
            Palette.paper.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top bar
                HStack(spacing: 10) {
                    Button { Haptics.tap(); dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(Palette.ink)
                            .frame(width: 36, height: 36)
                    }
                    Text("导图")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Palette.ink)

                    // Segmented toggle
                    HStack(spacing: 2) {
                        segButton("Wi-Fi", active: isWifiMode) { switchMode(true) }
                        segButton("SD 卡", active: !isWifiMode) { switchMode(false) }
                    }
                    .padding(3)
                    .background(Palette.alt)
                    .cornerRadius(18)

                    Button { Haptics.tap(); reloadCurrent() } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Palette.ink)
                            .frame(width: 36, height: 36)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                // Count + Filter Dropdown
                HStack(spacing: 10) {
                    Text("\(shownEntries.count) 张")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Palette.inkDim)

                    Button {
                        Haptics.tap()
                        showFilterSheet = true
                    } label: {
                        HStack {
                            Text(filterSummary)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(Palette.ink)
                                .lineLimit(1)
                            Spacer()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Palette.inkDim)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(Palette.white)
                        .cornerRadius(17)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

                if showProgress {
                    ProgressView(value: busyProgress)
                        .tint(Palette.green)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 6)
                }

                // Grid
                if isLoading && entries.isEmpty {
                    Spacer()
                    ProgressView("正在读取相机照片…")
                        .tint(Palette.ink)
                    Spacer()
                } else if entries.isEmpty {
                    Spacer()
                    VStack(spacing: 14) {
                        Text(isWifiMode ? "请先连接相机热点\nDIRECT-xxxx:ILCE-7C" : "点击下方按钮从「文件」选择\nSD 卡 DCIM 目录里的 JPG")
                            .font(.system(size: 14))
                            .foregroundColor(Palette.inkDim)
                            .multilineTextAlignment(.center)
                        Button(isWifiMode ? "重试连接" : "选择照片 / SD 卡") {
                            Haptics.tap()
                            if isWifiMode { reloadCurrent() } else { showFileImporter = true }
                        }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 24)
                        .frame(height: 40)
                        .background(Palette.ink)
                        .cornerRadius(20)
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 2) {
                            ForEach(shownEntries) { item in
                                thumbCell(item)
                            }
                        }
                        .padding(2)
                    }
                }

                Text(statusHint)
                    .font(.system(size: 11))
                    .foregroundColor(Palette.inkMute)
                    .padding(.vertical, 6)

                // Sticky Bottom Action Bar
                VStack(spacing: 10) {
                    HStack {
                        Button("全选") {
                            Haptics.tap()
                            for s in shownEntries { setSelected(id: s.id, true) }
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Palette.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 28)
                        .background(Palette.alt)
                        .cornerRadius(14)

                        Button("反选") {
                            Haptics.tap()
                            for s in shownEntries { setSelected(id: s.id, !s.selected) }
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Palette.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 28)
                        .background(Palette.alt)
                        .cornerRadius(14)

                        Spacer()
                        let mb = Double(selectedEntries.reduce(0) { $0 + $1.sizeBytes }) / (1024 * 1024)
                        Text(selectedEntries.isEmpty ? "已选 0 张" : String(format: "已选 %d 张 · %.1f MB", selectedEntries.count, mb))
                            .font(.system(size: 12))
                            .foregroundColor(Palette.inkDim)
                    }

                    HStack(spacing: 10) {
                        Button {
                            Haptics.confirm()
                            saveOriginalsToPhotos()
                        } label: {
                            Text(selectedEntries.isEmpty ? "保存原图" : "保存原图 (\(selectedEntries.count))")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(Palette.ink)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(Palette.alt)
                                .cornerRadius(23)
                        }

                        Button {
                            Haptics.confirm()
                            sendToWatermark(selectedEntries)
                        } label: {
                            Text(selectedEntries.isEmpty ? "去加水印" : "去加水印 (\(selectedEntries.count))")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(Palette.green)
                                .cornerRadius(23)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 14)
                .background(Palette.white.shadow(color: .black.opacity(0.05), radius: 8, y: -2))
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            if entries.isEmpty { reloadCurrent() }
        }
        .navigationDestination(isPresented: $goWatermark) {
            WatermarkEditorView()
        }
        .sheet(isPresented: $showFilterSheet) {
            FilterSheetView(entries: entries, selectedFilters: $selectedFilters, unsavedOnly: $unsavedOnly, savedNames: store.savedNames)
        }
        .fullScreenCover(isPresented: $showPreview) {
            let list = shownEntries
            if let start = previewIndex, !list.isEmpty {
                PhotoPreviewPager(
                    entries: $entries,
                    shownIds: list.map { $0.id },
                    startIndex: min(start, list.count - 1),
                    wifiHost: store.wifiHost,
                    onGoWatermark: { targets in
                        showPreview = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                            sendToWatermark(targets)
                        }
                    }
                )
            }
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.jpeg, .folder], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result {
                loadLocalURLs(urls)
            }
        }
        .alert("提示", isPresented: Binding(get: { alertMsg != nil }, set: { if !$0 { alertMsg = nil } })) {
            Button("好", role: .cancel) {}
        } message: { Text(alertMsg ?? "") }
    }

    private func segButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(active ? .white : Palette.inkDim)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background(active ? Palette.ink : Color.clear)
                .cornerRadius(15)
        }
        .buttonStyle(.plain)
    }

    private func thumbCell(_ item: GalleryEntry) -> some View {
        GeometryReader { geo in
            ZStack {
                if let img = item.thumb {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.width * 1.08)
                        .clipped()
                } else {
                    Rectangle().fill(Palette.alt)
                }

                if item.selected {
                    Rectangle()
                        .stroke(Palette.green, lineWidth: 3.5)
                }

                VStack {
                    HStack {
                        if !item.shortBadge.isEmpty {
                            Text(item.shortBadge)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(Palette.ink)
                                .lineLimit(1)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Palette.white.opacity(0.92))
                                .cornerRadius(6)
                        }
                        Spacer()
                        ZStack {
                            Circle()
                                .fill(item.selected ? Palette.green : Palette.white.opacity(0.9))
                                .frame(width: 22, height: 22)
                            if item.selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.white)
                            }
                        }
                    }
                    .padding(6)

                    Spacer()

                    if store.savedNames.contains(item.name) {
                        HStack {
                            Spacer()
                            Text("已存")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Palette.ink.opacity(0.85))
                                .cornerRadius(4)
                        }
                        .padding(5)
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                Haptics.tap()
                setSelected(id: item.id, !item.selected)
            }
            .onLongPressGesture(minimumDuration: 0.35) {
                Haptics.confirm()
                if let i = shownEntries.firstIndex(where: { $0.id == item.id }) {
                    previewIndex = i
                    showPreview = true
                }
            }
        }
        .aspectRatio(1.0 / 1.08, contentMode: .fit)
    }

    private func setSelected(id: String, _ val: Bool) {
        if let i = entries.firstIndex(where: { $0.id == id }) {
            entries[i].selected = val
        }
    }

    private func switchMode(_ wifi: Bool) {
        isWifiMode = wifi
        selectedFilters.removeAll()
        unsavedOnly = false
        reloadCurrent()
    }

    private func reloadCurrent() {
        entries.removeAll()
        if isWifiMode {
            loadWifi()
        } else {
            showFileImporter = true
        }
    }

    private func loadWifi() {
        let host = store.wifiHost
        isLoading = true
        statusHint = "正在读取相机照片…"
        Task {
            do {
                let remote = try await CameraWifiClient.listPhotos(host: host)
                let sorted = remote.sorted {
                    let d0 = $0.dir ?? "100MSDCF"
                    let d1 = $1.dir ?? "100MSDCF"
                    if d0 != d1 { return d0 > d1 }
                    return $0.name > $1.name
                }
                entries = sorted.map {
                    GalleryEntry(id: "wifi:\($0.dir ?? "100MSDCF")/\($0.name)", name: $0.name, sizeBytes: $0.size, isWifi: true, wifiDir: $0.dir ?? "100MSDCF", localURL: nil)
                }
                isLoading = false
                statusHint = "长按查看原图与滤镜信息"
                await loadHeadsLazily(host: host)
            } catch {
                isLoading = false
                statusHint = "连接失败：\(error.localizedDescription)"
            }
        }
    }

    private func loadHeadsLazily(host: String) async {
        let snapshot = entries
        for item in snapshot {
            if Task.isCancelled || !isWifiMode { break }
            do {
                let head = try await CameraWifiClient.fetchHead(host: host, name: item.name, dir: item.wifiDir)
                let parsed = ExifAndThumb.parseHead(data: head, filename: item.name)
                if let idx = entries.firstIndex(where: { $0.id == item.id }) {
                    entries[idx].meta = parsed.meta
                    entries[idx].entry = parsed.entry
                    entries[idx].thumb = parsed.thumb
                    entries[idx].status = parsed.entry != nil ? "EXIF直读" : "未标注"
                }
            } catch {
                // Continue loading remaining thumbnails
            }
        }
    }

    private func loadLocalURLs(_ urls: [URL]) {
        isLoading = true
        Task {
            var found: [GalleryEntry] = []
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                var isDir: ObjCBool = false
                if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                    if let en = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) {
                        for case let f as URL in en {
                            if ["jpg", "jpeg"].contains(f.pathExtension.lowercased()) {
                                let p = ExifAndThumb.parseFullFile(url: f)
                                let sz = (try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
                                found.append(GalleryEntry(id: "sd:\(f.path)", name: f.lastPathComponent, sizeBytes: sz, isWifi: false, wifiDir: "", localURL: f, thumb: p.thumb, meta: p.meta, entry: p.entry, status: p.entry != nil ? "EXIF直读" : "未标注"))
                            }
                        }
                    }
                } else if ["jpg", "jpeg"].contains(url.pathExtension.lowercased()) {
                    let p = ExifAndThumb.parseFullFile(url: url)
                    let sz = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
                    found.append(GalleryEntry(id: "sd:\(url.path)", name: url.lastPathComponent, sizeBytes: sz, isWifi: false, wifiDir: "", localURL: url, thumb: p.thumb, meta: p.meta, entry: p.entry, status: p.entry != nil ? "EXIF直读" : "未标注"))
                }
            }
            entries = found.sorted { $0.name > $1.name }
            isLoading = false
        }
    }

    private func saveOriginalsToPhotos() {
        let sel = selectedEntries
        guard !sel.isEmpty else { alertMsg = "请先勾选要保存的照片"; return }
        showProgress = true
        busyProgress = 0
        let host = store.wifiHost
        Task {
            var okNames: [String] = []
            for (i, e) in sel.enumerated() {
                do {
                    let fileURL: URL
                    if e.isWifi {
                        fileURL = try await CameraWifiClient.downloadPhoto(host: host, name: e.name, dir: e.wifiDir)
                    } else if let u = e.localURL {
                        fileURL = u
                    } else { continue }
                    let raw = try Data(contentsOf: fileURL)
                    try await PHPhotoLibrary.shared().performChanges {
                        let req = PHAssetCreationRequest.forAsset()
                        req.addResource(with: .photo, data: raw, options: nil)
                    }
                    okNames.append(e.name)
                } catch { }
                busyProgress = Double(i + 1) / Double(sel.count)
            }
            store.markSaved(okNames)
            showProgress = false
            Haptics.success()
            alertMsg = "已无损保存 \(okNames.count)/\(sel.count) 张原图至系统相册（完整保留 EXIF 滤镜信息）"
        }
    }

    private func sendToWatermark(_ sel: [GalleryEntry]) {
        guard !sel.isEmpty else { alertMsg = "请先勾选照片"; return }
        showProgress = true
        busyProgress = 0
        let host = store.wifiHost
        Task {
            var items: [PhotoItem] = []
            for (i, e) in sel.enumerated() {
                do {
                    let u: URL
                    if e.isWifi {
                        u = try await CameraWifiClient.downloadPhoto(host: host, name: e.name, dir: e.wifiDir)
                    } else if let lu = e.localURL {
                        u = lu
                    } else { continue }
                    let meta = e.meta ?? PhotoMeta(filename: e.name)
                    items.append(PhotoItem(fileURL: u, thumbImage: e.thumb, meta: meta, entry: e.entry, status: e.status.isEmpty ? "EXIF直读" : e.status))
                } catch { }
                busyProgress = Double(i + 1) / Double(sel.count)
            }
            showProgress = false
            if items.isEmpty {
                alertMsg = "读取原图失败"
                return
            }
            store.handoffItems = items
            goWatermark = true
        }
    }
}

private struct FilterSheetView: View {
    @Environment(\.dismiss) private var dismiss
    let entries: [GalleryEntry]
    @Binding var selectedFilters: Set<String>
    @Binding var unsavedOnly: Bool
    let savedNames: Set<String>
    @State private var tempSel: Set<String> = []
    @State private var tempUnsaved = false

    private var filterCounts: [(String, Int)] {
        var map: [String: Int] = [:]
        for e in entries { map[e.filterLabel, default: 0] += 1 }
        return map.sorted { $0.value > $1.value }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("筛选滤镜（可多选）")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Palette.ink)
                Spacer()
                Button("重置") {
                    Haptics.tap()
                    selectedFilters.removeAll()
                    unsavedOnly = false
                    dismiss()
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Palette.inkDim)
            }

            Toggle("仅看未保存照片", isOn: $tempUnsaved)
                .font(.system(size: 15, weight: .bold))
                .tint(Palette.green)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .background(Palette.white)
                .cornerRadius(16)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(filterCounts, id: \.0) { label, count in
                        let checked = tempSel.contains(label)
                        Button {
                            Haptics.tap()
                            if checked { tempSel.remove(label) } else { tempSel.insert(label) }
                        } label: {
                            HStack {
                                Image(systemName: checked ? "checkmark.square.fill" : "square")
                                    .foregroundColor(checked ? Palette.green : Palette.inkMute)
                                    .font(.system(size: 18))
                                Text(label)
                                    .font(.system(size: 14, weight: checked ? .bold : .regular))
                                    .foregroundColor(Palette.ink)
                                Spacer()
                                Text("\(count) 张")
                                    .font(.system(size: 12))
                                    .foregroundColor(Palette.inkDim)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 48)
                            .background(checked ? Palette.greenSoft : Palette.white)
                            .cornerRadius(14)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Button {
                Haptics.confirm()
                selectedFilters = tempSel
                unsavedOnly = tempUnsaved
                dismiss()
            } label: {
                Text(tempSel.isEmpty ? "应用筛选" : "应用筛选（已选 \(tempSel.count) 项）")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Palette.ink)
                    .cornerRadius(24)
            }
        }
        .padding(20)
        .background(Palette.paper.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .onAppear {
            tempSel = selectedFilters
            tempUnsaved = unsavedOnly
        }
    }
}

private struct PhotoPreviewPager: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var entries: [GalleryEntry]
    let shownIds: [String]
    let startIndex: Int
    let wifiHost: String
    let onGoWatermark: ([GalleryEntry]) -> Void

    @State private var curIdx = 0
    @State private var fullImages: [String: UIImage] = [:]

    private var currentEntry: GalleryEntry? {
        guard curIdx < shownIds.count else { return nil }
        let id = shownIds[curIdx]
        return entries.first { $0.id == id }
    }

    private var selectedList: [GalleryEntry] {
        shownIds.compactMap { id in entries.first { $0.id == id && $0.selected } }
    }

    var body: some View {
        ZStack {
            Color(hex: 0x141412).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { Haptics.tap(); dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 36, height: 36)
                    }
                    Spacer()
                    Text("\(currentEntry?.name ?? "")  (\(curIdx + 1)/\(shownIds.count))")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Button {
                        toggleCurrent()
                    } label: {
                        Text(currentEntry?.selected == true ? "已选" : "未选")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(currentEntry?.selected == true ? .white : Palette.ink)
                            .padding(.horizontal, 12)
                            .frame(height: 28)
                            .background(currentEntry?.selected == true ? Palette.green : Palette.alt)
                            .cornerRadius(14)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)

                TabView(selection: $curIdx) {
                    ForEach(Array(shownIds.enumerated()), id: \.offset) { idx, id in
                        if let e = entries.first(where: { $0.id == id }) {
                            ZStack {
                                if let img = fullImages[id] ?? e.thumb {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFit()
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(e.selected ? Palette.green : Color.clear, lineWidth: 5)
                                        )
                                        .padding(12)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { toggleCurrent() }
                            .tag(idx)
                        }
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .onChange(of: curIdx) { _ in loadFullForCurrent() }

                // Warm paper info card
                if let e = currentEntry {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(e.status.isEmpty ? "EXIF 直读" : e.status)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(Palette.green)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(Palette.greenSoft)
                            .cornerRadius(10)
                        Text(e.filterLabel)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(Palette.ink)
                        if let ev = e.entry {
                            Text("强度 \(ev.strength)%  ·  槽位 #\(ev.slot)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Palette.inkDim)
                        }
                        if let m = e.meta, !m.exifLine.isEmpty {
                            Text(m.exifLine)
                                .font(.system(size: 12))
                                .foregroundColor(Palette.inkMute)
                        }

                        HStack(spacing: 10) {
                            Button(e.selected ? "取消勾选" : "勾选") {
                                toggleCurrent()
                            }
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Palette.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(Palette.alt)
                            .cornerRadius(21)

                            let sc = selectedList.count
                            Button(sc > 1 ? "批量加水印 (\(sc))" : "单张加水印") {
                                Haptics.confirm()
                                onGoWatermark(sc > 1 ? selectedList : [e])
                            }
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(Palette.ink)
                            .cornerRadius(21)
                        }
                        .padding(.top, 8)
                    }
                    .padding(18)
                    .background(Palette.paper)
                    .cornerRadius(24)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 14)
                }
            }
        }
        .onAppear {
            curIdx = startIndex
            loadFullForCurrent()
        }
    }

    private func toggleCurrent() {
        guard let e = currentEntry, let i = entries.firstIndex(where: { $0.id == e.id }) else { return }
        Haptics.tap()
        entries[i].selected.toggle()
    }

    private func loadFullForCurrent() {
        guard let e = currentEntry, fullImages[e.id] == nil else { return }
        Task {
            if !e.isWifi, let u = e.localURL {
                if let img = ExifAndThumb.decodeOrientedImage(url: u, maxPixel: 1800) {
                    fullImages[e.id] = img
                }
            } else if e.isWifi {
                if let u = try? await CameraWifiClient.downloadPhoto(host: wifiHost, name: e.name, dir: e.wifiDir),
                   let img = ExifAndThumb.decodeOrientedImage(url: u, maxPixel: 1800) {
                    fullImages[e.id] = img
                }
            }
        }
    }
}
