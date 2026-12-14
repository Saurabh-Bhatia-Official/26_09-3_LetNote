# Compiles main + test sources and runs the JUnit suite offline (no Maven),
# using target/test-classpath.txt produced by tool/resolve-classpath.ps1.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

$cp = [IO.File]::ReadAllText((Join-Path $root 'target/test-classpath.txt')).Trim()
# Maven Surefire injects junit-platform-launcher; resolve it here explicitly so
# the same suite can run without Maven.
$launcher = Join-Path $env:USERPROFILE '.m2/repository/org/junit/platform/junit-platform-launcher/1.12.2/junit-platform-launcher-1.12.2.jar'
if ((Test-Path $launcher) -and -not $cp.Contains('junit-platform-launcher')) { $cp = $cp + ';' + $launcher }
$mainOut = Join-Path $root 'target/classes'
$testOut = Join-Path $root 'target/test-classes'
New-Item -ItemType Directory -Force -Path $mainOut, $testOut | Out-Null

function Compile([string[]]$sources, [string]$out, [string]$classpath, [string]$argfile) {
  if ($sources.Count -eq 0) { throw "No sources for $argfile" }
  # javac handles the full classpath natively; an @argfile mangles the long
  # Windows separator list, so only the source file list goes through a file.
  $srcFile = Join-Path $root "target/$argfile"
  # In an @argfile a backslash is an escape character, so use forward slashes.
  Set-Content -Path $srcFile -Value ($sources | ForEach-Object { '"' + $_.Replace('\', '/') + '"' }) -Encoding ascii
  & javac -proc:none -encoding UTF-8 -nowarn -parameters -classpath $classpath -d $out "@$srcFile"
  if ($LASTEXITCODE -ne 0) { throw "javac failed for $argfile" }
}

$mainSources = Get-ChildItem (Join-Path $root 'src/main/java') -Recurse -Filter *.java | ForEach-Object { $_.FullName }
Compile $mainSources $mainOut $cp 'compile.args'
Write-Output "Compiled $($mainSources.Count) main sources."

# Resources must be on the runtime classpath for Flyway + application.yml.
$resOut = Join-Path $mainOut ''
Copy-Item (Join-Path $root 'src/main/resources/*') $resOut -Recurse -Force

$testSources = Get-ChildItem (Join-Path $root 'src/test/java') -Recurse -Filter *.java | ForEach-Object { $_.FullName }
Compile $testSources $testOut $cp 'compile-test.args'
Write-Output "Compiled $($testSources.Count) test sources."

# Minimal JUnit Platform launcher (same approach the project used before).
$runner = Join-Path $root 'target/RunTests.java'
@'
import org.junit.platform.launcher.*;
import org.junit.platform.launcher.core.*;
import org.junit.platform.launcher.listeners.*;
import static org.junit.platform.engine.discovery.DiscoverySelectors.selectClass;

public class RunTests {
  public static void main(String[] args) throws Exception {
    var builder = LauncherDiscoveryRequestBuilder.request();
    for (String name : args) builder.selectors(selectClass(Class.forName(name)));
    var listener = new SummaryGeneratingListener();
    LauncherFactory.create().execute(builder.build(), listener);
    var summary = listener.getSummary();
    var out = new java.io.PrintWriter(System.out);
    summary.printTo(out);
    summary.printFailuresTo(out, 50);
    out.flush();
    System.exit(summary.getTotalFailureCount() > 0 ? 1 : 0);
  }
}
'@ | Set-Content -Path $runner -Encoding ascii

& javac -cp $cp -d (Join-Path $root 'target') $runner
if ($LASTEXITCODE -ne 0) { throw 'runner compile failed' }
$cp = (Join-Path $root 'target') + ';' + $cp

$tests = @(
  'com.letnote.LetNoteApiApplicationTests',
  'com.letnote.AuthSecurityTests',
  'com.letnote.SyncEngineTests',
  'com.letnote.TaskModuleTests'
)
Write-Output "Running $($tests.Count) test classes..."
& java -cp $cp RunTests @tests
exit $LASTEXITCODE
