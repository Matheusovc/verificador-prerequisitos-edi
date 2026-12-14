<#
    Verificador de Pre-Requisitos @EDI
    Checa os pre-requisitos de instalacao do @EDI (E-Sales / Banestes) na maquina
    e gera um relatorio HTML visual (verde / amarelo / vermelho).

    Uso:
        powershell -ExecutionPolicy Bypass -File .\Verificar-PreRequisitos.ps1
        (ou use o Verificar-PreRequisitos.bat - clique duplo)

    Parametros:
        -InstallDir   Pasta onde o @EDI sera/esta instalado (padrao: autodetecta)
        -NoOpen       Nao abrir o relatorio no navegador ao final
#>
param(
    [string]$InstallDir = "",
    [switch]$NoOpen
)

$ErrorActionPreference = "SilentlyContinue"

# ----- Configuracao dos alvos (do Manual de Instalacao @EDI) -----
$SRV_DNS   = "edi2.banestes.com.br"
$PORTA_FTP = 990
$PORTAS_PASSIVAS = @(15000, 15049)
$PORTA_FB  = 3052
$EXES_DEP  = @("ESales.exe","Autenticador.exe","GBak.exe","Scheduler.exe","Sched_Service.exe")

# Autodeteccao da pasta de instalacao
if (-not $InstallDir) {
    foreach ($p in @("C:\Banestes\@EDI","D:\BANESTES\@EDI","C:\Banestes\@EDI 17788","D:\BANESTES\@EDI 17788")) {
        if (Test-Path $p) { $InstallDir = $p; break }
    }
    if (-not $InstallDir) { $InstallDir = "C:\Banestes\@EDI" }
}

$results = New-Object System.Collections.Generic.List[object]
function Add-Check($cat, $nome, $status, $valor, $req) {
    $results.Add([pscustomobject]@{ Categoria=$cat; Nome=$nome; Status=$status; Valor=$valor; Requisito=$req })
}

Write-Host "Verificando pre-requisitos @EDI..." -ForegroundColor Cyan

# ============================= SISTEMA =============================
try {
    $cs  = Get-CimInstance Win32_ComputerSystem
    $ram = [math]::Round($cs.TotalPhysicalMemory/1GB, 1)
    Add-Check "Sistema" "Memoria RAM" ($(if($ram -ge 2){"OK"}else{"FAIL"})) "$ram GB" "Minimo 2 GB"
} catch { Add-Check "Sistema" "Memoria RAM" "INFO" "nao verificado" "Minimo 2 GB" }

try {
    $os = Get-CimInstance Win32_OperatingSystem
    Add-Check "Sistema" "Sistema Operacional" "OK" "$($os.Caption) $($os.OSArchitecture)" "Windows"
} catch { Add-Check "Sistema" "Sistema Operacional" "INFO" "nao verificado" "Windows" }

try {
    $drive = ($InstallDir.Substring(0,2))
    $ld = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$drive'"
    if ($ld) {
        $free = [math]::Round($ld.FreeSpace/1GB, 1)
        $st = if ($free -ge 80) {"OK"} elseif ($free -ge 20) {"WARN"} else {"FAIL"}
        Add-Check "Sistema" "Espaco livre em disco ($drive)" $st "$free GB livres" "Recomendado 80 GB"
    } else {
        Add-Check "Sistema" "Espaco livre em disco ($drive)" "WARN" "disco $drive nao encontrado" "Recomendado 80 GB"
    }
} catch { Add-Check "Sistema" "Espaco livre em disco" "INFO" "nao verificado" "Recomendado 80 GB" }

$cn = $env:COMPUTERNAME
$okNome = $cn -match '^[A-Za-z0-9\-]+$'
Add-Check "Sistema" "Nome da estacao" ($(if($okNome){"OK"}else{"FAIL"})) $cn "Sem caracteres especiais"

