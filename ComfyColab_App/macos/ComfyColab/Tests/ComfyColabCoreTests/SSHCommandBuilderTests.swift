import Darwin
import Foundation
import XCTest
@testable import ComfyColabCore

private struct MockPortProbe: PortProbing {
    let availablePorts: Set<Int>

    func isPortAvailable(_ port: Int) -> Bool {
        availablePorts.contains(port)
    }
}

final class SSHCommandBuilderTests: XCTestCase {
    func testBuildSSHArgumentsUsesAbsoluteColabPathAndFreePort() {
        let freePort = SSHCommandBuilder.findFreeLocalPort(in: 8188...8199) { port in port != 8188 }
        XCTAssertEqual(freePort, 8189)

        let args = SSHCommandBuilder.buildTunnelArguments(
            colabBinaryPath: "/Users/test/.local/bin/colab",
            sessionName: "comfy-app",
            localPort: 8189,
            remotePort: 8188,
            controlPath: "/tmp/comfycolab-ctrl.sock",
            forceSSH: true,
            remoteCommand: "bash -lc 'echo ok'"
        )
        XCTAssertTrue(args.contains("127.0.0.1:8189:127.0.0.1:8188"))
        XCTAssertTrue(args.contains("ProxyCommand=/Users/test/.local/bin/colab ssh --proxy-mode --force -s comfy-app"))
        XCTAssertTrue(args.contains("ExitOnForwardFailure=yes"))
        XCTAssertTrue(args.contains("StrictHostKeyChecking=no"))
        XCTAssertTrue(args.contains("UserKnownHostsFile=/dev/null"))
        XCTAssertTrue(args.contains("ServerAliveInterval=30"))
        XCTAssertTrue(args.contains("ServerAliveCountMax=3"))
        XCTAssertTrue(args.contains("ControlMaster=auto"))
        XCTAssertTrue(args.contains("ControlPath=/tmp/comfycolab-ctrl.sock"))
        XCTAssertTrue(args.contains("ControlPersist=no"))
        XCTAssertEqual(args.suffix(2), ["root@colab-runtime", "bash -lc 'echo ok'"])
    }

    func testBuildSSHArgumentsWithoutForceOmitsForceAndShellEscapesSpacesInPath() {
        let args = SSHCommandBuilder.buildTunnelArguments(
            colabBinaryPath: "/Applications/My Colab/bin/colab",
            sessionName: "comfy-app",
            localPort: 8188,
            remotePort: 8188,
            controlPath: nil,
            forceSSH: false,
            remoteCommand: nil
        )
        XCTAssertTrue(args.contains("ProxyCommand='/Applications/My Colab/bin/colab' ssh --proxy-mode -s comfy-app"))
        XCTAssertFalse(args.contains { $0.contains("--force") })
        XCTAssertFalse(args.contains { $0.contains("ControlPath=") })
        XCTAssertEqual(args.last, "root@colab-runtime")
    }

