# Provisioning the virtual meter against `nectar_sts_dart` server

This guide walks an end-to-end provisioning + first-token round-trip:

1. Bring up the Dart vending server (`nectar_sts_dart/bin/server.dart`).
2. Optionally register the meter in the server's registry so the
   vendor can issue tokens by serial instead of repeating identity
   fields.
3. Personalize the Flutter virtual meter with the **same** identity
   and **same** vending key.
4. Issue an electricity-credit token from the server.
5. Apply the token in the Flutter app and watch the balance update.

> **Why "the same" twice?** STS keys never travel over the wire. Both
> the server (vendor side) and the meter (customer side) independently
> derive the per-meter decoder key from
> `(vending_key, IIN, IAIN, KeyType, SGC, TI, KRN[, BaseDate])`
> via DKGA-02 / DKGA-04. If a single field differs, the derived
> decoder keys diverge and every token will fail CRC at the meter.

---

## 0. Prerequisites

| Component | Location | Purpose |
| --- | --- | --- |
| `nectar_sts_dart` server | `C:\www\dart\nectar_sts_dart` | Vendor-side HTTP API. Issues tokens. |
| `nectar_virtual_meter` Flutter app | `C:\www\flutter\nectar_virtual_meter` | Customer-side meter simulator. Decodes tokens. |

You need:

- Dart SDK 3.4+ (any of the SDKs bundled with Flutter 3.41 works).
- Flutter SDK 3.41 (already verified).
- The Dart server's path-dep `tls` package at `C:\www\dart\tls` (already in place).

---

## 1. Start the vending server

```powershell
cd C:\www\dart\nectar_sts_dart
dart pub get
```

Pick a vending key for this demo. **For real deployments this is a
secret held in an HSM**; for the round-trip we hard-code a known
value. The default demo key is `0123456789ABCDEF` (8 bytes / 16 hex
chars, DES-shaped).

Create a `.env` (copy `.env.example` and edit) or set env vars
inline:

```powershell
$env:PORT             = "8787"
$env:VENDING_KEY_HEX  = "0123456789ABCDEF"
$env:NECTAR_API_TOKEN = "demo-token"   # any non-empty value enables Bearer auth
dart run bin/server.dart
```

You should see something like:

```
nectar_sts_dart HTTP server
  listening on http://0.0.0.0:8787
  routes:
    GET    /healthz
    POST   /v1/tokens
    GET    /v1/tokens[?iin=&iain=]
    GET    /v1/tokens/{tokenNo}
    POST   /v1/tokens/{tokenNo}
    POST   /v1/meters
    GET    /v1/meters
    GET    /v1/meters/{serial}
    DELETE /v1/meters/{serial}
```

Smoke test:

```powershell
curl http://127.0.0.1:8787/healthz
```

---

## 2. (Optional) Register the meter in the server registry

Registering a meter lets the vendor mint tokens with a single
`meter_serial` shortcut instead of repeating the full identity block
on every call.

```powershell
$headers = @{ Authorization = "Bearer demo-token" }
$body = @{
  serial                            = "MTR-000001"
  encryption_algorithm              = "sta"
  subscriber_label                  = "Demo customer"
  identity = @{
    issuer_identification_no          = "600727"
    decoder_reference_number          = "12345678901"
    key_type                          = 2
    supply_group_code                 = "123456"
    tariff_index                      = "07"
    key_revision_no                   = 1
    decoder_key_generation_algorithm  = "02"
  }
} | ConvertTo-Json -Depth 4

Invoke-RestMethod -Uri http://127.0.0.1:8787/v1/meters `
                  -Method Post -Headers $headers `
                  -ContentType 'application/json' -Body $body
```

Expected response (HTTP 201):

```json
{
  "status":     { "code": 201, "message": "Meter registered" },
  "request_id": "…",
  "data":       { "serial": "MTR-000001", … }
}
```

The same call again returns **409 DuplicateMeterSerialException** —
serials are unique.

> The server registry holds *no secrets* — only the identity tuple
> and an operator-chosen label. The vending key never leaves the
> server process.

---

## 3. Personalize the Flutter meter

Run the Flutter app:

```powershell
cd C:\www\flutter\nectar_virtual_meter
flutter run -d windows    # or -d chrome / -d linux / -d android
```

Open the **Setup** tab and fill in **exactly the same identity
fields and vending key** you used on the server:

| Field | Value | Notes |
| --- | --- | --- |
| Issuer Identification Number (IIN) | `600727` | 6 digits |
| Decoder Reference Number (IAIN) | `12345678901` | 11 digits |
| Supply Group Code (SGC) | `123456` | 6 digits |
| Tariff Index (TI) | `07` | 2 digits |
| Key Revision Number | `1` | 1..9 |
| Key Type | `2` | 0..3 |
| Decoder-key generation algorithm | `DKGA-02 (DES)` | match server |
| Encryption algorithm | `STA (EA07)` | match server |
| Vending key (hex) | `0123456789ABCDEF` | the value of `VENDING_KEY_HEX` |
| Initial balance (kWh) | `0` | starting credit |

Tap **Personalize meter**. The Dashboard tab now shows:

- balance: `0.000 kWh`
- the derived decoder key (8 bytes for STA, hex)
- the identity tuple
- empty applied-token log

State is persisted via `SharedPreferences` so the meter survives
app restarts on every supported platform.

---

## 4. Issue a credit token from the server

### Option A — by serial (after step 2)

