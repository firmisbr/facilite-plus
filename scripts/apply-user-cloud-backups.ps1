# Aplica bucket + policies de backup na nuvem (user-backups).
# Uso:
#   .\scripts\apply-user-cloud-backups.ps1
# Requer .env.release com SUPABASE_URL e SUPABASE_SERVICE_ROLE_KEY.
# Policies exigem SQL no Dashboard (ou SUPABASE_DB_PASSWORD + psql/supabase CLI).

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$envPath = Join-Path $root '.env.release'
if (-not (Test-Path $envPath)) {
    throw "Arquivo .env.release nao encontrado em $root"
}

$envMap = @{}
Get-Content $envPath | ForEach-Object {
    if ($_ -match '^\s*#' -or $_ -match '^\s*$') { return }
    $parts = $_.Split('=', 2)
    if ($parts.Length -eq 2) {
        $envMap[$parts[0].Trim()] = $parts[1].Trim()
    }
}

$url = $envMap['SUPABASE_URL']
$key = $envMap['SUPABASE_SERVICE_ROLE_KEY']
if (-not $url -or -not $key) {
    throw 'SUPABASE_URL e SUPABASE_SERVICE_ROLE_KEY sao obrigatorios no .env.release'
}

$headers = @{
    Authorization = "Bearer $key"
    apikey        = $key
    'Content-Type' = 'application/json'
}

$body = @{
    id                  = 'user-backups'
    name                = 'user-backups'
    public              = $false
    file_size_limit     = 20971520
    allowed_mime_types  = @('application/json', 'text/plain', 'application/octet-stream')
} | ConvertTo-Json

Write-Host 'Criando/atualizando bucket user-backups...'
try {
    Invoke-RestMethod -Method Post -Uri "$url/storage/v1/bucket" -Headers $headers -Body $body | Out-Null
    Write-Host 'Bucket criado.'
} catch {
    $msg = $_.ErrorDetails.Message
    if ($msg -match 'already exists|Duplicate|409') {
        Write-Host 'Bucket ja existe.'
    } else {
        # Atualiza se existir
        try {
            $updateBody = @{
                public             = $false
                file_size_limit    = 20971520
                allowed_mime_types = @('application/json', 'text/plain', 'application/octet-stream')
            } | ConvertTo-Json
            Invoke-RestMethod -Method Put -Uri "$url/storage/v1/bucket/user-backups" -Headers $headers -Body $updateBody | Out-Null
            Write-Host 'Bucket atualizado.'
        } catch {
            throw
        }
    }
}

$migration = Join-Path $root 'supabase\migrations\20261201140000_user_cloud_backups.sql'
Write-Host ''
Write-Host 'Bucket OK. Ainda falta aplicar as policies RLS (SQL).'
Write-Host 'Abra o SQL Editor do projeto e rode o arquivo:'
Write-Host "  $migration"
Write-Host ''
Write-Host 'Ou cole no Dashboard:'
Write-Host '  https://supabase.com/dashboard/project/ptedwefjwohitzalovea/sql/new'
Write-Host ''
Get-Content $migration | Write-Host
