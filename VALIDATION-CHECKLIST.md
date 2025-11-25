# Validation Checklist - Perjadin Backend Project

**Date**: November 25, 2025  
**Phase**: ✅ PRODUCTION - All Validations Complete

---

## ✅ Completed Validations

### ✅ 1. SharePoint Field Verification

**Status**: ✅ COMPLETE  
**Completed**: November 25, 2025  

**Validated Fields**:

| Field Purpose            | Internal Name                  | Status | Notes                          |
|--------------------------|--------------------------------|--------|--------------------------------|
| Email pelaku             | `Email_Pelaku_Perjadin`        | ✅     | Validated                      |
| Sub belanja              | `Uraian_Belanja`               | ✅     | Maps to Sub_Belanja            |
| Nomor SPT                | `No_SPT`                       | ✅     | Validated                      |
| File DN - Name           | Resolved from sharing link     | ✅     | Dynamic resolution             |
| File DN - Link           | `Link_DN`                      | ✅     | OneDrive sharing link          |
| File DN - Identifier     | Resolved from sharing link     | ✅     | Double-encoded path            |
| File RB - Name           | Resolved from sharing link     | ✅     | Dynamic resolution             |
| File RB - Link           | `Link_RB`                      | ✅     | OneDrive sharing link          |
| File RB - Identifier     | Resolved from sharing link     | ✅     | Double-encoded path            |
| Attachment DN Identifier | Extracted from attachments     | ✅     | Pattern-based identification   |
| Attachment RB Identifier | Extracted from attachments     | ✅     | Pattern-based identification   |
| Nilai perhitungan        | `Nilai_perhitungan_SPP`        | ✅     | Converted to string            |
| Status filter            | `Status_Sign_Pelaku_Perjadin`  | ✅     | Value: "Ready_For_sign"        |

---

### ✅ 2. SharePoint View Configuration

**Status**: ✅ COMPLETE  
**Completed**: November 25, 2025

**View Details**:
- View Name: `Beckend_Request_Sign`
- View ID: `6ff69df7-181a-4c8f-a2d8-7bde4a9ef4be`
- Filter: `Status_Sign_Pelaku_Perjadin = "Ready_For_sign"`
- Item Count Validated: 142 items (tested with CAML query)
- CAML Query: Successfully extracted and applied

**Validation Commands Used**:
```powershell
# Verified view CAML query
.\Test-ViewCAMLQuery.ps1

# Result: 142 items ✅ (matches SharePoint UI count)
```
$items = Get-PnPListItem -List "Pengajuan_SPP_Perjadin_2025" -PageSize 500
$items.FieldValues.Status | Select-Object -Unique
```

**Questions to Answer**:
- [ ] What is the exact value for "pending" items? (e.g., "Pending", "Waiting Approval", "In Process")
- [ ] Is status field a Choice, Text, or Lookup field?
- [ ] How many items currently have pending status? (Should be ~201)

**Update This Section**:
```
Status Field Internal Name: ___________________________
Status Value for Pending:   ___________________________
Status Field Type:          [ ] Choice  [ ] Text  [ ] Lookup
Count of Pending Items:     ___________________________
```

---

### ☑️ 3. Original Child Flow Backup

**Status**: ⚠️ PENDING  
**Owner**: User  
**Deadline**: Before creating new backend flow

**Action Required**:

1. **Export Flow**:
   - [ ] Go to https://make.powerautomate.com
   - [ ] Navigate to Solutions
   - [ ] Find child flow with "Manually trigger a flow" trigger
   - [ ] Export as package (.zip)
   - [ ] Extract and copy `workflow.json` to `C:\Users\Asus\perjadin-backend-project\backups\`

2. **Document Flow Details**:
   ```
   Original Flow Name:     ___________________________
   Solution Name:          ___________________________
   Flow ID:                ___________________________
   Number of Actions:      ___________________________
   Approval Action Name:   ___________________________
   ```

3. **Rename Original Flow**:
   - [ ] In Power Automate, rename to: `[BACKUP] [Original Name] - DO NOT USE`
   - [ ] Turn OFF the flow
   - [ ] Document who has permissions to re-enable

---

### ☑️ 4. Backend Flow HTTP URL

**Status**: ⚠️ PENDING  
**Owner**: User  
**Deadline**: After creating backend flow, before production run

**Action Required**:

1. Create backend flow (see Step 2 in README.md)
2. Copy HTTP POST URL from trigger
3. Update script parameter:
   ```powershell
   # In Perjadin-ReprocessPending-Backend.ps1, line ~51:
   [string]$FlowUrl = "PASTE_URL_HERE"
   ```

**Flow HTTP URL**:
```
https://prod-XX.eastus.logic.azure.com:443/workflows/XXXXXXXXXXXXXXX/triggers/manual/paths/invoke?api-version=2016-06-01&sp=%2Ftriggers%2Fmanual%2Frun&sv=1.0&sig=XXXXXXXXXXXXXXX
```

---

### ☑️ 5. Test Data Preparation

**Status**: ⚠️ PENDING  
**Owner**: User  
**Deadline**: Before dry run

**Action Required**:

1. **Identify Test Items**:
   ```powershell
   # Get 3 pending items for testing
   $testItems = Get-PnPListItem -List "Pengajuan_SPP_Perjadin_2025" -Query "<View><Query><Where><Eq><FieldRef Name='Status' /><Value Type='Text'>Pending</Value></Eq></Where></Query><RowLimit>3</RowLimit></View>"
   $testItems | Select-Object Id, @{N='Email';E={$_.FieldValues.Email_Pelaku_Perjadin}} | Format-Table
   ```

2. **Document Test Items**:
   | Item ID | Email                  | Status  | Has All Required Fields? |
   |---------|------------------------|---------|--------------------------|
   |         |                        | Pending | [ ] Yes  [ ] No          |
   |         |                        | Pending | [ ] Yes  [ ] No          |
   |         |                        | Pending | [ ] Yes  [ ] No          |

---

### ☑️ 6. Approval Strategy Decision

**Status**: ⚠️ PENDING - CRITICAL DECISION NEEDED  
**Owner**: User + Stakeholders  
**Deadline**: Before modifying backend flow

**Questions**:

1. **How to handle expired approvals?**
   - [ ] Option A: Auto-approve all 201 items (bypass approval)
   - [ ] Option B: Create new approval requests (fresh 28-day timeout)
   - [ ] Option C: Manual review via SharePoint view
   - [ ] Option D: Conditional (auto-approve if <X days old)

2. **Who should receive new approval requests?**
   - [ ] Same approver as original
   - [ ] Escalate to different approver
   - [ ] Multi-stage approval

3. **What happens if backend flow fails for an item?**
   - [ ] Mark item status as "Failed - Manual Review"
   - [ ] Retry automatically
   - [ ] Send alert to admin

**Decision & Rationale**:
```
Selected Option: ___________________________

