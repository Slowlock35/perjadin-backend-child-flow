# Perjadin Backend Project - README

**Project**: Backend HTTP Flow untuk Power Automate Perjadin  
**Created**: November 25, 2025  
**Status**: Step 1 - Scaffolding Complete  

---

## 📁 Project Structure

```
perjadin-backend-project/
│
├── docs/
│   └── flows/
│       └── perjadin-backend-http-flow-design.md  # Architecture & design doc
│
├── tools/
│   └── pnp/
│       └── Perjadin-ReprocessPending-Backend.ps1  # Batch processing script
│
├── backups/                                        # TODO: Create this folder
│   └── [original-child-flow-export.json]          # Will contain flow backup
│
└── README.md                                       # This file
```

---

## 🎯 Quick Start

### Step 1: Validation (CURRENT)

**Before proceeding to Step 2, validate these TODOs:**

#### 1️⃣ Verify SharePoint Field Internal Names

```powershell
# Connect to SharePoint
Connect-PnPOnline -Url "https://minaesaarsip.sharepoint.com/sites/spt/" -Interactive

# Get all field internal names
Get-PnPField -List "Pengajuan_SPP_Perjadin_2025" | 
    Select-Object InternalName, Title, TypeAsString | 
    Format-Table -AutoSize

# Export to file for reference
Get-PnPField -List "Pengajuan_SPP_Perjadin_2025" | 
    Select-Object InternalName, Title, TypeAsString | 
    Export-Csv -Path ".\field-mapping.csv" -NoTypeInformation
```

**Fields to confirm:**
- ✅ `Uraian_Belanja` (for Sub_Belanja)
- ✅ `Email_Pelaku_Perjadin`
- ✅ `No_SPT`
- ⚠️ `File_Name_DN`, `Link_DN`, `File_Identifier_DN`
- ⚠️ `File_Name_RB`, `Link_RB`, `File_Identifier_RB`
- ⚠️ `Attachment_Identifier_DN`, `Attachment_Identifier_RB`
- ⚠️ `Nilai_perhitungan_SPP`
- ⚠️ **Status field** (for filtering pending items)

#### 2️⃣ Identify Pending Items Status Value

```powershell
# Check unique status values
$items = Get-PnPListItem -List "Pengajuan_SPP_Perjadin_2025"
$items | Select-Object -ExpandProperty FieldValues | 
    Select-Object -ExpandProperty Status -Unique
```

Update `$StatusValueFilter` in script if not "Pending".

#### 3️⃣ Export Original Child Flow

1. Go to [Power Automate Portal](https://make.powerautomate.com)
2. Open your Solution containing the child flow
3. Find the child flow (with "Manually trigger a flow" trigger)
4. Click **Export** → **Package (.zip)**
5. Extract and save `workflow.json` to `backups/` folder
6. **Rename** flow in Power Automate to: `[BACKUP] Original Child Flow - DO NOT USE`

---

## 🚀 Step 2: Create Backend HTTP Flow (NEXT)

### Manual Steps in Power Automate

1. **Create new flow** in same Solution
2. **Name**: `Perjadin Backend - HTTP Triggered`
3. **Trigger**: Select "When a HTTP request is received"
4. **Paste JSON Schema** from design doc:
   - Open `docs/flows/perjadin-backend-http-flow-design.md`
   - Copy schema from "HTTP Request JSON Schema" section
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
