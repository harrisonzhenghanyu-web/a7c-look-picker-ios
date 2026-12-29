import SwiftUI
import UniformTypeIdentifiers

struct LutManagerView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var isWifiMode = true
    @State private var packs: [RemotePack] = []
    @State private var localPacks: [URL] = []
    @State private var statusMsg = ""
    @State private var showNewPack = false
    @State private var newPackName = ""
    @State private var renameTarget: RemotePack? = nil
    @State private var renameText = ""
    @State private var showImportBin = false
    @State private var activePackName: String? = nil
    @State private var activePackURL: URL? = nil
    @State private var goPackDetail = false
    @State private var goMarket = false
    @State private var alertMsg: String? = nil

    var body: some View {
        ZStack {
            Palette.paper.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Button { Haptics.tap(); dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(Palette.ink)
                            .frame(width: 36, height: 36)
                    }
                    Spacer()
                    Text("导入 LUT")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(Palette.ink)
                    Spacer()
                    Button("+ 新建包") {
                        Haptics.tap()
                        newPackName = ""
                        showNewPack = true
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(Palette.green)
                    .cornerRadius(16)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)

                // Wi-Fi | SD 卡 toggle
                HStack(spacing: 2) {
                    modeBtn("Wi-Fi 无线管理", active: isWifiMode) { isWifiMode = true; refresh() }
                    modeBtn("文件 / SD 卡", active: !isWifiMode) { isWifiMode = false; showImportBin = true }
                }
                .padding(3)
                .background(Palette.alt)
                .cornerRadius(19)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

                // Capacity bar
                let count = isWifiMode ? packs.count : localPacks.count
                VStack(alignment: .leading, spacing: 6) {
                    Text(statusMsg.isEmpty ? "\(isWifiMode ? "Wi-Fi 相机" : "本地/SD卡") /ZVC/  ·  已装 \(count) / \(LutBundle.maxPacks) 个包" : statusMsg)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Palette.ink)
                    ProgressView(value: Double(min(count, LutBundle.maxPacks)), total: Double(LutBundle.maxPacks))
                        .tint(Palette.green)
                }
                .padding(14)
                .background(Palette.white)
                .cornerRadius(16)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

                // LUT Market Entry Card
                Button {
                    Haptics.tap()
                    goMarket = true
                } label: {
                    HStack(spacing: 12) {
                        Text("市场")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(Palette.green)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Palette.green.opacity(0.14))
                            .cornerRadius(12)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("LUT 滤镜市场")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(Palette.ink)
                            Text("联网下载滤镜包到本地缓存，离线推相机或导出")
                                .font(.system(size: 11))
                                .foregroundColor(Palette.inkDim)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text("逛逛 ›")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Palette.green)
                    }
                    .padding(14)
                    .background(Palette.white)
                    .cornerRadius(16)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)

                ScrollView {
                    VStack(spacing: 10) {
                        if isWifiMode {
                            ForEach(packs) { p in
                                packCard(name: p.name, size: p.size, badge: "WiFi", onOpen: {
                                    activePackName = p.name
                                    activePackURL = nil
                                    goPackDetail = true
                                }, onRename: {
                                    renameTarget = p
                                    renameText = p.name.replacingOccurrences(of: ".bin", with: "")
                                }, onDelete: {
                                    deleteWifiPack(p.name)
                                })
                            }
                        } else {
                            ForEach(localPacks, id: \.path) { url in
                                let sz = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
                                packCard(name: url.lastPathComponent, size: sz, badge: "BIN", onOpen: {
                                    activePackName = url.lastPathComponent
                                    activePackURL = url
                                    goPackDetail = true
                                }, onRename: {}, onDelete: {
                                    localPacks.removeAll { $0 == url }
                                })
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }

                HStack(spacing: 10) {
                    Button("导入 .bin 包") {
                        Haptics.tap()
                        showImportBin = true
                    }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Palette.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(Palette.alt)
                    .cornerRadius(23)

                    Button(isWifiMode ? "刷新相机" : "选择 .bin") {
                        Haptics.tap()
                        if isWifiMode { refresh() } else { showImportBin = true }
                    }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(Palette.ink)
                    .cornerRadius(23)
                }
                .padding(16)
                .background(Palette.white)
            }
        }
        .navigationBarHidden(true)
        .onAppear { refresh() }
        .navigationDestination(isPresented: $goPackDetail) {
            LutPackDetailView(wifiMode: isWifiMode, packName: activePackName ?? "pack.bin", localURL: activePackURL)
        }
        .navigationDestination(isPresented: $goMarket) {
            LutMarketView()
        }
        .fileImporter(isPresented: $showImportBin, allowedContentTypes: [.data], allowsMultipleSelection: true) { res in
            if case .success(let urls) = res {
                importBinFiles(urls)
            }
        }
        .alert("新建 .bin 滤镜包", isPresented: $showNewPack) {
            TextField("例如：我的胶片包", text: $newPackName)
            Button("取消", role: .cancel) {}
            Button("创建") { createNewPack() }
        }
        .alert("重命名 .bin 包", isPresented: Binding(get: { renameTarget != nil }, set: { if !$0 { renameTarget = nil } })) {
            TextField("新名称", text: $renameText)
            Button("取消", role: .cancel) {}
            Button("确定") {
                if let t = renameTarget { performRename(old: t.name, rawNew: renameText) }
            }
        }
        .alert("提示", isPresented: Binding(get: { alertMsg != nil }, set: { if !$0 { alertMsg = nil } })) {
            Button("好", role: .cancel) {}
        } message: { Text(alertMsg ?? "") }
    }

    private func modeBtn(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(active ? .white : Palette.inkDim)
                .frame(maxWidth: .infinity)
                .frame(height: 32)
                .background(active ? Palette.ink : .clear)
                .cornerRadius(16)
        }
        .buttonStyle(.plain)
    }

    private func packCard(name: String, size: Int64, badge: String, onOpen: @escaping () -> Void, onRename: @escaping () -> Void, onDelete: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Text(badge)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(Palette.green)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Palette.greenSoft)
                .cornerRadius(10)

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.ink)
                    .lineLimit(1)
                let kb = max(1, size / 1024)
                let est = max(0, (size - 24) / Int64(LutBundle.recSize))
                Text("\(est) / 18 款  ·  \(kb) KB")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.inkDim)
            }
            Spacer()

            if isWifiMode {
                Button("改名") { Haptics.tap(); onRename() }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Palette.ink)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(Palette.alt)
                    .cornerRadius(16)
            }

            Button("管理") { Haptics.tap(); onOpen() }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(Palette.ink)
                .cornerRadius(16)

            Button("删") { Haptics.tap(); onDelete() }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Palette.red)
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(Palette.alt)
                .cornerRadius(16)
        }
        .padding(14)
        .background(Palette.white)
        .cornerRadius(16)
        .onTapGesture { Haptics.tap(); onOpen() }
    }

    private func refresh() {
        guard isWifiMode else { statusMsg = ""; return }
        let host = store.wifiHost
        Task {
            do {
                let list = try await CameraWifiClient.listPacks(host: host)
                packs = list
                statusMsg = ""
            } catch {
                statusMsg = "连接相机失败：\(error.localizedDescription)"
            }
        }
    }

    private func createNewPack() {
        var nm = newPackName.trimmingCharacters(in: .whitespacesAndNewlines)
        if nm.isEmpty { nm = "new_pack" }
        if !nm.lowercased().hasSuffix(".bin") { nm += ".bin" }
        let host = store.wifiHost
        Task {
            do {
                let blob = try LutBundle.packBundle([LutLookRecord(id: "stock-base", name: "默认中性")])
                if isWifiMode {
                    try await CameraWifiClient.uploadPack(host: host, name: nm, blob: blob)
                    Haptics.success()
                    refresh()
                }
            } catch {
                alertMsg = "创建失败：\(error.localizedDescription)"
            }
        }
    }

    private func performRename(old: String, rawNew: String) {
        var nn = rawNew.trimmingCharacters(in: .whitespacesAndNewlines)
        if nn.isEmpty { return }
        if !nn.lowercased().hasSuffix(".bin") { nn += ".bin" }
        guard nn != old else { return }
        let host = store.wifiHost
        Task {
            do {
                let bytes = try await CameraWifiClient.getPack(host: host, name: old)
                try await CameraWifiClient.uploadPack(host: host, name: nn, blob: bytes)
                try? await CameraWifiClient.deletePack(host: host, name: old)
                Haptics.success()
                refresh()
            } catch {
                alertMsg = "重命名失败：\(error.localizedDescription)"
            }
        }
    }

    private func deleteWifiPack(_ name: String) {
        let host = store.wifiHost
        Task {
            do {
                try await CameraWifiClient.deletePack(host: host, name: name)
                Haptics.success()
                refresh()
            } catch {
                alertMsg = "删除失败：\(error.localizedDescription)"
            }
        }
    }

    private func importBinFiles(_ urls: [URL]) {
        let host = store.wifiHost
        Task {
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if isWifiMode {
                    if let data = try? Data(contentsOf: url) {
                        var nm = url.lastPathComponent
                        if !nm.lowercased().hasSuffix(".bin") { nm += ".bin" }
                        try? await CameraWifiClient.uploadPack(host: host, name: nm, blob: data)
                    }
                } else {
                    localPacks.append(url)
                }
            }
            if isWifiMode { refresh() }
        }
    }
}