```powershell
$headers = @{ Authorization = "Bearer demo-token" }
$body = @{
  meter_serial = "MTR-000001"
  class        = "0"
  subclass     = "0"
  amount       = 25.0
  token_id     = (Get-Date -AsUtc).ToString("yyyy-MM-ddTHH:mm:ssZ")
} | ConvertTo-Json

Invoke-RestMethod -Uri http://127.0.0.1:8787/v1/tokens `
                  -Method Post -Headers $headers `
                  -ContentType 'application/json' -Body $body
```

### Option B — flat identity (no registration)

```powershell
$headers = @{ Authorization = "Bearer demo-token" }
$body = @{
  decoder_key_generation_algorithm = "02"
  encryption_algorithm             = "sta"
  key_type                         = 2
  supply_group_code                = "123456"
  tariff_index                     = "07"
  key_revision_no                  = 1
  issuer_identification_no         = "600727"
  decoder_reference_number         = "12345678901"
  class                            = "0"
  subclass                         = "0"
  amount                           = 25.0
  token_id                         = (Get-Date -AsUtc).ToString("yyyy-MM-ddTHH:mm:ssZ")
} | ConvertTo-Json

Invoke-RestMethod -Uri http://127.0.0.1:8787/v1/tokens `
                  -Method Post -Headers $headers `
                  -ContentType 'application/json' -Body $body
```

Either way the response carries the 20-digit token in `data.token.tokenNo`:

```json
{
  "status":     { "code": 200, "message": "Token issued" },
  "request_id": "…",
  "data": {
    "token": {
      "tokenNo": "69556367501624534633",
      "type":    "TransferElectricityCreditToken",
      …
    }
  }
}
```

> **Re-using a token_id is rejected** by the server's TID-collision
> check (`VENDING_LOG_FILE`). Use a fresh timestamp per request or
> let the server pick one by omitting `token_id`.

---

## 5. Apply the token in the Flutter app

1. Switch to the **Apply** tab.
2. Paste or type the 20 digits returned in step 4.
3. Tap **Apply token**.

A dialog confirms:

```
Credit accepted
Amount       : 25.000 kWh
New balance  : 25.000 kWh
TID (minutes): 808784
Issued at    : 2026-06-11 14:32:00
```

The **Dashboard** now shows `25.000 kWh`. The **Log → Credit** tab
lists the applied token with its TID and serial trail.

Try applying the **same token again** — the result is
`Replay rejected` (the meter remembers the TID forever in this sim;
real meters use a sliding window).

---

## 6. Troubleshooting

| Symptom | Likely cause |
| --- | --- |
| Dialog shows **Rejected: …InvalidCrcException…** | Mismatched vending key, identity tuple or DKGA/EA on the two sides. Compare every field in the Dashboard → Identity card against the server's request body. |
| Dialog shows **Replay rejected** | This TID has already been applied. Server's vending log also keeps a copy — re-issue with a fresh `token_id`. |
| Server returns **401 Unauthorized** | Missing or wrong `Authorization: Bearer …` header. Match `NECTAR_API_TOKEN` env var. |
| Server returns **409 DuplicateMeterSerialException** | The serial exists. `DELETE /v1/meters/{serial}` to remove, then re-register. |
| Server returns **412 Missing prerequisite row** | You enabled MySQL mode (`STS_DB_HOST`) but the Laravel `sts-vending` dashboard hasn't created the parent rows yet. Create them in the dashboard first, or unset `STS_DB_HOST` to fall back to JSON-file mode. |
| Server log warns `VENDING_KEY_HEX not set — using built-in demo key` | Acceptable for this round-trip. Set a real key in `.env` before any non-demo use. |
| Server log warns `NECTAR_API_TOKEN not set — API is OPEN` | Acceptable for local testing. Set a bearer in `.env` before exposing the port. |

---

## 7. Resetting the meter

From the Flutter app's **Admin → Danger zone**, tap **Forget meter**
to wipe `SharedPreferences`. The meter is gone and the Setup tab
will re-personalize from scratch. The server-side registry entry is
unaffected — drop it with:

```powershell
$headers = @{ Authorization = "Bearer demo-token" }
Invoke-RestMethod -Uri http://127.0.0.1:8787/v1/meters/MTR-000001 `
                  -Method Delete -Headers $headers
```

---

## 8. Sharing a meter across devices

Meter state is a single self-contained JSON document
(`nectar_sts_dart.virtual_meter/v3` schema). Use **Admin → Import /
export** to:

- **Export** the meter as a JSON file (or to the clipboard on Web).
- **Import** a meter exported elsewhere — including one created by
  the `nectar_sts_dart` CLI:

  ```powershell
  cd C:\www\dart\nectar_sts_dart
  dart run bin/meter.dart setup `
    --file meter.json `
    --iin 600727 --iain 12345678901 `
    --key-type 2 --sgc 123456 --ti 07 --krn 1 `
    --vending-key-hex 0123456789ABCDEF
  ```

  Then open `meter.json` from **Admin → Import meter** in the
  Flutter app.

This is also the easiest way to migrate a meter from desktop to
phone or to share a fixed test fixture with a teammate.

---

## 9. Alternative back-end: Java `tokens-service`

The same Flutter meter works against the Java
[`tokens-service`](https://github.com/NectarAPI/tokens-service)
because the wire JSON for `POST /v1/tokens` is identical (the Dart
server intentionally mirrors the Java envelope and param keys). The
Java service has no `/v1/meters` registry route, so use **Option B
(flat identity)** in step 4. Everything else is the same.

Pointers:

- Java request body: `TokensController.generateToken(...)` in
  `src/main/java/ke/co/nectar/tokens/controllers/TokensController.java`.
- Param key catalogue: see the table in
  `nectar_sts_dart/README.md` (`NectarAPI-compatible params API`)
  — identical set of keys works against both servers.
