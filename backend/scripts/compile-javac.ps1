# Compiles the Spring backend with javac against the local Maven cache.
# Used when Maven is unavailable in the environment. Not a replacement for `mvn test`.
param(
  [string]$Target = "compile"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$m2 = Join-Path $env:USERPROFILE ".m2\repository"

# Versions pinned by Spring Boot 3.5.6's dependency management.
$pins = @(
  "org\springframework\boot\spring-boot\3.5.6",
  "org\springframework\boot\spring-boot-autoconfigure\3.5.6",
  "org\springframework\boot\spring-boot-actuator\3.5.6",
  "org\springframework\boot\spring-boot-actuator-autoconfigure\3.5.6",
  "org\springframework\spring-core\6.2.11",
  "org\springframework\spring-beans\6.2.11",
  "org\springframework\spring-context\6.2.11",
  "org\springframework\spring-aop\6.2.11",
  "org\springframework\spring-expression\6.2.11",
  "org\springframework\spring-jcl\6.2.11",
  "org\springframework\spring-web\6.2.11",
  "org\springframework\spring-webmvc\6.2.11",
  "org\springframework\spring-tx\6.2.11",
  "org\springframework\spring-jdbc\6.2.11",
  "org\springframework\spring-orm\6.2.11",
  "org\springframework\data\spring-data-jpa\3.5.5",
  "org\springframework\data\spring-data-commons\3.5.5",
  "org\springframework\security\spring-security-core\6.5.6",
  "org\springframework\security\spring-security-web\6.5.6",
  "org\springframework\security\spring-security-config\6.5.6",
  "org\springframework\security\spring-security-crypto\6.5.6",
  "org\hibernate\orm\hibernate-core\6.6.29.Final",
  "com\fasterxml\jackson\core\jackson-databind\2.19.2",
  "com\fasterxml\jackson\core\jackson-core\2.19.2",
  "com\fasterxml\jackson\core\jackson-annotations\2.19.2",
  "io\jsonwebtoken\jjwt-api\0.12.6",
  "org\flywaydb\flyway-core\11.7.2",
  "org\flywaydb\flyway-database-postgresql\11.7.2",
  "com\h2database\h2\2.3.232",
  "org\postgresql\postgresql\42.7.7",
  "org\apache\tomcat\embed\tomcat-embed-core\10.1.48",
  "org\apache\tomcat\embed\tomcat-embed-el\10.1.48",
  "jakarta\persistence\jakarta.persistence-api\3.1.0",
  "jakarta\validation\jakarta.validation-api\3.0.2",
  "jakarta\annotation\jakarta.annotation-api\2.1.1",
  "org\apache\tomcat\embed\tomcat-embed-core\10.1.48",
  "jakarta\transaction\jakarta.transaction-api\2.0.1",
  "org\slf4j\slf4j-api\2.0.17",
  "org\hibernate\validator\hibernate-validator\9.0.1.Final",
  "org\jboss\logging\jboss-logging\3.6.1.Final",
  "com\zaxxer\HikariCP\6.3.3"
)

$jars = New-Object System.Collections.Generic.List[string]
foreach ($pin in $pins) {
  $dir = Join-Path $m2 $pin
  if (-not (Test-Path $dir)) { Write-Warning "missing: $pin"; continue }
  Get-ChildItem $dir -Filter *.jar | Where-Object { $_.Name -notmatch 'sources|javadoc' } |
    ForEach-Object { $jars.Add($_.FullName) }
}

# Transitive runtime jars added from the cache of any already-built Boot app.
$extraPatterns = '(?i)^(jakarta\.(el|xml\.bind|activation)|angus-|antlr4-runtime|byte-buddy|classmate|jandex|jboss-logging|hibernate-models|hibernate-commons-annotations|micrometer-(core|commons|observation)|snakeyaml|logback-|slf4j-api|commons-lang3|jaxb-|istack|stax2|woodstox|txw2|jakarta\.mail|spring-jcl)'
Get-ChildItem $m2 -Recurse -Filter *.jar |
  Where-Object { $_.Name -match $extraPatterns -and $_.Name -notmatch 'sources|javadoc' -and $_.FullName -notmatch 'slf4j-api\\1\.|hibernate-validator\\[89]\.0\.[23]|jboss-logging\\3\.(5|6\.3)|HikariCP\\[57]\.0' } |
  ForEach-Object { if (-not $jars.Contains($_.FullName)) { $jars.Add($_.FullName) } }

$classpath = ($jars | Select-Object -Unique) -join ';'
$out = Join-Path $root "build\classes"
$sources = Get-ChildItem (Join-Path $root "src\main\java") -Recurse -Filter *.java | ForEach-Object { $_.FullName }
New-Item -ItemType Directory -Force -Path $out | Out-Null

Write-Host "Compiling $($sources.Count) sources against $($jars.Count) jars"
& javac -encoding UTF-8 -source 21 -target 21 -parameters -nowarn -proc:none -cp $classpath -d $out $sources
if ($LASTEXITCODE -ne 0 -or $Error.Count -gt 0) { throw "javac failed" }
Write-Host "Main sources compiled to $out"

if ($Target -eq "test") {
  # Test sources need the test-only dependencies plus the JUnit platform.
  $testPins = @(
    "org\springframework\boot\spring-boot-test\3.5.6",
    "org\springframework\boot\spring-boot-test-autoconfigure\3.5.6",
    "org\springframework\spring-test\6.2.11",
    "org\springframework\security\spring-security-test\6.5.6",
    "org\assertj\assertj-core",
    "org\junit\jupiter\junit-jupiter-api",
    "org\junit\platform\junit-platform-commons",
    "org\opentest4j\opentest4j",
    "org\apiguardian\apiguardian-api",
    "org\hamcrest\hamcrest\2.2"
  )
  foreach ($pin in $testPins) {
    $dir = Join-Path $m2 $pin
    if (Test-Path $dir) {
      Get-ChildItem $dir -Filter *.jar -Recurse | Where-Object { $_.Name -notmatch 'sources|javadoc' } |
        ForEach-Object { if (-not $jars.Contains($_.FullName)) { $jars.Add($_.FullName) } }
    }
  }
  $testClasspath = (($jars | Select-Object -Unique) + $out) -join ';'
  $testOut = Join-Path $root "build\test-classes"
  New-Item -ItemType Directory -Force -Path $testOut | Out-Null
  $testSources = Get-ChildItem (Join-Path $root "src\test\java") -Recurse -Filter *.java | ForEach-Object { $_.FullName }
  Write-Host "Compiling $($testSources.Count) test sources"
  & javac -encoding UTF-8 -source 21 -target 21 -parameters -nowarn -proc:none -cp $testClasspath -d $testOut $testSources
  if ($LASTEXITCODE -ne 0) { throw "test javac failed" }
  Write-Host "Test sources compiled to $testOut"
}
