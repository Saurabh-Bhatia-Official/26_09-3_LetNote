# Compiles backend test sources against main classes + cached .m2 classpath.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$lines = Get-Content (Join-Path $root 'target/javac-test-validation.args')
$classpath = $lines[2].Trim('"')
$out = Join-Path $root 'target/test-classes'
New-Item -ItemType Directory -Force -Path $out | Out-Null
$outArg = $out.Replace('\', '/')

$sources = Get-ChildItem (Join-Path $root 'src/test/java') -Recurse -Filter *.java |
  ForEach-Object { '"' + $_.FullName.Replace('\', '/') + '"' }

$argfile = Join-Path $root 'target/compile-test.args'
@(
  '-proc:none'
  '-encoding'
  'UTF-8'
  '-classpath'
  "`"$classpath`""
  '-d'
  "`"$outArg`""
) + $sources | Set-Content -Path $argfile -Encoding ascii

Write-Output "Compiling $($sources.Count) test sources..."
& javac "@$argfile"
if ($LASTEXITCODE -ne 0) {
  Write-Output "javac failed with exit code $LASTEXITCODE"
  exit $LASTEXITCODE
}
Write-Output "OK: backend test sources compiled."
