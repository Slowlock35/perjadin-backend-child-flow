# PnP PowerShell Validation Commands - Real SharePoint Data Extraction

**Date**: November 25, 2025  
**Phase**: Step 2 - Real Data Validation  
**Purpose**: Extract actual SharePoint field metadata and sample data for JSON mapping

---

## 📋 Section 1 — Purpose & Safety

### What These Commands Will Do

These PnP PowerShell commands will extract **real metadata and sample data** from your SharePoint environment to:

1. **Identify all SharePoint fields** with exact internal names
2. **List all available views** in the list
3. **Extract sample item data** to verify field population
4. **Test DN/RB file metadata extraction** to validate reconstruction logic

### Safety Guarantees

✅ **READ-ONLY OPERATIONS**: All commands are safe and non-destructive  
✅ **NO DATA MODIFICATION**: Zero risk to SharePoint data  
✅ **NO FLOW EXECUTION**: No backend HTTP calls  
✅ **NO BATCH PROCESSING**: Only metadata extraction  

You can run these commands multiple times without any side effects.

---

## 🔧 Section 2 — PnP PowerShell Commands to Execute

### Prerequisites

Ensure PnP.PowerShell module is installed:

```powershell
# Check if installed
Get-Module -ListAvailable -Name PnP.PowerShell

# If not installed, run:
Install-Module -Name PnP.PowerShell -Scope CurrentUser -Force -AllowClobber
```

---

### Step 1: Navigate to Project Folder

```powershell
# Navigate to project directory
cd C:\Users\Asus\perjadin-backend-project

# Verify you're in the correct location
Get-Location
```

**Expected Output**: `C:\Users\Asus\perjadin-backend-project`

---

### Step 2: Connect to SharePoint

```powershell
# Connect to SharePoint site interactively
Connect-PnPOnline -Url "https://minaesaarsip.sharepoint.com/sites/spt/" -Interactive
```

**Expected Behavior**:
- Browser window opens for authentication
- After successful login, returns to PowerShell prompt
- No error messages

**Verification**:
```powershell
# Verify connection
Get-PnPContext
```

---

### Step 3: Extract All SharePoint List Fields

```powershell
# Export all field metadata to CSV
Get-PnPField -List "Pengajuan_SPP_Perjadin_2025" |
    Select-Object InternalName, Title, TypeAsString, Required, Hidden |
    Export-Csv ".\FIELD-DUMP.csv" -NoTypeInformation -Encoding UTF8

# Verify export
Write-Host "✅ FIELD-DUMP.csv created successfully!" -ForegroundColor Green
Write-Host "Total fields exported: $((Import-Csv '.\FIELD-DUMP.csv').Count)" -ForegroundColor Cyan

# Preview first 10 fields
Import-Csv ".\FIELD-DUMP.csv" | Select-Object -First 10 | Format-Table -AutoSize
```

**What This Extracts**:
- `InternalName` - The actual field name used in code (e.g., `Uraian_Belanja`)
- `Title` - Display name shown in SharePoint UI
- `TypeAsString` - Field type (Text, Choice, Hyperlink, Number, etc.)
- `Required` - Whether field is mandatory
- `Hidden` - Whether field is hidden from forms

**Expected Output**: CSV file with ~50-150 rows depending on list customization

---

### Step 4: Extract All Available Views

```powershell
# Export all view metadata to CSV
Get-PnPView -List "Pengajuan_SPP_Perjadin_2025" |
    Select-Object Title, Id, DefaultView, ViewType, RowLimit |
    Export-Csv ".\VIEW-DUMP.csv" -NoTypeInformation -Encoding UTF8

# Verify export
Write-Host "✅ VIEW-DUMP.csv created successfully!" -ForegroundColor Green
Write-Host "Total views found: $((Import-Csv '.\VIEW-DUMP.csv').Count)" -ForegroundColor Cyan

# Display all view names
Write-Host "`nAvailable Views:" -ForegroundColor Yellow
Import-Csv ".\VIEW-DUMP.csv" | ForEach-Object {
    $defaultMark = if ($_.DefaultView -eq "True") { " [DEFAULT]" } else { "" }
    Write-Host "  - $($_.Title)$defaultMark" -ForegroundColor White
}
```

**What This Extracts**:
- `Title` - View name (e.g., "All Items", "Pending Approval")
- `Id` - Unique GUID for the view
- `DefaultView` - True/False indicating if this is the default view
- `ViewType` - Type of view (HTML, Grid, Calendar, etc.)
- `RowLimit` - Maximum rows displayed in view

**Expected Output**: CSV file with 5-20 rows

**⚠️ IMPORTANT**: Review the view names and select which view contains the ~201 pending items.

---

### Step 5: Extract Sample Items from Selected View

**⚠️ ACTION REQUIRED**: Replace `<VIEW_NAME>` with actual view title from Step 4 output.

**Common view names to try**:
- `"All Items"`
- `"Pending Approval"`
- `"Waiting for Signature"`
- `"Recent Items"`

```powershell
# Replace <VIEW_NAME> with actual view title
$viewName = "<VIEW_NAME>"  # TODO: UPDATE THIS

