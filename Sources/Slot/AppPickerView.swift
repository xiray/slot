import AppKit
import SwiftUI

struct AppEntry: Identifiable, Hashable {
    let bundleID: String
    let name: String
    let path: String?

    var id: String { bundleID }
}

enum InstalledApps {
    static func scan() -> [AppEntry] {
        var entries: [String: AppEntry] = [:]
        let fileManager = FileManager.default
        let ownBundleID = Bundle.main.bundleIdentifier

        // Running apps first (covers apps started from unusual locations).
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy != .prohibited,
                  let bundleID = app.bundleIdentifier,
                  bundleID != ownBundleID else { continue }
            let name = app.localizedName ?? bundleID
            entries[bundleID] = AppEntry(bundleID: bundleID, name: name, path: app.bundleURL?.path)
        }

        let directories = [
            "/Applications",
            "/Applications/Utilities",
            "/System/Applications",
            "/System/Applications/Utilities",
            NSHomeDirectory() + "/Applications"
        ]

        for directory in directories {
            guard let items = try? fileManager.contentsOfDirectory(atPath: directory) else { continue }
            for item in items where item.hasSuffix(".app") {
                let fullPath = (directory as NSString).appendingPathComponent(item)
                guard let bundle = Bundle(path: fullPath),
                      let bundleID = bundle.bundleIdentifier,
                      bundleID != ownBundleID else { continue }
                if entries[bundleID] != nil { continue }
                let displayName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                    ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
                    ?? (item as NSString).deletingPathExtension
                entries[bundleID] = AppEntry(bundleID: bundleID, name: displayName, path: fullPath)
            }
        }

        return entries.values.sorted { lhs, rhs in
            lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }
}

struct AppPickerView: View {
    let existingBundleIDs: Set<String>
    let onPick: (AppEntry) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var apps: [AppEntry] = []
    @State private var searchText: String = ""
    @State private var manualBundleID: String = ""
    @State private var manualName: String = ""

    private var filteredApps: [AppEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return apps }
        return apps.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.bundleID.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("添加应用预设"))
                        .font(.system(size: 16, weight: .bold))
                    Text(L("选择应用后会自动复制全局预设，可再单独修改；同一应用可添加多套预设。"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(L("取消")) { dismiss() }
                    .buttonStyle(.borderless)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 12)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                TextField(L("搜索应用名称或 Bundle ID"), text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.055))
            )
            .padding(.horizontal, 20)
            .padding(.bottom, 10)

            Divider()

            if apps.isEmpty {
                VStack(spacing: 8) {
                    ProgressView()
                    Text(L("正在查找应用…"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filteredApps.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 22))
                        .foregroundStyle(.tertiary)
                    Text(L("没有找到匹配的应用，可在下方手动输入 Bundle ID"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(filteredApps) { entry in
                    Button {
                        onPick(entry)
                        dismiss()
                    } label: {
                        HStack(spacing: 10) {
                            AppIconView(path: entry.path, size: 26)
                                .frame(width: 30, height: 30)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.name)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.primary)
                                Text(entry.bundleID)
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            if existingBundleIDs.contains(entry.bundleID) {
                                Text(L("已添加"))
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.primary.opacity(0.07)))
                            }
                        }
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text(L("手动输入"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    TextField(L("Bundle ID（例如 com.example.app）"), text: $manualBundleID)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                    TextField(L("显示名称（可选）"), text: $manualName)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                        .frame(width: 130)
                    Button(L("添加")) {
                        let bundleID = manualBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !bundleID.isEmpty else { return }
                        let name = manualName.trimmingCharacters(in: .whitespacesAndNewlines)
                        let resolvedName = name.isEmpty ? (bundleID.components(separatedBy: ".").last ?? bundleID) : name
                        onPick(AppEntry(bundleID: bundleID, name: resolvedName, path: nil))
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                    .disabled(manualBundleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(16)
        }
        .frame(width: 520, height: 560)
        .onAppear {
            DispatchQueue.global(qos: .userInitiated).async {
                let scanned = InstalledApps.scan()
                DispatchQueue.main.async {
                    apps = scanned
                }
            }
        }
    }
}

struct AppIconView: View {
    let path: String?
    let size: CGFloat

    var body: some View {
        if let path {
            Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
        } else {
            Image(systemName: "app.fill")
                .font(.system(size: size * 0.8))
                .foregroundStyle(.secondary)
        }
    }
}
