$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$cfg=[xml](Get-Content (Join-Path $root 'Webebook/Webebook/Web.config'))
$con=New-Object Data.SqlClient.SqlConnection(($cfg.configuration.connectionStrings.add | Where-Object name -eq 'datawebebookConnectionString').connectionString)
try {
 $con.Open();$cmd=$con.CreateCommand();$cmd.CommandText=[IO.File]::ReadAllText((Join-Path $root 'data/library-features.sql'));[void]$cmd.ExecuteNonQuery()
 Write-Output 'Reading notes migration applied.'
}finally{$con.Dispose()}
