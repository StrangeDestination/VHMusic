# Downloads a YouTube playlist as mp3 into music/, rebuilds README.md with direct
# links for the music player mod's "Http URL" source, and pushes to GitHub.
#
#   .\sync.ps1 "https://www.youtube.com/playlist?list=..."
#   .\sync.ps1 "<playlist>" -Items 1-5     # only some entries
#   .\sync.ps1 "<playlist>" -NoPush        # download + README only
#   .\sync.ps1                             # just rebuild README and push
param(
    [string]$Playlist,
    [string]$Items,
    [switch]$NoPush
)
Set-Location $PSScriptRoot

# winget installs these outside PATH until the shell is restarted, so look there too.
function Find-Tool($name) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $hit = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter "$name.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($hit) { return $hit.FullName }
    throw "$name not found. Install it with: winget install yt-dlp.yt-dlp"
}

if ($Playlist) {
    $ytdlp = Find-Tool 'yt-dlp'
    foreach ($tool in 'ffmpeg', 'deno') {
        $env:PATH = (Split-Path (Find-Tool $tool)) + [IO.Path]::PathSeparator + $env:PATH
    }
    $ytArgs = @(
        '-x', '--audio-format', 'mp3', '--audio-quality', '5', '--embed-metadata',
        '--download-archive', 'archive.txt',   # skips songs already downloaded
        '--ignore-errors', '--no-progress', '--encoding', 'utf-8',
        '-t', 'sleep',                         # paced requests: YouTube rate-limits fast bulk downloads
        '-o', 'music/%(id)s.%(ext)s',
        '--print-to-file', "after_move:%(id)s`t%(title)s`t%(duration)s", 'songs.tsv'
    )
    if ($Items) { $ytArgs += @('--playlist-items', $Items) }
    & $ytdlp @ytArgs $Playlist
    if ($LASTEXITCODE -ne 0) { Write-Warning "yt-dlp reported errors; some songs may have been skipped." }
}

# Direct-link base comes from the GitHub remote.
$base = 'https://raw.githubusercontent.com/YOUR-USER/YOUR-REPO/main/music/'
$remote = git remote get-url origin 2>$null
if ($remote -match 'github\.com[:/]([^/]+)/(.+?)(\.git)?$') {
    $base = "https://raw.githubusercontent.com/$($Matches[1])/$($Matches[2])/main/music/"
} else {
    Write-Warning "No GitHub remote set yet; README links use a placeholder. Run: git remote add origin <repo url>"
}

$readme = @('# Boombox music', '',
    'Direct links for the music player mod. In the Music Manager choose **Add music**,',
    'pick the **Http URL** source, and paste a link from below.', '')
$links = @()
$seen = @{}
$n = 0
if (Test-Path songs.tsv) {
    foreach ($line in Get-Content songs.tsv -Encoding UTF8) {
        $id, $title, $secs = $line -split "`t"
        if (-not $id -or $seen[$id] -or -not (Test-Path "music/$id.mp3")) { continue }
        $seen[$id] = $true
        if ((Get-Item "music/$id.mp3").Length -gt 95MB) { Write-Warning "$title is over GitHub's 100 MB file limit and will fail to push." }
        $n++
        $len = ''
        if ($secs -match '^\d+$') { $len = ' ({0}:{1:00})' -f [int]([math]::Floor([int]$secs / 60)), ([int]$secs % 60) }
        $url = "$base$id.mp3"
        $readme += @("### $n. $title$len", '', '```', $url, '```', '')
        $links += $url
    }
}
$utf8 = New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllLines("$PSScriptRoot\README.md", $readme, $utf8)
[IO.File]::WriteAllLines("$PSScriptRoot\links.txt", $links, $utf8)
Write-Host "$n songs listed in README.md"

if (-not $NoPush) {
    git add -A
    git diff --cached --quiet
    if ($LASTEXITCODE -ne 0) { git commit -m "Update songs ($n total)" }
    git pull --rebase -q origin main      # someone may have pushed while we downloaded
    git push -u origin main
}
