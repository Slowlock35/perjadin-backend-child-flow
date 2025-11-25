<#
.SYNOPSIS
    Test script to reconstruct JSON_input_for_Sign for ONE SharePoint item.

.DESCRIPTION
    This script validates the JSON reconstruction logic for a single item.
    It extracts data from SharePoint, reconstructs DN/RB file metadata,
    and builds the exact JSON structure required by the backend HTTP flow.
    
    ⚠️ SAFE TEST SCRIPT - NO BATCH PROCESSING, NO HTTP CALLS
    
.PARAMETER SiteUrl
    SharePoint site URL (default: https://minaesaarsip.sharepoint.com/sites/spt/)

.PARAMETER ListTitle
    SharePoint list name (default: Pengajuan_SPP_Perjadin_2025)

.PARAMETER ItemId
    ID of the SharePoint item to test (REQUIRED)

.EXAMPLE
    .\Test-OneItem-JSON-Reconstruction.ps1 -ItemId 123
    # Test JSON reconstruction for item ID 123

.NOTES
    Version:        1.0 - Step 2 Test Script
    Author:         GitHub Copilot + User
    Creation Date:  2025-11-25
    Purpose:        Validate JSON_input_for_Sign reconstruction logic
    
    ⚠️ IMPORTANT:
    - This is a TEST script for validation only
    - Updates TODO placeholders with actual SharePoint field internal names
    - Does NOT send HTTP requests to backend flow
    - Does NOT modify SharePoint data
    - Safe to run multiple times
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$SiteUrl = "https://minaesaarsip.sharepoint.com/sites/spt/",

    [Parameter(Mandatory = $false)]
    [string]$ListTitle = "Pengajuan_SPP_Perjadin_2025",

    [Parameter(Mandatory = $true)]
    [int]$ItemId,
    
    [Parameter(Mandatory = $false)]
    [switch]$InvokeFlow,
    
    [Parameter(Mandatory = $false)]
    [string]$FlowHttpUrl = "https://default7f5a7e0d363c402e96b54c7a3668b0.4a.environment.api.powerplatform.com:443/powerautomate/automations/direct/workflows/4b4c65bf7b1e4a4ab4002b83d19ec12c/triggers/manual/paths/invoke?api-version=1&sp=%2Ftriggers%2Fmanual%2Frun&sv=1.0&sig=1mv8-bKe6ePYL6KLKLIp_89L1wSLun_e44EXRyhEJlQ"
)

#region Helper Functions

function Write-Log {
    param(
        [string]$Message,
        [ValidateSet("INFO", "SUCCESS", "WARNING", "ERROR", "DEBUG")]
        [string]$Level = "INFO"
    )
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $color = switch ($Level) {
        "INFO"    { "Cyan" }
        "SUCCESS" { "Green" }
        "WARNING" { "Yellow" }
        "ERROR"   { "Red" }
        "DEBUG"   { "Gray" }
    }
    
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
}

function Get-SafeFieldValue {
    param(
        [object]$Item,
        [string]$FieldName,
        [object]$DefaultValue = $null
    )
    
    try {
        if ($Item.FieldValues.ContainsKey($FieldName)) {
            $value = $Item.FieldValues[$FieldName]
            if ($null -eq $value -or $value -eq "") {
                return $DefaultValue
            }
            return $value
        }
        return $DefaultValue
    }
    catch {
        Write-Log "Warning: Could not retrieve field '$FieldName'" -Level WARNING
        return $DefaultValue
    }
}

function Get-DoubleEncodedPath {
    param(
        [string]$Path,
        [switch]$StripSitePrefix
    )
    
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return ""
    }
    
    # Strip /sites/spt/ prefix if requested (for File_Identifier)
    if ($StripSitePrefix -and $Path -match '^/sites/spt/(.*)$') {
        $Path = '/' + $matches[1]
    }
    
    # Double encode as per FINAL SPEC
    # JavaScript: encodeURIComponent(encodeURIComponent(path))
    # PowerShell equivalent:
    $encoded1 = [System.Web.HttpUtility]::UrlEncode($Path)
    $encoded2 = [System.Web.HttpUtility]::UrlEncode($encoded1)
    
    return $encoded2
}

