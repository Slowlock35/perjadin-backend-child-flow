# Perjadin Backend Project - README

**Project**: Backend HTTP Flow untuk Power Automate Perjadin  
**Created**: November 25, 2025  
**Status**: ✅ PRODUCTION - Batch Processing Active  

---

## 📁 Project Structure

```
perjadin-backend-project/
│
├── docs/
│   └── flows/
│       ├── perjadin-backend-http-flow-design.md     # Architecture & design doc
│       ├── perjadin-dn-rb-identification.md         # DN/RB file identification logic
│       └── perjadin-pnp-validation-run.md           # PnP validation documentation
│
├── tools/
│   └── pnp/
│       ├── Test-OneItem-JSON-Reconstruction.ps1     # Single item JSON processor
│       ├── Batch-Process-Ready_For_sign_Items.ps1   # Batch processor (PRODUCTION)
│       ├── Test-ViewCAMLQuery.ps1                   # View query validator
│       └── Test-FilteredItemCount.ps1               # Item count checker
│
├── VALIDATION-CHECKLIST.md                          # Validation checklist
└── README.md                                         # This file
```

---

## 🎯 Quick Start

### ✅ Production Batch Processing

**Process items with `Status_Sign_Pelaku_Perjadin = "Ready_For_sign"`**

```powershell
cd "c:\Users\Asus\perjadin-backend-project\tools\pnp"

# Run batch process for all pending items
.\Batch-Process-Ready_For_sign_Items.ps1

# Or process specific items
.\Batch-Process-Ready_For_sign_Items.ps1 -ItemIds 1266,1348,1195
```

**Configuration:**
- Batch Size: 10 items
- Delay between items: 0 seconds (fast processing)
- Delay between batches: 10 seconds (throttle control)
- HTTP timeout: 2 seconds (flow triggers immediately)
- Max retries: 3 attempts per item

**Estimasi waktu:** ~5-7 menit untuk ~140 items

---

## 🔧 Technical Implementation

### Flow Integration
- **Flow HTTP URL**: Configured in `Test-OneItem-JSON-Reconstruction.ps1`
- **Trigger**: "When an HTTP request is received"
- **Schema**: Simplified to 3 fields (number, email, text)
- **Authentication**: URL contains embedded signature (no separate token needed)

### SharePoint View Query
- **View**: Beckend_Request_Sign
- **View ID**: `6ff69df7-181a-4c8f-a2d8-7bde4a9ef4be`
- **Filter**: `Status_Sign_Pelaku_Perjadin = "Ready_For_sign"`
- **CAML Query**: Extracted and applied via PnP PowerShell

### Key Fields Validated
- ✅ `Uraian_Belanja` → Sub_Belanja
- ✅ `Email_Pelaku_Perjadin`
- ✅ `No_SPT`
- ✅ `Link_DN`, `Link_RB` (OneDrive sharing links)
- ✅ File metadata resolved from sharing links
- ✅ Attachment identifiers (DN/RB) extracted
- ✅ `Nilai_perhitungan_SPP`

---

## 📊 Monitoring & Logs

### Terminal Output
Batch script provides real-time progress:
```
🔄 BATCH 1/14 - Processing 10 items
[5/138 - 3.6%] 🚀 Processing Item 1234... ✅
⏸️ Batch 1 complete. Cooling down for 10 sec...
```

### Log Files
- Daily log: `batch-process-YYYYMMDD.log`
- Failed items: `failed-items-YYYYMMDD.csv` (if any)

### Flow Monitoring
Monitor triggered flows in Power Automate portal:
- Navigate to: https://make.powerautomate.com
- Select flow: Backend flow
- View run history for approval queue

---

## 🔍 Testing & Validation

### Single Item Test
```powershell
# Test with one item
.\Test-OneItem-JSON-Reconstruction.ps1 -ItemId 1266 -InvokeFlow
```

### View Item Count
```powershell
# Verify filtered item count
.\Test-ViewCAMLQuery.ps1
```

### Field Validation
See `VALIDATION-CHECKLIST.md` for complete validation steps.
   - Paste into "Request Body JSON Schema" field
5. **Copy actions** from original child flow:
   - Parse JSON_input_for_Sign
   - Get SharePoint item
   - Approval logic (modify timeout handling)
   - Update item status
   - Send notifications
6. **Add final action**: "Response" with HTTP 200 OK
7. **Save flow** and copy the **HTTP POST URL**
8. **Update script**: Paste URL into `$FlowUrl` parameter

---

## 🧪 Step 3: Testing

### Test 1: Single Item via Postman

