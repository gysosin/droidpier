package io.github.shrey113.openandroiddex.agent;

import org.json.JSONObject;
import org.json.JSONArray;

import java.io.BufferedReader;
import java.io.BufferedWriter;
import java.io.InputStreamReader;
import java.io.OutputStreamWriter;
import java.net.InetAddress;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.UUID;
import java.util.regex.Pattern;

public final class Main {
    private static final Pattern TOKEN = Pattern.compile("^[A-Za-z0-9_-]{32,128}$");

    private Main() {}

    public static void main(String[] args) throws Exception {
        Configuration configuration = Configuration.parse(args);
        while (!Thread.currentThread().isInterrupted()) {
            try {
                runSession(configuration);
            } catch (Exception error) {
                System.err.println("agent session ended: " + error.getClass().getSimpleName());
                Thread.sleep(2000);
            }
        }
    }

    private static void runSession(Configuration configuration) throws Exception {
        try (Socket socket = new Socket(InetAddress.getLoopbackAddress(), configuration.port());
             BufferedReader input = new BufferedReader(new InputStreamReader(
                 socket.getInputStream(), StandardCharsets.UTF_8));
             BufferedWriter output = new BufferedWriter(new OutputStreamWriter(
                 socket.getOutputStream(), StandardCharsets.UTF_8))) {
            socket.setKeepAlive(true);
            send(output, "agent.hello", new JSONObject()
                .put("sessionToken", configuration.token())
                .put("capabilities", new JSONArray()
                    .put("app.launch")
                    .put("app.force_stop")));
            String line;
            while ((line = input.readLine()) != null) {
                handle(line, output);
            }
        }
    }

    private static void handle(String line, BufferedWriter output) throws Exception {
        JSONObject message = new JSONObject(line);
        if (message.optInt("v") != 1) return;
        String type = message.optString("type");
        if ("ping".equals(type)) {
            send(output, "pong", new JSONObject().put("replyTo", message.optString("id")));
            return;
        }
        if ("app.launch".equals(type) || "app.force_stop".equals(type)) {
            String packageName = message.optJSONObject("data").optString("packageName");
            Process process = AgentCommand.processFor(type, packageName)
                .redirectErrorStream(true)
                .start();
            int exitCode = process.waitFor();
            send(output, "command.result", new JSONObject()
                .put("replyTo", message.optString("id"))
                .put("success", exitCode == 0));
        }
    }

    private static void send(BufferedWriter output, String type, JSONObject data) throws Exception {
        JSONObject envelope = new JSONObject()
            .put("v", 1)
            .put("id", UUID.randomUUID().toString())
            .put("type", type)
            .put("timestamp", Instant.now().toString())
            .put("data", data);
        output.write(envelope.toString());
        output.newLine();
        output.flush();
    }

    private static final class Configuration {
        private final String token;
        private final int port;

        private Configuration(String token, int port) {
            this.token = token;
            this.port = port;
        }

        String token() {
            return token;
        }

        int port() {
            return port;
        }

        static Configuration parse(String[] args) {
            String token = null;
            int port = 3698;
            for (int index = 0; index < args.length - 1; index += 2) {
                switch (args[index]) {
                    case "--token" -> token = args[index + 1];
                    case "--port" -> port = Integer.parseInt(args[index + 1]);
                    default -> throw new IllegalArgumentException("Unknown argument");
                }
            }
            if (token == null || !TOKEN.matcher(token).matches()) {
                throw new IllegalArgumentException("A valid session token is required");
            }
            if (port < 1 || port > 65535) {
                throw new IllegalArgumentException("Port is out of range");
            }
            return new Configuration(token, port);
        }
    }
}