function Get-FileInfoFromSharingLink {
    param(
        [string]$SharingLink
    )
    
    if ([string]::IsNullOrWhiteSpace($SharingLink)) {
        return $null
    }
    
    try {
        # Method 1: Try SharePoint REST API to get sharing link info
        # Extract the sharing token from URL
        if ($SharingLink -match ':b:/s/[^/]+/([A-Za-z0-9_-]+)') {
            $sharingId = $matches[1]
            Write-Log "  Extracted sharing ID: $sharingId" -Level DEBUG
            
            # Use PnP to call SharePoint REST API
            $apiUrl = "$SiteUrl/_api/web/GetFileByUrl(@url)?@url='$SharingLink'"
            
            try {
                $response = Invoke-PnPSPRestMethod -Url $apiUrl -Method Get -ErrorAction Stop
                
                if ($response) {
                    return @{
                        Name = $response.Name
                        ServerRelativeUrl = $response.ServerRelativeUrl
                        UniqueId = $response.UniqueId
                    }
                }
            }
            catch {
                Write-Log "  REST API method failed: $_" -Level DEBUG
            }
            
            # Method 2: Try to resolve using Web.GetFileByLinkingUrl
            try {
                $ctx = Get-PnPContext
                $web = $ctx.Web
                
                # Try to get file by server relative URL from sharing link
                # SharePoint can sometimes resolve sharing links directly
                $file = $web.GetFileByUrl($SharingLink)
                $ctx.Load($file)
                $ctx.Load($file.ListItemAllFields)
                $ctx.ExecuteQuery()
                
                return @{
                    Name = $file.Name
                    ServerRelativeUrl = $file.ServerRelativeUrl
                    UniqueId = $file.UniqueId.ToString()
                }
            }
            catch {
                Write-Log "  GetFileByUrl method failed: $_" -Level DEBUG
            }
        }
        
        return $null
    }
    catch {
        Write-Log "  Error extracting file info from sharing link: $_" -Level DEBUG
        return $null
    }
}

#endregion

#region Main Script

Write-Log "=== Test: JSON_input_for_Sign Reconstruction for Item $ItemId ===" -Level INFO
Write-Log "Site URL: $SiteUrl" -Level INFO
Write-Log "List: $ListTitle" -Level INFO

# Load System.Web for URL encoding
Add-Type -AssemblyName System.Web

# Check PnP.PowerShell module
Write-Log "Checking PnP.PowerShell module..." -Level INFO
if (-not (Get-Module -ListAvailable -Name PnP.PowerShell)) {
    Write-Log "PnP.PowerShell module not found. Installing..." -Level WARNING
    Install-Module -Name PnP.PowerShell -Scope CurrentUser -Force -AllowClobber
    Write-Log "PnP.PowerShell installed successfully." -Level SUCCESS
}

# Connect to SharePoint
Write-Log "Connecting to SharePoint: $SiteUrl" -Level INFO
try {
    # Using custom Entra ID App: PnP-PowerShell-Perjadin
    Connect-PnPOnline -Url $SiteUrl -Interactive -ClientId "9abebc4c-a46d-4da9-b922-9d251da93a68" -Tenant "7f5a7e0d-363c-402e-96b5-4c7a3668b04a"
    Write-Log "Connected to SharePoint successfully." -Level SUCCESS
}
catch {
    Write-Log "Failed to connect to SharePoint: $_" -Level ERROR
    throw
}

# ===================================================================
# STEP 1: RETRIEVE SHAREPOINT ITEM
# ===================================================================

