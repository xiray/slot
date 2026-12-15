import SwiftUI

/// Searchable icon picker shared by ordinary slots, folders, and folder items.
struct IconPickerView: View {
    @Binding var icon: String
    @State private var mode: IconPickerMode = .symbols
    @State private var query = ""

    private var normalizedIcon: String {
        icon.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filteredGroups: [IconGroup] {
        IconLibrary.filteredGroups(for: mode, query: query)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                SlotIconView(icon: icon, size: 20, color: .primary)
                    .frame(width: 42, height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.primary.opacity(0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.primary.opacity(0.10), lineWidth: 1)
                    )
                TextField(L("SF Symbol 名称或 Emoji"), text: $icon)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                if !icon.isEmpty {
                    Button {
                        icon = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help(L("清空图标"))
                }
            }

            HStack(spacing: 10) {
                Picker("", selection: $mode) {
                    ForEach(IconPickerMode.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 170)

                Spacer()

                Text(Lf("共 %d 个候选图标", IconLibrary.candidateCount(for: mode)))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                TextField(L("搜索图标名称或关键词"), text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11))
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )

            Group {
                if filteredGroups.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 18))
                            .foregroundStyle(.tertiary)
                        Text(L("没有匹配的图标，可调整关键词或直接输入图标名称。"))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 9) {
                            ForEach(filteredGroups) { group in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(group.title)
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    LazyVGrid(
                                        columns: Array(repeating: GridItem(.fixed(30), spacing: 4), count: 8),
                                        spacing: 4
                                    ) {
                                        ForEach(group.candidates) { candidate in
                                            iconButton(candidate)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(7)
                    }
                    .frame(height: 154)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(nsColor: .textBackgroundColor).opacity(0.7))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                }
            }
        }
    }

    private func iconButton(_ candidate: IconCandidate) -> some View {
        let selected = normalizedIcon == candidate.icon
        return Button {
            icon = candidate.icon
        } label: {
            Group {
                if mode == .emoji {
                    Text(candidate.icon)
                        .font(.system(size: 16))
                } else {
                    Image(systemName: candidate.icon)
                        .font(.system(size: 13))
                }
            }
            .frame(width: 30, height: 30)
            .foregroundStyle(selected ? Color.accentColor : Color.primary.opacity(0.82))
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(selected ? Color.accentColor.opacity(0.55) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .help(candidate.name)
    }
}
