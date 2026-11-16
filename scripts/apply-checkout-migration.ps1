$ErrorActionPreference = 'Stop'
$workspacePath = Split-Path $PSScriptRoot -Parent
$config = [xml](Get-Content (Join-Path $workspacePath 'Webebook\Webebook\Web.config'))
$connection = New-Object Data.SqlClient.SqlConnection(($config.configuration.connectionStrings.add | Where-Object name -eq 'datawebebookConnectionString').connectionString)
$transaction = $null
try {
    $connection.Open()
    $transaction = $connection.BeginTransaction()
    $script = Get-Content (Join-Path $workspacePath 'Webebook\Migration_ThanhToan_TonKho.sql') -Raw -Encoding UTF8
    foreach ($batch in [regex]::Split($script,'(?m)^\s*GO\s*\r?$')) {
        if (![string]::IsNullOrWhiteSpace($batch)) {
            $command = $connection.CreateCommand(); $command.Transaction = $transaction
            $command.CommandText = $batch; $command.CommandTimeout=45
            [void]$command.ExecuteNonQuery()
        }
    }
    $transaction.Commit(); $transaction=$null
    'Checkout stock migration applied. Existing stock and order values were not rewritten.'
} finally {
    if($transaction) { $transaction.Rollback() }
    $connection.Dispose()
}