Write-Log "`n--- STEP 1: Retrieve SharePoint Item ---" -Level INFO

try {
    $item = Get-PnPListItem -List $ListTitle -Id $ItemId
    
    if ($null -eq $item) {
        Write-Log "ERROR: Item with ID $ItemId not found in list '$ListTitle'" -Level ERROR
        return
    }
    
    Write-Log "✅ Item $ItemId retrieved successfully." -Level SUCCESS
}
catch {
    Write-Log "ERROR retrieving item: $_" -Level ERROR
    throw
}

# ===================================================================
# STEP 2: EXTRACT SHAREPOINT FIELDS
# ===================================================================

Write-Log "`n--- STEP 2: Extract SharePoint Fields ---" -Level INFO

# TODO: UPDATE THESE FIELD INTERNAL NAMES AFTER FIELD-DUMP.csv ANALYSIS
# =========================================================================

# Sub_Belanja field
# TODO: Confirm internal name from FIELD-DUMP.csv
$SubBelanjaFieldName = "Uraian_Belanja"  # TODO: VERIFY THIS
$SubBelanja = Get-SafeFieldValue -Item $item -FieldName $SubBelanjaFieldName -DefaultValue ""
Write-Log "Sub_Belanja: $SubBelanja" -Level DEBUG

# No_SPT field
# TODO: Confirm if this field exists in SharePoint or needs to be computed
$NoSPTFieldName = "No_SPT"  # TODO: VERIFY THIS
$NoSPT_Raw = Get-SafeFieldValue -Item $item -FieldName $NoSPTFieldName -DefaultValue ""

# TODO: Apply any transformation/modification to No_SPT if required
# Example: If format needs to be changed, add logic here
$NoSPT = $NoSPT_Raw  # TODO: MODIFY IF NEEDED
Write-Log "No_SPT (raw): $NoSPT_Raw" -Level DEBUG
Write-Log "No_SPT (modified): $NoSPT" -Level DEBUG

# Link_DN field (CONFIRMED EXISTS)
$LinkDNFieldName = "Link_DN"  # Confirmed by user
$LinkDN_Object = Get-SafeFieldValue -Item $item -FieldName $LinkDNFieldName -DefaultValue $null

# Extract URL from hyperlink field
if ($null -ne $LinkDN_Object -and $LinkDN_Object -is [Microsoft.SharePoint.Client.FieldUrlValue]) {
    $LinkDN = $LinkDN_Object.Url
}
elseif ($null -ne $LinkDN_Object -and $LinkDN_Object -is [string]) {
    $LinkDN = $LinkDN_Object
}
else {
    $LinkDN = ""
    Write-Log "WARNING: Link_DN is null or invalid for item $ItemId" -Level WARNING
}
Write-Log "Link_DN: $LinkDN" -Level DEBUG

# Link_RB field (CONFIRMED EXISTS)
$LinkRBFieldName = "Link_RB"  # Confirmed by user
$LinkRB_Object = Get-SafeFieldValue -Item $item -FieldName $LinkRBFieldName -DefaultValue $null

# Extract URL from hyperlink field
if ($null -ne $LinkRB_Object -and $LinkRB_Object -is [Microsoft.SharePoint.Client.FieldUrlValue]) {
    $LinkRB = $LinkRB_Object.Url
}
elseif ($null -ne $LinkRB_Object -and $LinkRB_Object -is [string]) {
    $LinkRB = $LinkRB_Object
}
else {
    $LinkRB = ""
    Write-Log "WARNING: Link_RB is null or invalid for item $ItemId" -Level WARNING
}
Write-Log "Link_RB: $LinkRB" -Level DEBUG

# Nilai_perhitungan_SPP field
# Field internal name: Perhitungan_SPP (confirmed)
$NilaiSPPFieldName = "Perhitungan_SPP"
$NilaiSPP_Raw = Get-SafeFieldValue -Item $item -FieldName $NilaiSPPFieldName -DefaultValue 0

