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
    let compactMode: Bool
    let initialFocusPath: String?
    let defaultTriggerWord: String
    let isTrainingMode: Bool

    @State private var currentFolderPath: String = ""
    @State private var expandedPaths: Set<String> = [""]
    @State private var selectedNode: DriveNode?
    @State private var hoveredRelPath: String?
    @State private var dropTargetPath: String?
    @State private var searchQuery: String = ""
    @State private var searchResults: [DriveNode]?
    @State private var previewPayload: DrivePreviewPayload?
    @State private var isLoadingPreview: Bool = false
    @State private var previewTask: Task<Void, Never>?
    @State private var previewRequestToken = UUID()
    @State private var editableText: String = ""
    @State private var originalText: String = ""
    @State private var isSavingText: Bool = false
    @State private var isDropTargeted: Bool = false

    @State private var isShowingNewFolderPrompt: Bool = false
    @State private var newFolderParentPath: String?
    @State private var newFolderName: String = ""

    @State private var isShowingNewFilePrompt: Bool = false
    @State private var newFileParentPath: String?
    @State private var newFileName: String = ""

    @State private var nodeToRename: DriveNode?
    @State private var renameDraft: String = ""
    @State private var nodeToMove: DriveNode?
    @State private var moveDestDraft: String = ""
    @State private var nodeToDelete: DriveNode?

    @State private var isMultiSelectActive: Bool = false
    @State private var selectedRelPaths: Set<String> = []
    @State private var isConfirmingBatchDelete: Bool = false
    @State private var actionFeedback: String?

    init(
        driveService: DriveFileService,
        driveRootPath: String,
        language: AppLanguage,
        onOpenOverview: @escaping () -> Void,
        onSelectAsTrainingDataset: ((String) -> Void)? = nil,
        compactMode: Bool = false,
        initialFocusPath: String? = nil,
        defaultTriggerWord: String = "",
        isTrainingMode: Bool = false
    ) {
        self.driveService = driveService
        self.driveRootPath = driveRootPath
        self.language = language
        self.onOpenOverview = onOpenOverview
        self.onSelectAsTrainingDataset = onSelectAsTrainingDataset
        self.compactMode = compactMode
        self.initialFocusPath = initialFocusPath
        self.defaultTriggerWord = defaultTriggerWord
        self.isTrainingMode = isTrainingMode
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
            if driveService.isConnected {
                bootstrapInitialTreeIfNeeded()
            }
        }
        .onChange(of: driveService.isConnected) { _, connected in
            if connected {
                bootstrapInitialTreeIfNeeded()
            } else {
                selectedNode = nil
                previewPayload = nil
                searchResults = nil
                selectedRelPaths.removeAll()
                isMultiSelectActive = false
            }
        }
        .onChange(of: initialFocusPath) { _, nextFocus in
            if driveService.isConnected, let nextFocus, !nextFocus.isEmpty {
                jumpToFolder(nextFocus)
            }
        }
    }

    private func bootstrapInitialTreeIfNeeded() {
        let focus = initialFocusPath?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !focus.isEmpty {
            jumpToFolder(focus)
        } else if driveService.childrenByPath[""] == nil {
            Task { _ = try? await driveService.listDirectory(relPath: "") }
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
        .padding(compactMode ? 12 : 32)
    }

    private var connectedExplorer: some View {
        VStack(spacing: compactMode ? 8 : 12) {
            topToolbar
            quickJumpBar

            if isMultiSelectActive && !selectedRelPaths.isEmpty {
                batchSelectionBar
            }

            if compactMode {
                VSplitView {
                    treePane
                        .frame(minHeight: 190, maxHeight: .infinity)
                    inspectorPane
                        .frame(minHeight: 170, maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HSplitView {
                    treePane
                        .frame(minWidth: 320, idealWidth: 440, maxWidth: .infinity)
                    inspectorPane
                        .frame(minWidth: 280, idealWidth: 360, maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if driveService.transferState != .idle || actionFeedback != nil || driveService.lastError != nil {
                statusFooterBar
            }
        }
        .padding(compactMode ? 10 : 20)
        .alert(AppStrings.text(.driveNewFolderTitle, language: language), isPresented: $isShowingNewFolderPrompt) {
            TextField("dataset_v1", text: $newFolderName)
            Button(AppStrings.text(.cancelButton, language: language), role: .cancel) {
                newFolderName = ""
                newFolderParentPath = nil
            }
            Button(AppStrings.text(.webViewOK, language: language)) {
                let targetName = newFolderName
                let parent = newFolderParentPath ?? ((selectedNode?.isDir == true ? selectedNode?.relPath : nil) ?? currentFolderPath)
                newFolderName = ""
                newFolderParentPath = nil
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
        .alert(AppStrings.text(.driveNewFileTitle, language: language), isPresented: $isShowingNewFilePrompt) {
            TextField("caption.txt / custom_preset.yaml", text: $newFileName)
            Button(AppStrings.text(.cancelButton, language: language), role: .cancel) {
                newFileName = ""
                newFileParentPath = nil
            }
            Button(AppStrings.text(.webViewOK, language: language)) {
                let fname = newFileName
                let parent = newFileParentPath ?? ((selectedNode?.isDir == true ? selectedNode?.relPath : nil) ?? currentFolderPath)
                newFileName = ""
                newFileParentPath = nil
                createAndOpenTextFile(in: parent, filename: fname, initialContent: "")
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
            AppStrings.text(.driveMoveTitle, language: language),
            isPresented: Binding(
                get: { nodeToMove != nil },
                set: { if !$0 { nodeToMove = nil } }
            )
        ) {
            TextField("training/datasets", text: $moveDestDraft)
            Button(AppStrings.text(.cancelButton, language: language), role: .cancel) {
                nodeToMove = nil
            }
            Button(AppStrings.text(.webViewOK, language: language)) {
                guard let target = nodeToMove else { return }
                let dest = moveDestDraft
                nodeToMove = nil
                Task {
                    do {
                        try await driveService.move(relPath: target.relPath, destDirRelPath: dest)
                        if selectedNode?.relPath == target.relPath {
                            selectedNode = nil
                            previewPayload = nil
                        }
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
                        selectedRelPaths.remove(target.relPath)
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
        .alert(
            AppStrings.text(.driveDeleteConfirmTitle, language: language),
            isPresented: $isConfirmingBatchDelete
        ) {
            Button(AppStrings.text(.cancelButton, language: language), role: .cancel) {}
            Button(AppStrings.text(.driveBatchDeleteButton, language: language), role: .destructive) {
                performBatchDelete()
            }
        } message: {
            Text("\(selectedRelPaths.count) items")
        }
    }

    private var batchSelectionBar: some View {
        HStack(spacing: 10) {
            Text("\(selectedRelPaths.count) selected")
                .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                .foregroundStyle(LiquidGlassPalette.textPrimary)

            Spacer()

            FLXButton(
                AppStrings.text(.driveBatchDeleteButton, language: language),
                systemImage: "trash",
                role: .destructive,
                variant: .outline
            ) {
                isConfirmingBatchDelete = true
            }
            .controlSize(.small)

            FLXButton(AppStrings.text(.cancelButton, language: language), variant: .outline) {
                selectedRelPaths.removeAll()
                isMultiSelectActive = false
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(LiquidGlassPalette.redAccent.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var topToolbar: some View {
        FLXCard {
            VStack(spacing: compactMode ? 6 : 0) {
                if compactMode {
                    HStack(spacing: 6) {
                        Image(systemName: "externaldrive.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(LiquidGlassPalette.cyanAccent)

                        Text(currentFolderPath.isEmpty ? "MyDrive/ComfyUI_Data" : "MyDrive/.../\(currentFolderPath)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.head)

                        Spacer()

                        refreshButton
                    }

                    HStack(spacing: 6) {
                        FLXTextField(AppStrings.text(.driveSearchPlaceholder, language: language), text: $searchQuery)
                            .onSubmit { runSearch() }
                            .onChange(of: searchQuery) { _, next in
                                if next.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    searchResults = nil
                                }
                            }

                        actionButtonGroup
                    }
                } else {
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
                            .frame(width: 160)
                            .onSubmit { runSearch() }
                            .onChange(of: searchQuery) { _, next in
                                if next.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    searchResults = nil
                                }
                            }

                        actionButtonGroup
                        refreshButton
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: compactMode ? 8 : 10))
    }

    @ViewBuilder
    private func compactToolbarButton(
        title: String,
        systemImage: String,
        variant: FLXButtonVariant,
        action: @escaping () -> Void
    ) -> some View {
        if compactMode {
            FLXButton(variant: variant, action: action) {
                Image(systemName: systemImage)
            }
            .controlSize(.small)
            .help(title)
        } else {
            FLXButton(title, systemImage: systemImage, variant: variant, action: action)
                .controlSize(.small)
                .help(title)
        }
    }

    @ViewBuilder
    private var actionButtonGroup: some View {
        compactToolbarButton(
            title: AppStrings.text(.driveUploadFilesButton, language: language),
            systemImage: "doc.badge.plus",
            variant: .secondary
        ) {
            pickAndUpload(chooseDirectories: false)
        }

        compactToolbarButton(
            title: AppStrings.text(.driveUploadFolderButton, language: language),
            systemImage: "folder.badge.plus",
            variant: .secondary
        ) {
            pickAndUpload(chooseDirectories: true)
        }

        compactToolbarButton(
            title: AppStrings.text(.driveNewFileButton, language: language),
            systemImage: "doc.plaintext",
            variant: .outline
        ) {
            openNewFilePrompt(in: activeTargetDirectory)
        }

        compactToolbarButton(
            title: AppStrings.text(.driveNewFolderButton, language: language),
            systemImage: "plus",
            variant: .outline
        ) {
            newFolderParentPath = activeTargetDirectory
            newFolderName = ""
            isShowingNewFolderPrompt = true
        }

        compactToolbarButton(
            title: AppStrings.text(.driveSelectModeButton, language: language),
            systemImage: isMultiSelectActive ? "checklist.checked" : "checklist",
            variant: isMultiSelectActive ? .primary : .outline
        ) {
            isMultiSelectActive.toggle()
            if !isMultiSelectActive {
                selectedRelPaths.removeAll()
            }
        }
    }

    private var refreshButton: some View {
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

    private var activeTargetDirectory: String {
        if let selectedNode {
            return selectedNode.isDir ? selectedNode.relPath : selectedNode.parentRelPath
        }
        return currentFolderPath
    }

    private var quickJumpBar: some View {
        let shortcuts: [(String, String)] = isTrainingMode
            ? [
                ("datasets", "training/datasets"),
                ("configs", "training/configs"),
                ("loras", "models/loras"),
                ("runs", "training/runs"),
                ("Root", "")
            ]
            : [
                ("Root", ""),
                ("models/loras", "models/loras"),
                ("datasets", "training/datasets"),
                ("configs", "training/configs"),
                ("output", "output"),
                ("workflows", "user/default/workflows")
            ]

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(shortcuts, id: \.1) { title, path in
                    let isActive = currentFolderPath == path
                    FLXButton(title, variant: isActive ? .primary : .secondary) {
                        jumpToFolder(path)
                    }
                    .controlSize(.small)
                }

                if !compactMode, let disk = driveService.diskStats {
                    Spacer(minLength: 12)
                    Text("Drive free: \(LiquidGlassFormatters.formatGB(disk.driveFreeBytes)) · NVMe free: \(LiquidGlassFormatters.formatGB(disk.nvmeFreeBytes))")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                }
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
                .padding(6)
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
        let isHoveredOrSelected = hoveredRelPath == node.relPath || isSelected
        let isRowDropTargeted = dropTargetPath == node.relPath
        let childEntries = driveService.childrenByPath[node.relPath] ?? []

        return AnyView(
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    if isMultiSelectActive {
                        if !node.isProtected {
                            Button {
                                if selectedRelPaths.contains(node.relPath) {
                                    selectedRelPaths.remove(node.relPath)
                                } else {
                                    selectedRelPaths.insert(node.relPath)
                                }
                            } label: {
                                Image(systemName: selectedRelPaths.contains(node.relPath) ? "checkmark.square.fill" : "square")
                                    .font(.system(size: 12))
                                    .foregroundStyle(selectedRelPaths.contains(node.relPath) ? LiquidGlassPalette.cyanAccent : LiquidGlassPalette.textSecondary)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Spacer().frame(width: 14)
                        }
                    }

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
                        .font(.system(size: 12))
                        .foregroundStyle(node.isDir ? LiquidGlassPalette.cyanAccent : LiquidGlassPalette.textSecondary)

                    Text(node.name)
                        .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Spacer(minLength: 4)

                    if isHoveredOrSelected && !isMultiSelectActive {
                        inlineRowQuickActions(for: node)
                    } else {
                        if node.isProtected && !compactMode {
                            FLXBadge(AppStrings.text(.driveProtectedBadge, language: language), variant: .secondary)
                        }
                        if !node.isDir {
                            Text(formatByteCount(node.sizeBytes))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(LiquidGlassPalette.textTertiary)
                        }
                    }
                }
                .padding(.leading, CGFloat(depth) * 14 + 6)
                .padding(.trailing, 8)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            isRowDropTargeted
                                ? LiquidGlassPalette.emeraldAccent.opacity(0.22)
                                : (isSelected ? LiquidGlassPalette.cyanAccent.opacity(0.14) : Color.clear)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(isRowDropTargeted ? LiquidGlassPalette.emeraldAccent : Color.clear, lineWidth: 1)
                )
                .contentShape(Rectangle())
                .onHover { hovering in
                    if hovering {
                        hoveredRelPath = node.relPath
                    } else if hoveredRelPath == node.relPath {
                        hoveredRelPath = nil
                    }
                }
                .onTapGesture {
                    selectNode(node)
                }
                .onDrop(
                    of: [.fileURL],
                    isTargeted: Binding(
                        get: { dropTargetPath == node.relPath },
                        set: { targeted in
                            if targeted {
                                dropTargetPath = node.relPath
                            } else if dropTargetPath == node.relPath {
                                dropTargetPath = nil
                            }
                        }
                    )
                ) { providers in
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
    private func inlineRowQuickActions(for node: DriveNode) -> some View {
        HStack(spacing: 4) {
            if node.isDir {
                rowIconButton(systemImage: "doc.badge.plus", help: AppStrings.text(.driveUploadFilesButton, language: language)) {
                    pickAndUpload(chooseDirectories: false, explicitDestination: node.relPath)
                }
                rowIconButton(systemImage: "doc.plaintext", help: AppStrings.text(.driveNewFileButton, language: language)) {
                    openNewFilePrompt(in: node.relPath)
                }
                rowIconButton(systemImage: "folder.badge.plus", help: AppStrings.text(.driveNewFolderButton, language: language)) {
                    newFolderParentPath = node.relPath
                    newFolderName = ""
                    isShowingNewFolderPrompt = true
                }
            } else if node.kind == .image || node.kind == .video || node.kind == .audio {
                rowIconButton(systemImage: "text.bubble", help: AppStrings.text(.driveCreateCaptionButton, language: language)) {
                    openOrCreateCompanionCaption(for: node)
                }
            }

            if !node.isProtected {
                rowIconButton(systemImage: "trash", tint: LiquidGlassPalette.redAccent, help: AppStrings.text(.driveDeleteButton, language: language)) {
                    nodeToDelete = node
                }
            }
        }
    }

    private func rowIconButton(
        systemImage: String,
        tint: Color = LiquidGlassPalette.textSecondary,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 20, height: 20)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .buttonStyle(.plain)
        .help(help)
    }

    @ViewBuilder
    private func nodeContextMenu(for node: DriveNode) -> some View {
        if node.isDir {
            Button(AppStrings.text(.driveUploadFilesButton, language: language)) {
                pickAndUpload(chooseDirectories: false, explicitDestination: node.relPath)
            }
            Button(AppStrings.text(.driveNewFileButton, language: language)) {
                openNewFilePrompt(in: node.relPath)
            }
            Button(AppStrings.text(.driveNewFolderButton, language: language)) {
                newFolderParentPath = node.relPath
                newFolderName = ""
                isShowingNewFolderPrompt = true
            }
        } else {
            if node.kind == .image || node.kind == .video || node.kind == .audio {
                Button(AppStrings.text(.driveCreateCaptionButton, language: language)) {
                    openOrCreateCompanionCaption(for: node)
                }
            }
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
            Button(AppStrings.text(.driveMoveButton, language: language)) {
                moveDestDraft = node.parentRelPath
                nodeToMove = node
            }
            Button(AppStrings.text(.driveDeleteButton, language: language), role: .destructive) {
                nodeToDelete = node
            }
        }
    }

    private var inspectorPane: some View {
        FLXCard {
            if let node = selectedNode {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: node.kind.systemImage)
                                .font(.system(size: 15))
                                .foregroundStyle(LiquidGlassPalette.cyanAccent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(node.name)
                                    .flxFont(.headline, weight: .semibold)
                                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                                    .lineLimit(2)
                                Text("\(driveRootPath)/\(node.relPath)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(LiquidGlassPalette.textTertiary)
                                    .textSelection(.enabled)
                                    .lineLimit(2)
                            }
                            Spacer()
                        }

                        FlowActionRow {
                            if node.isDir {
                                FLXButton(
                                    AppStrings.text(.driveNewFileButton, language: language),
                                    systemImage: "doc.plaintext",
                                    variant: .secondary
                                ) {
                                    openNewFilePrompt(in: node.relPath)
                                }
                                .controlSize(.small)
                            } else {
                                if node.kind == .image || node.kind == .video || node.kind == .audio {
                                    FLXButton(
                                        AppStrings.text(.driveCreateCaptionButton, language: language),
                                        systemImage: "text.bubble",
                                        variant: .primary
                                    ) {
                                        openOrCreateCompanionCaption(for: node)
                                    }
                                    .controlSize(.small)
                                }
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
                                    AppStrings.text(.driveMoveButton, language: language),
                                    variant: .outline
                                ) {
                                    moveDestDraft = node.parentRelPath
                                    nodeToMove = node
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
                    }
                    .padding(10)
                }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "sidebar.right")
                        .font(.system(size: 22))
                        .foregroundStyle(LiquidGlassPalette.textTertiary)
                    Text(AppStrings.text(.driveEmptyFolderHint, language: language))
                        .font(.system(size: 11.5))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(16)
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
                        .frame(maxHeight: compactMode ? 200 : 320)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            case .text:
                VStack(alignment: .leading, spacing: 8) {
                    TextEditor(text: $editableText)
                        .font(.system(size: 12, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(LiquidGlassPalette.consoleBackground, in: RoundedRectangle(cornerRadius: 8))
                        .frame(minHeight: compactMode ? 120 : 200, maxHeight: compactMode ? 220 : 340)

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
                                    actionFeedback = "Saved \(node.name)"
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
                        .font(.system(size: 11.5))
                    Spacer()
                    FLXButton(AppStrings.text(.cancelButton, language: language), variant: .outline) {
                        driveService.cancelActiveTransfer()
                    }
                    .controlSize(.small)
                case .downloading(let name, let bytes):
                    FLXProgressView().controlSize(.small)
                    Text("Downloading \(name) (\(formatByteCount(bytes)))...")
                        .font(.system(size: 11.5))
                    Spacer()
                    FLXButton(AppStrings.text(.cancelButton, language: language), variant: .outline) {
                        driveService.cancelActiveTransfer()
                    }
                    .controlSize(.small)
                case .completed(let msg):
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                    Text(msg)
                        .font(.system(size: 11.5))
                    Spacer()
                case .failed(let msg):
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(LiquidGlassPalette.redAccent)
                    Text(msg)
                        .font(.system(size: 11.5))
                    Spacer()
                case .idle:
                    if let msg = actionFeedback ?? driveService.lastError {
                        Image(systemName: "info.circle")
                            .foregroundStyle(LiquidGlassPalette.amberAccent)
                        Text(msg)
                            .font(.system(size: 11.5))
                        Spacer()
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 8))
    }

    private func openNewFilePrompt(in parentDir: String) {
        newFileParentPath = parentDir
        newFileName = isTrainingMode ? "caption.txt" : "notes.txt"
        isShowingNewFilePrompt = true
    }

    private func createAndOpenTextFile(in parentDir: String, filename: String, initialContent: String) {
        Task {
            do {
                let rel = try await driveService.createTextFile(
                    in: parentDir,
                    filename: filename,
                    content: initialContent
                )
                expandedPaths.insert(parentDir)
                if let entries = driveService.childrenByPath[parentDir],
                   let created = entries.first(where: { $0.relPath == rel }) {
                    selectNode(created)
                }
            } catch {
                actionFeedback = error.localizedDescription
            }
        }
    }

    private func openOrCreateCompanionCaption(for node: DriveNode) {
        let stem = (node.name as NSString).deletingPathExtension
        let captionFilename = "\(stem).txt"
        let parentDir = node.parentRelPath
        let captionRelPath = parentDir.isEmpty ? captionFilename : "\(parentDir)/\(captionFilename)"

        if let entries = driveService.childrenByPath[parentDir],
           let existing = entries.first(where: { $0.relPath == captionRelPath }) {
            selectNode(existing)
            return
        }

        let seed = defaultTriggerWord.trimmingCharacters(in: .whitespacesAndNewlines)
        createAndOpenTextFile(in: parentDir, filename: captionFilename, initialContent: seed)
    }

    private func performBatchDelete() {
        let rels = Array(selectedRelPaths)
        var items: [(relPath: String, isDir: Bool)] = []
        let allCachedNodes = driveService.childrenByPath.values.flatMap { $0 }
        for rel in rels {
            if let found = allCachedNodes.first(where: { $0.relPath == rel }) {
                if !found.isProtected {
                    items.append((relPath: found.relPath, isDir: found.isDir))
                }
            }
        }
        guard !items.isEmpty else { return }

        Task {
            do {
                let removed = try await driveService.deleteMultiple(items)
                selectedRelPaths.removeAll()
                isMultiSelectActive = false
                if let sel = selectedNode, items.contains(where: { $0.relPath == sel.relPath }) {
                    selectedNode = nil
                    previewPayload = nil
                }
                actionFeedback = "Deleted \(removed) item(s)"
            } catch {
                actionFeedback = error.localizedDescription
            }
        }
    }

    private func selectNode(_ node: DriveNode) {
        previewTask?.cancel()
        let requestToken = UUID()
        previewRequestToken = requestToken
        selectedNode = node
        if node.isDir {
            isLoadingPreview = false
            currentFolderPath = node.relPath
            toggleExpand(node, forceExpand: true)
            previewPayload = nil
            return
        }
        currentFolderPath = node.parentRelPath
        isLoadingPreview = true
        previewPayload = nil
        previewTask = Task {
            defer {
                if previewRequestToken == requestToken {
                    isLoadingPreview = false
                }
            }
            guard let loaded = try? await driveService.loadPreview(relPath: node.relPath) else { return }
            guard !Task.isCancelled,
                  previewRequestToken == requestToken,
                  selectedNode?.relPath == node.relPath else {
                return
            }
            previewPayload = loaded
            if let text = loaded.text {
                editableText = text
                originalText = text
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
        expandedPaths.insert("")
        var ancestors: [String] = [""]
        if !path.isEmpty {
            var accum = ""
            for part in path.split(separator: "/") {
                accum = accum.isEmpty ? String(part) : "\(accum)/\(part)"
                expandedPaths.insert(accum)
                ancestors.append(accum)
            }
        }
        Task {
            for folder in ancestors {
                _ = try? await driveService.listDirectory(relPath: folder, forceRefresh: true)
            }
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

    private func pickAndUpload(chooseDirectories: Bool, explicitDestination: String? = nil) {
        let panel = NSOpenPanel()
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.canChooseFiles = !chooseDirectories
        panel.canChooseDirectories = chooseDirectories
        panel.allowsMultipleSelection = true
        panel.begin { response in
            guard response == .OK, !panel.urls.isEmpty else { return }
            let urls = panel.urls
            let target = explicitDestination ?? activeTargetDirectory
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

private struct FlowActionRow<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                content()
            }
        }
    }
}
