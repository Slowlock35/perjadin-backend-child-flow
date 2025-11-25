# Design: Backend HTTP-Triggered Flow untuk Perjadin

**Tanggal**: 25 November 2025  
**Status**: Step 1 - Scaffolding & Design  
**Tujuan**: Refactor child flow manual trigger → HTTP backend untuk batch processing 201 pending items

---

## 📋 Problem Statement

### Situasi Saat Ini
- **Parent Flow** memanggil **Child Flow** yang menggunakan trigger "Manually trigger a flow"
- Salah satu Child Flow menjadi **non-aktif** karena approval tidak direspons >21 hari (expired timeout)
- Parent Flow **stuck menunggu** response dari Child → alur buntu
- Ada **~201 item pending** yang perlu diproses ulang

### Solusi
1. **Backup** child flow lama
2. Buat **versi baru Child Flow** dengan **HTTP Request trigger** (tidak ada timeout 21 hari)
3. Gunakan **PnP.PowerShell** untuk batch trigger 201 items
4. Bypass parent flow yang stuck, langsung kirim ke backend HTTP

---

## 🏗️ Arsitektur Solusi

```
┌──────────────────────────────────────────────────────────────┐
│  SharePoint List: Pengajuan_SPP_Perjadin_2025                │
│  Site: https://minaesaarsip.sharepoint.com/sites/spt/        │
│                                                                │
│  • ID                                                          │
│  • Email_Pelaku_Perjadin                                       │
│  • Uraian_Belanja (Sub_Belanja)                               │
│  • Status Field (filter pending items)                        │
│  • File_Name_DN, Link_DN, File_Identifier_DN                  │
│  • File_Name_RB, Link_RB, File_Identifier_RB                  │
│  • Attachment_Identifier_DN, Attachment_Identifier_RB         │
│  • Nilai_perhitungan_SPP                                      │
│  • No_SPT (atau computed field)                               │
└────────────────┬─────────────────────────────────────────────┘
                 │
                 │ PnP.PowerShell Script
                 │ (Batch Executor)
                 │
                 ↓
    ┌────────────────────────────────┐
    │  Get-PnPListItem with CAML     │
    │  Filter: Status = "Pending"    │
    └────────────┬───────────────────┘
                 │
                 │ Loop 201 items
                 │
                 ↓
    ┌────────────────────────────────┐
    │  Compose JSON_input_for_Sign   │
    │  Mapping SP fields → JSON      │
    └────────────┬───────────────────┘
                 │
                 │ HTTP POST
                 │
                 ↓
┌────────────────────────────────────────────────────────────┐
│  NEW: HTTP-Triggered Backend Flow                          │
│  (Replaces "Manually trigger a flow")                      │
│                                                              │
│  Trigger: HTTP Request                                      │
│  Input Schema:                                              │
│    - ID (integer)                                           │
│    - Email_Pelaku_Perjadin (string)                         │
│    - JSON_input_for_Sign (string/object)                    │
│                                                              │
│  Actions (same as original child flow):                     │
│    1. Parse JSON_input_for_Sign                             │
│    2. Execute approval logic                                │
│    3. Update SharePoint item status                         │
│    4. Send notifications                                    │
│    5. Return HTTP 200 OK                                    │
└────────────────────────────────────────────────────────────┘
```

---

## 📝 HTTP Request JSON Schema (Backend Flow)

### Schema untuk Power Automate HTTP Request Trigger

```json
{
    "type": "object",
    "properties": {
        "ID": {
            "type": "integer",
            "title": "SharePoint Item ID",
            "description": "ID dari item di list Pengajuan_SPP_Perjadin_2025"
        },
        "Email_Pelaku_Perjadin": {
            "type": "string",
            "title": "Email Pelaku Perjadin",
            "description": "Email user yang melakukan perjalanan dinas"
        },
        "JSON_input_for_Sign": {
            "type": "object",
            "title": "Data untuk Digital Signature",
            "description": "JSON object berisi semua field yang dibutuhkan untuk proses signing",
            "properties": {
                "Sub_Belanja": {
                    "type": "string"
                },
                "No_SPT": {
                    "type": "string"
                },
                "File_Name_DN": {
                    "type": "string"
                },
                "Link_DN": {
                    "type": "string"
                },
                "File_Identifier_DN": {
                    "type": "string"
                },
                "File_Name_RB": {
                    "type": "string"
                },
                "Link_RB": {
                    "type": "string"
                },
                "File_Identifier_RB": {
                    "type": "string"
                },
                "Attachment_Identifier_DN": {
                    "type": "string"
                },
                "Attachment_Identifier_RB": {
                    "type": "string"
                },
                "Nilai_perhitungan_SPP": {
                    "type": "integer"
                }
            },
            "required": [
                "Sub_Belanja",
                "No_SPT",
                "Nilai_perhitungan_SPP"
            ]
        }
    },
    "required": [
        "ID",
        "Email_Pelaku_Perjadin",
        "JSON_input_for_Sign"
    ]
}
```

---

## 🧪 Sample HTTP Request Payload

### Example 1: Realistic Test Payload

```json
{
    "ID": 157,
    "Email_Pelaku_Perjadin": "john.doe@minaesaarsip.onmicrosoft.com",
    "JSON_input_for_Sign": {
        "Sub_Belanja": "Perjalanan Dinas Dalam Negeri - Kepala Bidang",
        "No_SPT": "SPT/2025/001/PERJADIN",
        "File_Name_DN": "DN_SPT_2025_001_20250115.pdf",
        "Link_DN": "https://minaesaarsip.sharepoint.com/sites/spt/Shared%20Documents/DN/DN_SPT_2025_001_20250115.pdf",
        "File_Identifier_DN": "b!Abc123DefGhi456JklMno789",
        "File_Name_RB": "RB_SPT_2025_001_20250115.pdf",
        "Link_RB": "https://minaesaarsip.sharepoint.com/sites/spt/Shared%20Documents/RB/RB_SPT_2025_001_20250115.pdf",
        "File_Identifier_RB": "b!Xyz987WvuTsr654PonMlk321",
        "Attachment_Identifier_DN": "att_dn_20250115_157",
        "Attachment_Identifier_RB": "att_rb_20250115_157",
        "Nilai_perhitungan_SPP": 5500000
    }
}
```

