# Sube el proyecto a la instancia EC2 y lo levanta.
# Uso (desde la carpeta puno-turismo):
#   powershell -ExecutionPolicy Bypass -File deploy\aws\subir.ps1 -Ip 3.85.120.14 -Llave C:\Users\TU_USUARIO\Downloads\labsuser.pem
param(
  [Parameter(Mandatory = $true)][string]$Ip,
  [Parameter(Mandatory = $true)][string]$Llave
)
$ErrorActionPreference = 'Stop'
$raiz = Resolve-Path (Join-Path $PSScriptRoot '..\..')
Set-Location $raiz

# ssh exige que la llave .pem solo la pueda leer tu usuario
icacls $Llave /inheritance:r /grant:r "$($env:USERNAME):(R)" | Out-Null

Write-Host '1/3 Regenerando el flujo de n8n...'
python n8n\build_workflows.py

Write-Host '2/3 Empaquetando y subiendo...'
$tgz = Join-Path $env:TEMP 'puno-turismo.tgz'
if (Test-Path $tgz) { Remove-Item $tgz -Force }
tar -czf $tgz --exclude=./liferay-portlet/target --exclude=liferay-portlet/target --exclude=./.env --exclude=.git --exclude=.idea .
scp -i $Llave -o StrictHostKeyChecking=accept-new $tgz "ec2-user@${Ip}:/home/ec2-user/puno-turismo.tgz"

Write-Host '3/3 Instalando en EC2 (espera a que user-data termine de instalar Docker)...'
$remoto = 'while [ ! -f ~/docker-listo.txt ]; do echo "Esperando instalacion de Docker..."; sleep 10; done; ' +
          'mkdir -p ~/puno-turismo && tar -xzf ~/puno-turismo.tgz -C ~/puno-turismo && ' +
          'cd ~/puno-turismo && sudo bash deploy/aws/instalar.sh'
ssh -i $Llave -o StrictHostKeyChecking=accept-new "ec2-user@$Ip" $remoto