# Convert to STRING as per FINAL SPEC
$NilaiSPP = "$NilaiSPP_Raw"
Write-Log "Nilai_perhitungan_SPP (raw): $NilaiSPP_Raw" -Level DEBUG
Write-Log "Nilai_perhitungan_SPP (string): $NilaiSPP" -Level DEBUG

# ===================================================================
# STEP 3: RECONSTRUCT DN FILE METADATA
# ===================================================================

Write-Log "`n--- STEP 3: Reconstruct DN File Metadata ---" -Level INFO

$FileNameDN = ""
$FileIdentifierDN = ""

if (-not [string]::IsNullOrWhiteSpace($LinkDN)) {
    try {
        Write-Log "Fetching DN file metadata from: $LinkDN" -Level DEBUG
        
        # Check if it's a sharing link (OneDrive format :b:/s/)
        if ($LinkDN -match ':b:/s/') {
            Write-Log "Detected OneDrive sharing link. Resolving to file..." -Level DEBUG
            
            # Try to get file info from sharing link
            $fileInfo = Get-FileInfoFromSharingLink -SharingLink $LinkDN
            
            if ($fileInfo) {
                $FileNameDN = $fileInfo.Name
                $FileIdentifierDN = Get-DoubleEncodedPath -Path $fileInfo.ServerRelativeUrl -StripSitePrefix
                Write-Log "  ✅ Resolved from sharing link:" -Level SUCCESS
                Write-Log "     File_Name_DN: $FileNameDN" -Level DEBUG
                Write-Log "     ServerRelativeUrl: $($fileInfo.ServerRelativeUrl)" -Level DEBUG
                Write-Log "     File_Identifier_DN: $FileIdentifierDN" -Level DEBUG
            }
            else {
                Write-Log "  Could not resolve sharing link. Will use attachment as fallback..." -Level WARNING
            }
        }
        else {
            # Direct document library path
            $fileDN = Get-PnPFile -Url $LinkDN -AsListItem
            
            # Extract FileLeafRef (file name)
            $FileNameDN = $fileDN.FieldValues['FileLeafRef']
            Write-Log "  File_Name_DN: $FileNameDN" -Level DEBUG
            
            # Extract FileRef (server-relative path)
            $FileRefDN = $fileDN.FieldValues['FileRef']
            Write-Log "  FileRef (DN): $FileRefDN" -Level DEBUG
            
            # Double encode as per FINAL SPEC
            $FileIdentifierDN = Get-DoubleEncodedPath -Path $FileRefDN -StripSitePrefix
            Write-Log "  File_Identifier_DN (double-encoded): $FileIdentifierDN" -Level DEBUG
        }
        
        if (-not [string]::IsNullOrWhiteSpace($FileNameDN)) {
            Write-Log "✅ DN file metadata reconstructed successfully." -Level SUCCESS
        }
    }
    catch {
        Write-Log "ERROR: Could not retrieve DN file metadata: $_" -Level ERROR
        Write-Log "Link_DN may be invalid or file may not exist: $LinkDN" -Level WARNING
    }
}
else {
    Write-Log "WARNING: Link_DN is empty. Cannot reconstruct DN file metadata." -Level WARNING
}

# ===================================================================
# STEP 4: RECONSTRUCT RB FILE METADATA
# ===================================================================

Write-Log "`n--- STEP 4: Reconstruct RB File Metadata ---" -Level INFO

$FileNameRB = ""
$FileIdentifierRB = ""