$fmt = (Get-Culture).DateTimeFormat.ShortDatePattern
$okData = $fmt -match 'dd.MM.y{2,4}'
Add-Check "Sistema" "Formato de data" ($(if($okData){"OK"}else{"WARN"})) $fmt "dd/MM/yyyy"

# ============================= PERMISSOES =============================
try {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    $admin = $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    Add-Check "Permissoes" "Executando como Administrador" ($(if($admin){"OK"}else{"WARN"})) ($(if($admin){"Sim"}else{"Nao - rode como administrador"})) "Admin exigido na instalacao/execucao"
} catch { Add-Check "Permissoes" "Executando como Administrador" "INFO" "nao verificado" "Admin exigido" }

# Permissao de escrita na pasta de instalacao (licao do carrier.ini)
try {
    if (Test-Path $InstallDir) {
        $testFile = Join-Path $InstallDir ("_perm_test_" + [guid]::NewGuid().ToString("N") + ".tmp")
        try {
            [IO.File]::WriteAllText($testFile, "x"); Remove-Item $testFile -Force
            Add-Check "Permissoes" "Escrita na pasta de instalacao" "OK" "Gravacao OK em $InstallDir" "Controle Total / Gravar"
        } catch {
            Add-Check "Permissoes" "Escrita na pasta de instalacao" "FAIL" "SEM permissao de escrita em $InstallDir" "Controle Total / Gravar"
        }
    } else {
        $parent = Split-Path $InstallDir -Parent
        $alvo = if (Test-Path $parent) { $parent } else { $InstallDir.Substring(0,3) }
        $testFile = Join-Path $alvo ("_perm_test_" + [guid]::NewGuid().ToString("N") + ".tmp")
        try {
            [IO.File]::WriteAllText($testFile, "x"); Remove-Item $testFile -Force
            Add-Check "Permissoes" "Escrita no local de instalacao" "OK" "Gravacao OK em $alvo (pasta sera criada)" "Controle Total / Gravar"
        } catch {
            Add-Check "Permissoes" "Escrita no local de instalacao" "WARN" "Sem escrita em $alvo" "Controle Total / Gravar"
        }
    }
} catch { Add-Check "Permissoes" "Escrita na pasta de instalacao" "INFO" "nao verificado" "Controle Total / Gravar" }

# ============================= PASTAS =============================
try {
    if (Test-Path $InstallDir) {
        $attr = (Get-Item $InstallDir).Attributes.ToString()
        $comp = $attr -match "Compressed"
        $enc  = $attr -match "Encrypted"
        if ($comp -or $enc) {
            $qual = @(); if($comp){$qual+="Compactada"}; if($enc){$qual+="Criptografada"}
            Add-Check "Pastas" "Atributos da pasta (@EDI)" "FAIL" ($qual -join " + ") "Sem compactacao/criptografia NTFS"
        } else {
            Add-Check "Pastas" "Atributos da pasta (@EDI)" "OK" "Normal (sem compactacao/criptografia)" "Sem compactacao/criptografia NTFS"
        }
    } else {
        Add-Check "Pastas" "Atributos da pasta (@EDI)" "INFO" "Pasta ainda nao existe ($InstallDir)" "Sem compactacao/criptografia NTFS"
    }
} catch { Add-Check "Pastas" "Atributos da pasta (@EDI)" "INFO" "nao verificado" "Sem compactacao/criptografia NTFS" }

# ============================= REDE / FIREWALL =============================
# DNS
try {
    $dns = Resolve-DnsName -Name $SRV_DNS -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress }
    if ($dns) {
        Add-Check "Rede e Firewall" "Resolucao DNS ($SRV_DNS)" "OK" (($dns.IPAddress) -join ", ") "Deve resolver"
    } else {
        Add-Check "Rede e Firewall" "Resolucao DNS ($SRV_DNS)" "FAIL" "Nao resolveu" "Deve resolver"
    }
} catch { Add-Check "Rede e Firewall" "Resolucao DNS ($SRV_DNS)" "FAIL" "Falha" "Deve resolver" }

