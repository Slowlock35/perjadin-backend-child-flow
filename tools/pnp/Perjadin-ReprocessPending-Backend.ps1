<#
.SYNOPSIS
    Batch reprocess 201 pending items dari SharePoint ke HTTP-triggered backend flow.

.DESCRIPTION
    Script ini mengambil semua pending items dari SharePoint list Pengajuan_SPP_Perjadin_2025,
    membuat JSON payload yang sesuai dengan child flow original (JSON_input_for_Sign),
    dan mengirimkannya ke backend HTTP-triggered Power Automate flow.

.PARAMETER SiteUrl
    URL SharePoint site (default: https://minaesaarsip.sharepoint.com/sites/spt/)

.PARAMETER ListTitle
    Nama SharePoint list (default: Pengajuan_SPP_Perjadin_2025)

.PARAMETER FlowUrl
    HTTP endpoint URL dari backend flow yang baru dibuat.
    TODO: Update setelah flow dibuat dan mendapatkan HTTP POST URL.

.PARAMETER StatusFieldInternalName
    Internal name field yang menandakan status item.
    TODO: Confirm dengan Get-PnPField -List "Pengajuan_SPP_Perjadin_2025"

.PARAMETER StatusValueFilter
    Nilai status untuk filter pending items (default: "Pending" atau "Waiting Approval")
    TODO: Confirm nilai exact dari status field.

.PARAMETER DryRun
    Jika true, hanya simulate tanpa kirim request ke flow (default: $true)

.PARAMETER BatchSize
    Jumlah items per batch execution (default: 10)

.PARAMETER DelayBetweenRequests
    Delay dalam seconds antara setiap HTTP request (default: 2)

.EXAMPLE
    .\Perjadin-ReprocessPending-Backend.ps1 -DryRun $true
    # Test run, tidak mengirim request, hanya menampilkan payload

.EXAMPLE
    .\Perjadin-ReprocessPending-Backend.ps1 -DryRun $false -BatchSize 5
    # Execute dengan 5 items per batch

.NOTES
    Version:        1.0 - Step 1 Scaffolding
    Author:         GitHub Copilot + User
    Creation Date:  2025-11-25
    Purpose:        Batch trigger backend HTTP flow untuk 201 pending perjadin items
    
    IMPORTANT:
    - This is Step 1 skeleton only
    - DO NOT execute without validating TODOs
    - Confirm all field internal names first
    - Get Flow URL before production run
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$SiteUrl = "https://minaesaarsip.sharepoint.com/sites/spt/",

    [Parameter(Mandatory = $false)]
    [string]$ListTitle = "Pengajuan_SPP_Perjadin_2025",

    [Parameter(Mandatory = $false)]
    [string]$FlowUrl = "", # TODO: ADD FLOW URL HERE AFTER CREATING BACKEND FLOW

    [Parameter(Mandatory = $false)]
    [string]$StatusFieldInternalName = "Status", # TODO: CONFIRM INTERNAL NAME

    [Parameter(Mandatory = $false)]
    [string]$StatusValueFilter = "Pending", # TODO: CONFIRM EXACT VALUE

    [Parameter(Mandatory = $false)]
    [string]$EmailFieldInternalName = "Email_Pelaku_Perjadin", # TODO: CONFIRM

    [Parameter(Mandatory = $false)]
    [bool]$DryRun = $true,

    [Parameter(Mandatory = $false)]
    [int]$BatchSize = 10,

    [Parameter(Mandatory = $false)]
    [int]$DelayBetweenRequests = 2
)

#region Helper Functions

function Write-Log {
    param(
        [string]$Message,
        [ValidateSet("INFO", "SUCCESS", "WARNING", "ERROR")]
        [string]$Level = "INFO"
    )
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $color = switch ($Level) {
        "INFO"    { "Cyan" }
        "SUCCESS" { "Green" }
        "WARNING" { "Yellow" }
        "ERROR"   { "Red" }
    }
    
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
}

function Test-PnPConnection {
    try {
        $ctx = Get-PnPContext
        if ($null -eq $ctx) {
            return $false
        }
        return $true
    }
    catch {
        return $false
    }
}

