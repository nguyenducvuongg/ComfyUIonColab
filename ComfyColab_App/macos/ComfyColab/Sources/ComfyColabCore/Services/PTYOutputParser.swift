import Foundation

/// Execution phase used to disambiguate `google-colab-cli==0.8.1` PTY prompts and errors.
public enum ParsePhase: Equatable, Hashable, Sendable {
    case provisioning
    case driveMount
    case bootstrapping
}

/// Parsed `[COMFYCOLAB_SESSION_META:...]` payload extending `mode`/`engine` with training config fields.
public struct PTYSessionMetadata: Equatable, Hashable, Sendable {
    public let mode: SessionKind
    public let engine: LoRATrainingEngine?
    public let modelFamily: LoRAModelFamily?
    public let objective: LoRATrainingObjective?
    public let datasetRelativePath: String?
    public let triggerWord: String?
    public let autoStopOnComplete: Bool?
    public let postCompleteGraceMinutes: Int?
    public let persistHuggingFaceCache: Bool?

    public init(
        mode: SessionKind,
        engine: LoRATrainingEngine? = nil,
        modelFamily: LoRAModelFamily? = nil,
        objective: LoRATrainingObjective? = nil,
        datasetRelativePath: String? = nil,
        triggerWord: String? = nil,
        autoStopOnComplete: Bool? = nil,
        postCompleteGraceMinutes: Int? = nil,
        persistHuggingFaceCache: Bool? = nil
    ) {
        self.mode = mode
        self.engine = engine
        self.modelFamily = modelFamily
        self.objective = objective
        self.datasetRelativePath = datasetRelativePath
        self.triggerWord = triggerWord
        self.autoStopOnComplete = autoStopOnComplete
        self.postCompleteGraceMinutes = postCompleteGraceMinutes
        self.persistHuggingFaceCache = persistHuggingFaceCache
    }

    /// Merges parsed fields over an existing config, preserving local selections when omitted.
    public func merged(into base: LoRATrainingConfig) -> LoRATrainingConfig {
        LoRATrainingConfig(
            modelFamily: modelFamily ?? base.modelFamily,
            engine: engine ?? base.engine,
            datasetRelativePath: datasetRelativePath ?? base.datasetRelativePath,
            autoStopOnComplete: autoStopOnComplete ?? base.autoStopOnComplete,
            postCompleteGraceMinutes: postCompleteGraceMinutes ?? base.postCompleteGraceMinutes,
            persistHuggingFaceCache: persistHuggingFaceCache ?? base.persistHuggingFaceCache,
            objective: objective ?? base.objective,
            triggerWord: triggerWord ?? base.triggerWord
        )
    }
}

/// Typed semantic events extracted from streaming PTY output.
public enum PTYSignal: Equatable, Hashable, Sendable {
    case colabAuthRequired(URL)
    case driveAuthRequired(URL?, DrivePromptKind)
    case driveAuthPropagated
    case bootstrapStage(BootstrapStage)
    case sessionMetadataDetected(PTYSessionMetadata)
    case trainingPrepared(TrainingSetupReport)
    case tailscaleURLDetected(URL)
    case errorDetected(AppError)
}

