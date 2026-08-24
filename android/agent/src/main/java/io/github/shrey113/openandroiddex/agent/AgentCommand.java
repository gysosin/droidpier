package io.github.shrey113.openandroiddex.agent;

import java.util.regex.Pattern;

final class AgentCommand {
    private static final Pattern PACKAGE = Pattern.compile("^[A-Za-z][A-Za-z0-9_]*(?:\\.[A-Za-z][A-Za-z0-9_]*)+$");

    private AgentCommand() {}

    static ProcessBuilder processFor(String type, String packageName) {
        return switch (type) {
            case "apps.list" -> new ProcessBuilder(
                "/system/bin/cmd", "package", "query-activities", "--brief",
                "-a", "android.intent.action.MAIN",
                "-c", "android.intent.category.LAUNCHER"
            );
            case "app.launch" -> packageCommand(
                packageName,
                "/system/bin/monkey", "-p", packageName, "-c",
                "android.intent.category.LAUNCHER", "1"
            );
            case "app.force_stop" -> packageCommand(
                packageName,
                "/system/bin/am", "force-stop", packageName
            );
            default -> throw new IllegalArgumentException("Unsupported command type");
        };
    }

    private static ProcessBuilder packageCommand(String packageName, String... command) {
        if (packageName == null || !PACKAGE.matcher(packageName).matches()) {
            throw new IllegalArgumentException("Invalid Android package name");
        }
        return new ProcessBuilder(command);
    }
}
