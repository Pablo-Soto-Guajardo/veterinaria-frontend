<#
  Abre todo lo necesario para presentar la EFT (menos el PowerPoint).
  Uso: doble clic en PRESENTAR.bat  (o en TOKEN.bat si solo necesitas un token nuevo).
  Va en veterinaria-frontend\presentacion. Usa las cuentas de demostración que ya
  están publicadas en el README de veterinaria-auth; nunca pongas aquí claves reales.
#>
param(
  [string]$Ip = "174.129.239.126",   # IP elástica de AWS. Si cambias de cuenta, cambia solo esta línea.
  [string]$Frontend = "",           # Ruta de veterinaria-frontend. Vacía = la busca sola.
  [switch]$SoloToken                # Solo saca un token nuevo y lo copia al portapapeles.
)

$Base        = "http://$Ip"
$GitHub      = "https://github.com/Pablo-Soto-Guajardo"
$AdminCorreo = "admin@duoc.cl"
$AdminClave  = "admin123"
$DemoPruebas = "npx vitest run src/pages/tienda/Checkout.spec.jsx"

function Paso($t) { Write-Host ""; Write-Host "== $t" -ForegroundColor Cyan }
function Ok($t)   { Write-Host "   OK  $t" -ForegroundColor Green }
function Mal($t)  { Write-Host "   !!  $t" -ForegroundColor Yellow }

