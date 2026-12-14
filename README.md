# Verificador de Pré-Requisitos @EDI

Ferramenta de apoio ao suporte **@EDI (E-Sales / Banestes)**. Roda na máquina do cliente **antes da instalação** do @EDI, verifica automaticamente todos os pré-requisitos do manual (+ aprendizados de campo) e gera um **relatório HTML visual** com status verde / amarelo / vermelho.

## Como usar

**Opção 1 — clique duplo (recomendado):**
1. Copie a pasta para a máquina do cliente.
2. Dê duplo clique em **`Verificar-PreRequisitos.bat`** (ele pede elevação de Administrador automaticamente).
3. O relatório HTML abre no navegador ao final.

**Opção 2 — PowerShell:**
```powershell
powershell -ExecutionPolicy Bypass -File .\Verificar-PreRequisitos.ps1
```

### Parâmetros
| Parâmetro | Função |
|---|---|
| `-InstallDir "D:\BANESTES\@EDI 17788"` | Pasta onde o @EDI será/está instalado (padrão: autodetecta) |
| `-NoOpen` | Gera o relatório sem abrir o navegador |

## O que é verificado

**Sistema**
- Memória RAM (mínimo 2 GB)
- Sistema Operacional
- Espaço livre em disco (recomendado 80 GB)
- Nome da estação (sem caracteres especiais)
- Formato de data (dd/MM/yyyy)

**Permissões**
- Execução como Administrador
- Permissão de escrita na pasta de instalação

**Pastas**
- Atributos NTFS (sem compactação/criptografia)

**Rede e Firewall**
- Resolução DNS (`edi2.banestes.com.br`)
- FTPS porta 990 (controle)
- FTPS portas passivas (15000–15049, amostra)
- Firebird porta 3052
- Perfis do Firewall do Windows

**Antivírus e DEP**
- Lista de executáveis a liberar (`ESales.exe`, `Autenticador.exe`, `GBak.exe`, `Scheduler.exe`, `Sched_Service.exe`)

## Saída
O relatório é gravado em `%TEMP%\EDI_PreRequisitos\` com data/hora e nome da máquina, pronto para anexar no chamado.

## Observações
- Ferramenta **somente leitura**: não instala, não altera configuração nem firewall. Apenas verifica e reporta.
- As portas passivas podem aparecer como "atenção" mesmo liberadas (só abrem durante a transferência).