struct LutPackDetailView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let wifiMode: Bool
    @State var packName: String
    let localURL: URL?

    @State private var looks: [LutLookRecord] = []
    @State private var renameIdx: Int? = nil
    @State private var renameText = ""
    @State private var showRenamePack = false
    @State private var packRenameText = ""
    @State private var showCubePicker = false
    @State private var alertMsg: String? = nil

    var body: some View {
        ZStack {
            Palette.paper.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { Haptics.tap(); dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(Palette.ink)
                            .frame(width: 36, height: 36)
                    }
                    Spacer()
                    Button {
                        Haptics.tap()
                        packRenameText = packName.replacingOccurrences(of: ".bin", with: "")
                        showRenamePack = true
                    } label: {
                        Text(packName)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(Palette.ink)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text("\(looks.count) / \(LutBundle.maxSlots)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Palette.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Palette.alt)
                        .cornerRadius(12)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)

                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(Array(looks.enumerated()), id: \.element.uid) { idx, lk in
                            VStack(spacing: 12) {
                                HStack {
                                    Text(String(format: "#%02d", idx + 1))
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(Palette.inkDim)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Palette.alt)
                                        .cornerRadius(10)
                                    Text(lk.name)
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundColor(Palette.ink)
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    Haptics.tap()
                                    renameIdx = idx
                                    renameText = lk.name
                                }

                                // Spacious 4-pill action row (matches Android v3.2.1!)
                                HStack(spacing: 8) {
                                    actionPill("↑ 上移", bg: Palette.alt, fg: idx > 0 ? Palette.ink : Palette.inkMute, enabled: idx > 0) {
                                        looks.swapAt(idx, idx - 1)
                                    }
                                    actionPill("↓ 下移", bg: Palette.alt, fg: idx < looks.count - 1 ? Palette.ink : Palette.inkMute, enabled: idx < looks.count - 1) {
                                        looks.swapAt(idx, idx + 1)
                                    }
                                    actionPill("改名", bg: Palette.greenSoft, fg: Palette.green, enabled: true) {
                                        renameIdx = idx
                                        renameText = lk.name
                                    }
                                    actionPill("删除", bg: Palette.alt, fg: Palette.red, enabled: looks.count > 1) {
                                        looks.remove(at: idx)
                                    }
                                }
                            }
                            .padding(16)
                            .background(Palette.white)
                            .cornerRadius(18)
                        }
                    }
                    .padding(16)
                }

                HStack(spacing: 10) {
                    Button("+ 导入 .cube") {
                        Haptics.tap()
                        showCubePicker = true
                    }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(Palette.green)
                    .cornerRadius(23)

                    Button(wifiMode ? "保存写回相机" : "保存写回 .bin") {
                        Haptics.confirm()
                        save()
                    }
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(Palette.ink)
                    .cornerRadius(23)
                }
                .padding(16)
                .background(Palette.white)
            }
        }
        .navigationBarHidden(true)
        .onAppear { load() }
        .fileImporter(isPresented: $showCubePicker, allowedContentTypes: [.data], allowsMultipleSelection: false) { res in
            if case .success(let urls) = res, let u = urls.first {
                let scoped = u.startAccessingSecurityScopedResource()
                defer { if scoped { u.stopAccessingSecurityScopedResource() } }
                if let txt = try? String(contentsOf: u, encoding: .utf8), looks.count < LutBundle.maxSlots {
                    let base = u.deletingPathExtension().lastPathComponent
                    looks.append(LutBundle.convertCubeToLook(text: txt, name: base))
                }
            }
        }
        .alert("重命名滤镜", isPresented: Binding(get: { renameIdx != nil }, set: { if !$0 { renameIdx = nil } })) {
            TextField("新名称", text: $renameText)
            Button("取消", role: .cancel) {}
            Button("确定") {
                if let i = renameIdx, !renameText.trimmingCharacters(in: .whitespaces).isEmpty {
                    looks[i].name = renameText.trimmingCharacters(in: .whitespaces)
                }
            }
        }
        .alert("重命名 .bin 包", isPresented: $showRenamePack) {
            TextField("新包名", text: $packRenameText)
            Button("取消", role: .cancel) {}
            Button("确定") {
                var nn = packRenameText.trimmingCharacters(in: .whitespacesAndNewlines)
                if nn.isEmpty { return }
                if !nn.lowercased().hasSuffix(".bin") { nn += ".bin" }
                if nn == packName { return }
                let old = packName
                Task {
                    if wifiMode, let blob = try? LutBundle.packBundle(looks) {
                        do {
                            try await CameraWifiClient.uploadPack(host: store.wifiHost, name: nn, blob: blob)
                            try? await CameraWifiClient.deletePack(host: store.wifiHost, name: old)
                            packName = nn
                            Haptics.success()
                        } catch { alertMsg = error.localizedDescription }
                    }
                }
            }
        }
        .alert("提示", isPresented: Binding(get: { alertMsg != nil }, set: { if !$0 { alertMsg = nil } })) {
            Button("好", role: .cancel) {}
        } message: { Text(alertMsg ?? "") }
    }

    private func actionPill(_ title: String, bg: Color, fg: Color, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(fg)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(bg)
                .cornerRadius(18)
        }
        .disabled(!enabled)
        .buttonStyle(.plain)
    }

    private func load() {
        Task {
            do {
                let data: Data
                if wifiMode {
                    data = try await CameraWifiClient.getPack(host: store.wifiHost, name: packName)
                } else if let u = localURL {
                    let scoped = u.startAccessingSecurityScopedResource()
                    defer { if scoped { u.stopAccessingSecurityScopedResource() } }
                    data = try Data(contentsOf: u)
                } else { return }
                looks = try LutBundle.parseBundle(data)
            } catch {
                alertMsg = "读取失败：\(error.localizedDescription)"
            }
        }
    }

    private func save() {
        Task {
            do {
                let blob = try LutBundle.packBundle(looks)
                if wifiMode {
                    try await CameraWifiClient.uploadPack(host: store.wifiHost, name: packName, blob: blob)
                    Haptics.success()
                    alertMsg = "已无线写回相机！共 \(looks.count) 款滤镜"
                } else if let u = localURL {
                    let scoped = u.startAccessingSecurityScopedResource()
                    defer { if scoped { u.stopAccessingSecurityScopedResource() } }
                    try blob.write(to: u)
                    Haptics.success()
                    alertMsg = "保存成功！"
                }
            } catch {
                alertMsg = "保存失败：\(error.localizedDescription)"
            }
        }
    }
}
