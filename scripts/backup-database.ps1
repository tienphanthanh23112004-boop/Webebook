param([Parameter(Mandatory=$true)][string]$ServerBackupDirectory)
$ErrorActionPreference='Stop'
# The destination is a path on the SQL Server host, writable by the SQL service account.
$cfg=[xml](Get-Content (Join-Path $PSScriptRoot '../Webebook/Webebook/Web.config'))
$con=New-Object Data.SqlClient.SqlConnection(($cfg.configuration.connectionStrings.add | Where-Object name -eq 'datawebebookConnectionString').connectionString)
try {
 $con.Open(); $cmd=$con.CreateCommand();$cmd.CommandText='SELECT DB_NAME()';$database=[string]$cmd.ExecuteScalar()
 $destination=$ServerBackupDirectory.TrimEnd('\','/')+'/'+$database+'-'+(Get-Date -Format yyyyMMdd-HHmmss)+'.bak'
 $cmd.CommandTimeout=600;$cmd.CommandText='BACKUP DATABASE '+('['+$database.Replace(']',']]')+']')+' TO DISK=@File WITH COPY_ONLY,CHECKSUM';[void]$cmd.Parameters.AddWithValue('@File',$destination);[void]$cmd.ExecuteNonQuery()
 $cmd.CommandText='RESTORE VERIFYONLY FROM DISK=@File WITH CHECKSUM';[void]$cmd.ExecuteNonQuery()
 Write-Output ('Backup verified: '+$destination)
}finally{$con.Dispose()}