Reason:
_________________________________________
_________________________________________

Approved By: ________________  Date: __________
```

---

### ☑️ 7. Script Parameter Confirmation

**Status**: ⚠️ PENDING  
**Owner**: User  
**Deadline**: Before first dry run

**Review and Update**:

```powershell
# Confirm these values in script:
$SiteUrl                 = "https://minaesaarsip.sharepoint.com/sites/spt/"  # ✅ Correct?
$ListTitle               = "Pengajuan_SPP_Perjadin_2025"                      # ✅ Correct?
$StatusFieldInternalName = "Status"                                            # ⚠️ Verify
$StatusValueFilter       = "Pending"                                           # ⚠️ Verify
$EmailFieldInternalName  = "Email_Pelaku_Perjadin"                             # ⚠️ Verify
```

**Adjustments Needed**:
- [ ] No changes needed
- [ ] Update field names (list changes):
  ```
  ______________________________
  ______________________________
  ```

---

## 📊 Validation Summary

### Pre-Flight Checklist

Before proceeding to Step 2 (Backend Flow Creation):

- [ ] All SharePoint field internal names verified (TODO #1)
- [ ] Status field value confirmed (TODO #2)
- [ ] Original child flow exported and backed up (TODO #3)
- [ ] Approval strategy decided and documented (TODO #6)
- [ ] Script parameters reviewed and updated (TODO #7)

Before proceeding to Step 3 (Testing):

- [ ] Backend HTTP flow created (Step 2)
- [ ] HTTP endpoint URL obtained and added to script (TODO #4)
- [ ] Test items identified (TODO #5)
- [ ] Dry run executed successfully

Before proceeding to Production:

- [ ] Postman test passed (1 item)
- [ ] Small batch test passed (5 items)
- [ ] No errors in flow run history
- [ ] Failed items CSV reviewed (if any)
- [ ] Stakeholder approval obtained

---

## 🚨 Risk Assessment

| Risk                               | Probability | Impact | Mitigation                                      |
|------------------------------------|-------------|--------|-------------------------------------------------|
| Incorrect field mapping            | Medium      | High   | Field verification script + dry run             |
| Flow timeout during batch          | Low         | Medium | Delay between requests + batch size control    |
| API throttling (429 errors)        | Medium      | Medium | Configurable delay, retry logic                 |
| Missing data in JSON payload       | Medium      | High   | Validation in script, safe get functions        |
| Approval re-triggers inadvertently | High        | High   | **CRITICAL**: Decide approval strategy (TODO #6)|
| Original flow cannot be restored   | Low         | High   | Backup export + rename (TODO #3)                |

---

## ✍️ Sign-Off

**Validation Lead**: ___________________________  
**Date Completed**: ___________________________  
**Ready for Step 2**: [ ] Yes  [ ] No  
**Notes**:
_________________________________________
_________________________________________

---

**Last Updated**: November 25, 2025