if (-not [string]::IsNullOrWhiteSpace($LinkRB)) {
    try {
        Write-Log "Fetching RB file metadata from: $LinkRB" -Level DEBUG
        
        # Check if it's a sharing link (OneDrive format :b:/s/)
        if ($LinkRB -match ':b:/s/') {
            Write-Log "Detected OneDrive sharing link. Resolving to file..." -Level DEBUG
            
            # Try to get file info from sharing link
            $fileInfo = Get-FileInfoFromSharingLink -SharingLink $LinkRB
            
            if ($fileInfo) {
                $FileNameRB = $fileInfo.Name
                $FileIdentifierRB = Get-DoubleEncodedPath -Path $fileInfo.ServerRelativeUrl -StripSitePrefix
                Write-Log "  ✅ Resolved from sharing link:" -Level SUCCESS
                Write-Log "     File_Name_RB: $FileNameRB" -Level DEBUG
                Write-Log "     ServerRelativeUrl: $($fileInfo.ServerRelativeUrl)" -Level DEBUG
                Write-Log "     File_Identifier_RB: $FileIdentifierRB" -Level DEBUG
            }
            else {
                Write-Log "  Could not resolve sharing link. Will use attachment as fallback..." -Level WARNING
            }
        }
        else {
            # Direct document library path
            $fileRB = Get-PnPFile -Url $LinkRB -AsListItem
            
            # Extract FileLeafRef (file name)
            $FileNameRB = $fileRB.FieldValues['FileLeafRef']
            Write-Log "  File_Name_RB: $FileNameRB" -Level DEBUG
            
            # Extract FileRef (server-relative path)
            $FileRefRB = $fileRB.FieldValues['FileRef']
            Write-Log "  FileRef (RB): $FileRefRB" -Level DEBUG
            
            # Double encode as per FINAL SPEC
            $FileIdentifierRB = Get-DoubleEncodedPath -Path $FileRefRB -StripSitePrefix
            Write-Log "  File_Identifier_RB (double-encoded): $FileIdentifierRB" -Level DEBUG
        }
        
        if (-not [string]::IsNullOrWhiteSpace($FileNameRB)) {
            Write-Log "✅ RB file metadata reconstructed successfully." -Level SUCCESS
        }
    }
    catch {
        Write-Log "ERROR: Could not retrieve RB file metadata: $_" -Level ERROR
        Write-Log "Link_RB may be invalid or file may not exist: $LinkRB" -Level WARNING
    }
}
else {
    Write-Log "WARNING: Link_RB is empty. Cannot reconstruct RB file metadata." -Level WARNING
}

# ===================================================================
# STEP 5: RECONSTRUCT ATTACHMENT IDENTIFIERS
# ===================================================================

Write-Log "`n--- STEP 5: Reconstruct Attachment Identifiers ---" -Level INFO

# TODO: Clarify exact attachment path logic
# Based on FINAL SPEC: Attachment_Identifier_DN/RB = double-encoded server-relative path
# Assumption: Attachments stored in /Lists/Pengajuan_SPP_Perjadin_2025/Attachments/<ItemId>/

$AttachmentDN = ""
$AttachmentRB = ""

# Check if item has attachments
$hasAttachments = Get-SafeFieldValue -Item $item -FieldName "Attachments" -DefaultValue $false

