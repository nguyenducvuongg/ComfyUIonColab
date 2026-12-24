import AppKit
import ComfyColabCore
import SwiftUI
import UniformTypeIdentifiers

struct DriveExplorerView: View {
    @ObservedObject var driveService: DriveFileService
    let driveRootPath: String
    let language: AppLanguage
    let onOpenOverview: () -> Void
    let onSelectAsTrainingDataset: ((String) -> Void)?

    @State private var currentFolderPath: String = ""
    @State private var expandedPaths: Set<String> = [""]
    @State private var selectedNode: DriveNode?
    @State private var searchQuery: String = ""
    @State private var searchResults: [DriveNode]?
    @State private var previewPayload: DrivePreviewPayload?
    @State private var isLoadingPreview: Bool = false
    @State private var editableText: String = ""
    @State private var originalText: String = ""
    @State private var isSavingText: Bool = false
    @State private var isDropTargeted: Bool = false

    @State private var isShowingNewFolderPrompt: Bool = false
    @State private var newFolderName: String = ""
    @State private var nodeToRename: DriveNode?
    @State private var renameDraft: String = ""
    @State private var nodeToDelete: DriveNode?
    @State private var actionFeedback: String?

    init(
        driveService: DriveFileService,
        driveRootPath: String,
        language: AppLanguage,
        onOpenOverview: @escaping () -> Void,
        onSelectAsTrainingDataset: ((String) -> Void)? = nil
    ) {
        self.driveService = driveService
        self.driveRootPath = driveRootPath
        self.language = language
        self.onOpenOverview = onOpenOverview
        self.onSelectAsTrainingDataset = onSelectAsTrainingDataset
    }

    var body: some View {
        Group {
            if driveService.isConnected {
                connectedExplorer
            } else {
                disconnectedPlaceholder
            }
        }
        .onAppear {
            if driveService.isConnected && driveService.childrenByPath[""] == nil {
                Task { _ = try? await driveService.listDirectory(relPath: "") }
            }
        }
        .onChange(of: driveService.isConnected) { _, connected in
            if connected {
                Task { _ = try? await driveService.listDirectory(relPath: currentFolderPath) }
            } else {
                selectedNode = nil
                previewPayload = nil
                searchResults = nil
            }
        }
    }

