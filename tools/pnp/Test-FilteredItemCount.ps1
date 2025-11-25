$SiteUrl = "https://minaesaarsip.sharepoint.com/sites/spt"
$ListTitle = "Pengajuan_SPP_Perjadin_2025"

Write-Host "================================================" -ForegroundColor Cyan
Write-Host "Testing Filtered Item Count" -ForegroundColor Cyan
Write-Host "================================================" -ForegroundColor Cyan
Write-Host ""

try {
    # Check connection
    try {
        $conn = Get-PnPConnection -ErrorAction Stop
        Write-Host "✓ Connected to: $($conn.Url)" -ForegroundColor Green
    } catch {
        Write-Host "Connecting to SharePoint..." -ForegroundColor White
        Connect-PnPOnline -Url $SiteUrl -Interactive -ClientId "9abebc4c-a46d-4da9-b922-9d251da93a68" -Tenant "7f5a7e0d-363c-402e-96b5-4c7a3668b04a" -ErrorAction Stop
        Write-Host "✓ Connected successfully" -ForegroundColor Green
    }
    Write-Host ""
    
    Write-Host "Fetching items with Status_DN_RB field..." -ForegroundColor White
    $allItems = Get-PnPListItem -List $ListTitle -PageSize 500 -Fields "ID","Status_DN_RB" -ErrorAction Stop
    
    Write-Host "Filtering items where Status_DN_RB = 'Pending Sign'..." -ForegroundColor White
    $pendingItems = $allItems | Where-Object { $_["Status_DN_RB"] -eq "Pending Sign" }
    
    Write-Host ""
    Write-Host "================================================" -ForegroundColor Cyan
    Write-Host "RESULTS" -ForegroundColor Cyan
    Write-Host "================================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Total items in list: $($allItems.Count)" -ForegroundColor Yellow
    Write-Host "Items with Status_DN_RB='Pending Sign': $($pendingItems.Count)" -ForegroundColor Green
    Write-Host ""
    
    if ($pendingItems.Count -gt 0) {
        Write-Host "Sample Item IDs (first 10 pending items):" -ForegroundColor White
        $pendingItems | Select-Object -First 10 | ForEach-Object {
            Write-Host "  - ID: $($_.Id)" -ForegroundColor Gray
        }
    }
    
    Write-Host ""
    Write-Host "================================================" -ForegroundColor Cyan
    Write-Host "✓ This is the exact count that Batch-Process script will process" -ForegroundColor Green
    Write-Host "================================================" -ForegroundColor Cyan
    
} catch {
    Write-Host ""
    Write-Host "✗ Error: $($_.Exception.Message)" -ForegroundColor Red
}
