function Fail-Annotate {
    param([string]$Label, [string]$Out)

    $msg = $Out -replace "`r", '' -replace "`n", ' | '
    if ($msg.Length -gt 1600) { $msg = $msg.Substring($msg.Length - 1600) }
    Write-Host "::error::$Label : $msg"
    exit 1
}