# Validate view exists
$view = Get-PnPView -List "Pengajuan_SPP_Perjadin_2025" -Identity $viewName

if ($null -eq $view) {
    Write-Host "❌ ERROR: View '$viewName' not found!" -ForegroundColor Red
    Write-Host "Available views:" -ForegroundColor Yellow
    Get-PnPView -List "Pengajuan_SPP_Perjadin_2025" | Select-Object -ExpandProperty Title
}
else {
    Write-Host "✅ View '$viewName' found. Extracting items..." -ForegroundColor Green
    
    # Get items from view
    $items = Get-PnPListItem -List "Pengajuan_SPP_Perjadin_2025" -PageSize 500
    
    # Export all field values
    $items | ForEach-Object { $_.FieldValues } |
        Export-Csv ".\ITEMS-FROM-VIEW.csv" -NoTypeInformation -Encoding UTF8
    
    Write-Host "✅ ITEMS-FROM-VIEW.csv created successfully!" -ForegroundColor Green
    Write-Host "Total items exported: $($items.Count)" -ForegroundColor Cyan
    
    # Show first item as preview
    Write-Host "`nFirst Item Preview:" -ForegroundColor Yellow
    $items[0].FieldValues | Format-List
}
```

**What This Extracts**:
- ALL field values for each item in the view
- Actual data to verify field population
- Sample data for testing JSON reconstruction

**Expected Output**: CSV file with ~201 rows (or more, depending on view)

**⚠️ CRITICAL**: If item count is NOT ~201, you may have selected the wrong view. Re-run with different view name.

---

### Step 6: Test DN File Metadata Extraction

**⚠️ ACTION REQUIRED**: Replace `<PASTE_SAMPLE_LINK_DN>` with an actual DN file link.

**How to get sample DN link**:
1. Open SharePoint list in browser: `https://minaesaarsip.sharepoint.com/sites/spt/Lists/Pengajuan_SPP_Perjadin_2025`
2. Find any item with a DN link populated
3. Right-click the DN link → **Copy link address**
4. Paste the URL into command below

**Expected link format**:
```
https://minaesaarsip.sharepoint.com/sites/spt/Shared%20Documents/DN/DN_SPT_2025_XXX.pdf
```

```powershell
# Replace <PASTE_SAMPLE_LINK_DN> with actual DN file URL
$testDN = "<PASTE_SAMPLE_LINK_DN>"  # TODO: PASTE ACTUAL DN LINK HERE

# Extract DN file metadata
try {
    Write-Host "Fetching DN file metadata from: $testDN" -ForegroundColor Cyan
    
    $dnFile = Get-PnPFile -Url $testDN -AsListItem
    
    # Export metadata to CSV
    $dnFile | Select-Object `
        @{N='FileLeafRef';E={$_.FieldValues['FileLeafRef']}}, `
        @{N='UniqueId';E={$_.FieldValues['UniqueId']}}, `
        @{N='FileRef';E={$_.FieldValues['FileRef']}}, `
        @{N='ID';E={$_.FieldValues['ID']}} |
        Export-Csv ".\TEST-DN-FILE.csv" -NoTypeInformation -Encoding UTF8
    
    Write-Host "✅ TEST-DN-FILE.csv created successfully!" -ForegroundColor Green
    
    # Display extracted values
    Write-Host "`nExtracted DN File Metadata:" -ForegroundColor Yellow
    Write-Host "  FileLeafRef (File Name): $($dnFile.FieldValues['FileLeafRef'])" -ForegroundColor White
    Write-Host "  UniqueId (GUID):         $($dnFile.FieldValues['UniqueId'])" -ForegroundColor White
    Write-Host "  FileRef (Server Path):   $($dnFile.FieldValues['FileRef'])" -ForegroundColor White
    Write-Host "  ID (Item ID):            $($dnFile.FieldValues['ID'])" -ForegroundColor White
}
catch {
    Write-Host "❌ ERROR: Could not retrieve DN file metadata." -ForegroundColor Red
    Write-Host "Error Details: $_" -ForegroundColor Red
    Write-Host "`nTroubleshooting:" -ForegroundColor Yellow
    Write-Host "  1. Verify the DN link is correct and accessible" -ForegroundColor White
    Write-Host "  2. Ensure you have permission to access the file" -ForegroundColor White
    Write-Host "  3. Try opening the link in browser first" -ForegroundColor White
}
```

**What This Extracts**:
- `FileLeafRef` - File name (e.g., `DN_SPT_2025_001.pdf`)
- `UniqueId` - File GUID identifier (used for File_Identifier_DN)
- `FileRef` - Server-relative path (e.g., `/sites/spt/Shared Documents/DN/...`)
- `ID` - Document library item ID

**Expected Output**: CSV file with 1 row showing DN file metadata

---

### Step 7: Test RB File Metadata Extraction

**⚠️ ACTION REQUIRED**: Replace `<PASTE_SAMPLE_LINK_RB>` with an actual RB file link.

**Same process as DN**: Copy link from SharePoint list item.

```powershell
# Replace <PASTE_SAMPLE_LINK_RB> with actual RB file URL
$testRB = "<PASTE_SAMPLE_LINK_RB>"  # TODO: PASTE ACTUAL RB LINK HERE

