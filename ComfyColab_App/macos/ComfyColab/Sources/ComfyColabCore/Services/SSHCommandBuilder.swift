import Darwin
import Foundation

/// Abstraction for probing whether a local TCP port is available to bind.
public protocol PortProbing: Sendable {
    func isPortAvailable(_ port: Int) -> Bool
}

/// Default POSIX socket probe checking whether `127.0.0.1:<port>` is free to bind.
public struct SocketPortProbe: PortProbing, Sendable {
    public init() {}

    public func isPortAvailable(_ port: Int) -> Bool {
        guard (1...65535).contains(port) else {
            return false
        }

        let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else {
            return false
        }
        defer { Darwin.close(fd) }

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = UInt16(port).bigEndian
        addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))

        let result = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.bind(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        return result == 0
    }
}

/// Builds OpenSSH tunnel commands, remote bootstrap payloads, model download invocations, and redacted logs.
public enum SSHCommandBuilder {
    public static let sshExecutableURL = URL(fileURLWithPath: "/usr/bin/ssh")
    public static let defaultRemotePort = 8188
    public static let defaultTelemetryPort = 8199
    public static let defaultBootstrapScriptURL =
        "https://raw.githubusercontent.com/nguyenducvuongg/ComfyUIonColab/main/ComfyColab_App/scripts/remote_bootstrap.sh"

    private static let redactedReplacement = "***"
    private static let queryTokenPrefixRegex = try? NSRegularExpression(
        pattern: #"([?&](?:token|api_key|apikey|key|access_token|auth)=)"#,
        options: [.caseInsensitive]
    )
    private static let envSecretPrefixRegex = try? NSRegularExpression(
        pattern: #"\b(CIVITAI_API_KEY|HF_TOKEN|TAILSCALE_AUTHKEY|TS_AUTHKEY)="#,
        options: []
    )
    private static let tskeyTokenRegex = try? NSRegularExpression(
        pattern: #"\btskey-[A-Za-z0-9_-]+"#,
        options: []
    )
    private static let bearerHeaderRegex = try? NSRegularExpression(
        pattern: #"(Authorization:\s*Bearer\s+)([^\s'"]+)"#,
        options: [.caseInsensitive]
    )

    /// Finds the first available TCP port in `range` using `isAvailable`.
    public static func findFreeLocalPort(
        in range: ClosedRange<Int> = 8188...8199,
        isAvailable: (Int) -> Bool
    ) -> Int? {
        for port in range where (1...65535).contains(port) {
            if isAvailable(port) {
                return port
            }
        }
        return nil
    }

    /// Finds the first available TCP port in `range` using an injectable `PortProbing` implementation.
    public static func findAvailablePort(
        in range: ClosedRange<Int> = 8188...8199,
        probe: any PortProbing = SocketPortProbe()
    ) -> Int? {
        findFreeLocalPort(in: range) { probe.isPortAvailable($0) }
    }

    /// Finds a distinct secondary local TCP port (outside `excluding`) for auxiliary forwarding (e.g., telemetry).
    public static func findSecondaryAvailablePort(
        in primaryRange: ClosedRange<Int> = 8188...8199,
        excluding primaryPort: Int,
        probe: any PortProbing = SocketPortProbe()
    ) -> Int? {
        if let inRange = findFreeLocalPort(in: primaryRange, isAvailable: { $0 != primaryPort && probe.isPortAvailable($0) }) {
            return inRange
        }
        let fallbackStart = min(65535, primaryRange.upperBound + 1)
        let fallbackEnd = min(65535, fallbackStart + 15)
        guard fallbackStart <= fallbackEnd else { return nil }
        return findFreeLocalPort(in: fallbackStart...fallbackEnd) { $0 != primaryPort && probe.isPortAvailable($0) }
    }

    /// Returns a compact Unix socket path under `/tmp` well within macOS `sun_path` limits.
    public static func defaultControlPath(sessionName: String) -> String {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_")
        let sanitizedScalars = sessionName.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        let suffix = String(sanitizedScalars)
        let normalized = suffix.isEmpty ? "comfy-app" : String(suffix.prefix(32))
        return "/tmp/comfycolab-\(normalized).sock"
    }

