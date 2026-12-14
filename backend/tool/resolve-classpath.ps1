# Builds a canonical, BOM-managed classpath for the local offline environment.
#
# This machine has no Maven/Gradle, but the local ~/.m2 cache contains many
# unrelated versions of the same artifacts (Boot 4.x, Security 7.x, Hibernate
# 7.x, Jackson 3.x, Tomcat 11, ...). Mixing them produces a Spring context that
# fails with "bean named 'entityManagerFactory' could not be found". This script
# resolves dependency versions the way Maven does:
#   1. Read the imported BOMs (spring-boot-dependencies and the Jackson / Spring
#      Data / Security BOMs it imports), resolving ${properties}.
#   2. Walk pom.xml transitively, honouring <exclusions>, <optional> and <scope>.
#   3. Nearest-wins conflict resolution, then pick the matching jar from ~/.m2.
#
# Outputs:
#   target/classpath.txt       runtime+compile classpath (semicolon separated)
#   target/test-classpath.txt  adds test scope
#   target/libs/*.jar          runtime jars, for packaging a runnable jar
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$m2 = if ($env:MAVEN_REPO) { $env:MAVEN_REPO } else { Join-Path $env:USERPROFILE '.m2/repository' }

$script:ManagedVersions = [System.Collections.Generic.Dictionary[string,string]]::new()
$script:BomImports = @{}
$script:PomCache = @{}

# --- Deterministic jar ordering (dependency-depth, then discovery) ----------
# The JVM uses the first class found on the classpath, so order by depth like
# Maven: a direct dependency always shadows a transitive one.
$script:GlobalOrder = 0
$script:SelectionOrder = @{}

# SharedContext: "group:artifact" -> properties visible to that pom (its own
# properties plus everything inherited from the imported BOM chain).
$script:SharedContext = @{}

