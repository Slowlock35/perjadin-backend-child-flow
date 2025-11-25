<#
.SYNOPSIS
    Batch process 201 pending items with throttling control

.DESCRIPTION
    Process pending Perjadin items through backend flow with:
    - Configurable batch size and delays
    - Retry logic for failed items  
    - Progress tracking and logging
    - CSV export of failed items

.PARAMETER BatchSize
    Items per batch (default: 10, recommended: 10-20)

.PARAMETER DelayBetweenItems
    Seconds between items (default: 5)

.PARAMETER DelayBetweenBatches  
    Seconds between batches (default: 30)

.PARAMETER MaxRetries
    Retry attempts for failed items (default: 3)

.PARAMETER ItemIds
    Specific item IDs to process (optional, will query pending items if not provided)

.EXAMPLE
    # Process all pending items with default settings
    .\Batch-Process-201Items.ps1

.EXAMPLE
    # Custom throttling: 15 items/batch, 3sec delay, 45sec between batches
    .\Batch-Process-201Items.ps1 -BatchSize 15 -DelayBetweenItems 3 -DelayBetweenBatches 45

.EXAMPLE
    # Process specific items only
    .\Batch-Process-201Items.ps1 -ItemIds 1517,1518,1519

.NOTES
    Author: AI Assistant
    Date: 2025-11-25
    Requires: Test-OneItem-JSON-Reconstruction.ps1 in same directory
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$SiteUrl = "https://minaesaarsip.sharepoint.com/sites/spt/",

    [Parameter(Mandatory = $false)]
    [string]$ListTitle = "Pengajuan_SPP_Perjadin_2025",

    [Parameter(Mandatory = $false)]
    [int[]]$ItemIds,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 50)]
    [int]$BatchSize = 10,

    [Parameter(Mandatory = $false)]
    [ValidateRange(0, 60)]
    [int]$DelayBetweenItems = 0,

    [Parameter(Mandatory = $false)]
    [ValidateRange(5, 300)]
    [int]$DelayBetweenBatches = 10,

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 5)]
    [int]$MaxRetries = 3
)

#region Helper Functions

function Write-BatchLog {
    param(
        [string]$Message,
        [ValidateSet('INFO', 'SUCCESS', 'WARNING', 'ERROR', 'DEBUG')]
        [string]$Level = 'INFO'
    )
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $color = switch ($Level) {
        'SUCCESS' { 'Green' }
        'WARNING' { 'Yellow' }
        'ERROR'   { 'Red' }
        'DEBUG'   { 'Gray' }
        default   { 'White' }
    }
    
    $logMessage = "[$timestamp] [$Level] $Message"
    Write-Host $logMessage -ForegroundColor $color
    
    # Log to file
    $logFile = Join-Path $PSScriptRoot "batch-process-$(Get-Date -Format 'yyyyMMdd').log"
    Add-Content -Path $logFile -Value $logMessage -ErrorAction SilentlyContinue
}

function Test-Prerequisites {
    # Check if single item script exists
    $singleItemScript = Join-Path $PSScriptRoot "Test-OneItem-JSON-Reconstruction.ps1"
    if (-not (Test-Path $singleItemScript)) {
        Write-BatchLog "Required script not found: $singleItemScript" -Level ERROR
        return $false
    }
    
    # Check PnP.PowerShell module
    if (-not (Get-Module -ListAvailable -Name PnP.PowerShell)) {
        Write-BatchLog "PnP.PowerShell module not installed" -Level ERROR
        return $false
    }
    
    return $true
}

function Get-PendingItems {
    param([string]$SiteUrl, [string]$ListTitle)
    
    Write-BatchLog "Querying items from Beckend_Request_Sign view..." -Level INFO
    
    try {
        # Connect if not already connected
        try {
            Get-PnPConnection -ErrorAction Stop | Out-Null
        } catch {
            Write-BatchLog "Connecting to SharePoint..." -Level INFO
            Connect-PnPOnline -Url $SiteUrl -Interactive -ClientId "9abebc4c-a46d-4da9-b922-9d251da93a68" -Tenant "7f5a7e0d-363c-402e-96b5-4c7a3668b04a" -ErrorAction Stop
        }
        
        # Use CAML query from Beckend_Request_Sign view
        # View ID: 6ff69df7-181a-4c8f-a2d8-7bde4a9ef4be
        # Filter: Status_Sign_Pelaku_Perjadin = "Ready_For_sign"
        # View URL: https://minaesaarsip.sharepoint.com/sites/spt/Lists/Pengajuan_SPP_Perjadin_2025/Beckend_Request_Sign.aspx?viewid=6ff69df7%2D181a%2D4c8f%2Da2d8%2D7bde4a9ef4be
        
        Write-BatchLog "Using view's CAML query for Status_Sign_Pelaku_Perjadin='Ready_For_sign'..." -Level DEBUG
        
        $camlQuery = "<View><Query><OrderBy><FieldRef Name='Modified' /></OrderBy><Where><Eq><FieldRef Name='Status_Sign_Pelaku_Perjadin' /><Value Type='Text'>Ready_For_sign</Value></Eq></Where></Query></View>"
        
        $items = Get-PnPListItem -List $ListTitle -Query $camlQuery -PageSize 500 -ErrorAction Stop
        
        $itemIds = $items | ForEach-Object { $_.Id }
        
        Write-BatchLog "Found $($itemIds.Count) items in Beckend_Request_Sign view" -Level SUCCESS
        
        return $itemIds
        
    } catch {
        Write-BatchLog "Failed to query items: $($_.Exception.Message)" -Level ERROR
        return @()
    }
}

