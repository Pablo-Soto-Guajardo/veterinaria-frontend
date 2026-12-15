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

# 2. Navegador (Chrome; si no está, Brave o Edge) ----------------------------------
$navegador = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
               "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
               "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
               "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe",
               "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe",
               "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
               "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") |
             Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

# 3. Terminal de pruebas: el coverage corre mientras se revisa AWS --------------------
$inicio  = Get-Date
$reporte = if ($Frontend) { Join-Path $Frontend "coverage\index.html" } else { $null }
if ($Frontend) {
  Paso "Abriendo la terminal de pruebas (npm run coverage tarda ~1 minuto)"
  $comandos = @"
`$Host.UI.RawUI.WindowTitle = 'Pruebas - veterinaria-frontend'
Set-Location -LiteralPath '$Frontend'
if (-not (Test-Path node_modules)) { Write-Host 'Instalando dependencias (primera vez, 1 a 2 minutos)...' -ForegroundColor Cyan; npm ci }
npm run coverage
try { Import-Module PSReadLine -ErrorAction Stop; [Microsoft.PowerShell.PSConsoleReadLine]::AddToHistory('$DemoPruebas') } catch {}
Write-Host ''
Write-Host 'Listo. En la diapositiva 17 aprieta FLECHA ARRIBA y ENTER para correr:' -ForegroundColor Cyan
Write-Host '  $DemoPruebas' -ForegroundColor Yellow
"@
  $codificado = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($comandos))
  Start-Process powershell -ArgumentList "-NoExit", "-NoProfile", "-ExecutionPolicy", "Bypass", "-EncodedCommand", $codificado
  Ok "Terminal 'Pruebas' abierta."
}

# 4. Servicios en AWS -------------------------------------------------------------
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

# 5. Token para Swagger -------------------------------------------------------------
$hayToken = Copiar-Token

# 6. Esperar el reporte de cobertura, para abrirlo en su lugar (diapositiva 17) -------
$hayReporte = $false
if ($reporte) {
  Paso "Esperando que termine npm run coverage (máximo 6 minutos)"
  $limite = (Get-Date).AddMinutes(6)
  while ((Get-Date) -lt $limite) {
    if ((Test-Path $reporte) -and ((Get-Item $reporte).LastWriteTime -gt $inicio)) { $hayReporte = $true; break }
    Write-Host "." -NoNewline
    Start-Sleep -Seconds 5
  }
  Write-Host ""
  if ($hayReporte) { Start-Sleep -Seconds 2; Ok "Reporte de cobertura listo." }
  else { Mal "El coverage no terminó a tiempo; revisa la ventana 'Pruebas'. Abro las pestañas sin el reporte." }
}

# 7. Pestañas en el orden de la presentación -------------------------------------------
Paso "Abriendo las pestañas en el orden de la presentación"
$plan = @(
  @{ url = "$Base/login";                               quien = "PABLO ";  diapo = "6";  que = "Iniciar sesión EN VIVO con admin@duoc.cl, F5 y achicar la ventana" },
  @{ url = "$Base/docs/catalogo/swagger-ui/index.html"; quien = "MAXI  ";  diapo = "8";  que = "Swagger de Catálogo: GET 200, Logout -> POST 401, Authorize -> POST 201" },
  @{ url = "$Base/productos";                           quien = "MAXI  ";  diapo = "10"; que = "F12 -> vista de celular: la grilla pasa a una columna" },
  @{ url = "$Base/login";                               quien = "PASCAL";  diapo = "14"; que = "Pagar con 4111 1111 1111 1111 y luego escribir /admin/usuarios" },
  @{ url = "$GitHub/veterinaria-catalogo/commits/main"; quien = "MAXI  ";  diapo = "16"; que = "Historial de commits con los autores" }
)
if ($hayReporte) {
  $plan += @{ url = ([Uri]$reporte).AbsoluteUri;        quien = "PASCAL";  diapo = "17"; que = "Reporte de cobertura (antes: flecha arriba + Enter en la ventana 'Pruebas')" }
}
$plan += @{ url = "$Base/docs/ventas/swagger-ui/index.html"; quien = "EXTRA ";  diapo = "-";  que = "Swagger de Ventas, por si lo piden en las preguntas" }
$plan += @{ url = "$Base/docs/auth/swagger-ui/index.html";   quien = "EXTRA ";  diapo = "-";  que = "Swagger de Auth, por si lo piden en las preguntas" }

$urls = $plan | ForEach-Object { $_.url }
if ($navegador) {
  Start-Process $navegador -ArgumentList (@("--new-window", "--start-maximized") + $urls)
} else {
  $urls | ForEach-Object { Start-Process $_; Start-Sleep -Milliseconds 400 }
}
Ok "$($urls.Count) pestañas abiertas."
Write-Host ""
$n = 1
foreach ($p in $plan) {
  Write-Host ("   Pestaña {0}  {1}  diapo {2,-2}  {3}" -f $n, $p.quien, $p.diapo, $p.que)
  $n++
}

# 8. Lo que queda a mano ------------------------------------------------------------
Paso "Falta hacer a mano antes de empezar (1 minuto)"
if ($hayToken) {
  Write-Host "   1. Pestaña 2 (Swagger Catálogo): Authorize -> Ctrl+V -> Authorize -> Close."
} else {
  Write-Host "   1. Última pestaña (Swagger Auth): POST /api/v1/auth/login con el admin, copiar el token y pegarlo en Authorize de la pestaña 2."
}
Write-Host "   2. Pestaña 4: entrar con cliente@gmail.com y dejar un producto en el carrito (queda listo para que Pascal pague)."
Write-Host "   3. Pestaña 1: NO iniciar sesión; Pablo lo hace en vivo."
Write-Host "   4. Si pasan más de 15 minutos antes de la demo de Maxi, doble clic en TOKEN.bat y volver a pegar."
Write-Host ""
