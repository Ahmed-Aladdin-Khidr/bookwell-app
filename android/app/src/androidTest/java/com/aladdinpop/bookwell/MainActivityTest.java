package com.aladdinpop.bookwell;

import androidx.test.platform.app.InstrumentationRegistry;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.junit.runners.Parameterized;
import org.junit.runners.Parameterized.Parameters;
import pl.leancode.patrol.PatrolJUnitRunner;

@RunWith(Parameterized.class)
public class MainActivityTest {
    private final String testName;
    public MainActivityTest(String testName) { this.testName = testName; }
    @Parameters(name = "{0}")
    public static Object[] cases() {
        PatrolJUnitRunner runner = (PatrolJUnitRunner) InstrumentationRegistry.getInstrumentation();
        runner.setUp(MainActivity.class);
        runner.waitForPatrolAppService();
        return runner.listDartTests();
    }
    @Test
    public void runFlutterJourney() {
        ((PatrolJUnitRunner) InstrumentationRegistry.getInstrumentation()).runDartTest(testName);
    }
}