function Invoke-ItemProcessing {
    param([int]$ItemId, [int]$AttemptNumber = 1)
    
    try {
        $scriptPath = Join-Path $PSScriptRoot "Test-OneItem-JSON-Reconstruction.ps1"
        
        # Capture both output and error
        $output = & $scriptPath -ItemId $ItemId -InvokeFlow 2>&1
        
        # Check if script executed successfully (no throw)
        if ($LASTEXITCODE -eq 0 -or $null -eq $LASTEXITCODE) {
            # Check output for error indicators
            $outputText = $output | Out-String
            if ($outputText -match "ERROR:|Failed to invoke flow|Response status code does not indicate success") {
                # Extract error message
                if ($outputText -match "Error Details: (.+)") {
                    $errorMsg = $matches[1]
                } else {
                    $errorMsg = "Flow invocation failed (check logs)"
                }
                
                return @{
                    Success = $false
                    Error = $errorMsg
                }
            } else {
                return @{
                    Success = $true
                    Error = $null
                }
            }
        } else {
            return @{
                Success = $false
                Error = "Script execution failed with exit code $LASTEXITCODE"
            }
        }
        
    } catch {
        return @{
            Success = $false
            Error = $_.Exception.Message
        }
    }
}

#endregion

#region Main Execution

Write-BatchLog "`n╔════════════════════════════════════════════════════════════╗" -Level SUCCESS
Write-BatchLog "║   BATCH PROCESS PENDING PERJADIN ITEMS                    ║" -Level SUCCESS
Write-BatchLog "╚════════════════════════════════════════════════════════════╝`n" -Level SUCCESS

Write-BatchLog "Configuration:" -Level INFO
Write-BatchLog "  Site: $SiteUrl" -Level INFO
Write-BatchLog "  List: $ListTitle" -Level INFO
Write-BatchLog "  Batch Size: $BatchSize items" -Level INFO
Write-BatchLog "  Delay between items: $DelayBetweenItems sec" -Level INFO
Write-BatchLog "  Delay between batches: $DelayBetweenBatches sec" -Level INFO
Write-BatchLog "  Max retries: $MaxRetries" -Level INFO

# Prerequisites check
Write-BatchLog "`nChecking prerequisites..." -Level INFO
if (-not (Test-Prerequisites)) {
    Write-BatchLog "Prerequisites check failed. Exiting." -Level ERROR
    exit 1
}
Write-BatchLog "Prerequisites OK" -Level SUCCESS

# Get items to process
if (-not $ItemIds -or $ItemIds.Count -eq 0) {
    $ItemIds = Get-PendingItems -SiteUrl $SiteUrl -ListTitle $ListTitle
    
    if ($ItemIds.Count -eq 0) {
        Write-BatchLog "No pending items found. Exiting." -Level WARNING
        exit 0
    }
}

$totalItems = $ItemIds.Count
Write-BatchLog "`nTotal items to process: $totalItems" -Level INFO

# Confirmation prompt
Write-Host "`n⚠️  About to process $totalItems items" -ForegroundColor Yellow
Write-Host "   This will trigger $totalItems backend flow runs" -ForegroundColor Yellow
Write-Host "   Estimated time: $([Math]::Round(($totalItems * $DelayBetweenItems + ($totalItems / $BatchSize) * $DelayBetweenBatches) / 60, 1)) minutes`n" -ForegroundColor Yellow

$confirmation = Read-Host "Continue? (yes/no)"
if ($confirmation -ne 'yes') {
    Write-BatchLog "Operation cancelled by user" -Level WARNING
    exit 0
}

# Split into batches
$batches = @()
for ($i = 0; $i -lt $ItemIds.Count; $i += $BatchSize) {
    $end = [Math]::Min($i + $BatchSize - 1, $ItemIds.Count - 1)
    $batches += ,@($ItemIds[$i..$end])
}

