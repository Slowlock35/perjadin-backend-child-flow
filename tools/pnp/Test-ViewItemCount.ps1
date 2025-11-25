param(
    [Parameter(Mandatory=$true)]
    [string]$ViewId
)

$SiteUrl = "https://minaesaarsip.sharepoint.com/sites/spt"
$ListTitle = "Pengajuan_SPP_Perjadin_2025"

Write-Host "================================================" -ForegroundColor Cyan
Write-Host "Testing View Item Count" -ForegroundColor Cyan
Write-Host "================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Site URL: $SiteUrl" -ForegroundColor Yellow
Write-Host "List: $ListTitle" -ForegroundColor Yellow
Write-Host "View ID: $ViewId" -ForegroundColor Yellow
Write-Host ""

try {
    # Check if already connected
    Write-Host "Checking PnP connection..." -ForegroundColor White
    try {
        $conn = Get-PnPConnection -ErrorAction Stop
        Write-Host "✓ Already connected to: $($conn.Url)" -ForegroundColor Green
    } catch {
        Write-Host "Not connected. Please connect first using:" -ForegroundColor Yellow
        Write-Host "  Connect-PnPOnline -Url $SiteUrl -Interactive" -ForegroundColor Yellow
        Write-Host ""
        Write-Host "Attempting to connect now..." -ForegroundColor White
        Connect-PnPOnline -Url $SiteUrl -Interactive -ClientId "9abebc4c-a46d-4da9-b922-9d251da93a68" -Tenant "7f5a7e0d-363c-402e-96b5-4c7a3668b04a" -ErrorAction Stop
        Write-Host "✓ Connected successfully" -ForegroundColor Green
    }
    Write-Host ""
    
    # Get view information
    Write-Host "Getting view information..." -ForegroundColor White
    $view = Get-PnPView -List $ListTitle -Identity $ViewId -ErrorAction Stop
    Write-Host "✓ View found: $($view.Title)" -ForegroundColor Green
    Write-Host ""
    
    # Get all items from list
    Write-Host "Querying ALL items from list (no filter)..." -ForegroundColor White
    $allItems = Get-PnPListItem -List $ListTitle -PageSize 2000 -ErrorAction Stop
    
    Write-Host ""
    Write-Host "================================================" -ForegroundColor Cyan
    Write-Host "RESULTS" -ForegroundColor Cyan
    Write-Host "================================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Total items in list (unfiltered): $($allItems.Count)" -ForegroundColor Yellow
    Write-Host ""
    
    Write-Host "NOTE: PnP Get-PnPListItem does NOT apply view filters automatically." -ForegroundColor Magenta
    Write-Host "The view filter only works in SharePoint UI, not in API queries." -ForegroundColor Magenta
    Write-Host ""
    Write-Host "To get ONLY the 142 items from the view, we need to:" -ForegroundColor Cyan
    Write-Host "  1. Extract the view's CAML query filter" -ForegroundColor White
    Write-Host "  2. Apply it manually in Get-PnPListItem" -ForegroundColor White
    Write-Host ""
    
    if ($allItems.Count -gt 1000) {
        Write-Host "⚠ List has $($allItems.Count) total items" -ForegroundColor Red
        Write-Host "  View filter is NOT being applied by Get-PnPListItem" -ForegroundColor Red
        Write-Host "  We need to manually filter for Status_DN_RB = 'Pending Sign'" -ForegroundColor Yellow
    }
    
    Write-Host ""
    Write-Host "Sample Item IDs (first 10):" -ForegroundColor White
    $allItems | Select-Object -First 10 | ForEach-Object {
        Write-Host "  - ID: $($_.Id)" -ForegroundColor Gray
    }
    
    Write-Host ""
    Write-Host "================================================" -ForegroundColor Cyan
    
} catch {
    Write-Host ""
    Write-Host "✗ Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host ""
} finally {
    Disconnect-PnPOnline -ErrorAction SilentlyContinue
}