# Porta 990
try {
    $r = Test-NetConnection -ComputerName $SRV_DNS -Port $PORTA_FTP -WarningAction SilentlyContinue
    if ($r.TcpTestSucceeded) {
        Add-Check "Rede e Firewall" "FTPS - porta $PORTA_FTP (controle)" "OK" "Aberta (IP $($r.RemoteAddress))" "Liberar 990"
    } else {
        Add-Check "Rede e Firewall" "FTPS - porta $PORTA_FTP (controle)" "FAIL" "Fechada / sem resposta" "Liberar 990"
    }
} catch { Add-Check "Rede e Firewall" "FTPS - porta $PORTA_FTP (controle)" "FAIL" "Falha no teste" "Liberar 990" }

# Portas passivas (amostra)
foreach ($p in $PORTAS_PASSIVAS) {
    try {
        $r = Test-NetConnection -ComputerName $SRV_DNS -Port $p -WarningAction SilentlyContinue
        if ($r.TcpTestSucceeded) {
            Add-Check "Rede e Firewall" "FTPS passiva - porta $p" "OK" "Aberta" "Liberar 15000-15049"
        } else {
            Add-Check "Rede e Firewall" "FTPS passiva - porta $p" "WARN" "Sem resposta (so abre durante transferencia)" "Liberar 15000-15049"
        }
    } catch { Add-Check "Rede e Firewall" "FTPS passiva - porta $p" "WARN" "nao verificado" "Liberar 15000-15049" }
}

# Firebird 3052 (local)
try {
    $okFb = $false; $det = ""
    foreach ($h in @("localhost", $env:COMPUTERNAME)) {
        $r = Test-NetConnection -ComputerName $h -Port $PORTA_FB -WarningAction SilentlyContinue
        if ($r.TcpTestSucceeded) { $okFb = $true; $det = "Aberta em $h" ; break }
    }
    if ($okFb) {
        Add-Check "Rede e Firewall" "Firebird - porta $PORTA_FB" "OK" $det "Liberar 3052 (entrada/saida)"
    } else {
        Add-Check "Rede e Firewall" "Firebird - porta $PORTA_FB" "WARN" "Sem resposta local (ok se Firebird ainda nao instalado)" "Liberar 3052 (entrada/saida)"
    }
} catch { Add-Check "Rede e Firewall" "Firebird - porta $PORTA_FB" "WARN" "nao verificado" "Liberar 3052" }

# Firewall do Windows - perfis
try {
    $prof = Get-NetFirewallProfile -ErrorAction SilentlyContinue
    if ($prof) {
        $on = ($prof | Where-Object { $_.Enabled }).Name -join ", "
        Add-Check "Rede e Firewall" "Firewall do Windows" "INFO" ($(if($on){"Ativo em: $on"}else{"Desativado"})) "Liberar @EDI/990/3052"
    }
} catch {}

# ============================= ANTIVIRUS / DEP (informativo) =============================
Add-Check "Antivirus e DEP" "Excecoes a liberar (DEP + Antivirus)" "INFO" ($EXES_DEP -join ", ") "Liberar execucao destes .exe"

# ============================= RESUMO =============================
$nOk   = ($results | Where-Object Status -eq "OK").Count
$nWarn = ($results | Where-Object Status -eq "WARN").Count
$nFail = ($results | Where-Object Status -eq "FAIL").Count
$nInfo = ($results | Where-Object Status -eq "INFO").Count

$veredito = if ($nFail -gt 0) { "NAO PRONTO" } elseif ($nWarn -gt 0) { "PRONTO COM RESSALVAS" } else { "PRONTO PARA INSTALAR" }
$vClass   = if ($nFail -gt 0) { "fail" } elseif ($nWarn -gt 0) { "warn" } else { "ok" }

