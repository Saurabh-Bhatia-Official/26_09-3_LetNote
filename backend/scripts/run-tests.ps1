# Runs the compiled JUnit 5 tests without Maven, using the local Maven cache.
# Requires scripts/compile-javac.ps1 -Target test to have been run first.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$m2 = Join-Path $env:USERPROFILE ".m2\repository"

$pins = @(
  "org\springframework\boot\spring-boot\3.5.6",
  "org\springframework\boot\spring-boot-autoconfigure\3.5.6",
  "org\springframework\boot\spring-boot-actuator\3.5.6",
  "org\springframework\boot\spring-boot-actuator-autoconfigure\3.5.6",
  "org\springframework\boot\spring-boot-test\3.5.6",
  "org\springframework\boot\spring-boot-test-autoconfigure\3.5.6",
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
  "org\springframework\spring-test\6.2.11",
  "org\springframework\data\spring-data-jpa\3.5.5",
  "org\springframework\data\spring-data-commons\3.5.5",
  "org\springframework\security\spring-security-core\6.5.6",
  "org\springframework\security\spring-security-web\6.5.6",
  "org\springframework\security\spring-security-config\6.5.6",
  "org\springframework\security\spring-security-crypto\6.5.6",
  "org\springframework\security\spring-security-test\6.5.5",
  "org\hibernate\orm\hibernate-core\6.6.29.Final",
  "com\fasterxml\jackson\core\jackson-databind\2.19.2",
  "com\fasterxml\jackson\core\jackson-core\2.19.2",
  "com\fasterxml\jackson\core\jackson-annotations\2.19.2",
  "com\fasterxml\jackson\datatype\jackson-datatype-jsr310\2.19.2",
  "io\jsonwebtoken\jjwt-api\0.12.6",
  "io\jsonwebtoken\jjwt-impl\0.12.6",
  "io\jsonwebtoken\jjwt-jackson\0.12.6",
  "org\flywaydb\flyway-core\11.7.2",
  "org\flywaydb\flyway-database-postgresql\11.7.2",
  "com\h2database\h2\2.3.232",
  "org\apache\tomcat\embed\tomcat-embed-core\10.1.48",
  "org\apache\tomcat\embed\tomcat-embed-el\10.1.48",
  "jakarta\persistence\jakarta.persistence-api\3.1.0",
  "jakarta\validation\jakarta.validation-api\3.0.2",
  "jakarta\annotation\jakarta.annotation-api\2.1.1",
  "org\apache\tomcat\embed\tomcat-embed-core\10.1.48",
  "jakarta\transaction\jakarta.transaction-api\2.0.1",
  "jakarta\xml\bind\jakarta.xml.bind-api\4.0.2",
  "org\glassfish\jaxb\jaxb-runtime\4.0.5",
  "org\slf4j\slf4j-api\2.0.17",
  "org\slf4j\jul-to-slf4j\2.0.17",
  "ch\qos\logback\logback-classic\1.5.20",
  "ch\qos\logback\logback-core\1.5.20",
  "com\zaxxer\HikariCP\6.3.3",
  "org\hibernate\validator\hibernate-validator\9.0.1.Final",
  "com\jayway\jsonpath\json-path\2.9.0",
  "net\minidev\json-smart\2.5.1",
  "net\minidev\accessors-smart\2.5.1",
  "org\ow2\asm\asm\9.7.1",
  "org\jboss\logging\jboss-logging\3.6.1.Final",
  "org\junit\jupiter\junit-jupiter-api\5.12.2",
  "org\junit\jupiter\junit-jupiter-engine\5.12.2",
  "org\junit\platform\junit-platform-commons\1.12.2",
  "org\junit\platform\junit-platform-engine\1.12.2",
  "org\junit\platform\junit-platform-launcher\1.12.2",
  "org\assertj\assertj-core\3.27.4",
  "org\hamcrest\hamcrest\2.2",
  "org\opentest4j\opentest4j\1.3.0",
  "org\apiguardian\apiguardian-api\1.1.2"
)

$jars = New-Object System.Collections.Generic.List[string]
foreach ($pin in $pins) {
  $dir = Join-Path $m2 $pin
  if (-not (Test-Path $dir)) { Write-Warning "missing: $pin"; continue }
  Get-ChildItem $dir -Filter *.jar | Where-Object { $_.Name -notmatch 'sources|javadoc' } |
  ForEach-Object { $jars.Add($_.FullName) }
}