function Get-SafeFieldValue {
    param(
        [object]$Item,
        [string]$FieldName,
        [object]$DefaultValue = $null
    )
    
    try {
        if ($Item.FieldValues.ContainsKey($FieldName)) {
            $value = $Item[$FieldName]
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

#endregion

#region Main Script

Write-Log "=== Perjadin Backend Batch Processor - Step 1 Skeleton ===" -Level INFO
Write-Log "Site URL: $SiteUrl" -Level INFO
Write-Log "List: $ListTitle" -Level INFO
Write-Log "Dry Run Mode: $DryRun" -Level WARNING

# Validate Flow URL
if ([string]::IsNullOrWhiteSpace($FlowUrl)) {
    Write-Log "ERROR: Flow URL is not set. Please update -FlowUrl parameter." -Level ERROR
    Write-Log "TODO: Create backend HTTP-triggered flow first, then copy the HTTP POST URL here." -Level ERROR
    if (-not $DryRun) {
        throw "Cannot proceed without Flow URL in production mode."
    }
}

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
    if (-not (Test-PnPConnection)) {
        Connect-PnPOnline -Url $SiteUrl -Interactive
        Write-Log "Connected to SharePoint successfully." -Level SUCCESS
    }
    else {
        Write-Log "Already connected to SharePoint." -Level INFO
    }
}
catch {
    Write-Log "Failed to connect to SharePoint: $_" -Level ERROR
    throw
}

# TODO: Uncomment below to verify field internal names
# Write-Log "Fetching list fields for verification..." -Level INFO
# $fields = Get-PnPField -List $ListTitle
# $fields | Select-Object InternalName, Title, TypeAsString | Format-Table
# Read-Host "Press Enter to continue after verifying field names..."

# Retrieve pending items
Write-Log "Retrieving pending items with status: $StatusValueFilter" -Level INFO

try {
    # TODO: Adjust CAML query based on actual status field type (Choice, Text, etc.)
    $camlQuery = @"
<View>
    <Query>
        <Where>
            <Eq>
                <FieldRef Name='$StatusFieldInternalName' />
                <Value Type='Text'>$StatusValueFilter</Value>
            </Eq>
        </Where>
    </Query>
    <RowLimit>500</RowLimit>
</View>
"@

    $items = Get-PnPListItem -List $ListTitle -Query $camlQuery
    
    Write-Log "Found $($items.Count) pending items." -Level SUCCESS
    
    if ($items.Count -eq 0) {
        Write-Log "No pending items to process. Exiting." -Level WARNING
        return
    }

}
catch {
    Write-Log "Failed to retrieve items: $_" -Level ERROR
    throw
}

# Process items in batches
$totalItems = $items.Count
$processedCount = 0
$successCount = 0
$failedCount = 0
$failedItems = @()

Write-Log "Starting batch processing ($BatchSize items per batch)..." -Level INFO

foreach ($item in $items) {
    $processedCount++
    $itemId = $item.Id
    
    Write-Log "[$processedCount/$totalItems] Processing Item ID: $itemId" -Level INFO
    
    try {
        # Extract email
        $email = Get-SafeFieldValue -Item $item -FieldName $EmailFieldInternalName -DefaultValue ""
        
        if ([string]::IsNullOrWhiteSpace($email)) {
            Write-Log "WARNING: Item $itemId has no email. Skipping." -Level WARNING
            $failedCount++
            $failedItems += @{
                ItemId = $itemId
                Reason = "Missing Email_Pelaku_Perjadin"
            }
            continue
        }
        
        # ===================================================================
        # TODO: CONFIRM ALL FIELD INTERNAL NAMES BELOW
        # Use Get-PnPField -List "Pengajuan_SPP_Perjadin_2025" to verify
        # ===================================================================
        
        # Compose JSON_input_for_Sign (matching original child flow structure)
        $jsonInputForSign = @{
            Sub_Belanja               = Get-SafeFieldValue -Item $item -FieldName "Uraian_Belanja" -DefaultValue ""
            No_SPT                    = Get-SafeFieldValue -Item $item -FieldName "No_SPT" -DefaultValue ""
            File_Name_DN              = Get-SafeFieldValue -Item $item -FieldName "File_Name_DN" -DefaultValue ""
            Link_DN                   = Get-SafeFieldValue -Item $item -FieldName "Link_DN" -DefaultValue ""
            File_Identifier_DN        = Get-SafeFieldValue -Item $item -FieldName "File_Identifier_DN" -DefaultValue ""
            File_Name_RB              = Get-SafeFieldValue -Item $item -FieldName "File_Name_RB" -DefaultValue ""
            Link_RB                   = Get-SafeFieldValue -Item $item -FieldName "Link_RB" -DefaultValue ""
            File_Identifier_RB        = Get-SafeFieldValue -Item $item -FieldName "File_Identifier_RB" -DefaultValue ""
            Attachment_Identifier_DN  = Get-SafeFieldValue -Item $item -FieldName "Attachment_Identifier_DN" -DefaultValue ""
            Attachment_Identifier_RB  = Get-SafeFieldValue -Item $item -FieldName "Attachment_Identifier_RB" -DefaultValue ""
            Nilai_perhitungan_SPP     = [int](Get-SafeFieldValue -Item $item -FieldName "Nilai_perhitungan_SPP" -DefaultValue 0)
        }
        
        # Build final HTTP request payload
        $payload = @{
            ID                     = $itemId
            Email_Pelaku_Perjadin  = $email
            JSON_input_for_Sign    = $jsonInputForSign
        }
        
        $payloadJson = $payload | ConvertTo-Json -Depth 10 -Compress
        
        # Display payload for dry run
        if ($DryRun) {
            Write-Log "DRY RUN - Payload for Item $itemId`:" -Level INFO
            $payload | ConvertTo-Json -Depth 10 | Write-Host -ForegroundColor Gray
        }
        else {
            # ===================================================================
            # PRODUCTION: Send HTTP POST to backend flow
            # ===================================================================
            Write-Log "Sending HTTP POST to backend flow for Item $itemId..." -Level INFO
            
            $headers = @{
                "Content-Type" = "application/json"
            }
            
            # TODO: UNCOMMENT AND TEST AFTER BACKEND FLOW IS CREATED
            <#
            try {
                $response = Invoke-RestMethod `
                    -Uri $FlowUrl `
                    -Method Post `
                    -Headers $headers `
                    -Body $payloadJson `
                    -TimeoutSec 300
                
                Write-Log "SUCCESS: Item $itemId processed. Response: $($response | ConvertTo-Json -Compress)" -Level SUCCESS
                $successCount++
            }
            catch {
                Write-Log "FAILED: Item $itemId - Error: $_" -Level ERROR
                $failedCount++
                $failedItems += @{
                    ItemId = $itemId
                    Reason = $_.Exception.Message
                }
            }
            #>
            
            # Temporary placeholder for Step 1
            Write-Log "SKIPPED: HTTP call is commented out (Step 1 skeleton only)" -Level WARNING
            $successCount++ # Mock success
        }
        
        # Delay between requests to avoid throttling
        if ($processedCount % $BatchSize -eq 0) {
            Write-Log "Batch completed. Waiting $DelayBetweenRequests seconds before next batch..." -Level INFO
            Start-Sleep -Seconds $DelayBetweenRequests
        }
        
    }
    catch {
        Write-Log "ERROR processing Item $itemId`: $_" -Level ERROR
        $failedCount++
        $failedItems += @{
            ItemId = $itemId
            Reason = $_.Exception.Message
        }
    }
}

# Summary
Write-Log "`n=== PROCESSING SUMMARY ===" -Level INFO
Write-Log "Total Items: $totalItems" -Level INFO
Write-Log "Processed: $processedCount" -Level INFO
Write-Log "Success: $successCount" -Level SUCCESS
Write-Log "Failed: $failedCount" -Level ERROR

if ($failedCount -gt 0) {
    Write-Log "`nFailed Items:" -Level ERROR
    $failedItems | ForEach-Object {
        Write-Log "  - Item ID $($_.ItemId): $($_.Reason)" -Level ERROR
    }
    
    # Export failed items to CSV
    $failedCsvPath = ".\perjadin-failed-items-$(Get-Date -Format 'yyyyMMdd-HHmmss').csv"
    $failedItems | Export-Csv -Path $failedCsvPath -NoTypeInformation
    Write-Log "Failed items exported to: $failedCsvPath" -Level INFO
}

Write-Log "`n=== SCRIPT COMPLETED ===" -Level SUCCESS

#endregion
