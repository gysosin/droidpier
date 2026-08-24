package io.github.shrey113.openandroiddex.agent;

import org.junit.Test;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertThrows;

public class AgentCommandTest {
    @Test
    public void launchUsesAnArgumentArray() {
        ProcessBuilder builder = AgentCommand.processFor("app.launch", "com.example.demo");

        assertEquals("/system/bin/monkey", builder.command().get(0));
        assertEquals("com.example.demo", builder.command().get(2));
    }

    @Test
    public void invalidPackageIsRejected() {
        assertThrows(
            IllegalArgumentException.class,
            () -> AgentCommand.processFor("app.launch", "com.example;rm")
        );
    }

    @Test
    public void applicationListingUsesTheFixedPackageManagerCommand() {
        ProcessBuilder builder = AgentCommand.processFor("apps.list", null);

        assertEquals("/system/bin/cmd", builder.command().get(0));
        assertEquals("query-activities", builder.command().get(2));
    }
}