### Example 2: Minimal Payload (Required Only)

```json
{
    "ID": 158,
    "Email_Pelaku_Perjadin": "jane.smith@minaesaarsip.onmicrosoft.com",
    "JSON_input_for_Sign": {
        "Sub_Belanja": "Perjalanan Dinas Luar Negeri",
        "No_SPT": "SPT/2025/002/PERJADIN",
        "Nilai_perhitungan_SPP": 12000000
    }
}
```

---

## ✅ Checklist: Actions dari Original Child Flow

> **TODO**: Validate dengan melihat export JSON dari child flow asli

- [ ] **Parse JSON_input_for_Sign** → Extract semua field
- [ ] **Get SharePoint Item** by ID dari list Pengajuan_SPP_Perjadin_2025
- [ ] **Condition checks**:
  - [ ] Validasi nilai SPP
  - [ ] Check status approval sebelumnya
  - [ ] Validasi kelengkapan dokumen (DN & RB)
- [ ] **Create Approval Request** (jika belum ada)
- [ ] **Wait for Approval** → DIGANTI dengan logic yang tidak timeout
- [ ] **Switch/Condition based on approval outcome**:
  - [ ] If Approved → Update status, trigger signing workflow
  - [ ] If Rejected → Update status, send rejection email
  - [ ] If Timeout → (handle gracefully)
- [ ] **Update SharePoint Item** dengan hasil approval
- [ ] **Send Email Notification** ke pelaku perjadin & atasan
- [ ] **Return response** ke parent (atau HTTP 200 OK)

---

## 🔧 Field Mapping: SharePoint → JSON_input_for_Sign

| JSON Field                  | Source SharePoint Column          | Type    | Notes                                      |
|-----------------------------|-----------------------------------|---------|--------------------------------------------|
| `Sub_Belanja`               | `Uraian_Belanja`                  | String  | Dropdown/Choice field                      |
| `No_SPT`                    | `No_SPT` atau computed            | String  | Mungkin hasil dari Format action           |
| `File_Name_DN`              | `File_Name_DN`                    | String  | TODO: Confirm internal name                |
| `Link_DN`                   | `Link_DN`                         | String  | Hyperlink field                            |
| `File_Identifier_DN`        | `File_Identifier_DN`              | String  | Graph API file ID                          |
| `File_Name_RB`              | `File_Name_RB`                    | String  | TODO: Confirm internal name                |
| `Link_RB`                   | `Link_RB`                         | String  | Hyperlink field                            |
| `File_Identifier_RB`        | `File_Identifier_RB`              | String  | Graph API file ID                          |
| `Attachment_Identifier_DN`  | `Attachment_Identifier_DN`        | String  | TODO: Confirm internal name                |
| `Attachment_Identifier_RB`  | `Attachment_Identifier_RB`        | String  | TODO: Confirm internal name                |
| `Nilai_perhitungan_SPP`     | `Nilai_perhitungan_SPP`           | Integer | Currency/Number field                      |

> **⚠️ TODO**: Verify exact internal names dengan `Get-PnPField -List "Pengajuan_SPP_Perjadin_2025"`

---

## 🚀 Deployment Plan (Step 2+)

1. **Export & Backup** existing child flow (via Power Automate portal)
2. **Create new HTTP-triggered flow** dalam solution yang sama
3. **Copy semua actions** dari child flow lama ke yang baru
4. **Modify trigger** dari "Manual" → "HTTP Request" dengan schema di atas
5. **Remove timeout-prone approvals** atau ganti dengan conditional logic
6. **Test** dengan 1-2 item dulu via Postman/PnP script
7. **Batch process** 201 items dengan PnP.PowerShell
8. **Monitor** execution logs di Power Automate run history

---

## 📌 Assumptions & TODOs

### Assumptions Made
1. SharePoint list sudah memiliki semua field yang disebutkan
2. Child flow asli ada dalam solution yang bisa di-export
3. User punya permission untuk:
   - SharePoint list access
   - Power Automate flow creation
   - PnP.PowerShell connection
4. Field `No_SPT` bisa di-retrieve dari list (atau perlu di-compute ulang)

### TODOs Before Step 2
- [ ] **Confirm internal names** semua field di SharePoint list
- [ ] **Export child flow JSON** untuk analisis detail actions
- [ ] **Identify status field** yang menandakan "pending" items
- [ ] **Get HTTP endpoint URL** setelah backend flow dibuat
- [ ] **Test PnP connection** ke site: `https://minaesaarsip.sharepoint.com/sites/spt/`
- [ ] **Decide approval strategy** untuk backend (instant decision? new approval?)

---

## 📚 References

- [Power Automate HTTP Request Trigger](https://learn.microsoft.com/en-us/power-automate/triggers-introduction#http-request)
- [PnP.PowerShell Get-PnPListItem](https://pnp.github.io/powershell/cmdlets/Get-PnPListItem.html)
- [Invoke-RestMethod PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/invoke-restmethod)

---

**Next Steps**: Generate PnP.PowerShell skeleton script → `tools/pnp/Perjadin-ReprocessPending-Backend.ps1`