# ============================= HTML =============================
function Enc($s){ if($null -eq $s){return ""}; return ([string]$s).Replace("&","&amp;").Replace("<","&lt;").Replace(">","&gt;") }

$rows = ""
foreach ($cat in ($results | Select-Object -ExpandProperty Categoria -Unique)) {
    $rows += "<div class='cat'><div class='cat-title'>$([string](Enc $cat))</div>"
    foreach ($c in ($results | Where-Object Categoria -eq $cat)) {
        $cls = switch ($c.Status) { "OK"{"ok"} "WARN"{"warn"} "FAIL"{"fail"} default{"info"} }
        $ico = switch ($c.Status) { "OK"{"&#10003;"} "WARN"{"&#33;"} "FAIL"{"&#10007;"} default{"i"} }
        $rows += @"
<div class="check">
  <div class="badge $cls">$ico</div>
  <div class="cinfo"><div class="cnome">$(Enc $c.Nome)</div><div class="creq">$(Enc $c.Requisito)</div></div>
  <div class="cval">$(Enc $c.Valor)</div>
</div>
"@
    }
    $rows += "</div>"
}

$dataHora = Get-Date -Format "dd/MM/yyyy HH:mm:ss"
$template = @"
<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Verificador de Pre-Requisitos @EDI</title>
<style>
  :root{ --azul:#0a3d7a; --azul2:#1e6fc4; --ok:#1a9d5a; --warn:#d99400; --fail:#d23b3b; --info:#5b6b7f; --bg:#eef2f7; --card:#ffffff; --txt:#1c2a3a; --mut:#6a7a8c; }
  *{box-sizing:border-box} body{margin:0;font-family:'Segoe UI',Arial,sans-serif;background:var(--bg);color:var(--txt);}
  .wrap{max-width:980px;margin:0 auto;padding:24px;}
  header{background:linear-gradient(135deg,var(--azul),var(--azul2));color:#fff;border-radius:16px;padding:28px 32px;box-shadow:0 10px 30px rgba(10,61,122,.25);}
  header h1{margin:0;font-size:26px;letter-spacing:.3px;} header h1 span{opacity:.85;font-weight:400;}
  .meta{margin-top:10px;font-size:13px;opacity:.9;display:flex;gap:18px;flex-wrap:wrap;}
  .meta b{font-weight:600}
  .verdict{margin:22px 0;padding:18px 24px;border-radius:14px;font-size:20px;font-weight:700;display:flex;align-items:center;gap:14px;color:#fff;}
  .verdict.ok{background:var(--ok)} .verdict.warn{background:var(--warn)} .verdict.fail{background:var(--fail)}
  .verdict .dot{width:14px;height:14px;border-radius:50%;background:#fff;opacity:.9}
  .counts{display:flex;gap:12px;margin:0 0 22px;flex-wrap:wrap}
  .pill{flex:1;min-width:120px;background:var(--card);border-radius:12px;padding:16px;text-align:center;box-shadow:0 2px 10px rgba(0,0,0,.05)}
  .pill .n{font-size:30px;font-weight:800;line-height:1} .pill .l{font-size:12px;color:var(--mut);margin-top:6px;text-transform:uppercase;letter-spacing:.5px}
  .pill.ok .n{color:var(--ok)} .pill.warn .n{color:var(--warn)} .pill.fail .n{color:var(--fail)} .pill.info .n{color:var(--info)}
  .cat{background:var(--card);border-radius:14px;padding:6px 18px 10px;margin-bottom:16px;box-shadow:0 2px 12px rgba(0,0,0,.05)}
  .cat-title{font-size:13px;font-weight:700;text-transform:uppercase;letter-spacing:1px;color:var(--azul);padding:14px 2px 6px;border-bottom:2px solid #eef2f7;margin-bottom:4px}
  .check{display:flex;align-items:center;gap:14px;padding:12px 2px;border-bottom:1px solid #f1f4f8}
  .check:last-child{border-bottom:none}
  .badge{width:30px;height:30px;border-radius:50%;flex:0 0 30px;display:flex;align-items:center;justify-content:center;color:#fff;font-weight:800;font-size:15px}
  .badge.ok{background:var(--ok)} .badge.warn{background:var(--warn)} .badge.fail{background:var(--fail)} .badge.info{background:var(--info)}
  .cinfo{flex:1} .cnome{font-weight:600;font-size:15px} .creq{font-size:12px;color:var(--mut);margin-top:2px}
  .cval{font-size:13px;color:var(--txt);text-align:right;max-width:46%;word-break:break-word}
  footer{color:var(--mut);font-size:12px;text-align:center;margin:18px 0 8px}
  .legend{display:flex;gap:16px;justify-content:center;flex-wrap:wrap;margin:10px 0;font-size:12px;color:var(--mut)}
  .legend i{display:inline-block;width:10px;height:10px;border-radius:50%;margin-right:5px;vertical-align:middle}
</style>
</head>
<body>
<div class="wrap">
  <header>
    <h1>@EDI <span>&middot; Verificador de Pre-Requisitos</span></h1>
    <div class="meta"><span><b>Maquina:</b> __MAQ__</span><span><b>Usuario:</b> __USER__</span><span><b>Pasta alvo:</b> __DIR__</span><span><b>Data:</b> __DATA__</span></div>
  </header>

  <div class="verdict __VCLASS__"><span class="dot"></span>__VEREDITO__</div>

  <div class="counts">
    <div class="pill ok"><div class="n">__NOK__</div><div class="l">OK</div></div>
    <div class="pill warn"><div class="n">__NWARN__</div><div class="l">Atencao</div></div>
    <div class="pill fail"><div class="n">__NFAIL__</div><div class="l">Falha</div></div>
    <div class="pill info"><div class="n">__NINFO__</div><div class="l">Info</div></div>
  </div>

  __ROWS__

  <div class="legend">
    <span><i style="background:#1a9d5a"></i>OK</span>
    <span><i style="background:#d99400"></i>Atencao</span>
    <span><i style="background:#d23b3b"></i>Falha</span>
    <span><i style="background:#5b6b7f"></i>Informativo</span>
  </div>
  <footer>Verificador de Pre-Requisitos @EDI &middot; Suporte eSales &middot; gerado em __DATA__</footer>
</div>
</body>
</html>
"@

$html = $template.
    Replace("__MAQ__",   (Enc $env:COMPUTERNAME)).
    Replace("__USER__",  (Enc $env:USERNAME)).
    Replace("__DIR__",   (Enc $InstallDir)).
    Replace("__DATA__",  (Enc $dataHora)).
    Replace("__VCLASS__",$vClass).
    Replace("__VEREDITO__",(Enc $veredito)).
    Replace("__NOK__",   [string]$nOk).
    Replace("__NWARN__", [string]$nWarn).
    Replace("__NFAIL__", [string]$nFail).
    Replace("__NINFO__", [string]$nInfo).
    Replace("__ROWS__",  $rows)

$outDir = Join-Path $env:TEMP "EDI_PreRequisitos"
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir | Out-Null }
$outFile = Join-Path $outDir ("PreRequisitos_" + $env:COMPUTERNAME + "_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".html")
[IO.File]::WriteAllText($outFile, $html, (New-Object Text.UTF8Encoding($false)))

Write-Host ""
Write-Host "  Resumo:  OK=$nOk  Atencao=$nWarn  Falha=$nFail  Info=$nInfo" -ForegroundColor White
Write-Host "  Veredito: $veredito" -ForegroundColor $(if($nFail){"Red"}elseif($nWarn){"Yellow"}else{"Green"})
Write-Host "  Relatorio: $outFile" -ForegroundColor Cyan

if (-not $NoOpen) { Start-Process $outFile }
