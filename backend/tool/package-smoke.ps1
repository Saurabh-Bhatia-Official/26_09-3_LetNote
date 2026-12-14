# Builds a single runnable jar (classes + resources + all dependency jars) so
# the Spring Boot app starts the same way `mvn package` would produce.
# Used only for local smoke validation in this offline environment.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$classpath = (Get-Content (Join-Path $root 'target/javac-validation.args'))[2].Trim('"')
$entries = $classpath.Split(';') | Where-Object { $_ -ne '' -and $_ -match '\.jar$' }
$entries = $entries | Where-Object {
  -not ($_ -match 'org[\\/]springframework[\\/]boot[\\/][^\\/]+[\\/](4|7)\.[0-9]') -and
  -not ($_ -match 'org[\\/]springframework[\\/][^\\/]+[\\/]7\.[0-9]') -and
  -not ($_ -match 'org[\\/]springframework[\\/]data[\\/][^\\/]+[\\/](4|5)\.[0-9]') -and
  -not ($_ -match 'org[\\/]springframework[\\/]security[\\/][^\\/]+[\\/](7|8)\.[0-9]') -and
  -not ($_ -match 'org[\\/]hibernate[\\/][^\\/]+[\\/]7\.[0-9]') -and
  -not ($_ -match 'org[\\/]hibernate\.orm[\\/][^\\/]+[\\/]7\.[0-9]')
}
$byArtifact = @{}
foreach ($entry in $entries) {
  $jar = $entry.Replace('\', '/')
  $parts = $jar.Split('/')
  $versionIndex = $null
  for ($i = $parts.Length - 2; $i -ge 1; $i--) {
    if ($parts[$i] -match '^\d+([.]\d+)+') { $versionIndex = $i; break }
  }
  if ($null -eq $versionIndex) { continue }
  $version = $parts[$versionIndex]
  $artifactKey = ($parts[0..($versionIndex - 1)] -join '/')
  $parsed = [version]'0.0.0'
  $isVersion = [version]::TryParse(($version -replace '[^0-9.].*$', ''), [ref]$parsed)
  if (-not $isVersion) {
    # Versions such as "6.6.29.Final" keep a trailing label; parse the numeric
    # prefix by matching the first three numeric groups.
    $m = [regex]::Match($version, '^(\d+)\.(\d+)\.(\d+)')
    if ($m.Success) {
      $parsed = [version]"$($m.Groups[1].Value).$($m.Groups[2].Value).$($m.Groups[3].Value)"
      $isVersion = $true
    }
  }
  if (-not $isVersion) { continue }
  $current = $byArtifact[$artifactKey]
  if ($null -eq $current -or $parsed -gt $current.Version) {
    $byArtifact[$artifactKey] = [pscustomobject]@{ Version = $parsed; Jar = $entry }
  }
}
# Boot 3.5.6 is built on Hibernate 6.x; force the whole org.hibernate tree to 6.*
# by re-selecting within the same artifact only from versions that start 6.
foreach ($key in @($byArtifact.Keys)) {
  if ($key -notmatch 'hibernate') { continue }
  $normalized = $key.Replace('\', '/')
  $candidates = $entries | Where-Object {
    $_.Replace('\', '/').StartsWith($normalized + '/')
  }
  $best = $null
  foreach ($jar in $candidates) {
    $rel = $jar.Replace('\', '/').Substring($normalized.Length + 1)
    $v = $rel.Split('/')[0]
    if ($v -notmatch '^6\.') { continue }
    $p = [version]($v -replace '[^0-9.].*$', '')
    if ($null -eq $best -or $p -gt $best.Version) {
      $best = [pscustomobject]@{ Version = $p; Jar = $jar }
    }
  }
  if ($best) { $byArtifact[$key] = $best }
}
$jars = $byArtifact.Values | ForEach-Object { $_.Jar }

$stage = Join-Path $root 'target/fat'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force -Path $stage | Out-Null
Copy-Item (Join-Path $root 'target/classes/*') $stage -Recurse -Force
Copy-Item (Join-Path $root 'src/main/resources/*') $stage -Recurse -Force

$libs = Join-Path $root 'target/fatlibs'
if (Test-Path $libs) { Remove-Item $libs -Recurse -Force }
New-Item -ItemType Directory -Force -Path $libs | Out-Null
foreach ($jar in $jars) {
  Copy-Item $jar $libs -Force
}

$outJar = Join-Path $root 'target/letnote-smoke.jar'
if (Test-Path $outJar) { Remove-Item $outJar -Force }
$manifest = Join-Path $root 'target/smoke-manifest.txt'
@('Manifest-Version: 1.0', 'Main-Class: com.letnote.LetNoteApiApplication', '') |
  Set-Content -Path $manifest -Encoding ascii
$jarTool = (Get-ChildItem 'C:\Program Files\Java' -Filter jar.exe -Recurse -ErrorAction SilentlyContinue |
  Select-Object -First 1).FullName
if (-not $jarTool) { throw 'jar.exe not found' }
& $jarTool --create --file $outJar --manifest $manifest -C $stage . -C $libs .
if ($LASTEXITCODE -ne 0) { Write-Output "jar failed: $LASTEXITCODE"; exit $LASTEXITCODE }
Write-Output "OK: wrote $outJar"
