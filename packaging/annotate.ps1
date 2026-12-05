function Fail-Annotate {
    param([string]$Label, [string]$Out)

    $lines = $Out -split "`r?`n" |
        Where-Object { $_ -match '(?i)error|could not|fatal|failed|not found|unsupported|invalid' } |
        Select-Object -Last 12
    $msg = ($lines -join ' | ')
    if (-not $msg) {
        $msg = ($Out -split "`r?`n" | Select-Object -Last 12) -join ' | '
    }
    $msg = $msg -replace "`r", '' -replace "`n", ' '
    if ($msg.Length -gt 1600) { $msg = $msg.Substring($msg.Length - 1600) }
    Write-Host "::error::$Label : $msg"
    exit 1
}