# Extract RB file metadata
try {
    Write-Host "Fetching RB file metadata from: $testRB" -ForegroundColor Cyan
    
    $rbFile = Get-PnPFile -Url $testRB -AsListItem
    
    # Export metadata to CSV
    $rbFile | Select-Object `
        @{N='FileLeafRef';E={$_.FieldValues['FileLeafRef']}}, `
        @{N='UniqueId';E={$_.FieldValues['UniqueId']}}, `
        @{N='FileRef';E={$_.FieldValues['FileRef']}}, `
        @{N='ID';E={$_.FieldValues['ID']}} |
        Export-Csv ".\TEST-RB-FILE.csv" -NoTypeInformation -Encoding UTF8
    
    Write-Host "✅ TEST-RB-FILE.csv created successfully!" -ForegroundColor Green
    
    # Display extracted values
    Write-Host "`nExtracted RB File Metadata:" -ForegroundColor Yellow
    Write-Host "  FileLeafRef (File Name): $($rbFile.FieldValues['FileLeafRef'])" -ForegroundColor White
    Write-Host "  UniqueId (GUID):         $($rbFile.FieldValues['UniqueId'])" -ForegroundColor White
    Write-Host "  FileRef (Server Path):   $($rbFile.FieldValues['FileRef'])" -ForegroundColor White
    Write-Host "  ID (Item ID):            $($rbFile.FieldValues['ID'])" -ForegroundColor White
}
catch {
    Write-Host "❌ ERROR: Could not retrieve RB file metadata." -ForegroundColor Red
    Write-Host "Error Details: $_" -ForegroundColor Red
    Write-Host "`nTroubleshooting:" -ForegroundColor Yellow
    Write-Host "  1. Verify the RB link is correct and accessible" -ForegroundColor White
    Write-Host "  2. Ensure you have permission to access the file" -ForegroundColor White
    Write-Host "  3. Try opening the link in browser first" -ForegroundColor White
}
```

**Expected Output**: CSV file with 1 row showing RB file metadata

---

### Step 8: Verify All CSV Files Created

```powershell
# List all generated CSV files
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "Verification: CSV Files Generated" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

$csvFiles = @(
    "FIELD-DUMP.csv",
    "VIEW-DUMP.csv",
    "ITEMS-FROM-VIEW.csv",
    "TEST-DN-FILE.csv",
    "TEST-RB-FILE.csv"
)