    /// Removes any leftover `ControlMaster` socket file before launching a new master SSH tunnel.
    public static func removeStaleControlSocket(at controlPath: String?) {
        guard let trimmed = controlPath?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return
        }
        try? FileManager.default.removeItem(atPath: trimmed)
    }

    /// Escapes `value` with POSIX single quotes (`'` -> `'\''`) for safe remote shell execution.
    public static func shellSingleQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// Quotes `value` with `shellSingleQuote` only when it contains whitespace or shell metacharacters.
    public static func shellEscapeTokenIfNeeded(_ value: String) -> String {
        guard !value.isEmpty else {
            return "''"
        }
        let isSafe = value.unicodeScalars.allSatisfy { scalar in
            switch scalar.value {
            case 0x30...0x39, // 0-9
                 0x41...0x5A, // A-Z
                 0x61...0x7A, // a-z
                 0x2D,        // -
                 0x2E,        // .
                 0x2F,        // /
                 0x3A,        // :
                 0x40,        // @
                 0x5F,        // _
                 0x2B,        // +
                 0x3D,        // =
                 0x2C:        // ,
                return true
            default:
                return false
            }
        }
        return isSafe ? value : shellSingleQuote(value)
    }

    /// Builds `/usr/bin/ssh` arguments enforcing `ProxyCommand` with an absolute `colab` path and `ExitOnForwardFailure=yes`.
    public static func buildTunnelArguments(
        colabBinaryPath: String,
        sessionName: String,
        localPort: Int,
        remotePort: Int = defaultRemotePort,
        controlPath: String? = nil,
        forceSSH: Bool = false,
        remoteCommand: String? = nil,
        telemetryLocalPort: Int? = nil,
        telemetryRemotePort: Int = defaultTelemetryPort
    ) -> [String] {
        let escapedColabPath = shellEscapeTokenIfNeeded(colabBinaryPath.trimmingCharacters(in: .whitespacesAndNewlines))
        let escapedSessionName = shellEscapeTokenIfNeeded(sessionName.trimmingCharacters(in: .whitespacesAndNewlines))

        var proxyTokens = [escapedColabPath, "ssh", "--proxy-mode"]
        if forceSSH {
            proxyTokens.append("--force")
        }
        proxyTokens.append(contentsOf: ["-s", escapedSessionName])
        let proxyCommand = proxyTokens.joined(separator: " ")

        var args = [
            "-T",
            "-C",
            "-L", "127.0.0.1:\(localPort):127.0.0.1:\(remotePort)"
        ]

        if let telemetryLocalPort, telemetryLocalPort != localPort {
            args.append(contentsOf: [
                "-L", "127.0.0.1:\(telemetryLocalPort):127.0.0.1:\(telemetryRemotePort)"
            ])
        }

        args.append(contentsOf: [
            "-o", "ProxyCommand=\(proxyCommand)",
            "-o", "StrictHostKeyChecking=no",
            "-o", "UserKnownHostsFile=/dev/null",
            "-o", "ExitOnForwardFailure=yes",
            "-o", "TCPKeepAlive=yes",
            "-o", "IPQoS=throughput",
            "-o", "ServerAliveInterval=30",
            "-o", "ServerAliveCountMax=3"
        ])

        if let controlPath = controlPath?.trimmingCharacters(in: .whitespacesAndNewlines), !controlPath.isEmpty {
            args.append(contentsOf: [
                "-o", "ControlMaster=auto",
                "-o", "ControlPath=\(controlPath)",
                "-o", "ControlPersist=no"
            ])
        }

        args.append("root@colab-runtime")

        if let remoteCommand = remoteCommand?.trimmingCharacters(in: .whitespacesAndNewlines), !remoteCommand.isEmpty {
            args.append(remoteCommand)
        }

        return args
    }

    /// Builds SSH arguments to run a one-shot command over an active `ControlMaster` socket without opening a second `colab ssh`.
    public static func buildControlCommandArguments(
        controlPath: String,
        remoteCommand: String
    ) -> [String] {
        [
            "-T",
            "-o", "ControlMaster=no",
            "-o", "ControlPath=\(controlPath)",
            "root@colab-runtime",
            remoteCommand
        ]
    }

    /// Merges GPU-matched `VRAMOptimizationPreset` flags into `extraArgs` without duplicating user-specified flags.
    public static func mergedExtraArgs(
        settings: AppSettings,
        gpuType: GPUType = .t4,
        explicitExtraArgs: String? = nil
    ) -> String {
        let rawBase = (explicitExtraArgs ?? settings.extraArgs)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let presetFlags = settings.vramPreset.resolvedComfyArgs(for: gpuType)
        guard !presetFlags.isEmpty else {
            return rawBase
        }

        let base = rawBase.isEmpty ? "--preview-method auto --enable-cors-header" : rawBase
        let tokens = base.split(whereSeparator: \.isWhitespace).map(String.init)
        let vramModeSet: Set<String> = ["--lowvram", "--normalvram", "--highvram", "--novram", "--gpu-only", "--cpu"]
        let precisionSet: Set<String> = ["--bf16-unet", "--fp16-unet", "--fp8_e4m3fn-unet", "--fp8_e5m2-unet"]

        let hasExplicitVRAMFlag = tokens.contains { vramModeSet.contains($0) }
        let hasExplicitPrecisionFlag = tokens.contains { precisionSet.contains($0) }

        var additions: [String] = []
        for flag in presetFlags {
            if vramModeSet.contains(flag) && hasExplicitVRAMFlag {
                continue
            }
            if precisionSet.contains(flag) && hasExplicitPrecisionFlag {
                continue
            }
            if !tokens.contains(flag) {
                additions.append(flag)
            }
        }
        guard !additions.isEmpty else {
            return base
        }
        return ([base] + additions).joined(separator: " ")
    }

    /// Builds the remote `bash -lc` bootstrap command with single-quote-escaped paths and flags.
    public static func buildRemoteBootstrapShellCommand(
        settings: AppSettings,
        remotePort: Int = defaultRemotePort,
        extraArgs: String? = nil,
        tailscaleAuthKey: String? = nil,
        bootstrapScriptURL: String = defaultBootstrapScriptURL,
        gpuType: GPUType = .t4,
        sessionMode: SessionMode = .comfyUI,
        telemetryRemotePort: Int = defaultTelemetryPort
    ) -> String {
        var flags: [String] = [
            "--drive-path", shellSingleQuote(settings.driveDataPath),
            "--port", "\(remotePort)",
            "--session-mode", shellSingleQuote(sessionMode.kind.rawValue),
            "--telemetry-port", "\(telemetryRemotePort)",
            "--enable-tailscale", settings.enableTailscaleHybrid ? "1" : "0"
        ]

        switch sessionMode {
        case .loraTraining(let trainingConfig):
            flags.append(contentsOf: [
                "--training-engine", shellSingleQuote(trainingConfig.engine.rawValue),
                "--training-model-family", shellSingleQuote(trainingConfig.modelFamily.pythonKey),
                "--training-objective", shellSingleQuote(trainingConfig.objective.rawValue),
                "--training-dataset", shellSingleQuote(trainingConfig.datasetRelativePath),
                "--training-autostop", trainingConfig.autoStopOnComplete ? "1" : "0",
                "--training-grace", "\(trainingConfig.postCompleteGraceMinutes)",
                "--persist-hf-cache", trainingConfig.persistHuggingFaceCache ? "1" : "0"
            ])
            let trimmedTrigger = trainingConfig.triggerWord.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedTrigger.isEmpty {
                flags.append(contentsOf: ["--training-trigger", shellSingleQuote(trimmedTrigger)])
            }
        case .comfyUI:
            let useSageAttention = settings.enableSageAttention && gpuType.supportsSageAttention
            flags.append(contentsOf: [
                "--update-nodes", settings.updateNodes ? "1" : "0",
                "--install-video-nodes", settings.installVideoNodes ? "1" : "0",
                "--use-backup", settings.useDriveBackup ? "1" : "0",
                "--sync-output-input", settings.enableOutputToInputSync ? "1" : "0",
                "--install-comfyreel", settings.installComfyReel ? "1" : "0",
                "--enable-sageattention", useSageAttention ? "1" : "0"
            ])
            let resolvedExtraArgs = mergedExtraArgs(
                settings: settings,
                gpuType: gpuType,
                explicitExtraArgs: extraArgs
            )
            if !resolvedExtraArgs.isEmpty {
                flags.append(contentsOf: ["--extra-args", shellSingleQuote(resolvedExtraArgs)])
            }
        }

        let resolvedHostname = settings.tailscaleHostname.trimmingCharacters(in: .whitespacesAndNewlines)
        if settings.enableTailscaleHybrid {
            let safeHostname = resolvedHostname.isEmpty ? AppSettings.defaultTailscaleHostname : resolvedHostname
            flags.append(contentsOf: ["--tailscale-hostname", shellSingleQuote(safeHostname)])
        }

        var envPrefix = ""
        if settings.enableTailscaleHybrid,
           let trimmedKey = tailscaleAuthKey?.trimmingCharacters(in: .whitespacesAndNewlines),
           !trimmedKey.isEmpty {
            envPrefix = "TAILSCALE_AUTHKEY=\(shellSingleQuote(trimmedKey)) "
        }

        let innerCommand =
            "set -o pipefail; curl -fsSL \(shellSingleQuote(bootstrapScriptURL)) | \(envPrefix)bash -s -- \(flags.joined(separator: " "))"
        return "bash -lc \(shellSingleQuote(innerCommand))"
    }

    /// Builds `comfycolab doctor --storage` payload executed over SSH `ControlMaster`.
    public static func buildDoctorStorageCommand(
        driveDataPath: String = AppSettings.defaultDriveDataPath
    ) -> String {
        let engineResolve =
            "ENGINE_DIR='/content/ComfyUIonColab/ComfyColab_App'; [ -d \"$ENGINE_DIR/comfycolab\" ] || ENGINE_DIR='/content/ComfyUIonColab'"
        let inner = "\(engineResolve); PYTHONPATH=\"$ENGINE_DIR\" python3 -u -m comfycolab doctor --storage --data-dir \(shellSingleQuote(driveDataPath))"
        return "bash -lc \(shellSingleQuote(inner))"
    }

    /// Builds `comfycolab cleanup` payload executed over SSH `ControlMaster`.
    public static func buildCleanupCommand(
        driveDataPath: String = AppSettings.defaultDriveDataPath,
        dryRun: Bool
    ) -> String {
        let engineResolve =
            "ENGINE_DIR='/content/ComfyUIonColab/ComfyColab_App'; [ -d \"$ENGINE_DIR/comfycolab\" ] || ENGINE_DIR='/content/ComfyUIonColab'"
        let dryFlag = dryRun ? " --dry-run" : ""
        let inner = "\(engineResolve); PYTHONPATH=\"$ENGINE_DIR\" python3 -u -m comfycolab cleanup --drive-path \(shellSingleQuote(driveDataPath))\(dryFlag)"
        return "bash -lc \(shellSingleQuote(inner))"
    }

    /// Builds `comfycolab start-training --stdin-json` payload; the request JSON is piped over stdin.
    public static func buildStartTrainingPayload(
        driveDataPath: String = AppSettings.defaultDriveDataPath,
        engine: LoRATrainingEngine = .aiToolkit
    ) -> String {
        let engineResolve =
            "ENGINE_DIR='/content/ComfyUIonColab/ComfyColab_App'; [ -d \"$ENGINE_DIR/comfycolab\" ] || ENGINE_DIR='/content/ComfyUIonColab'"
        let inner =
            "\(engineResolve); PYTHONPATH=\"$ENGINE_DIR\" python3 -u -m comfycolab start-training --stdin-json --engine \(engine.rawValue) --drive-path \(shellSingleQuote(driveDataPath))"
        return "bash -lc \(shellSingleQuote(inner))"
    }

    /// Builds `comfycolab prepare-training --print-marker` payload used to refresh the studio setup report.
    public static func buildPrepareTrainingPayload(
        driveDataPath: String = AppSettings.defaultDriveDataPath,
        engine: LoRATrainingEngine = .aiToolkit
    ) -> String {
        let engineResolve =
            "ENGINE_DIR='/content/ComfyUIonColab/ComfyColab_App'; [ -d \"$ENGINE_DIR/comfycolab\" ] || ENGINE_DIR='/content/ComfyUIonColab'"
        let inner =
            "\(engineResolve); PYTHONPATH=\"$ENGINE_DIR\" python3 -u -m comfycolab prepare-training --print-marker --engine \(engine.rawValue) --drive-path \(shellSingleQuote(driveDataPath))"
        return "bash -lc \(shellSingleQuote(inner))"
    }

    /// Builds `comfycolab auto-caption --stdin-json` payload; the caption request JSON is piped over stdin.
    public static func buildAutoCaptionPayload(
        driveDataPath: String = AppSettings.defaultDriveDataPath,
        engine: LoRATrainingEngine = .aiToolkit
    ) -> String {
        let engineResolve =
            "ENGINE_DIR='/content/ComfyUIonColab/ComfyColab_App'; [ -d \"$ENGINE_DIR/comfycolab\" ] || ENGINE_DIR='/content/ComfyUIonColab'"
        let inner =
            "\(engineResolve); PYTHONPATH=\"$ENGINE_DIR\" python3 -u -m comfycolab auto-caption --stdin-json --engine \(engine.rawValue) --drive-path \(shellSingleQuote(driveDataPath))"
        return "bash -lc \(shellSingleQuote(inner))"
    }

    /// Builds `comfycolab drive-fs <subcommand>` shell payload for interactive Drive Explorer operations.
    public static func buildDriveFSCommand(
        driveDataPath: String = AppSettings.defaultDriveDataPath,
        subcommand: String,
        arguments: [String] = []
    ) -> String {
        let engineResolve =
            "ENGINE_DIR='/content/ComfyUIonColab/ComfyColab_App'; [ -d \"$ENGINE_DIR/comfycolab\" ] || ENGINE_DIR='/content/ComfyUIonColab'"
        var cliParts = [
            shellSingleQuote(subcommand),
            "--drive-path",
            shellSingleQuote(driveDataPath)
        ]
        for arg in arguments {
            cliParts.append(shellSingleQuote(arg))
        }
        let inner = "\(engineResolve); PYTHONPATH=\"$ENGINE_DIR\" python3 -u -m comfycolab drive-fs \(cliParts.joined(separator: " "))"
        return "bash -lc \(shellSingleQuote(inner))"
    }

    /// Builds a remote `python3 -u -m comfycolab download` shell payload for single or batch downloads.
    public static func buildDownloadCommand(
        request: ModelDownloadRequest,
        driveDataPath: String = AppSettings.defaultDriveDataPath
    ) -> String {
        var envAssignments: [String] = []
        if let civitaiKey = request.civitaiApiKey?.trimmingCharacters(in: .whitespacesAndNewlines), !civitaiKey.isEmpty {
            envAssignments.append("CIVITAI_API_KEY=\(shellSingleQuote(civitaiKey))")
        }
        if let hfToken = request.hfToken?.trimmingCharacters(in: .whitespacesAndNewlines), !hfToken.isEmpty {
            envAssignments.append("HF_TOKEN=\(shellSingleQuote(hfToken))")
        }

        let engineResolve =
            "ENGINE_DIR='/content/ComfyUIonColab/ComfyColab_App'; [ -d \"$ENGINE_DIR/comfycolab\" ] || ENGINE_DIR='/content/ComfyUIonColab'"
        let envPrefix = envAssignments.isEmpty ? "" : envAssignments.joined(separator: " ") + " "
        let skipFlag = request.skipExisting ? "--skip-existing" : "--no-skip-existing"

        let innerScript: String
        switch request.mode {
        case .single:
            var cliArgs = [
                "--drive-path", shellSingleQuote(driveDataPath),
                "--url", shellSingleQuote(request.url.trimmingCharacters(in: .whitespacesAndNewlines)),
                "--folder", shellSingleQuote(request.folder.trimmingCharacters(in: .whitespacesAndNewlines))
            ]
            if let customFilename = request.customFilename?.trimmingCharacters(in: .whitespacesAndNewlines),
               !customFilename.isEmpty {
                cliArgs.append(contentsOf: ["--filename", shellSingleQuote(customFilename)])
            }
            cliArgs.append(skipFlag)
            innerScript = "\(engineResolve); PYTHONPATH=\"$ENGINE_DIR\" \(envPrefix)python3 -u -m comfycolab download \(cliArgs.joined(separator: " "))"

        case .batch:
            let normalizedBatch = ModelDownloadRequest.normalizedBatchText(request.batchText)
            let cliArgs = [
                "--drive-path", shellSingleQuote(driveDataPath),
                "--batch-file", "\"$BATCH_FILE\"",
                skipFlag
            ]
            innerScript =
                "\(engineResolve); BATCH_FILE=$(mktemp /tmp/comfycolab_batch.XXXXXX); trap 'rm -f \"$BATCH_FILE\"' EXIT; printf '%s\\n' \(shellSingleQuote(normalizedBatch)) > \"$BATCH_FILE\"; PYTHONPATH=\"$ENGINE_DIR\" \(envPrefix)python3 -u -m comfycolab download \(cliArgs.joined(separator: " "))"
        }

        return "bash -lc \(shellSingleQuote(innerScript))"
    }

    /// Returns a fully redacted log preview for a `ModelDownloadRequest` command payload.
    public static func redactedLogPreview(
        for request: ModelDownloadRequest,
        driveDataPath: String = AppSettings.defaultDriveDataPath
    ) -> String {
        let command = buildDownloadCommand(request: request, driveDataPath: driveDataPath)
        return redactedLogPreview(command, secrets: extractedSecrets(from: request))
    }

    /// Extracts explicit secret values (API keys, tokens, and query token values) from a `ModelDownloadRequest`.
    public static func extractedSecrets(from request: ModelDownloadRequest) -> [String] {
        var secrets: [String] = []
        if let civitaiKey = request.civitaiApiKey?.trimmingCharacters(in: .whitespacesAndNewlines), !civitaiKey.isEmpty {
            secrets.append(civitaiKey)
        }
        if let hfToken = request.hfToken?.trimmingCharacters(in: .whitespacesAndNewlines), !hfToken.isEmpty {
            secrets.append(hfToken)
        }

        let candidateTexts = [request.url, request.batchText]
        for text in candidateTexts where !text.isEmpty {
            if let regex = queryTokenPrefixRegex {
                let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
                let matches = regex.matches(in: text, options: [], range: nsRange)
                for match in matches {
                    guard let prefixRange = Range(match.range, in: text) else { continue }
                    var cursor = prefixRange.upperBound
                    while cursor < text.endIndex {
                        let ch = text[cursor]
                        if ch == "&" || ch == "#" || ch == "\"" || ch.isWhitespace {
                            break
                        }
                        cursor = text.index(after: cursor)
                    }
                    let tokenValue = String(text[prefixRange.upperBound..<cursor])
                    if !tokenValue.isEmpty {
                        secrets.append(tokenValue)
                    }
                }
            }
        }
        return secrets
    }

    /// Redacts API keys, tokens, and query credentials before logging commands or output.
    public static func redactedLogPreview(_ text: String, secrets: [String] = []) -> String {
        var result = text

        // Replace explicit secrets (including 1x and 2x shell-single-quote-escaped forms) longest-first.
        var expandedSecrets: [String] = []
        for secret in secrets {
            let trimmed = secret.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let onceEscaped = trimmed.replacingOccurrences(of: "'", with: "'\\''")
            let twiceEscaped = onceEscaped.replacingOccurrences(of: "'", with: "'\\''")
            for variant in [twiceEscaped, onceEscaped, trimmed] where !expandedSecrets.contains(variant) {
                expandedSecrets.append(variant)
            }
        }
        expandedSecrets.sort { $0.count > $1.count }
        for variant in expandedSecrets {
            result = result.replacingOccurrences(of: variant, with: redactedReplacement)
        }

        result = redactEnvAssignments(in: result)
        result = redactQueryTokens(in: result)
        result = replaceMatches(
            regex: tskeyTokenRegex,
            in: result,
            template: redactedReplacement
        )
        result = replaceMatches(
            regex: bearerHeaderRegex,
            in: result,
            template: "$1\(redactedReplacement)"
        )

        return result
    }

    private static func redactEnvAssignments(in text: String) -> String {
        guard let regex = envSecretPrefixRegex else { return text }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, options: [], range: nsRange)
        guard !matches.isEmpty else { return text }

        var output = ""
        var copyCursor = text.startIndex

        for match in matches {
            guard let prefixRange = Range(match.range, in: text) else { continue }
            if prefixRange.lowerBound < copyCursor {
                continue
            }

            output.append(contentsOf: text[copyCursor..<prefixRange.upperBound])
            let valueEnd = scanShellQuotedOrTokenEnd(in: text, from: prefixRange.upperBound)
            output.append(redactedReplacement)
            copyCursor = valueEnd
        }

        output.append(contentsOf: text[copyCursor..<text.endIndex])
        return output
    }

    private static let level2Quote = "'\\''"
    private static let level2EscapedInnerQuote = level2Quote.replacingOccurrences(of: "'", with: level2Quote)

    private static func scanShellQuotedOrTokenEnd(in text: String, from start: String.Index) -> String.Index {
        guard start < text.endIndex else { return start }

        if text[start...].hasPrefix(level2Quote) {
            var cursor = text.index(start, offsetBy: level2Quote.count)
            while cursor < text.endIndex {
                if text[cursor...].hasPrefix(level2EscapedInnerQuote) {
                    cursor = text.index(cursor, offsetBy: level2EscapedInnerQuote.count)
                } else if text[cursor...].hasPrefix(level2Quote) {
                    return text.index(cursor, offsetBy: level2Quote.count)
                } else {
                    cursor = text.index(after: cursor)
                }
            }
            return text.endIndex
        }

        if text[start] == "'" {
            var cursor = text.index(after: start)
            while cursor < text.endIndex {
                if text[cursor...].hasPrefix(level2Quote) {
                    cursor = text.index(cursor, offsetBy: level2Quote.count)
                } else if text[cursor] == "'" {
                    return text.index(after: cursor)
                } else {
                    cursor = text.index(after: cursor)
                }
            }
            return text.endIndex
        }

        if text[start] == "\"" {
            var cursor = text.index(after: start)
            while cursor < text.endIndex {
                let ch = text[cursor]
                if ch == "\\" {
                    let next = text.index(after: cursor)
                    cursor = next < text.endIndex ? text.index(after: next) : text.endIndex
                } else if ch == "\"" {
                    return text.index(after: cursor)
                } else {
                    cursor = text.index(after: cursor)
                }
            }
            return text.endIndex
        }

        var cursor = start
        while cursor < text.endIndex && !text[cursor].isWhitespace {
            cursor = text.index(after: cursor)
        }
        return cursor
    }

    private static func redactQueryTokens(in text: String) -> String {
        guard let regex = queryTokenPrefixRegex else { return text }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, options: [], range: nsRange)
        guard !matches.isEmpty else { return text }

        var output = ""
        var copyCursor = text.startIndex

        for match in matches {
            guard let prefixRange = Range(match.range, in: text) else { continue }
            if prefixRange.lowerBound < copyCursor {
                continue
            }

            output.append(contentsOf: text[copyCursor..<prefixRange.upperBound])
            var cursor = prefixRange.upperBound

            while cursor < text.endIndex {
                let ch = text[cursor]
                if ch == "&" || ch == "#" || ch == "\"" || ch.isWhitespace {
                    break
                }
                if text[cursor...].hasPrefix(level2EscapedInnerQuote) {
                    cursor = text.index(cursor, offsetBy: level2EscapedInnerQuote.count)
                    continue
                }
                if text[cursor...].hasPrefix(level2Quote) {
                    let afterQuote = text.index(cursor, offsetBy: level2Quote.count)
                    let isTerminator: Bool = {
                        if afterQuote == text.endIndex { return true }
                        let nextChar = text[afterQuote]
                        if nextChar.isWhitespace || nextChar == "&" || nextChar == "#" {
                            return true
                        }
                        if nextChar == "'" {
                            let afterOuter = text.index(after: afterQuote)
                            return afterOuter == text.endIndex || text[afterOuter].isWhitespace
                        }
                        return false
                    }()
                    if isTerminator {
                        break
                    }
                    cursor = afterQuote
                    continue
                }
                if ch == "'" {
                    break
                }
                cursor = text.index(after: cursor)
            }

            output.append(redactedReplacement)
            copyCursor = cursor
        }

        output.append(contentsOf: text[copyCursor..<text.endIndex])
        return output
    }

    private static func replaceMatches(regex: NSRegularExpression?, in text: String, template: String) -> String {
        guard let regex else { return text }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: template)
    }
}