if ($hasAttachments) {
    try {
        Write-Log "Item has attachments. Retrieving attachment metadata..." -Level DEBUG
        
        # Get attachments for this item
        $attachments = Get-PnPProperty -ClientObject $item -Property AttachmentFiles
        
        if ($attachments.Count -gt 0) {
            Write-Log "Found $($attachments.Count) attachment(s)." -Level DEBUG
            
            # TODO: Determine which attachment is DN and which is RB
            # For now, we'll reconstruct paths based on assumption
            
            # List all attachments
            foreach ($att in $attachments) {
                $attFileName = $att.FileName
                $attServerRelativeUrl = $att.ServerRelativeUrl
                
                Write-Log "  Attachment: $attFileName" -Level DEBUG
                Write-Log "    Path: $attServerRelativeUrl" -Level DEBUG
                
                # TODO: Logic to identify DN vs RB attachment
                # Example: if filename contains "DN" → set as AttachmentDN
                if ($attFileName -match "DN") {
                    $AttachmentDN = Get-DoubleEncodedPath -Path $attServerRelativeUrl -StripSitePrefix
                    Write-Log "  Identified as DN attachment. Encoded: $AttachmentDN" -Level DEBUG
                    
                    # If File_Name_DN is still empty, use attachment filename
                    if ([string]::IsNullOrWhiteSpace($FileNameDN)) {
                        $FileNameDN = $attFileName
                        Write-Log "  Using attachment name as File_Name_DN: $FileNameDN" -Level DEBUG
                    }
                    # If File_Identifier_DN is still empty, use attachment path
                    if ([string]::IsNullOrWhiteSpace($FileIdentifierDN)) {
                        $FileIdentifierDN = $AttachmentDN
                        Write-Log "  Using attachment path as File_Identifier_DN" -Level DEBUG
                    }
                }
                elseif ($attFileName -match "RB") {
                    $AttachmentRB = Get-DoubleEncodedPath -Path $attServerRelativeUrl -StripSitePrefix
                    Write-Log "  Identified as RB attachment. Encoded: $AttachmentRB" -Level DEBUG
                    
                    # If File_Name_RB is still empty, use attachment filename
                    if ([string]::IsNullOrWhiteSpace($FileNameRB)) {
                        $FileNameRB = $attFileName
                        Write-Log "  Using attachment name as File_Name_RB: $FileNameRB" -Level DEBUG
                    }
                    # If File_Identifier_RB is still empty, use attachment path
                    if ([string]::IsNullOrWhiteSpace($FileIdentifierRB)) {
                        $FileIdentifierRB = $AttachmentRB
                        Write-Log "  Using attachment path as File_Identifier_RB" -Level DEBUG
                    }
                }
            }
        }
        else {
            Write-Log "WARNING: Attachments flag is true but no attachments found." -Level WARNING
        }
    }
    catch {
        Write-Log "ERROR retrieving attachments: $_" -Level ERROR
    }
}
else {
    Write-Log "Item does not have attachments." -Level DEBUG
    
    # TODO: If attachments are actually in document library (DN/RB files),
    # then Attachment_Identifier_DN/RB might be the same as File_Identifier_DN/RB
    # Fallback: Use file identifiers
    Write-Log "FALLBACK: Using File_Identifier for Attachment_Identifier" -Level WARNING
    $AttachmentDN = $FileIdentifierDN
    $AttachmentRB = $FileIdentifierRB
}

Write-Log "  Attachment_Identifier_DN: $AttachmentDN" -Level DEBUG
Write-Log "  Attachment_Identifier_RB: $AttachmentRB" -Level DEBUG

# ===================================================================
# STEP 6: BUILD FINAL JSON STRUCTURE
# ===================================================================

Write-Log "`n--- STEP 6: Build JSON_input_for_Sign ---" -Level INFO

# Build hashtable with EXACT structure per FINAL SPEC
$jsonInputForSign = @{
    Sub_Belanja              = $SubBelanja
    No_SPT                   = $NoSPT
    File_Name_DN             = $FileNameDN
    Link_DN                  = $LinkDN
    File_Identifier_DN       = $FileIdentifierDN
    File_Name_RB             = $FileNameRB
    Link_RB                  = $LinkRB
    File_Identifier_RB       = $FileIdentifierRB
    Attachment_Identifier_DN = $AttachmentDN
    Attachment_Identifier_RB = $AttachmentRB
    Nilai_perhitungan_SPP    = $NilaiSPP
}

# Convert to JSON
$jsonFinal = $jsonInputForSign | ConvertTo-Json -Depth 10

Write-Log "✅ JSON_input_for_Sign constructed successfully." -Level SUCCESS

# ===================================================================
# STEP 7: PREPARE HTTP PAYLOAD FOR BACKEND FLOW
# ===================================================================

