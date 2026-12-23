# Run by the GitHub workflow on the self-hosted runner.
# PLAYLIST (optional) is the link pasted into the "Run workflow" form.
Set-Location $PSScriptRoot
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
if ($env:PLAYLIST -and -not (Select-String -Path playlists.txt -SimpleMatch $env:PLAYLIST -Quiet)) {
    Add-Content playlists.txt $env:PLAYLIST
}
foreach ($p in Get-Content playlists.txt) {
    if ($p.Trim()) { & "$PSScriptRoot\sync.ps1" $p.Trim() -NoPush }
}
& "$PSScriptRoot\sync.ps1"
exit $LASTEXITCODE
