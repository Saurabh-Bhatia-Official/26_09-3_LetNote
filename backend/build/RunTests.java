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