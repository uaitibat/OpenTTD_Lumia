function Fail-Annotate {
    param([string]$Label, [string]$Out)

    $lines = $Out -split "`r?`n" |
        Where-Object { $_ -match '(?i)error|FAILED:|fatal|undefined reference|LNK[0-9]+' } |
        Select-Object -Last 8
    $head = ($lines -join ' | ')
    $tail = ($Out -replace "`r", '' -replace "`n", ' | ')
    if ($tail.Length -gt 900) { $tail = $tail.Substring($tail.Length - 900) }
    $msg = "$head ## TAIL: $tail"
    if ($msg.Length -gt 1600) { $msg = $msg.Substring($msg.Length - 1600) }
    Write-Host "::error::$Label : $msg"
    exit 1
}
