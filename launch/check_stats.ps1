# SoundForge EQ — Zero-Budget Free Analytics Checker
# Fetches live public GitHub Releases download counts, repo stats, and latest build metadata.
# Run anytime: pwsh -File ".\launch\check_stats.ps1"

$repo = "Tausifonly001/SoundForge_EQ-Advance-audio-tools-with-AI"
$headers = @{ "User-Agent" = "SoundForge-Launch-Analytics" }

Write-Host "=== SoundForge EQ Live Distribution Stats ===" -ForegroundColor Cyan
Write-Host "Checked at: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')"

try {
    $repoInfo = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo" -Headers $headers
    Write-Host "`n[GitHub Repository]" -ForegroundColor Yellow
    Write-Host "  Stars       : $($repoInfo.stargazers_count)"
    Write-Host "  Forks       : $($repoInfo.forks_count)"
    Write-Host "  Watchers    : $($repoInfo.subscribers_count)"
    Write-Host "  Open Issues : $($repoInfo.open_issues_count)"
    Write-Host "  Topics      : $($repoInfo.topics -join ', ')"
} catch {
    Write-Warning "Failed to query repo info: $_"
}

try {
    $releases = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases" -Headers $headers
    $totalDownloads = 0
    Write-Host "`n[GitHub Releases Downloads]" -ForegroundColor Yellow
    foreach ($rel in $releases) {
        Write-Host "  Tag: $($rel.tag_name) | Published: $($rel.published_at)"
        foreach ($asset in $rel.assets) {
            if ($asset.name -like "*.apk") {
                $totalDownloads += [int64]$asset.download_count
            }
            $sizeMb = [math]::Round($asset.size / 1MB, 2)
            Write-Host ("    - {0,-38} {1,6} MB  downloads={2}" -f $asset.name, $sizeMb, $asset.download_count)
        }
    }
    Write-Host "`n  Total APK Downloads (GitHub Releases): $totalDownloads" -ForegroundColor Green
} catch {
    Write-Warning "Failed to query releases: $_"
}

Write-Host "`n[Other Free Store Consoles — Check Manually Weekly]" -ForegroundColor Yellow
Write-Host "  Samsung Galaxy Store : https://seller.samsungapps.com"
Write-Host "  Indus Appstore       : https://developer.phonepeappstore.com"
Write-Host "  Uptodown Developers  : https://en.uptodown.com/developers"
Write-Host "  APKPure Developers   : https://developer.apkpure.com"
Write-Host "  itch.io Analytics    : https://itch.io/dashboard"
Write-Host "  Cloudflare Analytics : https://dash.cloudflare.com"
