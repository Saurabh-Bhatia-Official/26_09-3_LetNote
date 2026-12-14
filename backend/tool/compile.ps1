# Compiles backend/src/main/java against the locally cached .m2 classpath.
# Uses an @argfile because the dependency classpath exceeds the Windows
# command-line length limit.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$lines = Get-Content (Join-Path $root 'target/javac-validation.args')
$classpath = $lines[2].Trim('"')
$out = Join-Path $root 'target/classes'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$outArg = $out.Replace('\', '/')

$sources = Get-ChildItem (Join-Path $root 'src/main/java') -Recurse -Filter *.java |
  ForEach-Object { '"' + $_.FullName.Replace('\', '/') + '"' }

$argfile = Join-Path $root 'target/compile.args'
@(
  '-proc:none'
  '-encoding'
  'UTF-8'
  '-classpath'
  "`"$classpath`""
  '-d'
  "`"$outArg`""
) + $sources | Set-Content -Path $argfile -Encoding ascii

Write-Output "Compiling $($sources.Count) Java sources..."
& javac "@$argfile"
if ($LASTEXITCODE -ne 0) {
  Write-Output "javac failed with exit code $LASTEXITCODE"
  exit $LASTEXITCODE
}
Write-Output "OK: backend main sources compiled."