    private var disconnectedPlaceholder: some View {
        FLXCard {
            FLXEmpty {
                FLXEmptyHeader {
                    FLXEmptyMedia(variant: .icon) {
                        Image(systemName: "externaldrive.badge.timemachine")
                            .font(.system(size: 28))
                            .foregroundStyle(LiquidGlassPalette.cyanAccent)
                    }
                    FLXEmptyTitle(AppStrings.text(.driveDisconnectedTitle, language: language))
                    FLXEmptyDescription(AppStrings.text(.driveDisconnectedBody, language: language))
                }
                FLXEmptyContent {
                    FLXButton(AppStrings.text(.navOverview, language: language), variant: .primary) {
                        onOpenOverview()
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.cyanAccent, padding: 24))
        .frame(maxWidth: 480)
        .padding(32)
    }

    private var connectedExplorer: some View {
        VStack(spacing: 12) {
            topToolbar
            quickJumpBar

            HSplitView {
                treePane
                    .frame(minWidth: 320, idealWidth: 440, maxWidth: .infinity)
                inspectorPane
                    .frame(minWidth: 280, idealWidth: 340, maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if driveService.transferState != .idle || actionFeedback != nil || driveService.lastError != nil {
                statusFooterBar
            }
        }
        .padding(20)
        .alert(AppStrings.text(.driveNewFolderTitle, language: language), isPresented: $isShowingNewFolderPrompt) {
            TextField("dataset_v1", text: $newFolderName)
            Button(AppStrings.text(.cancelButton, language: language), role: .cancel) {
                newFolderName = ""
            }
            Button(AppStrings.text(.webViewOK, language: language)) {
                let targetName = newFolderName
                newFolderName = ""
                let parent = (selectedNode?.isDir == true ? selectedNode?.relPath : nil) ?? currentFolderPath
                Task {
                    do {
                        try await driveService.createFolder(parentRelPath: parent, name: targetName)
                        expandedPaths.insert(parent)
                    } catch {
                        actionFeedback = error.localizedDescription
                    }
                }
            }
        }
        .alert(
            AppStrings.text(.driveRenameTitle, language: language),
            isPresented: Binding(
                get: { nodeToRename != nil },
                set: { if !$0 { nodeToRename = nil } }
            )
        ) {
            TextField("", text: $renameDraft)
            Button(AppStrings.text(.cancelButton, language: language), role: .cancel) {
                nodeToRename = nil
            }
            Button(AppStrings.text(.webViewOK, language: language)) {
                guard let target = nodeToRename else { return }
                let updatedName = renameDraft
                nodeToRename = nil
                Task {
                    do {
                        try await driveService.rename(relPath: target.relPath, newName: updatedName)
                    } catch {
                        actionFeedback = error.localizedDescription
                    }
                }
            }
        }
        .alert(
            AppStrings.text(.driveDeleteConfirmTitle, language: language),
            isPresented: Binding(
                get: { nodeToDelete != nil },
                set: { if !$0 { nodeToDelete = nil } }
            )
        ) {
            Button(AppStrings.text(.cancelButton, language: language), role: .cancel) {
                nodeToDelete = nil
            }
            Button(AppStrings.text(.driveDeleteButton, language: language), role: .destructive) {
                guard let target = nodeToDelete else { return }
                nodeToDelete = nil
                Task {
                    do {
                        try await driveService.delete(relPath: target.relPath, recursive: target.isDir)
                        if selectedNode?.relPath == target.relPath {
                            selectedNode = nil
                            previewPayload = nil
                        }
                    } catch {
                        actionFeedback = error.localizedDescription
                    }
                }
            }
        } message: {
            if let nodeToDelete {
                Text(nodeToDelete.relPath)
            }
        }
    }

    private var topToolbar: some View {
        FLXCard {
            HStack(spacing: 8) {
                Image(systemName: "externaldrive.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(LiquidGlassPalette.cyanAccent)

                Text(currentFolderPath.isEmpty ? "MyDrive/ComfyUI_Data" : "MyDrive/ComfyUI_Data/\(currentFolderPath)")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer()

                FLXTextField(AppStrings.text(.driveSearchPlaceholder, language: language), text: $searchQuery)
                    .frame(width: 170)
                    .onSubmit {
                        runSearch()
                    }
                    .onChange(of: searchQuery) { _, next in
                        if next.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            searchResults = nil
                        }
                    }

                FLXButton(
                    AppStrings.text(.driveUploadFilesButton, language: language),
                    systemImage: "doc.badge.plus",
                    variant: .secondary
                ) {
                    pickAndUpload(chooseDirectories: false)
                }
                .controlSize(.small)

                FLXButton(
                    AppStrings.text(.driveUploadFolderButton, language: language),
                    systemImage: "folder.badge.plus",
                    variant: .secondary
                ) {
                    pickAndUpload(chooseDirectories: true)
                }
                .controlSize(.small)

                FLXButton(
                    AppStrings.text(.driveNewFolderButton, language: language),
                    systemImage: "plus",
                    variant: .outline
                ) {
                    newFolderName = ""
                    isShowingNewFolderPrompt = true
                }
                .controlSize(.small)

                FLXButton(variant: .outline) {
                    Task {
                        searchResults = nil
                        _ = try? await driveService.listDirectory(relPath: currentFolderPath, forceRefresh: true)
                    }
                } label: {
                    if driveService.isLoadingDirectory {
                        FLXProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .controlSize(.small)
                .help(AppStrings.text(.driveRefreshButton, language: language))
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 10))
    }

    private var quickJumpBar: some View {
        let shortcuts: [(String, String)] = [
            ("Root", ""),
            ("models/loras", "models/loras"),
            ("training/datasets", "training/datasets"),
            ("output", "output"),
            ("workflows", "user/default/workflows")
        ]

        return HStack(spacing: 6) {
            ForEach(shortcuts, id: \.1) { title, path in
                let isActive = currentFolderPath == path
                FLXButton(title, variant: isActive ? .primary : .secondary) {
                    jumpToFolder(path)
                }
                .controlSize(.small)
            }

            Spacer()

            if let disk = driveService.diskStats {
                Text("Drive free: \(LiquidGlassFormatters.formatGB(disk.driveFreeBytes)) · NVMe free: \(LiquidGlassFormatters.formatGB(disk.nvmeFreeBytes))")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }
        }
    }

    private var treePane: some View {
        let rootEntries = searchResults ?? (driveService.childrenByPath[""] ?? [])
        return FLXCard {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if rootEntries.isEmpty {
                        Text(AppStrings.text(.driveEmptyFolderHint, language: language))
                            .font(.system(size: 12))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                            .padding(16)
                    } else {
                        ForEach(rootEntries) { node in
                            treeRow(node: node, depth: 0)
                        }
                    }
                }
                .padding(8)
            }
        }
        .flxCardStyle(FLXComfyCardStyle(
            tint: isDropTargeted ? LiquidGlassPalette.cyanAccent : nil,
            padding: 4
        ))
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers: providers, destRelDir: currentFolderPath)
        }
    }

    private func treeRow(node: DriveNode, depth: Int) -> AnyView {
        let isExpanded = expandedPaths.contains(node.relPath)
        let isSelected = selectedNode?.relPath == node.relPath
        let childEntries = driveService.childrenByPath[node.relPath] ?? []

        return AnyView(
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    if node.isDir {
                        Button {
                            toggleExpand(node)
                        } label: {
                            Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(LiquidGlassPalette.textSecondary)
                                .frame(width: 14, height: 14)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Spacer().frame(width: 14)
                    }

                    Image(systemName: node.kind.systemImage)
                        .font(.system(size: 12.5))
                        .foregroundStyle(node.isDir ? LiquidGlassPalette.cyanAccent : LiquidGlassPalette.textSecondary)

                    Text(node.name)
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Spacer(minLength: 4)

                    if node.isProtected {
                        FLXBadge(AppStrings.text(.driveProtectedBadge, language: language), variant: .secondary)
                    }

                    if !node.isDir {
                        Text(formatByteCount(node.sizeBytes))
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(LiquidGlassPalette.textTertiary)
                    }
                }
                .padding(.leading, CGFloat(depth) * 16 + 6)
                .padding(.trailing, 8)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isSelected ? LiquidGlassPalette.cyanAccent.opacity(0.14) : Color.clear)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    selectNode(node)
                }
                .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                    let targetDir = node.isDir ? node.relPath : node.parentRelPath
                    return handleDrop(providers: providers, destRelDir: targetDir)
                }
                .contextMenu {
                    nodeContextMenu(for: node)
                }

                if node.isDir && isExpanded {
                    ForEach(childEntries) { child in
                        treeRow(node: child, depth: depth + 1)
                    }
                }
            }
        )
    }

    @ViewBuilder
    private func nodeContextMenu(for node: DriveNode) -> some View {
        if !node.isDir {
            Button(AppStrings.text(.driveDownloadButton, language: language)) {
                downloadNode(node)
            }
        }
        Button(AppStrings.text(.driveCopyPathButton, language: language)) {
            copyColabPath(for: node)
        }
        if !node.isProtected {
            Divider()
            Button(AppStrings.text(.driveRenameButton, language: language)) {
                renameDraft = node.name
                nodeToRename = node
            }
            Button(AppStrings.text(.driveDeleteButton, language: language), role: .destructive) {
                nodeToDelete = node
            }
        }
    }

    private var inspectorPane: some View {
        FLXCard {
            if let node = selectedNode {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: node.kind.systemImage)
                            .font(.system(size: 16))
                            .foregroundStyle(LiquidGlassPalette.cyanAccent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(node.name)
                                .flxFont(.headline, weight: .semibold)
                                .foregroundStyle(LiquidGlassPalette.textPrimary)
                                .lineLimit(2)
                            Text("\(driveRootPath)/\(node.relPath)")
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(LiquidGlassPalette.textTertiary)
                                .textSelection(.enabled)
                                .lineLimit(2)
                        }
                        Spacer()
                    }

                    HStack(spacing: 6) {
                        if !node.isDir {
                            FLXButton(
                                AppStrings.text(.driveDownloadButton, language: language),
                                systemImage: "arrow.down.circle",
                                variant: .secondary
                            ) {
                                downloadNode(node)
                            }
                            .controlSize(.small)
                        }

                        FLXButton(
                            AppStrings.text(.driveCopyPathButton, language: language),
                            systemImage: "doc.on.doc",
                            variant: .outline
                        ) {
                            copyColabPath(for: node)
                        }
                        .controlSize(.small)

                        if !node.isProtected {
                            FLXButton(
                                AppStrings.text(.driveRenameButton, language: language),
                                variant: .outline
                            ) {
                                renameDraft = node.name
                                nodeToRename = node
                            }
                            .controlSize(.small)

                            FLXButton(
                                AppStrings.text(.driveDeleteButton, language: language),
                                role: .destructive,
                                variant: .outline
                            ) {
                                nodeToDelete = node
                            }
                            .controlSize(.small)
                        }
                    }

                    if node.isDir,
                       let onSelectAsTrainingDataset,
                       node.relPath.hasPrefix("training/datasets") {
                        FLXButton(
                            AppStrings.text(.driveUseAsDatasetButton, language: language),
                            systemImage: "sparkles",
                            variant: .primary
                        ) {
                            onSelectAsTrainingDataset(node.relPath)
                        }
                        .controlSize(.small)
                    }

                    Divider().overlay(LiquidGlassPalette.borderSubtle)

                    previewBody(for: node)

                    Spacer(minLength: 0)
                }
                .padding(12)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "sidebar.right")
                        .font(.system(size: 24))
                        .foregroundStyle(LiquidGlassPalette.textTertiary)
                    Text(AppStrings.text(.driveEmptyFolderHint, language: language))
                        .font(.system(size: 12))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(20)
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 4))
    }

    @ViewBuilder
    private func previewBody(for node: DriveNode) -> some View {
        if node.isDir {
            let count = (driveService.childrenByPath[node.relPath] ?? []).count
            Text("\(count) items")
                .font(.system(size: 12))
                .foregroundStyle(LiquidGlassPalette.textSecondary)
        } else if isLoadingPreview {
            HStack(spacing: 8) {
                FLXProgressView().controlSize(.small)
                Text("Loading preview...")
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }
        } else if let preview = previewPayload, preview.relPath == node.relPath {
            switch preview.kind {
            case .image:
                if let data = preview.decodedImageData, let nsImage = NSImage(data: data) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 320)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            case .text:
                VStack(alignment: .leading, spacing: 8) {
                    TextEditor(text: $editableText)
                        .font(.system(size: 12, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(LiquidGlassPalette.consoleBackground, in: RoundedRectangle(cornerRadius: 8))
                        .frame(minHeight: 200, maxHeight: 340)

                    HStack {
                        Text(formatByteCount(preview.sizeBytes))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(LiquidGlassPalette.textTertiary)
                        Spacer()
                        FLXButton(
                            AppStrings.text(.driveSaveTextButton, language: language),
                            systemImage: "square.and.arrow.down",
                            variant: .primary
                        ) {
                            Task {
                                isSavingText = true
                                defer { isSavingText = false }
                                do {
                                    try await driveService.saveTextFile(relPath: node.relPath, content: editableText)
                                    originalText = editableText
                                } catch {
                                    actionFeedback = error.localizedDescription
                                }
                            }
                        }
                        .controlSize(.small)
                        .disabled(isSavingText || editableText == originalText || (preview.truncated ?? false))
                    }
                }
            case .binary:
                Text("Binary file · \(formatByteCount(preview.sizeBytes))")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }
        }
    }

    private var statusFooterBar: some View {
        FLXCard {
            HStack(spacing: 10) {
                switch driveService.transferState {
                case .uploading(let name, let bytes):
                    FLXProgressView().controlSize(.small)
                    Text("Uploading \(name) (\(formatByteCount(bytes)))...")
                        .font(.system(size: 12))
                    Spacer()
                    FLXButton(AppStrings.text(.cancelButton, language: language), variant: .outline) {
                        driveService.cancelActiveTransfer()
                    }
                    .controlSize(.small)
                case .downloading(let name, let bytes):
                    FLXProgressView().controlSize(.small)
                    Text("Downloading \(name) (\(formatByteCount(bytes)))...")
                        .font(.system(size: 12))
                    Spacer()
                    FLXButton(AppStrings.text(.cancelButton, language: language), variant: .outline) {
                        driveService.cancelActiveTransfer()
                    }
                    .controlSize(.small)
                case .completed(let msg):
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                    Text(msg)
                        .font(.system(size: 12))
                    Spacer()
                case .failed(let msg):
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(LiquidGlassPalette.redAccent)
                    Text(msg)
                        .font(.system(size: 12))
                    Spacer()
                case .idle:
                    if let msg = actionFeedback ?? driveService.lastError {
                        Image(systemName: "info.circle")
                            .foregroundStyle(LiquidGlassPalette.amberAccent)
                        Text(msg)
                            .font(.system(size: 12))
                        Spacer()
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 10))
    }

    private func selectNode(_ node: DriveNode) {
        selectedNode = node
        if node.isDir {
            currentFolderPath = node.relPath
            toggleExpand(node, forceExpand: true)
            previewPayload = nil
            return
        }
        currentFolderPath = node.parentRelPath
        isLoadingPreview = true
        previewPayload = nil
        Task {
            defer { isLoadingPreview = false }
            if let loaded = try? await driveService.loadPreview(relPath: node.relPath) {
                previewPayload = loaded
                if let text = loaded.text {
                    editableText = text
                    originalText = text
                }
            }
        }
    }

    private func toggleExpand(_ node: DriveNode, forceExpand: Bool = false) {
        guard node.isDir else { return }
        let shouldExpand = forceExpand || !expandedPaths.contains(node.relPath)
        if shouldExpand {
            expandedPaths.insert(node.relPath)
            if driveService.childrenByPath[node.relPath] == nil {
                Task { _ = try? await driveService.listDirectory(relPath: node.relPath) }
            }
        } else {
            expandedPaths.remove(node.relPath)
        }
    }

    private func jumpToFolder(_ path: String) {
        searchResults = nil
        currentFolderPath = path
        if !path.isEmpty {
            var accum = ""
            for part in path.split(separator: "/") {
                accum = accum.isEmpty ? String(part) : "\(accum)/\(part)"
                expandedPaths.insert(accum)
            }
        }
        Task {
            _ = try? await driveService.listDirectory(relPath: path, forceRefresh: true)
        }
    }

    private func runSearch() {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searchResults = nil
            return
        }
        Task {
            if let res = try? await driveService.listDirectory(relPath: currentFolderPath, search: trimmed) {
                searchResults = res.entries
            }
        }
    }

    private func pickAndUpload(chooseDirectories: Bool) {
        let panel = NSOpenPanel()
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.canChooseFiles = !chooseDirectories
        panel.canChooseDirectories = chooseDirectories
        panel.allowsMultipleSelection = true
        panel.begin { response in
            guard response == .OK, !panel.urls.isEmpty else { return }
            let urls = panel.urls
            let target = (selectedNode?.isDir == true ? selectedNode?.relPath : nil) ?? currentFolderPath
            Task {
                _ = try? await driveService.uploadLocalURLs(urls, to: target)
            }
        }
    }

    private func downloadNode(_ node: DriveNode) {
        let panel = NSSavePanel()
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.nameFieldStringValue = node.name
        panel.begin { response in
            guard response == .OK, let destURL = panel.url else { return }
            Task {
                _ = try? await driveService.downloadFile(relPath: node.relPath, to: destURL)
            }
        }
    }

    private func handleDrop(providers: [NSItemProvider], destRelDir: String) -> Bool {
        let urlProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !urlProviders.isEmpty else { return false }
        let targetDir = destRelDir
        Task { @MainActor in
            var droppedURLs: [URL] = []
            for provider in urlProviders {
                if let url = await loadFileURL(from: provider) {
                    droppedURLs.append(url)
                }
            }
            if !droppedURLs.isEmpty {
                _ = try? await driveService.uploadLocalURLs(droppedURLs, to: targetDir)
            }
        }
        return true
    }

    private func loadFileURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    continuation.resume(returning: url)
                } else if let url = item as? URL {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func copyColabPath(for node: DriveNode) {
        let full = node.relPath.isEmpty ? driveRootPath : "\(driveRootPath)/\(node.relPath)"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(full, forType: .string)
        actionFeedback = "Copied \(full)"
    }

    private func formatByteCount(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