$extraPatterns = '(?i)^(jakarta\.(el|xml\.bind|activation)|angus-|antlr4-runtime|byte-buddy|classmate|jandex|jboss-logging|hibernate-models|hibernate-commons-annotations|micrometer-(core|commons|observation)|snakeyaml|logback-(classic|core)|slf4j-api|commons-lang3|jaxb-|istack|stax2|woodstox|txw2|log4j-to-slf4j|jul-to-slf4j)'
Get-ChildItem $m2 -Recurse -Filter *.jar |
Where-Object { $_.Name -match $extraPatterns -and $_.Name -notmatch 'sources|javadoc' } |
Where-Object { $_.FullName -notmatch 'slf4j-api\\1\.' -and $_.FullName -notmatch 'HikariCP\\[57]\.0' -and $_.FullName -notmatch 'logback-(classic|core)\\1\.[0-4]|logback-(classic|core)\\1\.5\.[0-9]\\' -and $_.FullName -notmatch 'hibernate-validator\\[89]\.0\.[23]' -and $_.FullName -notmatch 'jboss-logging\\3\.(5|6\.3)' -and $_.FullName -notmatch 'json-smart\\(?!2\.5\.1)' -and $_.FullName -notmatch 'accessors-smart\\(?!2\.5\.1)' -and $_.FullName -notmatch 'asm\\asm\\(?!9\.7\.1)' } |
ForEach-Object { if (-not $jars.Contains($_.FullName)) { $jars.Add($_.FullName) } }

$classes = Join-Path $root "build\classes"
$testClasses = Join-Path $root "build\test-classes"
# Copy resources so application.yml and Flyway migrations are on the classpath.
$resources = Join-Path $root "src\main\resources"
Copy-Item (Join-Path $resources "*") $classes -Recurse -Force
$classpath = ((@($classes, $testClasses, (Join-Path $root 'build')) + ($jars | Select-Object -Unique)) -join ';')
[IO.File]::WriteAllText((Join-Path $root "build\classpath.txt"), $classpath)

$runner = Join-Path $root "build\RunTests.java"
$runnerSource = @'
import org.junit.platform.launcher.*;
import org.junit.platform.launcher.core.*;
import org.junit.platform.launcher.listeners.*;
import static org.junit.platform.engine.discovery.DiscoverySelectors.selectClass;

public class RunTests {
  public static void main(String[] args) throws Exception {
    var builder = LauncherDiscoveryRequestBuilder.request();
    String list = System.getProperty("letnote.tests", "");
    java.io.File file = new java.io.File("build/test-classes.txt");
    if (file.exists()) {
      for (String line : java.nio.file.Files.readAllLines(file.toPath())) {
        if (!line.isBlank()) builder.selectors(selectClass(Class.forName(line.trim())));
      }
    }
    for (String name : args) builder.selectors(selectClass(Class.forName(name)));
    for (String name : list.split(",")) {
      if (!name.isBlank()) builder.selectors(selectClass(Class.forName(name.trim())));
    }
    var request = builder.build();
    var listener = new SummaryGeneratingListener();
    LauncherFactory.create().execute(request, listener);
    var summary = listener.getSummary();
    var out = new java.io.PrintWriter(System.out);
    summary.printTo(out);
    summary.printFailuresTo(out, 20);
    out.flush();
    System.exit(summary.getTotalFailureCount() > 0 ? 1 : 0);
  }
}
'@
[IO.File]::WriteAllText($runner, $runnerSource)

& javac -cp $classpath -d (Join-Path $root "build") $runner
if ($LASTEXITCODE -ne 0) { throw "runner compile failed" }

$testNames = @(
  "com.letnote.LetNoteApiApplicationTests",
  "com.letnote.AuthSecurityTests",
  "com.letnote.SyncEngineTests",
  "com.letnote.TaskModuleTests"
)

# Pass test classes via a file (Windows PowerShell 5.1 mangles ';' and ':' in
# native arguments, so -cp and -D on the command line are unreliable).
[IO.File]::WriteAllLines((Join-Path $root "build\test-classes.txt"), $testNames)
& java -cp "$classpath" RunTests
exit $LASTEXITCODE