/// Stateful streaming parser locked to `google-colab-cli==0.8.1` and `[COMFYCOLAB_STAGE:*]` contracts.
public struct PTYOutputParser: Sendable {
    private static let oauthURLRegex = compileRegex(#"https://accounts\.google\.com/o/oauth2/[^\s\)\]>\"']+"#)
    private static let stageMarkerRegex = compileRegex(#"\[COMFYCOLAB_STAGE:([A-Z0-9_]+)\]"#)
    private static let sessionMetaRegex = compileRegex(#"\[COMFYCOLAB_SESSION_META:([^\]]+)\]"#)
    private static let trainingPreparedRegex = compileRegex(#"\[COMFYCOLAB_TRAINING_PREPARED:([^\]]+)\]"#)
    private static let tailscaleURLRegex = compileRegex(#"\[COMFYCOLAB_TAILSCALE_URL:([^\]]+)\]"#)
    private static let sessionLineRegex = compileRegex(#"^\[([^\]]+)\]\s+([^|]+?)\s*\|\s*(.+)$"#)
    private static let httpStatusRegex = compileRegex(#"\bHTTP\s+(502|503|504)\b"#)
    private static let http429Regex = compileRegex(#"\bHTTP\s+429\b"#)
    private static let http412Regex = compileRegex(#"\bHTTP\s+412\b"#)
    private static let outcomeBlockedRegex = compileRegex(#"\boutcome\s*[:=]\s*5\b"#)
    private static let driveBrowserOpenedMarker = "[colab] Opened the authorization page in your default browser."

    private let gpuType: GPUType

    private var pendingEscapeSequence = ""
    private var currentLine = ""
    private var currentLineStageCursor = 0
    private var currentLineSessionMetaCursor = 0
    private var currentLineTrainingPreparedCursor = 0
    private var currentLineTailscaleCursor = 0
    private var currentLineMatchedColabHeader = false
    private var currentLineMatchedDriveHeader = false
    private var currentLineEmittedDrivePropagated = false
    private var currentLineEmittedError = false

    private var inColabAuthFlow = false
    private var pendingColabAuthURL: URL?
    private var emittedColabAuthForCurrentPrompt = false

    private var inDriveAuthFlow = false
    private var pendingDriveAuthURL: URL?
    private var emittedDriveAuthForCurrentPrompt = false

    public init(gpuType: GPUType = .t4) {
        self.gpuType = gpuType
    }

    /// Consumes a streaming PTY chunk for `phase` and returns newly detected signals in order.
    public mutating func feed(_ chunk: String, phase: ParsePhase) -> [PTYSignal] {
        let rawInput = pendingEscapeSequence + chunk
        let (cleaned, trailingEscape) = Self.stripANSIPreservingIncompleteEscape(rawInput)
        pendingEscapeSequence = trailingEscape

        guard !cleaned.isEmpty else {
            return []
        }

        var signals: [PTYSignal] = []
        var segmentStart = cleaned.startIndex

        while let newlineIndex = cleaned[segmentStart...].firstIndex(of: "\n") {
            let fragment = String(cleaned[segmentStart..<newlineIndex])
            currentLine.append(fragment)
            signals.append(contentsOf: processCurrentLine(phase: phase, isLineComplete: true))
            resetCurrentLineState()
            segmentStart = cleaned.index(after: newlineIndex)
        }

        if segmentStart < cleaned.endIndex {
            currentLine.append(contentsOf: cleaned[segmentStart...])
            signals.append(contentsOf: processCurrentLine(phase: phase, isLineComplete: false))
        }

        return signals
    }

    /// Enforces the No Duplicate Tab Rule:
    /// - `colab` OAuth (`oauth2`, `token_usage=remote`) does NOT auto-open a browser, so Swift opens it (`true`).
    /// - `colab drivemount` calls `open_url_in_browser` and prints `Opened the authorization page in your default browser.` (`false`).
    public static func shouldAutoOpenBrowser(for phase: ParsePhase, output: String) -> Bool {
        let cleaned = stripANSI(output)
        if cleaned.contains(driveBrowserOpenedMarker) {
            return false
        }

        guard extractFirstOAuthURL(in: cleaned) != nil else {
            return false
        }

        switch phase {
        case .provisioning:
            return true
        case .driveMount:
            return true
        case .bootstrapping:
            return cleaned.contains("To authorize colab-cli") || cleaned.contains("token_usage=remote")
        }
    }

    /// Removes ANSI CSI/OSC escape sequences, terminal control bytes, and normalizes `\r\n` / `\r` to `\n`.
    public static func stripANSI(_ text: String) -> String {
        stripANSIPreservingIncompleteEscape(text).cleaned
    }

    /// Parses `colab sessions` stdout lines into `ColabSessionRecord` entries.
    public static func parseSessionsList(_ output: String) -> [ColabSessionRecord] {
        let cleaned = stripANSI(output)
        var records: [ColabSessionRecord] = []

        for rawLine in cleaned.split(whereSeparator: \.isNewline) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            if trimmed.hasPrefix("[colab]") && !trimmed.contains("Hardware:") {
                continue
            }
            guard let match = firstRegexMatch(sessionLineRegex, in: trimmed),
                  let idRange = Range(match.range(at: 1), in: trimmed),
                  let metadataRange = Range(match.range(at: 3), in: trimmed) else {
                continue
            }

            let sessionID = String(trimmed[idRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !sessionID.isEmpty else { continue }

            let endpoint: String = {
                guard let endpointRange = Range(match.range(at: 2), in: trimmed) else { return "" }
                return String(trimmed[endpointRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            }()

            let metadata = String(trimmed[metadataRange])
            var gpu: String?
            var status = "running"

            for part in metadata.split(separator: "|") {
                let item = part.trimmingCharacters(in: .whitespacesAndNewlines)
                if item.hasPrefix("Hardware:") {
                    let value = item.dropFirst("Hardware:".count).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !value.isEmpty &&
                        value.caseInsensitiveCompare("None") != .orderedSame &&
                        value.caseInsensitiveCompare("null") != .orderedSame &&
                        value != "-" {
                        gpu = value
                    }
                } else if item.hasPrefix("Status:") {
                    let value = item.dropFirst("Status:".count).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !value.isEmpty {
                        status = value
                    }
                }
            }

            if sessionID == "?", !endpoint.isEmpty {
                records.append(
                    ColabSessionRecord(
                        id: endpoint,
                        endpoint: endpoint,
                        gpu: gpu,
                        status: status,
                        source: .cli,
                        isOrphaned: true
                    )
                )
            } else {
                records.append(
                    ColabSessionRecord(
                        id: sessionID,
                        endpoint: endpoint.isEmpty ? nil : endpoint,
                        gpu: gpu,
                        status: status,
                        source: .cli,
                        isOrphaned: false
                    )
                )
            }
        }

        return records
    }

    private mutating func resetCurrentLineState() {
        currentLine = ""
        currentLineStageCursor = 0
        currentLineSessionMetaCursor = 0
        currentLineTrainingPreparedCursor = 0
        currentLineTailscaleCursor = 0
        currentLineMatchedColabHeader = false
        currentLineMatchedDriveHeader = false
        currentLineEmittedDrivePropagated = false
        currentLineEmittedError = false
    }

    private mutating func processCurrentLine(phase: ParsePhase, isLineComplete: Bool) -> [PTYSignal] {
        guard !currentLine.isEmpty else { return [] }

        var signals: [PTYSignal] = []

        signals.append(contentsOf: extractNewStageMarkers())
        signals.append(contentsOf: extractNewSessionMetadata())
        signals.append(contentsOf: extractNewTrainingPrepared())
        signals.append(contentsOf: extractNewTailscaleURLs())

        if currentLine.contains("To authorize colab-cli"), !currentLineMatchedColabHeader {
            currentLineMatchedColabHeader = true
            inColabAuthFlow = true
            inDriveAuthFlow = false
            pendingColabAuthURL = nil
            emittedColabAuthForCurrentPrompt = false
        }

        if currentLine.contains("REQUIRED: Google Drive Authorization needed."), !currentLineMatchedDriveHeader {
            currentLineMatchedDriveHeader = true
            inDriveAuthFlow = true
            inColabAuthFlow = false
            pendingColabAuthURL = nil
            pendingDriveAuthURL = nil
            emittedDriveAuthForCurrentPrompt = false
        }

        if let (url, urlRange) = Self.extractFirstOAuthURLMatch(in: currentLine),
           isLineComplete || urlRange.upperBound < currentLine.endIndex {
            let isColabRemoteOAuth =
                url.absoluteString.contains("token_usage=remote") ||
                inColabAuthFlow ||
                (phase == .provisioning && !inDriveAuthFlow)

            if isColabRemoteOAuth {
                if !emittedColabAuthForCurrentPrompt {
                    emittedColabAuthForCurrentPrompt = true
                    pendingColabAuthURL = nil
                    signals.append(.colabAuthRequired(url))
                }
            } else if inDriveAuthFlow || phase == .driveMount {
                pendingDriveAuthURL = url
            } else {
                pendingColabAuthURL = url
            }
        }

        if currentLine.contains("After approving, Google will display an authorization code.") ||
            (pendingColabAuthURL != nil && currentLine.contains("After approving")) {
            inColabAuthFlow = true
            inDriveAuthFlow = false
            if let url = pendingColabAuthURL, !emittedColabAuthForCurrentPrompt {
                emittedColabAuthForCurrentPrompt = true
                pendingColabAuthURL = nil
                signals.append(.colabAuthRequired(url))
            }
        }

        if currentLine.contains("Press Enter after you have granted access...") {
            if (inDriveAuthFlow || phase == .driveMount) && !emittedDriveAuthForCurrentPrompt {
                emittedDriveAuthForCurrentPrompt = true
                signals.append(.driveAuthRequired(pendingDriveAuthURL, .pressEnter))
            }
        } else if Self.containsCodeEntryPrompt(currentLine) {
            if (inDriveAuthFlow || phase == .driveMount) && !inColabAuthFlow && !emittedDriveAuthForCurrentPrompt {
                emittedDriveAuthForCurrentPrompt = true
                signals.append(.driveAuthRequired(pendingDriveAuthURL, .pasteCode))
            } else if !inDriveAuthFlow && phase != .driveMount,
                      let url = pendingColabAuthURL,
                      !emittedColabAuthForCurrentPrompt {
                inColabAuthFlow = true
                emittedColabAuthForCurrentPrompt = true
                pendingColabAuthURL = nil
                signals.append(.colabAuthRequired(url))
            }
        }

        if currentLine.contains("Credentials propagated. Resuming mount..."), !currentLineEmittedDrivePropagated {
            currentLineEmittedDrivePropagated = true
            inDriveAuthFlow = false
            pendingDriveAuthURL = nil
            emittedDriveAuthForCurrentPrompt = false
            signals.append(.driveAuthPropagated)
        }

        if !currentLineEmittedError, let error = classifyError(in: currentLine, phase: phase) {
            currentLineEmittedError = true
            signals.append(.errorDetected(error))
        }

        return signals
    }

    private mutating func extractNewStageMarkers() -> [PTYSignal] {
        guard let regex = Self.stageMarkerRegex else {
            return []
        }
        let nsRange = NSRange(currentLine.startIndex..<currentLine.endIndex, in: currentLine)
        let matches = regex.matches(in: currentLine, range: nsRange)
        var emitted: [PTYSignal] = []

        for match in matches {
            let matchEnd = match.range.location + match.range.length
            guard matchEnd > currentLineStageCursor else { continue }
            currentLineStageCursor = matchEnd

            if let rawRange = Range(match.range(at: 1), in: currentLine),
               let stage = BootstrapStage(rawValue: String(currentLine[rawRange])) {
                emitted.append(.bootstrapStage(stage))
            }
        }

        return emitted
    }

    private mutating func extractNewSessionMetadata() -> [PTYSignal] {
        guard let regex = Self.sessionMetaRegex else {
            return []
        }
        let nsRange = NSRange(currentLine.startIndex..<currentLine.endIndex, in: currentLine)
        let matches = regex.matches(in: currentLine, range: nsRange)
        var emitted: [PTYSignal] = []

        for match in matches {
            let matchEnd = match.range.location + match.range.length
            guard matchEnd > currentLineSessionMetaCursor else { continue }
            currentLineSessionMetaCursor = matchEnd

            guard let bodyRange = Range(match.range(at: 1), in: currentLine) else { continue }
            let rawBody = String(currentLine[bodyRange])
            var parsedMode: SessionKind?
            var parsedEngine: LoRATrainingEngine?
            var parsedModelFamily: LoRAModelFamily?
            var parsedObjective: LoRATrainingObjective?
            var parsedDataset: String?
            var parsedTrigger: String?
            var parsedAutoStop: Bool?
            var parsedGrace: Int?
            var parsedPersistHF: Bool?

            for pair in rawBody.split(separator: ";", omittingEmptySubsequences: false) {
                let kv = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                guard kv.count == 2 else { continue }
                let key = kv[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                let rawVal = kv[1].trimmingCharacters(in: .whitespacesAndNewlines)
                let val = rawVal.lowercased()
                switch key {
                case "mode":
                    parsedMode = SessionKind(rawValue: val)
                case "engine":
                    parsedEngine = LoRATrainingEngine(rawValue: val)
                case "model_family":
                    parsedModelFamily = LoRAModelFamily(rawValue: val)
                case "objective":
                    parsedObjective = LoRATrainingObjective(rawValue: val)
                case "dataset":
                    parsedDataset = rawVal.removingPercentEncoding ?? rawVal
                case "trigger":
                    parsedTrigger = rawVal.removingPercentEncoding ?? rawVal
                case "autostop":
                    parsedAutoStop = Self.parseBoolFlag(val)
                case "grace":
                    parsedGrace = Int(val)
                case "persist_hf":
                    parsedPersistHF = Self.parseBoolFlag(val)
                default:
                    break
                }
            }
            if let parsedMode {
                emitted.append(.sessionMetadataDetected(PTYSessionMetadata(
                    mode: parsedMode,
                    engine: parsedEngine,
                    modelFamily: parsedModelFamily,
                    objective: parsedObjective,
                    datasetRelativePath: parsedDataset,
                    triggerWord: parsedTrigger,
                    autoStopOnComplete: parsedAutoStop,
                    postCompleteGraceMinutes: parsedGrace,
                    persistHuggingFaceCache: parsedPersistHF
                )))
            }
        }

        return emitted
    }

    private mutating func extractNewTrainingPrepared() -> [PTYSignal] {
        guard let regex = Self.trainingPreparedRegex else {
            return []
        }
        let nsRange = NSRange(currentLine.startIndex..<currentLine.endIndex, in: currentLine)
        let matches = regex.matches(in: currentLine, range: nsRange)
        var emitted: [PTYSignal] = []

        for match in matches {
            let matchEnd = match.range.location + match.range.length
            guard matchEnd > currentLineTrainingPreparedCursor else { continue }
            currentLineTrainingPreparedCursor = matchEnd

            guard let bodyRange = Range(match.range(at: 1), in: currentLine) else { continue }
            let rawBody = String(currentLine[bodyRange])
            guard let report = TrainingSetupReport.decodePreparedMarker(rawBody) else { continue }
            emitted.append(.trainingPrepared(report))
        }

        return emitted
    }

    private mutating func extractNewTailscaleURLs() -> [PTYSignal] {
        guard let regex = Self.tailscaleURLRegex else {
            return []
        }
        let nsRange = NSRange(currentLine.startIndex..<currentLine.endIndex, in: currentLine)
        let matches = regex.matches(in: currentLine, range: nsRange)
        var emitted: [PTYSignal] = []

        for match in matches {
            let matchEnd = match.range.location + match.range.length
            guard matchEnd > currentLineTailscaleCursor else { continue }
            currentLineTailscaleCursor = matchEnd

            if let urlRange = Range(match.range(at: 1), in: currentLine) {
                let raw = String(currentLine[urlRange]).trimmingCharacters(in: .whitespacesAndNewlines)
                if let url = URL(string: raw),
                   let scheme = url.scheme?.lowercased(),
                   (scheme == "https" || scheme == "http"),
                   WebViewNavigationHelper.isTailscaleHost(url.host) {
                    emitted.append(.tailscaleURLDetected(url))
                }
            }
        }

        return emitted
    }

    private func classifyError(in line: String, phase: ParsePhase) -> AppError? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if line.contains("SSH session limit reached (HTTP 429)") ||
            line.contains("Already-active SSH session (HTTP 429)") {
            return .sshConcurrencyLimit429
        }

        if line.contains("Drive credentials could not be propagated") {
            return .colabAuthFailed(detail: trimmed)
        }

        if line.contains("quota or entitlement") ||
            line.contains("Forbidden (HTTP 403)") {
            return .freeTierRestricted(detail: trimmed)
        }

        if line.contains("Backend rejected accelerator") {
            let lower = line.lowercased()
            let entitlementMarkers = ["free tier", "paid", "subscription", "entitlement", "quota", "403"]
            if entitlementMarkers.contains(where: { lower.contains($0) }) {
                return .freeTierRestricted(detail: trimmed)
            }
            return .gpuUnavailable(gpu: gpuType, detail: trimmed)
        }

        if line.localizedCaseInsensitiveContains("mount failed") ||
            (phase == .driveMount && line.localizedCaseInsensitiveContains("timed out")) {
            return .driveMountTimeout
        }

        if line.contains("Allocation refused (precondition failed)") ||
            line.contains("Backend returned HTTP 502") ||
            line.contains("Backend returned HTTP 503") ||
            line.contains("Backend returned HTTP 504") ||
            line.contains("Backend returned HTTP 412") ||
            line.contains("[colab] Bad gateway") ||
            (phase == .provisioning &&
                (Self.matchesRegex(Self.httpStatusRegex, in: line) ||
                    Self.matchesRegex(Self.http429Regex, in: line) ||
                    Self.matchesRegex(Self.http412Regex, in: line) ||
                    line.localizedCaseInsensitiveContains("timed out") ||
                    line.localizedCaseInsensitiveContains("precondition failed") ||
                    line.localizedCaseInsensitiveContains("readtimeout") ||
                    line.localizedCaseInsensitiveContains("remotedisconnected") ||
                    line.localizedCaseInsensitiveContains("service unavailable") ||
                    Self.matchesRegex(Self.outcomeBlockedRegex, in: line.lowercased()))) {
            return .gpuUnavailable(gpu: gpuType, detail: trimmed)
        }

        if (phase == .provisioning || inColabAuthFlow) &&
            (line.localizedCaseInsensitiveContains("invalid_grant") ||
                line.localizedCaseInsensitiveContains("Invalid authorization code") ||
                line.localizedCaseInsensitiveContains("Error retrieving access token")) {
            return .colabAuthFailed(detail: trimmed)
        }

        return nil
    }

    private static func containsCodeEntryPrompt(_ line: String) -> Bool {
        line.contains("Enter the authorization code:") ||
            line.contains("Enter authorization code:") ||
            line.contains("Enter verification code:")
    }

    private static func parseBoolFlag(_ value: String) -> Bool? {
        switch value {
        case "1", "true", "yes", "on":
            return true
        case "0", "false", "no", "off":
            return false
        default:
            return nil
        }
    }

    private static func extractFirstOAuthURL(in text: String) -> URL? {
        extractFirstOAuthURLMatch(in: text)?.url
    }

    private static func extractFirstOAuthURLMatch(in text: String) -> (url: URL, range: Range<String.Index>)? {
        guard let match = firstRegexMatch(oauthURLRegex, in: text),
              let range = Range(match.range, in: text),
              let url = URL(string: String(text[range])) else {
            return nil
        }
        return (url, range)
    }

    private static func compileRegex(_ pattern: String) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: pattern)
    }

    private static func firstRegexMatch(_ regex: NSRegularExpression?, in text: String) -> NSTextCheckingResult? {
        guard let regex else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.firstMatch(in: text, range: range)
    }

    private static func matchesRegex(_ regex: NSRegularExpression?, in text: String) -> Bool {
        firstRegexMatch(regex, in: text) != nil
    }

    private static func stripANSIPreservingIncompleteEscape(_ text: String) -> (cleaned: String, trailingEscape: String) {
        let scalars = text.unicodeScalars
        var output = String.UnicodeScalarView()
        output.reserveCapacity(scalars.count)

        var index = scalars.startIndex
        let end = scalars.endIndex

        while index < end {
            let scalar = scalars[index]

            if scalar.value == 0x1B {
                let nextIndex = scalars.index(after: index)
                guard nextIndex < end else {
                    return (String(output), String(scalars[index..<end]))
                }

                let next = scalars[nextIndex]
                if next.value == 0x5B {
                    // CSI: ESC [ params intermediates final-byte(0x40..0x7E)
                    var cursor = scalars.index(after: nextIndex)
                    var stepCount = 0
                    while cursor < end && stepCount < 256 {
                        let code = scalars[cursor].value
                        if (0x40...0x7E).contains(code) {
                            index = scalars.index(after: cursor)
                            break
                        }
                        if !(0x20...0x3F).contains(code) {
                            index = cursor
                            break
                        }
                        cursor = scalars.index(after: cursor)
                        stepCount += 1
                    }
                    if cursor == end {
                        return (String(output), String(scalars[index..<end]))
                    }
                    if stepCount >= 256 {
                        index = scalars.index(after: nextIndex)
                    }
                    continue
                } else if next.value == 0x5D {
                    // OSC: ESC ] ... (BEL | ESC \)
                    var cursor = scalars.index(after: nextIndex)
                    var stepCount = 0
                    var terminated = false
                    while cursor < end && stepCount < 1024 {
                        let code = scalars[cursor].value
                        if code == 0x07 {
                            index = scalars.index(after: cursor)
                            terminated = true
                            break
                        }
                        if code == 0x1B {
                            let stNext = scalars.index(after: cursor)
                            if stNext == end {
                                return (String(output), String(scalars[index..<end]))
                            }
                            if scalars[stNext].value == 0x5C {
                                index = scalars.index(after: stNext)
                                terminated = true
                                break
                            }
                        }
                        cursor = scalars.index(after: cursor)
                        stepCount += 1
                    }
                    if !terminated {
                        if cursor == end && stepCount < 1024 {
                            return (String(output), String(scalars[index..<end]))
                        }
                        index = scalars.index(after: nextIndex)
                    }
                    continue
                } else if next.value == 0x28 || next.value == 0x29 || next.value == 0x2A || next.value == 0x2B {
                    // 3-byte character set designator ESC ( X
                    let thirdIndex = scalars.index(after: nextIndex)
                    guard thirdIndex < end else {
                        return (String(output), String(scalars[index..<end]))
                    }
                    index = scalars.index(after: thirdIndex)
                    continue
                } else {
                    // 2-byte escape sequence
                    index = scalars.index(after: nextIndex)
                    continue
                }
            }

            if scalar.value == 0x0D {
                let nextIndex = scalars.index(after: index)
                if nextIndex < end && scalars[nextIndex].value == 0x0A {
                    index = nextIndex
                    continue
                }
                output.append("\n")
                index = nextIndex
                continue
            }

            if scalar.value == 0x0A || scalar.value == 0x09 {
                output.append(scalar)
            } else if scalar.value >= 0x20 && scalar.value != 0x7F {
                output.append(scalar)
            }

            index = scalars.index(after: index)
        }

        return (String(output), "")
    }
}