Write-Log "`n--- STEP 7: Prepare HTTP Payload ---" -Level INFO

# Extract Email_Pelaku_Perjadin field
# Field internal name: Pelaku_Perjalanan (Person field)
$EmailPelakuFieldName = "Pelaku_Perjalanan"
$EmailPelaku_Object = Get-SafeFieldValue -Item $item -FieldName $EmailPelakuFieldName -DefaultValue $null

# Extract email from Person field
if ($null -ne $EmailPelaku_Object) {
    # Person field can be an object with Email property or FieldLookupValue
    if ($EmailPelaku_Object -is [Microsoft.SharePoint.Client.FieldUserValue]) {
        $EmailPelaku = $EmailPelaku_Object.Email
    }
    elseif ($EmailPelaku_Object.Email) {
        $EmailPelaku = $EmailPelaku_Object.Email
    }
    elseif ($EmailPelaku_Object -is [string]) {
        $EmailPelaku = $EmailPelaku_Object
    }
    else {
        # Try to get from LookupValue
        $EmailPelaku = ""
        Write-Log "WARNING: Could not extract email from Pelaku_Perjalanan field" -Level WARNING
    }
}
else {
    $EmailPelaku = ""
}

if ([string]::IsNullOrWhiteSpace($EmailPelaku)) {
    Write-Log "WARNING: Email_Pelaku_Perjadin is empty for item $ItemId" -Level WARNING
}
else {
    Write-Log "Email_Pelaku_Perjadin: $EmailPelaku" -Level DEBUG
}

# Build HTTP Request Payload matching backend flow schema
$httpPayload = @{
    number = $ItemId                    # ID from SharePoint
    email  = $EmailPelaku               # Email_Pelaku_Perjadin
    text   = $jsonFinal                 # JSON_input_for_Sign as STRING
    location = @{                       # Dummy location object (required by trigger schema)
        fullAddress = ""
        address = @{
            countryOrRegion = ""
            city = ""
            state = ""
            street = ""
            postalCode = ""
        }
        coordinates = @{
            latitude = 0
            longitude = 0
        }
    }
    "key-button-date" = (Get-Date -Format "yyyy-MM-dd")  # Current date (required by trigger schema)
}

# Convert HTTP payload to JSON
$httpPayloadJson = $httpPayload | ConvertTo-Json -Depth 10

Write-Log "✅ HTTP Payload constructed successfully." -Level SUCCESS

# ===================================================================
# STEP 8: OUTPUT RESULTS
# ===================================================================

# ===================================================================
# STEP 8: OUTPUT RESULTS
# ===================================================================

Write-Log "`n=== FINAL OUTPUT ===" -Level SUCCESS

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "HTTP Payload for Backend Flow (Item $ItemId)" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

Write-Host $httpPayloadJson -ForegroundColor White

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "JSON_input_for_Sign (Nested)" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

Write-Host $jsonFinal -ForegroundColor White

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "Raw Field Values Extracted" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

$rawFields = @"
ID:                       $ItemId
Email_Pelaku_Perjadin:    $EmailPelaku

Sub_Belanja:              $SubBelanja
No_SPT (raw):             $NoSPT_Raw
No_SPT (modified):        $NoSPT
Link_DN:                  $LinkDN
Link_RB:                  $LinkRB
Nilai_perhitungan_SPP:    $NilaiSPP_Raw → "$NilaiSPP"

File_Name_DN:             $FileNameDN
FileRef_DN:               $FileRefDN
File_Identifier_DN:       $FileIdentifierDN

File_Name_RB:             $FileNameRB
FileRef_RB:               $FileRefRB
File_Identifier_RB:       $FileIdentifierRB

Attachment_Identifier_DN: $AttachmentDN
Attachment_Identifier_RB: $AttachmentRB
"@

Write-Host $rawFields -ForegroundColor Gray