Write-BatchLog "`nProcessing in $($batches.Count) batches..." -Level INFO

# Tracking
$successCount = 0
$failedItems = @()
$startTime = Get-Date

# Process batches
for ($batchIndex = 0; $batchIndex -lt $batches.Count; $batchIndex++) {
    $batch = $batches[$batchIndex]
    $batchNumber = $batchIndex + 1
    
    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host "🔄 BATCH $batchNumber/$($batches.Count) - Processing $($batch.Count) items" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-BatchLog "`n========================================" -Level INFO
    Write-BatchLog "BATCH $batchNumber/$($batches.Count) - Processing $($batch.Count) items" -Level INFO
    Write-BatchLog "========================================" -Level INFO
    
    foreach ($itemId in $batch) {
        $itemNumber = $successCount + $failedItems.Count + 1
        $progress = [Math]::Round(($itemNumber / $totalItems) * 100, 1)
        
        Write-Host "[$itemNumber/$totalItems - $progress%] 🚀 Processing Item $itemId..." -ForegroundColor Yellow -NoNewline
        Write-BatchLog "`n[$itemNumber/$totalItems - $progress%] Processing Item $itemId" -Level INFO
        
        # Retry logic
        $success = $false
        $lastError = $null
        
        for ($attempt = 1; $attempt -le $MaxRetries; $attempt++) {
            if ($attempt -gt 1) {
                Write-BatchLog "  Retry $attempt/$MaxRetries" -Level WARNING
                Start-Sleep -Seconds 3
            }
            
            $result = Invoke-ItemProcessing -ItemId $itemId -AttemptNumber $attempt
            
            if ($result.Success) {
                $success = $true
                break
            } else {
                $lastError = $result.Error
                Write-BatchLog "  Attempt $attempt failed: $lastError" -Level WARNING
            }
        }
        
        if ($success) {
            $successCount++
            Write-Host " ✅" -ForegroundColor Green
            Write-BatchLog "  ✅ Item $itemId completed" -Level SUCCESS
        } else {
            $failedItems += @{
                ItemId = $itemId
                Error = $lastError
                Batch = $batchNumber
            }
            Write-Host " ❌" -ForegroundColor Red
            Write-BatchLog "  ❌ Item $itemId failed after $MaxRetries attempts" -Level ERROR
        }
    }
    
    # Delay between batches (except last)
    if ($batchIndex -lt $batches.Count - 1) {
        Write-Host "`n⏸️  Batch $batchNumber complete. Cooling down for $DelayBetweenBatches sec..." -ForegroundColor Magenta
        Write-BatchLog "`n⏸️  Batch $batchNumber complete. Cooling down for $DelayBetweenBatches sec..." -Level INFO
        Start-Sleep -Seconds $DelayBetweenBatches
    }
}

#endregion

#region Summary Report

$endTime = Get-Date
$duration = $endTime - $startTime

Write-BatchLog "`n╔════════════════════════════════════════════════════════════╗" -Level SUCCESS
Write-BatchLog "║   BATCH PROCESSING COMPLETE                               ║" -Level SUCCESS
Write-BatchLog "╚════════════════════════════════════════════════════════════╝`n" -Level SUCCESS

Write-BatchLog "Summary:" -Level INFO
Write-BatchLog "  Total items: $totalItems" -Level INFO
Write-BatchLog "  ✅ Successful: $successCount" -Level SUCCESS
Write-BatchLog "  ❌ Failed: $($failedItems.Count)" -Level $(if ($failedItems.Count -gt 0) { 'ERROR' } else { 'INFO' })
Write-BatchLog "  ⏱️  Duration: $($duration.ToString('hh\:mm\:ss'))" -Level INFO

if ($failedItems.Count -gt 0) {
    Write-BatchLog "`nFailed Items:" -Level ERROR
    foreach ($failed in $failedItems) {
        Write-BatchLog "  Item $($failed.ItemId) (Batch $($failed.Batch)): $($failed.Error)" -Level ERROR
    }
    
    # Export to CSV
    $csvPath = Join-Path $PSScriptRoot "failed-items-$(Get-Date -Format 'yyyyMMdd-HHmmss').csv"
    $failedItems | ForEach-Object { [PSCustomObject]$_ } | Export-Csv -Path $csvPath -NoTypeInformation
    Write-BatchLog "`n📄 Failed items exported: $csvPath" -Level INFO
    Write-BatchLog "   Run again with: -ItemIds $($failedItems.ItemId -join ',')" -Level INFO
}

$logFile = Join-Path $PSScriptRoot "batch-process-$(Get-Date -Format 'yyyyMMdd').log"
Write-BatchLog "`n📋 Full log: $logFile" -Level INFO

Write-BatchLog "`n✨ Process complete!" -Level SUCCESS

#endregion