function Get-Pom([string]$group, [string]$artifact, [string]$version) {
  $key = "$group`:$artifact`:$version"
  if ($script:PomCache.ContainsKey($key)) { return $script:PomCache[$key] }
  $path = Join-Path $m2 (($group.Replace('.', '\')) + "\$artifact\$version\$artifact-$version.pom")
  $pom = $null
  if (Test-Path $path) {
    [xml]$pom = Get-Content $path -Raw -Encoding UTF8
  }
  $script:PomCache[$key] = $pom
  return $pom
}

function Get-JarPath([string]$group, [string]$artifact, [string]$version) {
  return Join-Path $m2 (($group.Replace('.', '\')) + "\$artifact\$version\$artifact-$version.jar")
}

# Expands ${...} against a property context, then against the pom itself.
function Expand-Value([string]$value, $pom, [hashtable]$ctx) {
  # The [string] parameter type coerces $null to "", so test for empty as well.
  if ([string]::IsNullOrEmpty($value)) { return $null }
  $result = $value.Trim()
  for ($pass = 0; $pass -lt 10; $pass++) {
    if ($result -notmatch '\$\{') { break }
    $result = [regex]::Replace($result, '\$\{([^}]+)\}', {
        param($m)
        $key = $m.Groups[1].Value
        if ($ctx -and $ctx.ContainsKey($key) -and $ctx[$key]) { return [string]$ctx[$key] }
        if ($pom -and $pom.project.properties) {
          $node = $pom.project.properties.SelectSingleNode($key)
          if ($node -and $node.InnerText) { return $node.InnerText.Trim() }
        }
        if ($key.StartsWith('project.')) {
          $short = $key.Substring(8)
          if ($pom -and $pom.project.properties) {
            $node = $pom.project.properties.SelectSingleNode($short)
            if ($node -and $node.InnerText) { return $node.InnerText.Trim() }
          }
        }
        return $m.Value
      })
  }
  return $result
}

function New-Context($pom, $parentCtx) {
  $ctx = @{}
  if ($parentCtx) { foreach ($k in $parentCtx.Keys) { $ctx[$k] = $parentCtx[$k] } }
  if ($pom -and $pom.project.properties) {
    foreach ($prop in $pom.project.properties.ChildNodes) {
      if ($prop.NodeType -eq 'Element') { $ctx[$prop.Name] = $prop.InnerText.Trim() }
    }
  }
  return $ctx
}

# Records dependencyManagement entries, importing BOMs as they are found.
function Import-Managed($pom, [hashtable]$ctx) {
  if (-not $pom -or -not $pom.project.dependencyManagement) { return }
  $deps = $pom.project.dependencyManagement.dependencies
  if (-not $deps -or -not $deps.dependency) { return }
  foreach ($dep in $deps.dependency) {
    $g = Expand-Value $dep.groupId $pom $ctx
    $a = Expand-Value $dep.artifactId $pom $ctx
    $v = Expand-Value $dep.version $pom $ctx
    $scope = Expand-Value $dep.scope $pom $ctx
    # Unresolved versions (a BOM property with no value) are treated as
    # "not managed" so the consumer's own default/nearest version is used.
    if ($scope -eq 'import' -and $dep.type -eq 'pom') {
      Import-Bom $g $a $v
      continue
    }
    if (-not $g -or -not $a -or -not $v) { continue }
    if (-not $script:ManagedVersions.ContainsKey("$g`:$a")) {
      $script:ManagedVersions["$g`:$a"] = $v
    }
  }
}

function Import-Bom([string]$group, [string]$artifact, [string]$version) {
  $key = "$group`:$artifact`:$version"
  if ($script:BomImports.ContainsKey($key)) { return }
  $script:BomImports[$key] = $true
  $pom = Get-Pom $group $artifact $version
  if ($null -eq $pom) { Write-Warning "BOM not cached: $key"; return }
  $ctx = New-Context $pom $null
  $ctx['project.version'] = $version
  $ctx['project.groupId'] = $group
  $ctx['project.artifactId'] = $artifact
  if ($pom.project.parent) {
    $pg = Expand-Value $pom.project.parent.groupId $pom $ctx
    $pa = Expand-Value $pom.project.parent.artifactId $pom $ctx
    $pv = Expand-Value $pom.project.parent.version $pom $ctx
    # Spring Boot's parent pom inherits most version properties from the BOM,
    # but some (e.g. the Java release) live there.
    Import-Parent-Properties $pg $pa $pv $ctx
  }
  # Properties from the imported BOM chain are visible to every dependency pom
  # (e.g. spring-data-jpa's ${springdata.commons}).
  foreach ($k in $ctx.Keys) {
    if (-not $script:SharedContext.ContainsKey($k)) { $script:SharedContext[$k] = $ctx[$k] }
  }
  Import-Managed $pom $ctx
}

function Import-Parent-Properties([string]$group, [string]$artifact, [string]$version, [hashtable]$ctx) {
  if (-not $group) { return }
  $pom = Get-Pom $group $artifact $version
  if ($null -eq $pom) { return }
  if ($pom.project.properties) {
    foreach ($prop in $pom.project.properties.ChildNodes) {
      if ($prop.NodeType -eq 'Element' -and -not $ctx.ContainsKey($prop.Name)) {
        $ctx[$prop.Name] = $prop.InnerText.Trim()
      }
    }
  }
  if ($pom.project.parent) {
    $pg = Expand-Value $pom.project.parent.groupId $pom $ctx
    $pa = Expand-Value $pom.project.parent.artifactId $pom $ctx
    $pv = Expand-Value $pom.project.parent.version $pom $ctx
    Import-Parent-Properties $pg $pa $pv $ctx
  }
}

$appPomPath = Join-Path $root 'pom.xml'
[xml]$appPom = Get-Content $appPomPath -Raw -Encoding UTF8
$bootVersion = Expand-Value $appPom.project.parent.version $appPom @{}
Import-Bom 'org.springframework.boot' 'spring-boot-dependencies' $bootVersion

$appProps = New-Context $appPom $null
Write-Output "BOM: Spring Boot $bootVersion -> $($script:ManagedVersions.Count) managed versions"

# --- Transitive resolution --------------------------------------------------
function New-Coord($dep, $pom, [hashtable]$ctx, [int]$depth) {
  $g = Expand-Value $dep.groupId $pom $ctx
  $a = Expand-Value $dep.artifactId $pom $ctx
  $v = Expand-Value $dep.version $pom $ctx
  $type = Expand-Value $dep.type $pom $ctx
  $scope = Expand-Value $dep.scope $pom $ctx
  if (-not $scope) { $scope = 'compile' }
  # Maven semantics: a dependencyManagement entry (the Boot BOM) pins the
  # version of every transitive dependency. Only a dependency declared directly
  # in this project's own pom may override it with a literal version. Without
  # this, some cached third-party poms leak stale pins (e.g. jackson-core
  # 2.18.3, slf4j-api 2.0.11) that are not even present in the local cache.
  $managed = $null
  if ($script:ManagedVersions.ContainsKey("$g`:$a")) { $managed = $script:ManagedVersions["$g`:$a"] }
  $declared = $dep.version
  $declaredLiteral = -not [string]::IsNullOrEmpty($declared) -and ($declared -notmatch '\$\{')
  if ($managed) {
    if ($depth -gt 0 -or -not $declaredLiteral) { $v = $managed }
  } elseif ([string]::IsNullOrEmpty($v) -or ($v -match '\$\{')) {
    $v = $null
  }
  $exclusions = @()
  if ($dep.exclusions -and $dep.exclusions.exclusion) {
    foreach ($ex in $dep.exclusions.exclusion) {
      $eg = Expand-Value $ex.groupId $pom $ctx
      $ea = Expand-Value $ex.artifactId $pom $ctx
      $exclusions += "$eg`:$ea"
    }
  }
  return [pscustomobject]@{
    group        = $g
    artifact     = $a
    version      = $v
    type         = $type
    scope        = $scope
    optional     = ($dep.optional -eq 'true')
    depth        = $depth
    exclusions   = $exclusions
  }
}

function Merge-Scope([string]$parent, [string]$child) {
  if ($child -eq 'test' -or $parent -eq 'test') { return 'test' }
  if ($child -eq 'provided' -or $parent -eq 'provided') { return 'provided' }
  if ($child -eq 'runtime' -or $parent -eq 'runtime') { return 'runtime' }
  return 'compile'
}

$selected = @{}
$queue = New-Object System.Collections.Generic.Queue[object]

foreach ($dep in $appPom.project.dependencies.dependency) {
  if ($null -eq $dep.groupId) { continue }
  $coord = New-Coord $dep $appPom $appProps 0
  $queue.Enqueue([pscustomobject]@{ coord = $coord; excluded = @() })
}

while ($queue.Count -gt 0) {
  $item = $queue.Dequeue()
  $coord = $item.coord
  if (-not $coord.group -or -not $coord.artifact) { continue }
  if ($coord.optional) { continue }
  $key = "$($coord.group):$($coord.artifact)"
  if ($item.excluded -contains $key) { continue }
  if ($selected.ContainsKey($key)) { continue }   # nearest definition wins
  $selected[$key] = $coord
  $script:SelectionOrder[$key] = $script:GlobalOrder++
  if (-not $coord.version) { Write-Warning "No version for $key"; continue }
  if (-not (Test-Path (Get-JarPath $coord.group $coord.artifact $coord.version))) {
    # Skip optional/compiler-only artifacts that are simply not cached here.
    continue
  }

  $childPom = Get-Pom $coord.group $coord.artifact $coord.version
  if ($null -eq $childPom) { continue }
  $ctx = New-Context $childPom $script:SharedContext
  $ctx['project.version'] = $coord.version
  $ctx['project.groupId'] = $coord.group
  $ctx['project.artifactId'] = $coord.artifact
  if (-not $childPom.project.dependencies -or -not $childPom.project.dependencies.dependency) { continue }
  foreach ($dep in $childPom.project.dependencies.dependency) {
    $next = New-Coord $dep $childPom $ctx ($coord.depth + 1)
    if ($next.optional) { continue }
    $next.scope = Merge-Scope $coord.scope $next.scope
    # Test deps of libraries never reach our compile/runtime/test classpath.
    if ($next.scope -eq 'test' -and $coord.scope -ne 'test') { continue }
    $queue.Enqueue([pscustomobject]@{
        coord    = $next
        excluded = @($item.excluded + $coord.exclusions + $next.exclusions)
      })
  }
}

function Get-Jars([string[]]$scopes) {
  $jars = @()
  foreach ($key in $selected.Keys) {
    $coord = $selected[$key]
    if ($scopes -notcontains $coord.scope) { continue }
    $jar = Get-JarPath $coord.group $coord.artifact $coord.version
    if (Test-Path $jar) {
      $jars += [pscustomobject]@{ depth = $coord.depth; order = $script:SelectionOrder[$key]; path = $jar }
    }
  }
  return @($jars | Sort-Object depth, order | ForEach-Object { $_.path })
}

# Deterministic order so repeated runs produce identical classpaths.
$mainJars = Get-Jars @('compile', 'runtime')
$testJars = Get-Jars @('compile', 'runtime', 'test')

$mainDirs = @((Join-Path $root 'target/classes'), (Join-Path $root 'src/main/resources'))
$testDirs = @((Join-Path $root 'target/test-classes'))

$mainCp = ($mainDirs + $mainJars) -join ';'
$testCp = ($testDirs + $mainDirs + $testJars) -join ';'

New-Item -ItemType Directory -Force -Path (Join-Path $root 'target') | Out-Null
Set-Content -Path (Join-Path $root 'target/classpath.txt') -Value $mainCp -Encoding UTF8 -NoNewline
Set-Content -Path (Join-Path $root 'target/test-classpath.txt') -Value $testCp -Encoding UTF8 -NoNewline

$libs = Join-Path $root 'target/libs'
if (Test-Path $libs) { Remove-Item $libs -Recurse -Force }
New-Item -ItemType Directory -Force -Path $libs | Out-Null
foreach ($jar in $mainJars) { Copy-Item $jar $libs -Force }

function Show-Version([string]$key) {
  if ($selected.ContainsKey($key)) { return $selected[$key].version }
  return '?'
}
Write-Output "Resolved $($selected.Count) artifacts, $($mainJars.Count) runtime jars."
Write-Output ("framework={0} security={1} data={2} hibernate={3} jackson={4} tomcat={5} h2={6} postgres={7} flyway={8}" -f `
    (Show-Version 'org.springframework:spring-core'),
  (Show-Version 'org.springframework.security:spring-security-core'),
  (Show-Version 'org.springframework.data:spring-data-jpa'),
  (Show-Version 'org.hibernate.orm:hibernate-core'),
  (Show-Version 'com.fasterxml.jackson.core:jackson-databind'),
  (Show-Version 'org.apache.tomcat.embed:tomcat-embed-core'),
  (Show-Version 'com.h2database:h2'),
  (Show-Version 'org.postgresql:postgresql'),
  (Show-Version 'org.flywaydb:flyway-core'))