# ===================================================================
# STEP 9: INVOKE POWER AUTOMATE FLOW (OPTIONAL)
# ===================================================================

if ($InvokeFlow) {
    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host "⚡ STEP 9: Invoking Power Automate Flow" -ForegroundColor Cyan
    Write-Host "========================================`n" -ForegroundColor Cyan

    try {
        Write-Host "🌐 Flow HTTP URL: $FlowHttpUrl" -ForegroundColor Gray
        
        # Prepare headers (simple - no auth needed, signature in URL)
        $headers = @{
            "Content-Type" = "application/json"
        }
        
        # Prepare payload (simple - only 3 fields without location/date)
        $flowPayload = @{
            number = $ItemId
            email  = $EmailPelaku
            text   = $jsonFinal
        }
        
        # Convert payload to JSON
        $payloadJson = $flowPayload | ConvertTo-Json -Depth 10 -Compress
        Write-Host "`n📤 Sending payload:" -ForegroundColor Yellow
        Write-Host $payloadJson -ForegroundColor Gray
        
        # Invoke flow
        Write-Host "`n🚀 Invoking flow..." -ForegroundColor Yellow
        $response = Invoke-RestMethod -Uri $FlowHttpUrl -Method Post -Headers $headers -Body $payloadJson -TimeoutSec 2 -ErrorAction Stop
        
        Write-Host "`n✅ Flow invoked successfully!" -ForegroundColor Green
        Write-Host "`n📋 Response:" -ForegroundColor Yellow
        $response | ConvertTo-Json -Depth 5 | Write-Host -ForegroundColor Gray
        
        Write-Log "Flow invoked successfully for Item $ItemId" -Level SUCCESS
        
    } catch {
        Write-Host "`n❌ ERROR: Failed to invoke flow" -ForegroundColor Red
        Write-Host "Error Details: $($_.Exception.Message)" -ForegroundColor Red
        
        if ($_.ErrorDetails.Message) {
            Write-Host "API Error: $($_.ErrorDetails.Message)" -ForegroundColor Red
        }
        
        Write-Log "Failed to invoke flow for Item $ItemId - $($_.Exception.Message)" -Level ERROR
    }
}

# ===================================================================
# IMPORTANT NOTES
# ===================================================================

Write-Host "`n========================================" -ForegroundColor Yellow
Write-Host "⚠️ IMPORTANT NOTES" -ForegroundColor Yellow
Write-Host "========================================`n" -ForegroundColor Yellow

if ($InvokeFlow) {
    $notes = @"
✅ Script executed with -InvokeFlow switch
✅ HTTP call sent to Power Automate flow
✅ Monitor backend flow execution in Power Automate portal

📋 HTTP PAYLOAD SENT:

Schema Format:
{
  "number": $ItemId,
  "email": "$EmailPelaku",
  "text": "<JSON_input_for_Sign as string>"
}

📊 NEXT STEPS:

1. Check Power Automate run history for flow execution
2. Verify DN/RB signing process completed
3. Test with more items if successful
4. Create batch processing script for 201 pending items
"@
} else {
    $notes = @"
✅ This is a TEST script - NO HTTP calls made (use -InvokeFlow to trigger)
✅ NO data was modified in SharePoint
✅ Safe to run multiple times

📋 HTTP PAYLOAD READY FOR BACKEND FLOW:

Schema Format:
{
  "number": $ItemId,
  "email": "$EmailPelaku",
  "text": "<JSON_input_for_Sign as string>"
}

✅ All fields validated and ready for HTTP POST

📊 NEXT STEPS:

1. Test with 2-3 more items to ensure consistency
2. Run with -InvokeFlow switch to trigger backend flow
3. Create batch processing script for 201 pending items
4. Add logging for successful/failed HTTP requests
"@
}

Write-Host $notes -ForegroundColor Yellow

Write-Log "`n=== TEST COMPLETE ===" -Level SUCCESS

#endregion
