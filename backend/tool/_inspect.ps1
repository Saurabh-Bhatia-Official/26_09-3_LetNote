# Runs the Spring Boot app in-process against an in-memory H2 database.
# Writes a java @argfile (forward slashes only) to stay under the Windows
# command-line length limit.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$classpath = (Get-Content (Join-Path $root 'target/javac-validation.args'))[2].Trim('"')
$entries = $classpath.Split(';') | Where-Object { $_ -ne '' -and $_ -match '\.jar$' }
# Pin to the project's Spring Boot line (see pom.xml: 3.5.6). The cache also
# holds 4.x/7.x artifacts which are binary-incompatible with the source.
$entries = $entries | Where-Object {
  $_ -notmatch 'org[\\/]springframework[\\/]boot[\\/][^\\/]+[\\/]4\.' -and
  $_ -notmatch 'org[\\/]springframework[\\/][^\\/]+[\\/]7\.' -and
  $_ -notmatch 'org[\\/]springframework[\\/]data[\\/][^\\/]+[\\/]4\.'
}
# The cached .m2 tree holds many versions of the same artifact. Keep only the
# highest version of each artifact so Spring Boot and its libraries agree.
$byArtifact = @{}
foreach ($entry in $entries) {
  $jar = $entry.Replace('\', '/')
  $parts = $jar.Split('/')
  if ($parts.Length -lt 3) { continue }
  $version = $parts[$parts.Length - 2]
  $artifactKey = ($parts[0..($parts.Length - 3)] -join '/')
  $parsed = [version]'0.0.0'
  $isVersion = [version]::TryParse(($version -replace '[^0-9.].*$', ''), [ref]$parsed)
  if (-not $isVersion) { continue }
  $current = $byArtifact[$artifactKey]
  if ($null -eq $current -or $parsed -gt $current.Version) {
    $byArtifact[$artifactKey] = [pscustomobject]@{ Version = $parsed; Jar = $entry }
  }
}
$cp = (($byArtifact.Values | ForEach-Object { $_.Jar }) -join ';').Replace('\', '/')
# Prepend compiled classes and resources; these carry no version segment.
$cp = (Join-Path $root 'target/classes').Replace('\', '/') + ';' +
      (Join-Path $root 'src/main/resources').Replace('\', '/') + ';' + $cp
$resources = (Join-Path $root 'src/main/resources').Replace('\', '/')

$argfile = Join-Path $root 'target/run.args'
$lines = @(
  "-classpath `"$cp`""
  '-Dspring.datasource.url=jdbc:h2:mem:smoke;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1'
  '-Dletnote.jwt.secret=smoke-secret-that-is-at-least-32-bytes-long'
  "-Dserver.port=$($env:LETNOTE_PORT)"
  'com.letnote.LetNoteApiApplication'
)
Set-Content -Path $argfile -Value $lines -Encoding ascii
Write-Output "Starting app on port $($env:LETNOTE_PORT)..."
Write-Output ("CP0=" + $cp.Substring(0,160)); Write-Output ("JARS=" + (($cp.Split(";")).Count)); Get-Content $argfile | Select-Object -First 1 | ForEach-Object { Write-Output # Runs the Spring Boot app in-process against an in-memory H2 database.
# Writes a java @argfile (forward slashes only) to stay under the Windows
# command-line length limit.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$classpath = (Get-Content (Join-Path $root 'target/javac-validation.args'))[2].Trim('"')
$entries = $classpath.Split(';') | Where-Object { $_ -ne '' -and $_ -match '\.jar$' }
# Pin to the project's Spring Boot line (see pom.xml: 3.5.6). The cache also
# holds 4.x/7.x artifacts which are binary-incompatible with the source.
$entries = $entries | Where-Object {
  $_ -notmatch 'org[\\/]springframework[\\/]boot[\\/][^\\/]+[\\/]4\.' -and
  $_ -notmatch 'org[\\/]springframework[\\/][^\\/]+[\\/]7\.' -and
  $_ -notmatch 'org[\\/]springframework[\\/]data[\\/][^\\/]+[\\/]4\.'
}
# The cached .m2 tree holds many versions of the same artifact. Keep only the
# highest version of each artifact so Spring Boot and its libraries agree.
$byArtifact = @{}
foreach ($entry in $entries) {
  $jar = $entry.Replace('\', '/')
  $parts = $jar.Split('/')
  if ($parts.Length -lt 3) { continue }
  $version = $parts[$parts.Length - 2]
  $artifactKey = ($parts[0..($parts.Length - 3)] -join '/')
  $parsed = [version]'0.0.0'
  $isVersion = [version]::TryParse(($version -replace '[^0-9.].*$', ''), [ref]$parsed)
  if (-not $isVersion) { continue }
  $current = $byArtifact[$artifactKey]
  if ($null -eq $current -or $parsed -gt $current.Version) {
    $byArtifact[$artifactKey] = [pscustomobject]@{ Version = $parsed; Jar = $entry }
  }
}
$cp = (($byArtifact.Values | ForEach-Object { $_.Jar }) -join ';').Replace('\', '/')
# Prepend compiled classes and resources; these carry no version segment.
$cp = (Join-Path $root 'target/classes').Replace('\', '/') + ';' +
      (Join-Path $root 'src/main/resources').Replace('\', '/') + ';' + $cp
$resources = (Join-Path $root 'src/main/resources').Replace('\', '/')

$argfile = Join-Path $root 'target/run.args'
$lines = @(
  "-classpath `"$cp`""
  '-Dspring.datasource.url=jdbc:h2:mem:smoke;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1'
  '-Dletnote.jwt.secret=smoke-secret-that-is-at-least-32-bytes-long'
  "-Dserver.port=$($env:LETNOTE_PORT)"
  'com.letnote.LetNoteApiApplication'
)
Set-Content -Path $argfile -Value $lines -Encoding ascii
Write-Output "Starting app on port $($env:LETNOTE_PORT)..."
& java "@$argfile"
.Substring(0,120) }