    func testFindAvailablePortWithInjectedProbeAndRealSocketProbe() throws {
        let probe = MockPortProbe(availablePorts: [8190, 8195])
        XCTAssertEqual(SSHCommandBuilder.findAvailablePort(in: 8188...8199, probe: probe), 8190)

        let exhaustedProbe = MockPortProbe(availablePorts: [])
        XCTAssertNil(SSHCommandBuilder.findAvailablePort(in: 8188...8199, probe: exhaustedProbe))

        // Bind a real ephemeral localhost listener socket and verify SocketPortProbe detects it as occupied.
        let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        XCTAssertGreaterThanOrEqual(fd, 0)
        defer { Darwin.close(fd) }

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = 0
        addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))

        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.bind(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        XCTAssertEqual(bindResult, 0)
        XCTAssertEqual(Darwin.listen(fd, 1), 0)

        var boundAddr = sockaddr_in()
        var boundLen = socklen_t(MemoryLayout<sockaddr_in>.size)
        let getsockResult = withUnsafeMutablePointer(to: &boundAddr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.getsockname(fd, sockPtr, &boundLen)
            }
        }
        XCTAssertEqual(getsockResult, 0)
        let occupiedPort = Int(UInt16(bigEndian: boundAddr.sin_port))

        let socketProbe = SocketPortProbe()
        XCTAssertFalse(socketProbe.isPortAvailable(occupiedPort))
        XCTAssertFalse(socketProbe.isPortAvailable(0))
        XCTAssertFalse(socketProbe.isPortAvailable(70000))
    }

    func testBuildRemoteBootstrapShellCommandEscapesPathsAndExtraArgsWithSingleQuotes() {
        let settings = AppSettings(
            sessionName: "comfy-app",
            driveDataPath: "/content/drive/MyDrive/O'Brien; touch /tmp/pwned",
            preferredLocalPort: 8188,
            idleStopMinutes: 20,
            updateNodes: false,
            installVideoNodes: false,
            useDriveBackup: false,
            enableOutputToInputSync: false,
            openMode: .externalBrowser,
            language: .vi
        )

        let command = SSHCommandBuilder.buildRemoteBootstrapShellCommand(
            settings: settings,
            remotePort: 8188,
            extraArgs: "--preview-method auto --cors-origin 'http://localhost'"
        )

        XCTAssertTrue(SSHCommandBuilder.defaultBootstrapScriptURL.contains("/main/ComfyColab_App/scripts/remote_bootstrap.sh"))
        XCTAssertTrue(command.hasPrefix("bash -lc '"))
        XCTAssertTrue(command.contains("ComfyColab_App/scripts/remote_bootstrap.sh"))
        XCTAssertTrue(command.contains("--port 8188"))
        XCTAssertTrue(command.contains("--update-nodes 0"))
        XCTAssertTrue(command.contains("--install-video-nodes 0"))
        XCTAssertTrue(command.contains("--use-backup 0"))
        XCTAssertTrue(command.contains("--sync-output-input 0"))
        XCTAssertTrue(command.contains("--install-comfyreel 0"))

        var enabledSettings = settings
        enabledSettings.installComfyReel = true
        let enabledCommand = SSHCommandBuilder.buildRemoteBootstrapShellCommand(settings: enabledSettings)
        XCTAssertTrue(enabledCommand.contains("--install-comfyreel 1"))
        // Verify shell-single-quote escaping survives nested bash -lc without unescaped metacharacters.
        XCTAssertTrue(command.contains("O'\\''"))
        XCTAssertTrue(command.contains("--extra-args"))
    }

    func testBuildDownloadCommandAndRedactedLogPreview() {
        let singleRequest = ModelDownloadRequest(
            mode: .single,
            url: "https://civitai.com/api/download/models/12345?token=raw-civitai-token&type=Model",
            folder: "loras",
            customFilename: "my 'cool' lora.safetensors",
            civitaiApiKey: "civitai-secret-key",
            hfToken: "hf_secret_token",
            skipExisting: true
        )

        let singleCmd = SSHCommandBuilder.buildDownloadCommand(
            request: singleRequest,
            driveDataPath: "/content/drive/MyDrive/ComfyUI_Data"
        )
        XCTAssertTrue(singleCmd.hasPrefix("bash -lc '"))
        XCTAssertTrue(singleCmd.contains("ENGINE_DIR='\\''/content/ComfyUIonColab/ComfyColab_App'\\''"))
        XCTAssertTrue(singleCmd.contains("python3 -u -m comfycolab download"))
        XCTAssertTrue(singleCmd.contains("--drive-path '\\''/content/drive/MyDrive/ComfyUI_Data'\\''"))
        XCTAssertTrue(singleCmd.contains("--folder '\\''loras'\\''"))
        XCTAssertTrue(singleCmd.contains(#"--filename '\''my '\''\'\'''\''cool'\''\'\'''\'' lora.safetensors'\''"#))
        XCTAssertTrue(singleCmd.contains("--skip-existing"))
        XCTAssertTrue(singleCmd.contains("CIVITAI_API_KEY='\\''civitai-secret-key'\\''"))
        XCTAssertTrue(singleCmd.contains("HF_TOKEN='\\''hf_secret_token'\\''"))

        // Verify redaction works automatically even without explicit `secrets:` list.
        let autoRedacted = SSHCommandBuilder.redactedLogPreview(singleCmd)
        XCTAssertFalse(autoRedacted.contains("civitai-secret-key"))
        XCTAssertFalse(autoRedacted.contains("hf_secret_token"))
        XCTAssertFalse(autoRedacted.contains("raw-civitai-token"))
        XCTAssertTrue(autoRedacted.contains("CIVITAI_API_KEY=***"))
        XCTAssertTrue(autoRedacted.contains("HF_TOKEN=***"))
        XCTAssertTrue(autoRedacted.contains("token=***"))

        let redacted = SSHCommandBuilder.redactedLogPreview(
            singleCmd,
            secrets: ["civitai-secret-key", "hf_secret_token", "raw-civitai-token"]
        )
        XCTAssertFalse(redacted.contains("civitai-secret-key"))
        XCTAssertFalse(redacted.contains("hf_secret_token"))
        XCTAssertFalse(redacted.contains("raw-civitai-token"))
        XCTAssertTrue(redacted.contains("CIVITAI_API_KEY=***"))
        XCTAssertTrue(redacted.contains("HF_TOKEN=***"))
        XCTAssertTrue(redacted.contains("token=***"))

        let batchRequest = ModelDownloadRequest(
            mode: .batch,
            batchText: "[checkpoints]\nhttps://huggingface.co/org/repo/resolve/main/model.safetensors?token=hf_abc123 | model.safetensors",
            skipExisting: false
        )
        let batchCmd = SSHCommandBuilder.buildDownloadCommand(
            request: batchRequest,
            driveDataPath: "/content/drive/MyDrive/ComfyUI_Data"
        )
        XCTAssertTrue(batchCmd.contains("--batch-file"))
        XCTAssertTrue(batchCmd.contains("--no-skip-existing"))

        let batchRedacted = SSHCommandBuilder.redactedLogPreview(batchCmd)
        XCTAssertFalse(batchRedacted.contains("hf_abc123"))
        XCTAssertTrue(batchRedacted.contains("token=***"))
    }

    func testBuildControlCommandArgumentsAndDefaultControlPath() {
        let controlPath = SSHCommandBuilder.defaultControlPath(sessionName: "comfy app/v2:test")
        XCTAssertTrue(controlPath.hasPrefix("/tmp/comfycolab-"))
        XCTAssertTrue(controlPath.hasSuffix(".sock"))
        XCTAssertLessThan(controlPath.utf8.count, 104)
        XCTAssertFalse(controlPath.contains(" "))
        XCTAssertFalse(controlPath.dropFirst("/tmp/".count).contains("/"))

        let fallbackPath = SSHCommandBuilder.defaultControlPath(sessionName: "")
        XCTAssertEqual(fallbackPath, "/tmp/comfycolab-comfy-app.sock")

        let args = SSHCommandBuilder.buildControlCommandArguments(
            controlPath: controlPath,
            remoteCommand: "bash -lc 'echo ready'"
        )
        XCTAssertEqual(
            args,
            [
                "-T",
                "-o", "ControlMaster=no",
                "-o", "ControlPath=\(controlPath)",
                "root@colab-runtime",
                "bash -lc 'echo ready'"
            ]
        )
        XCTAssertFalse(args.contains { $0.contains("ProxyCommand") })
        XCTAssertFalse(args.contains { $0.contains("--proxy-mode") })
    }

    func testRedactedLogPreviewFullyRedactsSecretsContainingSingleQuotes() {
        let trickyCivitai = "abc'def'ghi"
        let trickyHF = "hf_head'tail_secret"
        let trickyURLToken = "qtok'secret'tail"

        let req = ModelDownloadRequest(
            mode: .single,
            url: "https://civitai.com/api/download/models/987?token=\(trickyURLToken)&format=SafeTensor",
            folder: "loras",
            customFilename: "style.safetensors",
            civitaiApiKey: trickyCivitai,
            hfToken: trickyHF,
            skipExisting: true
        )

        let cmd = SSHCommandBuilder.buildDownloadCommand(
            request: req,
            driveDataPath: "/content/drive/MyDrive/ComfyUI_Data"
        )

        // Auto-redaction without passing `secrets:` must strip the entire quoted value including tails after `'`.
        let autoRedacted = SSHCommandBuilder.redactedLogPreview(cmd)
        for leakedFragment in ["abc", "def", "ghi", "hf_head", "tail_secret", "qtok", "secret", "tail"] {
            XCTAssertFalse(
                autoRedacted.contains(leakedFragment),
                "Leaked fragment '\(leakedFragment)' in autoRedacted: \(autoRedacted)"
            )
        }
        XCTAssertTrue(autoRedacted.contains("CIVITAI_API_KEY=***"))
        XCTAssertTrue(autoRedacted.contains("HF_TOKEN=***"))
        XCTAssertTrue(autoRedacted.contains("token=***"))
        XCTAssertTrue(autoRedacted.contains("--folder '\\''loras'\\''"))
        XCTAssertTrue(autoRedacted.contains("&format=SafeTensor"))

        // Convenience overload for ModelDownloadRequest must also redact everything.
        let reqRedacted = SSHCommandBuilder.redactedLogPreview(
            for: req,
            driveDataPath: "/content/drive/MyDrive/ComfyUI_Data"
        )
        for leakedFragment in ["abc", "def", "ghi", "hf_head", "tail_secret", "qtok", "secret", "tail"] {
            XCTAssertFalse(reqRedacted.contains(leakedFragment))
        }

        // Explicit `secrets:` must redact raw, 1x-escaped, and 2x-escaped forms plus Bearer headers.
        let bearerAndRaw = "Authorization: Bearer \(trickyHF) raw=\(trickyCivitai) escaped=abc'\\''def'\\''ghi"
        let explicitRedacted = SSHCommandBuilder.redactedLogPreview(
            bearerAndRaw,
            secrets: [trickyCivitai, trickyHF]
        )
        for leakedFragment in ["abc", "def", "ghi", "hf_head", "tail_secret"] {
            XCTAssertFalse(explicitRedacted.contains(leakedFragment))
        }
        XCTAssertTrue(explicitRedacted.contains("Authorization: Bearer ***"))
    }

    func testBuildDownloadCommandBatchNormalizesPipeFolderSyntaxAndEscapesQuotes() {
        let req = ModelDownloadRequest(
            mode: .batch,
            batchText: """
            loras | https://civitai.com/api/download/models/42?token=pipe'secret | my 'cool' lora.safetensors
            models/vae | https://huggingface.co/org/vae/resolve/main/ae.safetensors
            """,
            civitaiApiKey: "civitai_priv'key_99",
            hfToken: "hf_priv'tok_88",
            skipExisting: false
        )

        let cmd = SSHCommandBuilder.buildDownloadCommand(
            request: req,
            driveDataPath: "/content/drive/MyDrive/ComfyUI_Data"
        )
        XCTAssertTrue(cmd.hasPrefix("bash -lc '"))
        XCTAssertTrue(cmd.contains("--batch-file"))
        XCTAssertTrue(cmd.contains("--no-skip-existing"))
        XCTAssertTrue(cmd.contains("[loras]"))
        XCTAssertTrue(cmd.contains("[models/vae]"))

        let redacted = SSHCommandBuilder.redactedLogPreview(for: req)
        XCTAssertFalse(redacted.contains("pipe"))
        XCTAssertFalse(redacted.contains("secret"))
        XCTAssertFalse(redacted.contains("civitai_priv"))
        XCTAssertFalse(redacted.contains("key_99"))
        XCTAssertFalse(redacted.contains("hf_priv"))
        XCTAssertFalse(redacted.contains("tok_88"))
        XCTAssertTrue(redacted.contains("token=***"))
        XCTAssertTrue(redacted.contains("CIVITAI_API_KEY=***"))
        XCTAssertTrue(redacted.contains("HF_TOKEN=***"))
    }

    func testBuildTunnelArgumentsIncludesCompressionAndKeepaliveOptions() {
        let args = SSHCommandBuilder.buildTunnelArguments(
            colabBinaryPath: "/usr/local/bin/colab",
            sessionName: "comfy-app",
            localPort: 8188,
            remotePort: 8188,
            controlPath: "/tmp/comfy-ctl.sock",
            forceSSH: false,
            remoteCommand: "echo ready"
        )

        XCTAssertTrue(args.contains("-C"))
        XCTAssertTrue(args.contains("TCPKeepAlive=yes"))
        XCTAssertTrue(args.contains("IPQoS=throughput"))
        XCTAssertTrue(args.contains("ServerAliveInterval=30"))
    }

    func testBuildRemoteBootstrapShellCommandWithTailscaleHybridAndSecretRedaction() {
        var settings = AppSettings.default
        let disabledCmd = SSHCommandBuilder.buildRemoteBootstrapShellCommand(
            settings: settings,
            tailscaleAuthKey: "tskey-auth-should-not-appear"
        )
        XCTAssertTrue(disabledCmd.contains("--enable-tailscale 0"))
        XCTAssertFalse(disabledCmd.contains("TAILSCALE_AUTHKEY"))
        XCTAssertFalse(disabledCmd.contains("tskey-auth"))

        settings.enableTailscaleHybrid = true
        settings.tailscaleHostname = "studio-gpu-01"
        let trickyAuthKey = "tskey-auth-abc'secret-xyz"
        let enabledCmd = SSHCommandBuilder.buildRemoteBootstrapShellCommand(
            settings: settings,
            tailscaleAuthKey: trickyAuthKey
        )
        XCTAssertTrue(enabledCmd.contains("--enable-tailscale 1"))
        XCTAssertTrue(enabledCmd.contains("--tailscale-hostname"))
        XCTAssertTrue(enabledCmd.contains("studio-gpu-01"))
        XCTAssertTrue(enabledCmd.contains("TAILSCALE_AUTHKEY="))

        let redacted = SSHCommandBuilder.redactedLogPreview(enabledCmd, secrets: [trickyAuthKey])
        XCTAssertFalse(redacted.contains("tskey-auth"))
        XCTAssertFalse(redacted.contains("secret-xyz"))
        XCTAssertTrue(redacted.contains("TAILSCALE_AUTHKEY=***"))

        let rawTskeyLine = "DEBUG key tskey-auth-99999abcdef leaked"
        let redactedTskey = SSHCommandBuilder.redactedLogPreview(rawTskeyLine)
        XCTAssertFalse(redactedTskey.contains("tskey-auth-99999abcdef"))
        XCTAssertTrue(redactedTskey.contains("DEBUG key *** leaked"))
    }
}