foreach ($csv in $csvFiles) {
    if (Test-Path ".\$csv") {
        $rowCount = (Import-Csv ".\$csv").Count
        Write-Host "✅ $csv - $rowCount rows" -ForegroundColor Green
    }
    else {
        Write-Host "❌ $csv - NOT FOUND" -ForegroundColor Red
    }
}

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "Next Step: Upload CSV Files" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan
```

---

## 📤 Section 3 — Files to Upload

After successfully running all commands, you should have **5 CSV files** in your project folder:

| File Name | Description | Expected Rows | Status |
|-----------|-------------|---------------|--------|
| `FIELD-DUMP.csv` | All SharePoint list fields with internal names | 50-150 | ⚠️ REQUIRED |
| `VIEW-DUMP.csv` | All available views in the list | 5-20 | ⚠️ REQUIRED |
| `ITEMS-FROM-VIEW.csv` | Sample items from selected view | ~201 | ⚠️ REQUIRED |
| `TEST-DN-FILE.csv` | DN file metadata extraction test | 1 | ⚠️ REQUIRED |
| `TEST-RB-FILE.csv` | RB file metadata extraction test | 1 | ⚠️ REQUIRED |

### How to Upload

**Option 1: Copy-Paste CSV Contents**
1. Open each CSV file in Notepad or VS Code
2. Copy the entire contents
3. Paste into chat when requested

**Option 2: Attach Files**
1. Use file attachment feature in chat
2. Attach all 5 CSV files at once

**Option 3: Share via OneDrive/SharePoint**
1. Upload CSVs to a SharePoint folder
2. Share the folder link (with read permission)

---

## 🚀 Section 4 — After CSV Upload

### What Happens Next

**AFTER YOU UPLOAD THE 5 CSV FILES**, GitHub Copilot Agent will perform comprehensive analysis and generate:

#### 1. **Final JSON_input_for_Sign Field Mapping**
- Exact mapping of all 11 JSON fields to SharePoint sources
- Confirmed internal field names from FIELD-DUMP.csv
- Data type conversions and transformations

#### 2. **Complete SharePoint Field Analysis**
- Validation of field existence
- Field type verification (Text, Choice, Hyperlink, Number, etc.)
- Required vs. optional field identification
- Missing field handling strategy

#### 3. **DN/RB File Reconstruction Logic**
- FileLeafRef → File_Name_DN/RB extraction
- FileRef → File_Identifier_DN/RB double-encoding
- Attachment_Identifier_DN/RB derivation
- Error handling for missing/invalid links

#### 4. **View-Based Filtering Strategy**
- Recommended view for batch processing
- CAML query if view-based filtering insufficient
- Status field mapping for "pending" items

#### 5. **Updated Backend HTTP Flow Schema**
- Finalized HTTP Request JSON schema
- Adjusted field types based on actual SP data
- Optional vs. required field configuration

#### 6. **Batch Processing Engine Design**
- Updated `Perjadin-ReprocessPending-Backend.ps1` with:
  - Confirmed field mappings
  - DN/RB reconstruction logic
  - Error handling for edge cases
  - Retry logic for failed items
  - Progress tracking and logging

#### 7. **Test Script Validation Updates**
- Updated `Test-OneItem-JSON-Reconstruction.ps1` with:
  - Confirmed field internal names
  - Validated transformation logic
  - Sample test data references

---

## ✅ Pre-Upload Checklist

Before uploading CSV files, verify:

- [ ] All 5 CSV files created successfully
- [ ] `FIELD-DUMP.csv` contains ~50+ rows
- [ ] `VIEW-DUMP.csv` contains view names
- [ ] `ITEMS-FROM-VIEW.csv` contains ~201 items (or close to it)
- [ ] `TEST-DN-FILE.csv` shows valid DN file metadata
- [ ] `TEST-RB-FILE.csv` shows valid RB file metadata
- [ ] No errors during command execution
- [ ] You replaced `<VIEW_NAME>`, `<PASTE_SAMPLE_LINK_DN>`, `<PASTE_SAMPLE_LINK_RB>` placeholders

---

## 🆘 Troubleshooting

### Issue: "List not found" error

**Solution**:
```powershell
# Verify list exists and get exact name
Get-PnPList | Where-Object { $_.Title -like "*Perjadin*" } | Select-Object Title
```

### Issue: "View not found" error

**Solution**:
```powershell
# List all views first
Get-PnPView -List "Pengajuan_SPP_Perjadin_2025" | Select-Object Title
# Then use exact Title value in $viewName
```

### Issue: "File not found" error for DN/RB

**Solution**:
1. Verify link format is server-relative or absolute URL
2. Try converting absolute URL to server-relative:
   ```powershell
   # If link is: https://minaesaarsip.sharepoint.com/sites/spt/Shared%20Documents/DN/file.pdf
   # Use: /sites/spt/Shared%20Documents/DN/file.pdf
   ```

### Issue: Connection timeout

**Solution**:
```powershell
# Reconnect
Disconnect-PnPOnline
Connect-PnPOnline -Url "https://minaesaarsip.sharepoint.com/sites/spt/" -Interactive
```

---

**Status**: ⚠️ READY TO EXECUTE  
**Next Action**: Run all PowerShell commands above and upload 5 CSV files  
**Estimated Time**: 5-10 minutes  

**Last Updated**: November 25, 2025
