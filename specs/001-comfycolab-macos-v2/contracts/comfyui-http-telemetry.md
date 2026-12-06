# Contract: ComfyUI Local HTTP Telemetry & Idle Auto-Stop

## 1. Local Endpoints Polled Over Existing SSH Forward (`127.0.0.1:<localPort>`)

No secondary SSH command (`nvidia-smi` over SSH) is ever opened for telemetry.

### 1.1 `GET http://127.0.0.1:<localPort>/system_stats`
- **Readiness Probe**: During `.bootstrapping`, poll every `1.5s` (request timeout `2.0s`). First HTTP `200` with decodable JSON transitions state to `.ready(localURL:)`.
- **Steady-State Poll**: Every `5.0s` while `.ready`.
- **Expected JSON Payload** (subset consumed; extra fields ignored):
```json
{
  "system": {
    "os": "posix",
    "ram_total": 13609451520,
    "ram_free": 9412345856
  },
  "devices": [
    {
      "name": "cuda:0 Tesla T4 : cudaMallocAsync",
      "type": "cuda",
      "index": 0,
      "vram_total": 15835660288,
      "vram_free": 12456789012,
      "torch_vram_total": 0,
      "torch_vram_free": 0
    }
  ]
}
```
- **Mapping**:
  - `gpuName`: normalized `devices[0].name` (fallback `"Colab GPU"` if `devices` empty)
  - `vramTotalBytes`: `devices[0].vram_total`
  - `vramUsedBytes`: `max(0, devices[0].vram_total - devices[0].vram_free)`
  - `ramTotalBytes`: `system.ram_total`
  - `ramUsedBytes`: `max(0, system.ram_total - system.ram_free)`

### 1.2 `GET http://127.0.0.1:<localPort>/queue`
- **Steady-State Poll**: Every `5.0s` alongside `/system_stats`.
- **Expected JSON Payload**:
```json
{
  "queue_running": [],
  "queue_pending": []
}
```
- **Mapping**:
  - `queueRunningCount`: `queue_running.count`
  - `queuePendingCount`: `queue_pending.count`

---

## 2. Fault Detection & Idle Watchdog Contract

| Condition | Action |
| :--- | :--- |
| `queueRunningCount + queuePendingCount > 0` | Reset `idleSeconds = 0`; clear warning flag (`hasSentWarning = false`) |
| `queueRunningCount == 0 && queuePendingCount == 0` while `.ready` | Accumulate `idleSeconds += elapsed` |
| `idleStopMinutes > 0` and `idleSeconds >= (idleStopMinutes * 60 - 120)` and `!hasSentWarning` | Trigger `onIdleWarning(remainingSeconds: 120)` → dispatch `UNUserNotificationCenter` alert |
| `idleStopMinutes > 0` and `idleSeconds >= idleStopMinutes * 60` | Trigger `onIdleTimeout()` → initiate `.stopping` (`colab stop -s <sessionName>`) + notification |
| `3` consecutive poll failures (`URLError` / non-200) while `.ready` | Transition `.ready` → `.reconnecting`; **pause** `idleSeconds` accumulation (do NOT reset to `0`, do NOT advance while disconnected) |
| Tunnel re-established and `/system_stats` returns HTTP `200` | Transition `.reconnecting` → `.ready`; resume polling |
| `5` failed reconnect attempts | Transition `.reconnecting` → `.error(.unknown("Mất kết nối tới ComfyUI sau 5 lần thử"))` |