function Copiar-Token {
  Paso "Token del administrador para Swagger"
  try {
    $cuerpo = @{ correo = $AdminCorreo; password = $AdminClave } | ConvertTo-Json
    $r = Invoke-RestMethod -Uri "$Base/api/auth-service/v1/auth/login" -Method Post `
         -ContentType "application/json" -Body $cuerpo -TimeoutSec 10
    Set-Clipboard -Value $r.token
    $vence = (Get-Date).AddSeconds([int]$r.expiraEnSegundos).ToString("HH:mm")
    Ok "Copiado al portapapeles. Vence a las $vence (dura 15 minutos)."
    return $true
  } catch {
    Mal "No pude iniciar sesión en Auth: $($_.Exception.Message)"
    return $false
  }
}

if ($SoloToken) { [void](Copiar-Token); exit }

Write-Host "Veterinaria San Marcos - preparando la presentación" -ForegroundColor White

# 1. Carpeta del frontend ------------------------------------------------------
Paso "Buscando la carpeta veterinaria-frontend"
if (-not $Frontend) {
  $cerca = @((Split-Path $PSScriptRoot -Parent),
             (Join-Path $PSScriptRoot "veterinaria-frontend"),
             (Join-Path (Split-Path $PSScriptRoot -Parent) "veterinaria-frontend"),
             $PSScriptRoot)
  $Frontend = $cerca | Where-Object { Test-Path (Join-Path $_ "package.json") } |
              Where-Object { (Get-Content (Join-Path $_ "package.json") -Raw) -match "vitest" } |
              Select-Object -First 1
}
if (-not $Frontend) {
  $raices = @("D:\veterinaria", "D:\", "$HOME\Desktop", "$HOME\Documents", "$HOME\Downloads", "$HOME\OneDrive",
              "$HOME\source", "$HOME\Escritorio") | Where-Object { Test-Path $_ }
  if ($raices) { $Frontend = Get-ChildItem -Path $raices -Directory -Recurse -Depth 4 -Filter "veterinaria-frontend" -ErrorAction SilentlyContinue |
              Where-Object { Test-Path (Join-Path $_.FullName "package.json") } |
              Select-Object -First 1 -ExpandProperty FullName }
}
if ($Frontend) { Ok $Frontend }
else { Mal "No la encontré. Ejecuta:  .\presentar.ps1 -Frontend 'C:\ruta\veterinaria-frontend'" }

# 2. Navegador (Chrome o, si no está, Edge) -------------------------------------------------------------------
$navegador = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
               "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
               "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
               "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
               "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") |
             Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

# 3. Servicios en AWS -------------------------------------------------------------
Paso "Revisando que AWS responda en $Base (espera hasta 1 minuto por servicio)"
$servicios = [ordered]@{
  "Tienda (Nginx)" = "$Base/"
  "Auth"           = "$Base/docs/auth/v3/api-docs"
  "Catálogo"       = "$Base/api/catalogo-service/v1/productos"
  "Ventas"         = "$Base/docs/ventas/v3/api-docs"
}
foreach ($nombre in $servicios.Keys) {
  $listo = $false
  for ($i = 1; $i -le 12 -and -not $listo; $i++) {
    try { Invoke-WebRequest -Uri $servicios[$nombre] -UseBasicParsing -TimeoutSec 5 | Out-Null; $listo = $true }
    catch { Start-Sleep -Seconds 5 }
  }
  if ($listo) { Ok $nombre } else { Mal "$nombre no responde. ¿Está encendido el Lab? ¿Levantaron los servicios?" }
}

# 4. Token para Swagger -------------------------------------------------------------
$hayToken = Copiar-Token

# 5. Pestañas, en el orden en que se usan -------------------------------------------------
Paso "Abriendo las pestañas"
$pestanas = @(
  "$Base/login",                                        # 1 Pablo  (diap. 6): admin + F5 + menú en celular
  "$Base/docs/catalogo/swagger-ui/index.html",          # 2 Maxi   (diap. 8): GET 200, POST 401 y 201
  "$Base/productos",                                    # 3 Maxi   (diap. 10): grilla en vista de celular
  "$Base/login",                                        # 4 Pascal (diap. 14): cliente + compra + /admin/usuarios
  "$GitHub/veterinaria-catalogo/commits/main",          # 5 Maxi   (diap. 16): historial de commits
  "$Base/docs/ventas/swagger-ui/index.html",            # 6 extra para preguntas
  "$Base/docs/auth/swagger-ui/index.html"               # 7 extra para preguntas
)
if ($navegador) {
  Start-Process $navegador -ArgumentList (@("--new-window", "--start-maximized") + $pestanas)
} else {
  $pestanas | ForEach-Object { Start-Process $_; Start-Sleep -Milliseconds 400 }
}
Ok "$($pestanas.Count) pestañas abiertas."

# 6. Terminal de pruebas ---------------
if ($Frontend) {
  Paso "Abriendo la terminal de pruebas (npm run coverage tarda ~1 minuto)"
  $reporte = Join-Path $Frontend "coverage\index.html"
  $abrir = if ($navegador) { "Start-Process '$navegador' -ArgumentList '`"$reporte`"'" } else { "Start-Process '$reporte'" }
  $comandos = @"
`$Host.UI.RawUI.WindowTitle = 'Pruebas - veterinaria-frontend'
Set-Location -LiteralPath '$Frontend'
if (-not (Test-Path node_modules)) { Write-Host 'Instalando dependencias (primera vez, 1 a 2 minutos)...' -ForegroundColor Cyan; npm ci }
npm run coverage
if (Test-Path '$reporte') { $abrir }
try { Import-Module PSReadLine -ErrorAction Stop; [Microsoft.PowerShell.PSConsoleReadLine]::AddToHistory('$DemoPruebas') } catch {}
Write-Host ''
Write-Host 'Listo. En la diapositiva 17 aprieta FLECHA ARRIBA y ENTER para correr:' -ForegroundColor Cyan
Write-Host '  $DemoPruebas' -ForegroundColor Yellow
"@
  $codificado = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($comandos))
  Start-Process powershell -ArgumentList "-NoExit", "-NoProfile", "-ExecutionPolicy", "Bypass", "-EncodedCommand", $codificado
  Ok "Terminal abierta; el reporte de cobertura se abrirá como última pestaña al terminar."
}

# 7. Lo que queda a mano ------------------------------------------------------------
Paso "Falta hacer a mano (1 minuto)"
if ($hayToken) {
  Write-Host "   1. Pestaña 2 (Swagger Catálogo): Authorize -> Ctrl+V -> Authorize -> Close."
} else {
  Write-Host "   1. Pestaña 7 (Swagger Auth): POST /api/v1/auth/login con el admin, copiar el token y pegarlo en Authorize de la pestaña 2."
}
Write-Host "   2. Pestaña 4: entrar con cliente@gmail.com y dejar un producto en el carrito."
Write-Host "   3. Dejar la pestaña 1 sin sesión para Pablo."
Write-Host "   4. Si pasan más de 15 minutos antes de la demo de Maxi, doble clic en TOKEN.bat y volver a pegar."
Write-Host ""
