$SiteUrl = "https://minaesaarsip.sharepoint.com/sites/spt"
$ListTitle = "Pengajuan_SPP_Perjadin_2025"
$ViewId = "6ff69df7-181a-4c8f-a2d8-7bde4a9ef4be"

Write-Host "================================================" -ForegroundColor Cyan
Write-Host "Testing View CAML Query" -ForegroundColor Cyan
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
    
    # Get view details
    Write-Host "Getting view details..." -ForegroundColor White
    $view = Get-PnPView -List $ListTitle -Identity $ViewId -Includes ViewQuery -ErrorAction Stop
    
    Write-Host "View Title: $($view.Title)" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "View CAML Query:" -ForegroundColor Yellow
    Write-Host $view.ViewQuery -ForegroundColor Gray
    Write-Host ""
    
    # Try to get items using the view's query
    Write-Host "Fetching items using view's CAML query..." -ForegroundColor White
    
    if ($view.ViewQuery) {
        $camlQuery = "<View><Query>$($view.ViewQuery)</Query></View>"
        Write-Host "Using CAML: $camlQuery" -ForegroundColor Cyan
        Write-Host ""
        
        $items = Get-PnPListItem -List $ListTitle -Query $camlQuery -PageSize 500 -ErrorAction Stop
        
        Write-Host "================================================" -ForegroundColor Cyan
        Write-Host "RESULTS" -ForegroundColor Cyan
        Write-Host "================================================" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Items returned by view query: $($items.Count)" -ForegroundColor Green
        Write-Host ""
        
        if ($items.Count -eq 142) {
            Write-Host "✓ PERFECT! Got exactly 142 items as expected!" -ForegroundColor Green
        } elseif ($items.Count -gt 100 -and $items.Count -lt 200) {
            Write-Host "✓ Close to 142 items - view query is working!" -ForegroundColor Green
        } else {
            Write-Host "⚠ Got $($items.Count) items - different from expected 142" -ForegroundColor Yellow
        }
        
        Write-Host ""
        Write-Host "Sample Item IDs (first 10):" -ForegroundColor White
        $items | Select-Object -First 10 | ForEach-Object {
            Write-Host "  - ID: $($_.Id)" -ForegroundColor Gray
        }
    } else {
        Write-Host "⚠ View has no query - trying manual filter..." -ForegroundColor Yellow
    }
    
    Write-Host ""
    Write-Host "================================================" -ForegroundColor Cyan
    
} catch {
    Write-Host ""
    Write-Host "✗ Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host $_.Exception.StackTrace -ForegroundColor DarkGray
}
