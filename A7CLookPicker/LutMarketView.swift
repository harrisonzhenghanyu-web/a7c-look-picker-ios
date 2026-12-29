import SwiftUI

struct LutMarketView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var packs: [MarketPack] = []
    @State private var selectedCat = "全部"
    @State private var searchText = ""
    @State private var statusMsg = "正在同步滤镜清单…"
    @State private var downloadingIds: Set<String> = []
    @State private var detailPack: MarketPack? = nil
    @State private var showSourceSheet = false
    @State private var sourceURLInput = MarketRepository.catalogURL
    @State private var shareURL: URL? = nil
    @State private var showShare = false
    @State private var alertMsg: String? = nil

    // 12-pack full merge state
    @State private var showMergePicker = false
    @State private var mergeCandidates: [RemotePack] = []
    @State private var pendingMergeLooks: [LutLookRecord] = []
    @State private var pendingMergeTitle = ""
    @State private var cacheVersion = 0

    private var categories: [String] {
        var list = ["全部", "已下载"]
        var seen = Set(list)
        for p in packs {
            for c in p.category where seen.insert(c).inserted {
                list.append(c)
            }
        }
        return list
    }

    private var filteredPacks: [MarketPack] {
        _ = cacheVersion
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return packs.filter { p in
            let catOk: Bool
            if selectedCat == "全部" {
                catOk = true
            } else if selectedCat == "已下载" {
                catOk = MarketRepository.isDownloaded(p)
            } else {
                catOk = p.category.contains { $0.caseInsensitiveCompare(selectedCat) == .orderedSame }
            }
            let qOk = q.isEmpty ||
                p.name.lowercased().contains(q) ||
                p.author.lowercased().contains(q) ||
                p.description.lowercased().contains(q) ||
                p.category.contains { $0.lowercased().contains(q) } ||
                p.looks.contains { $0.lowercased().contains(q) }
            return catOk && qOk
        }
    }

    var body: some View {
        ZStack {
            Palette.paper.ignoresSafeArea()

            VStack(spacing: 0) {
                // Top bar
                HStack {
                    Button { Haptics.tap(); dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(Palette.ink)
                            .frame(width: 36, height: 36)
                    }
                    Spacer()
                    Text("LUT 市场")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(Palette.ink)
                    Spacer()
                    Button("源地址") {
                        Haptics.tap()
                        sourceURLInput = MarketRepository.catalogURL
                        showSourceSheet = true
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Palette.green)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)

                // Search bar
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(Palette.inkMute)
                        .font(.system(size: 14))
                    TextField("搜索滤镜包、作者或风格…", text: $searchText)
                        .font(.system(size: 14))
                        .foregroundColor(Palette.ink)
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(Palette.inkMute)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(Palette.white)
                .cornerRadius(20)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)

                // Category chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(categories, id: \.self) { cat in
                            let active = cat == selectedCat
                            Button(cat) {
                                Haptics.tap()
                                selectedCat = cat
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(active ? .white : Palette.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(active ? Palette.ink : Palette.alt)
                            .cornerRadius(16)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 8)

                // Status bar
                HStack {
                    Text(statusMsg)
                        .font(.system(size: 12))
                        .foregroundColor(Palette.inkDim)
                        .lineLimit(1)
                    Spacer()
                    Button("刷新") {
                        Haptics.tap()
                        loadCatalog(force: true)
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Palette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Palette.alt)
                    .cornerRadius(12)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Palette.white)
                .cornerRadius(16)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

                // List
                ScrollView {
                    LazyVStack(spacing: 12) {
                        if filteredPacks.isEmpty {
                            Text(packs.isEmpty ? "暂未获取到滤镜包\n联网后点「刷新」，或点击右上角「源地址」切换 CDN。" : "没有符合条件的滤镜包")
                                .font(.system(size: 13))
                                .foregroundColor(Palette.inkDim)
                                .multilineTextAlignment(.center)
                                .padding(.vertical, 60)
                                .padding(.horizontal, 24)
                        } else {
                            ForEach(filteredPacks) { pack in
                                MarketPackCard(
                                    pack: pack,
                                    isDownloaded: MarketRepository.isDownloaded(pack),
                                    hasUpdate: MarketRepository.hasUpdate(pack),
                                    isDownloading: downloadingIds.contains(pack.id),
                                    onTap: { detailPack = pack },
                                    onDownload: { download(pack) },
                                    onExport: { exportCached(pack) },
                                    onPush: { pushToCamera(pack) }
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
        .navigationBarHidden(true)
        .onAppear { loadCatalog(force: false) }
        .sheet(item: $detailPack) { pack in
            MarketDetailSheet(
                pack: pack,
                isDownloaded: MarketRepository.isDownloaded(pack),
                hasUpdate: MarketRepository.hasUpdate(pack),
                isDownloading: downloadingIds.contains(pack.id),
                onDownload: { download(pack) },
                onExport: { exportCached(pack) },
                onPush: { pushToCamera(pack) }
            )
        }
        .sheet(isPresented: $showSourceSheet) {
            sourceSheetView
        }
        .sheet(isPresented: $showShare) {
            if let u = shareURL {
                ShareSheet(items: [u])
            }
        }
        .confirmationDialog(
            "相机滤镜包已满（12 / 12）",
            isPresented: $showMergePicker,
            titleVisibility: .visible
        ) {
            ForEach(mergeCandidates) { cand in
                let used = usedSlots(size: cand.size)
                let free = max(0, LutBundle.maxSlots - used)
                Button("合并到 \(cand.name)（剩 \(free) 位）") {
                    mergeInto(target: cand)
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("「\(pendingMergeTitle)」含 \(pendingMergeLooks.count) 款滤镜。选择还有空位的现有包进行合并，或返回「导入 LUT」删除旧包。")
        }
        .alert("提示", isPresented: Binding(get: { alertMsg != nil }, set: { if !$0 { alertMsg = nil } })) {
            Button("好", role: .cancel) {}
        } message: {
            Text(alertMsg ?? "")
        }
    }

    private var sourceSheetView: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("清单地址 (catalog.json)")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Palette.ink)
                TextField("https://.../catalog.json", text: $sourceURLInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(Palette.white)
                    .cornerRadius(12)
                HStack(spacing: 10) {
                    Button("GitHub 默认源") {
                        sourceURLInput = MarketRepository.defaultCatalogURL
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Palette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Palette.alt)
                    .cornerRadius(16)

                    Button("jsDelivr 加速源") {
                        sourceURLInput = MarketRepository.jsDelivrCatalogURL
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Palette.green)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Palette.green.opacity(0.14))
                    .cornerRadius(16)
                }
                Spacer()
            }
            .padding(16)
            .background(Palette.paper.ignoresSafeArea())
            .navigationTitle("市场源地址")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showSourceSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存并刷新") {
                        MarketRepository.catalogURL = sourceURLInput
                        showSourceSheet = false
                        loadCatalog(force: true)
                    }
                }
            }
        }
        .presentationDetents([.height(280)])
    }

    private func usedSlots(size: Int64) -> Int {
        let body = max(0, size - Int64(LutBundle.headerSize + 4))
        return Int(body / Int64(LutBundle.recSize))
    }

    private func loadCatalog(force: Bool) {
        if !force, let cached = MarketRepository.readCachedCatalog() {
            packs = cached.packs
            statusMsg = "已加载本地缓存（\(packs.count) 个包），同步中…"
        } else {
            statusMsg = "正在刷新市场清单…"
        }
        let urlStr = MarketRepository.catalogURL
        Task {
            do {
                let catalog = try await MarketRepository.fetchCatalog(urlString: urlStr)
                packs = catalog.packs
                let datePart = String(catalog.updatedAt.prefix(10))
                statusMsg = datePart.isEmpty
                    ? "在线已同步 \(packs.count) 个滤镜包"
                    : "在线已同步 \(packs.count) 个滤镜包 · \(datePart)"
                cacheVersion += 1
            } catch {
                if !packs.isEmpty {
                    statusMsg = "离线模式（\(packs.count) 个缓存包）· 无法连接清单"
                } else {
                    statusMsg = "加载失败：\(error.localizedDescription)"
                }
            }
        }
    }

    private func download(_ pack: MarketPack) {
        guard !downloadingIds.contains(pack.id) else { return }
        downloadingIds.insert(pack.id)
        Task {
            do {
                let file = try await MarketRepository.downloadPack(pack)
                cacheVersion += 1
                alertMsg = "已下载并通过校验：\(file.lastPathComponent)（可导出或无线推送相机）"
            } catch {
                alertMsg = "下载失败：\(error.localizedDescription)"
            }
            downloadingIds.remove(pack.id)
        }
    }

    private func exportCached(_ pack: MarketPack) {
        let url = MarketRepository.cachedPackURL(pack)
        guard FileManager.default.fileExists(atPath: url.path) else {
            alertMsg = "请先下载该滤镜包"
            return
        }
        shareURL = url
        showShare = true
    }

    private func pushToCamera(_ pack: MarketPack) {
        let url = MarketRepository.cachedPackURL(pack)
        guard let blob = try? Data(contentsOf: url) else {
            alertMsg = "请先下载该滤镜包"
            return
        }
        let host = store.wifiHost
        Task {
            do {
                let looks = try LutBundle.parseBundle(blob)
                let targetName = MarketRepository.safeFileName(pack.fileName)
                let existing = (try? await CameraWifiClient.listPacks(host: host)) ?? []
                let alreadyExists = existing.contains { $0.name.caseInsensitiveCompare(targetName) == .orderedSame }

                if !alreadyExists && existing.count >= LutBundle.maxPacks {
                    let mergeable = existing.filter { usedSlots(size: $0.size) < LutBundle.maxSlots }
                        .sorted { usedSlots(size: $0.size) < usedSlots(size: $1.size) }
                    if mergeable.isEmpty {
                        alertMsg = "相机 12 个包和所有 18 个槽位均已满，请先返回「导入 LUT」删除旧包。"
                    } else {
                        pendingMergeTitle = pack.name
                        pendingMergeLooks = looks
                        mergeCandidates = mergeable
                        showMergePicker = true
                    }
                    return
                }

                try await CameraWifiClient.uploadPack(host: host, name: targetName, blob: blob)
                alertMsg = "已无线推送 \(targetName)（\(looks.count) 款滤镜）"
            } catch {
                alertMsg = "推送失败：\(error.localizedDescription)"
            }
        }
    }

    private func mergeInto(target: RemotePack) {
        let host = store.wifiHost
        let incoming = pendingMergeLooks
        Task {
            do {
                let oldData = try await CameraWifiClient.getPack(host: host, name: target.name)
                let existingLooks = try LutBundle.parseBundle(oldData)
                let free = max(0, LutBundle.maxSlots - existingLooks.count)
                if free == 0 {
                    alertMsg = "\(target.name) 已满 18 款，无法继续合并"
                    return
                }
                let toAdd = Array(incoming.prefix(free))
                let merged = existingLooks + toAdd
                let packed = try LutBundle.packBundle(merged)
                try await CameraWifiClient.uploadPack(host: host, name: target.name, blob: packed)
                let skipped = incoming.count - toAdd.count
                let tail = skipped > 0 ? "（因 18 槽上限跳过 \(skipped) 款）" : ""
                alertMsg = "已合并 \(toAdd.count) 款到 \(target.name)，共 \(merged.count)/18 款\(tail)"
            } catch {
                alertMsg = "合并失败：\(error.localizedDescription)"
            }
        }
    }
}

private struct MarketPackCard: View {
    let pack: MarketPack
    let isDownloaded: Bool
    let hasUpdate: Bool
    let isDownloading: Bool
    let onTap: () -> Void
    let onDownload: () -> Void
    let onExport: () -> Void
    let onPush: () -> Void

    @State private var thumb: UIImage? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Palette.green.opacity(0.14))
                    if let img = thumb {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Text("LUT")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Palette.green)
                    }
                }
                .frame(width: 62, height: 62)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 3) {
                    Text(pack.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Palette.ink)
                        .lineLimit(1)
                    let kb = max(1, Int(pack.sizeBytes / 1024))
                    Text("\(pack.author) · v\(pack.version) · \(pack.looks.count) 款 · \(kb) KB")
                        .font(.system(size: 12))
                        .foregroundColor(Palette.inkDim)
                        .lineLimit(1)
                    if !pack.category.isEmpty {
                        Text(pack.category.joined(separator: " / "))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Palette.green)
                    }
                }

                Spacer()

                statusPill
            }

            if !pack.description.isEmpty {
                Text(pack.description)
                    .font(.system(size: 12))
                    .foregroundColor(Palette.inkDim)
                    .lineLimit(2)
            }

            HStack(spacing: 8) {
                Spacer()
                if !isDownloaded || hasUpdate {
                    Button(isDownloading ? "正在校验…" : (hasUpdate ? "更新到本地" : "下载到缓存")) {
                        Haptics.tap()
                        onDownload()
                    }
                    .disabled(isDownloading)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(isDownloading ? Palette.ink : Palette.green)
                    .cornerRadius(16)
                }
                if isDownloaded {
                    Button("导出 .bin") {
                        Haptics.tap()
                        onExport()
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Palette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Palette.alt)
                    .cornerRadius(16)

                    Button("推送相机") {
                        Haptics.tap()
                        onPush()
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 7)
                    .background(Palette.ink)
                    .cornerRadius(16)
                }
            }
        }
        .padding(14)
        .background(Palette.white)
        .cornerRadius(16)
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
        .task(id: pack.coverAfterUrl) {
            let url = pack.coverAfterUrl.isEmpty ? pack.coverBeforeUrl : pack.coverAfterUrl
            if thumb == nil && !url.isEmpty {
                thumb = await MarketRepository.loadImage(urlString: url)
            }
        }
    }

    private var statusPill: some View {
        let (text, bg, fg): (String, Color, Color) = {
            if isDownloading { return ("下载中…", Palette.alt, Palette.inkDim) }
            if hasUpdate { return ("有更新", Color.orange.opacity(0.25), Palette.ink) }
            if isDownloaded { return ("已缓存", Palette.green.opacity(0.14), Palette.green) }
            return ("云端", Palette.alt, Palette.inkDim)
        }()
        return Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(fg)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(bg)
            .cornerRadius(12)
    }
}