```json
POST [Your-Flow-HTTP-URL]
Content-Type: application/json

{
    "ID": 123,
    "Email_Pelaku_Perjadin": "test@minaesaarsip.onmicrosoft.com",
    "JSON_input_for_Sign": {
        "Sub_Belanja": "Test Belanja",
        "No_SPT": "TEST/2025/001",
        "Nilai_perhitungan_SPP": 1000000
    }
}
```

### Test 2: Dry Run with PnP Script

```powershell
cd C:\Users\Asus\perjadin-backend-project\tools\pnp\

# Dry run (no actual HTTP calls)
.\Perjadin-ReprocessPending-Backend.ps1 -DryRun $true
```

Review output to ensure:
- All fields are mapped correctly
- No missing values
- JSON payload is valid

### Test 3: Small Batch (5 items)

```powershell
# Update $FlowUrl in script first!

.\Perjadin-ReprocessPending-Backend.ps1 `
    -DryRun $false `
    -BatchSize 5 `
    -DelayBetweenRequests 3
```

Monitor flow runs in Power Automate portal.

---

## 📋 TODO Checklist

### Before Production Run

- [ ] **Verify all field internal names** (Step 1.1 above)
- [ ] **Confirm status field value** for pending items (Step 1.2)
- [ ] **Export & backup original child flow** (Step 1.3)
- [ ] **Create backend HTTP flow** (Step 2)
- [ ] **Update `$FlowUrl` in script** with actual HTTP endpoint
- [ ] **Test with 1 item** via Postman (Step 3.1)
- [ ] **Dry run script** to validate payload structure (Step 3.2)
- [ ] **Test with 5 items** batch (Step 3.3)
- [ ] **Review failed items CSV** (if any)
- [ ] **Full production run** for all 201 items

### Optional Enhancements

- [ ] Add retry logic for failed HTTP requests
- [ ] Implement parallel processing (careful with throttling)
- [ ] Add progress bar for batch processing
- [ ] Create log file export
- [ ] Add email notification on completion

---

## 🔧 Script Parameters Reference

| Parameter                  | Default Value                                      | Description                                    |
|----------------------------|----------------------------------------------------|------------------------------------------------|
| `$SiteUrl`                 | `https://minaesaarsip.sharepoint.com/sites/spt/`  | SharePoint site URL                            |
| `$ListTitle`               | `Pengajuan_SPP_Perjadin_2025`                      | SharePoint list name                           |
| `$FlowUrl`                 | `""` (empty)                                       | **TODO**: Add HTTP POST URL here               |
| `$StatusFieldInternalName` | `Status`                                           | **TODO**: Confirm internal name                |
| `$StatusValueFilter`       | `Pending`                                          | **TODO**: Confirm exact value                  |
| `$EmailFieldInternalName`  | `Email_Pelaku_Perjadin`                            | **TODO**: Confirm internal name                |
| `$DryRun`                  | `$true`                                            | Set to `$false` for production                 |
| `$BatchSize`               | `10`                                               | Items per batch (adjust for throttling)        |
| `$DelayBetweenRequests`    | `2` seconds                                        | Delay to avoid API throttling                  |

---

## 📞 Support & Troubleshooting

### Common Issues

**Issue**: "Field not found" error
- **Solution**: Run field verification script (Step 1.1)
- Check exact internal name with `Get-PnPField`

**Issue**: HTTP 429 (Too Many Requests)
- **Solution**: Increase `$DelayBetweenRequests` to 5-10 seconds
- Reduce `$BatchSize` to 5

**Issue**: Flow times out
- **Solution**: Remove "Wait for Approval" action in backend flow
- Use async approval pattern instead

**Issue**: "No pending items found"
- **Solution**: Verify `$StatusValueFilter` value
- Check CAML query in script (may need to change `Type='Text'` to `Type='Choice'`)

---

## 📚 Documentation References

- [Design Document](./docs/flows/perjadin-backend-http-flow-design.md)
- [PnP PowerShell Script](./tools/pnp/Perjadin-ReprocessPending-Backend.ps1)
- [Power Automate HTTP Trigger Docs](https://learn.microsoft.com/en-us/power-automate/triggers-introduction#http-request)
- [PnP PowerShell Cmdlets](https://pnp.github.io/powershell/)

---

## ✅ Sign-Off

**Step 1 Scaffolding Status**: ✅ **COMPLETE**

**Files Created**:
1. ✅ `docs/flows/perjadin-backend-http-flow-design.md` - Architecture & design
2. ✅ `tools/pnp/Perjadin-ReprocessPending-Backend.ps1` - Batch processing script
3. ✅ `README.md` - This file

**Next Actions**:
1. Validate all TODOs above
2. Create backend HTTP flow in Power Automate
3. Update script with Flow URL
4. Execute testing plan

---

**Last Updated**: November 25, 2025  
**Version**: 1.0 (Step 1 Skeleton)