private struct MarketDetailSheet: View {
    let pack: MarketPack
    let isDownloaded: Bool
    let hasUpdate: Bool
    let isDownloading: Bool
    let onDownload: () -> Void
    let onExport: () -> Void
    let onPush: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var beforeImg: UIImage? = nil
    @State private var afterImg: UIImage? = nil
    @State private var showAfter = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !pack.coverBeforeUrl.isEmpty || !pack.coverAfterUrl.isEmpty {
                        ZStack(alignment: .bottomTrailing) {
                            let cur = showAfter ? (afterImg ?? beforeImg) : (beforeImg ?? afterImg)
                            if let img = cur {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(height: 210)
                                    .clipped()
                            } else {
                                Color.gray.opacity(0.15).frame(height: 210)
                            }
                            Text(showAfter ? "套用效果 · 点按看原图" : "原图 · 点按看效果")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Palette.ink.opacity(0.85))
                                .cornerRadius(12)
                                .padding(10)
                        }
                        .cornerRadius(14)
                        .onTapGesture {
                            if !pack.coverBeforeUrl.isEmpty && !pack.coverAfterUrl.isEmpty {
                                showAfter.toggle()
                            }
                        }
                    }

                    Text(pack.name)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Palette.ink)
                    Text("作者：\(pack.author) · v\(pack.version) · \(pack.fileName)")
                        .font(.system(size: 12))
                        .foregroundColor(Palette.inkDim)

                    if !pack.description.isEmpty {
                        Text(pack.description)
                            .font(.system(size: 14))
                            .foregroundColor(Palette.ink)
                    }

                    if !pack.looks.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("包含滤镜（\(pack.looks.count) 款）：")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Palette.ink)
                            Text(pack.looks.joined(separator: "  ·  "))
                                .font(.system(size: 12))
                                .foregroundColor(Palette.inkDim)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Palette.white)
                        .cornerRadius(12)
                    }

                    Text("提示：连上相机 Wi-Fi 后手机通常无外网，建议先在联网时下载缓存，再无线推送至相机或导出写入 SD 卡。")
                        .font(.system(size: 11))
                        .foregroundColor(Palette.inkMute)

                    HStack(spacing: 10) {
                        if !isDownloaded || hasUpdate {
                            Button(isDownloading ? "下载中…" : (hasUpdate ? "更新缓存" : "下载缓存")) {
                                onDownload()
                            }
                            .disabled(isDownloading)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Palette.green)
                            .cornerRadius(22)
                        } else {
                            Button("导出 .bin") {
                                onExport()
                            }
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Palette.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Palette.alt)
                            .cornerRadius(22)

                            Button("推送相机") {
                                dismiss()
                                onPush()
                            }
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(Palette.ink)
                            .cornerRadius(22)
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(16)
            }
            .background(Palette.paper.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .task {
                if !pack.coverBeforeUrl.isEmpty {
                    beforeImg = await MarketRepository.loadImage(urlString: pack.coverBeforeUrl)
                }
                if !pack.coverAfterUrl.isEmpty {
                    afterImg = await MarketRepository.loadImage(urlString: pack.coverAfterUrl)
                }
            }
        }
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
