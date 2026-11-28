package com.example.salesbatch.workflow;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import java.util.stream.Stream;

import org.eclipse.jetty.server.Server;
import org.eclipse.jetty.server.ServerConnector;
import org.junit.Test;

import com.example.salesbatch.workflow.config.AppConfig;

/**
 * SBJ17-15 side-by-side harness for AC4 (kept under scripts/ci/SBJ17-15/sbs, never in the app's test tree:
 * scripts/ci/SBJ17-15/AC4-side-by-side.sh copies it into a throwaway copy of each build). Starts the real
 * WorkflowServer with the in-memory fakes, sends a fixed list of requests and writes every response (status, content
 * type, body, with run ids masked) and every report file to -Dsbs.out, one file per case. Run with -Dtest=SbsHarness
 * on old and new, then diff.
 */
public class SbsHarness {

    private int port;
    private Path out;
    private final List<String> ids = new ArrayList<>();

    @Test
    public void run() throws Exception {
        out = Files.createDirectories(Paths.get(System.getProperty("sbs.out")));
        Path reports = Files.createDirectories(out.resolveSibling(out.getFileName() + "-reports"));
        Path inputs = Paths.get(System.getProperty("sbs.inputs"));
        System.setProperty("activiti.jdbc.url", "jdbc:h2:mem:sbs;DB_CLOSE_DELAY=-1");
        System.setProperty("report.dir", reports.toString());
        Server server = WorkflowServer.createServer(0, AppConfig.class, TestInfraConfig.class);
        server.start();
        port = ((ServerConnector) server.getConnectors()[0]).getLocalPort();
        try {
            List<Path> csvs;
            try (Stream<Path> s = Files.list(inputs)) {
                csvs = s.filter(p -> p.toString().endsWith(".csv")).sorted().collect(Collectors.toList());
            }
            int day = 1;
            for (Path csv : csvs) {
                String date = String.format("202612%02d", day++);
                String name = csv.getFileName().toString();
                runFlow("upload-approve-" + name, csv, date, true, true);
            }
            Path first = csvs.get(0);
            runFlow("upload-reject", first, "20261130", false, true);
            runFlow("json-start-approve", first, "20261129", true, false);

            // Request-shape cases: errors and edge paths of the HTTP layer.
            write("bad-date-upload", upload(first, "2026-11-13"));
            write("bad-date-json", call("POST", "/batches", "application/json",
                    "{\"csvPath\":\"" + esc(first) + "\",\"businessDate\":\"2026-11-13\"}"));
            write("upload-missing-date", uploadNoDate(first));
            write("json-malformed", call("POST", "/batches", "application/json", "{\"csvPath\":"));
            write("json-empty-body", call("POST", "/batches", "application/json", ""));
            write("json-unknown-field", call("POST", "/batches", "application/json",
                    "{\"csvPath\":\"" + esc(first) + "\",\"businessDate\":\"20261128\",\"extra\":1}"));
            write("json-wrong-content-type", call("POST", "/batches", "text/plain", "x"));
            write("json-missing-file", call("POST", "/batches", "application/json",
                    "{\"csvPath\":\"/no/such/file.csv\",\"businessDate\":\"20261127\"}"));
            write("status-unknown", call("GET", "/batches/does-not-exist", null, null));
            write("approve-unknown", call("POST", "/batches/does-not-exist/approve", null, null));
            write("approve-bad-boolean", call("POST", "/batches/does-not-exist/approve?approved=maybe", null, null));
            write("agg-no-date", call("GET", "/data/agg", null, null));
            write("agg-bad-date", call("GET", "/data/agg?date=2026-12-01", null, null));
            write("raw-bad-date", call("GET", "/data/raw?date=x", null, null));
            write("agg-empty-day", call("GET", "/data/agg?date=19990101", null, null));
            write("not-found-path", call("GET", "/nope", null, null));
            write("method-not-allowed", call("DELETE", "/batches", null, null));
            write("put-status", call("PUT", "/batches/1", "application/json", "{}"));
            write("accept-xml", callAccept("GET", "/data/agg?date=20261201", "application/xml"));
            write("root", call("GET", "/", null, null));
            write("openapi", call("GET", "/docs/openapi.json", null, null));
            write("swagger-index", call("GET", "/docs/index.html", null, null));
            write("options-batches", call("OPTIONS", "/batches", null, null));
            write("head-agg", call("HEAD", "/data/agg?date=20261201", null, null));
        } finally {
            server.stop();
        }
    }

    private void runFlow(String name, Path csv, String date, boolean approved, boolean viaUpload) throws Exception {
        StringBuilder log = new StringBuilder();
        String started = viaUpload ? upload(csv, date)
                : call("POST", "/batches", "application/json",
                        "{\"csvPath\":\"" + esc(csv) + "\",\"businessDate\":\"" + date + "\"}");
        log.append("start: ").append(started.replaceAll("\"status\":\"(QUEUED|RUNNING)\"", "\"status\":\"<early>\"")).append('\n');
        Matcher m = Pattern.compile("\"processInstanceId\":\"([^\"]+)\"").matcher(started);
        if (m.find()) {
            String id = m.group(1);
            String status = await(id, "WAITING_APPROVAL", "FAILED");
            log.append("settled: ").append(status).append('\n');
            if (status.contains("WAITING_APPROVAL")) {
                log.append("approve: ").append(call("POST", "/batches/" + id + "/approve?approved=" + approved
                        + "&approver=alice", null, null)).append('\n');
                log.append("final: ").append(await(id, "COMPLETED", "REJECTED", "PUBLISHED", "FAILED")).append('\n');
                log.append("approve-again: ").append(call("POST", "/batches/" + id + "/approve", null, null)).append('\n');
            }
        }
        log.append("raw: ").append(call("GET", "/data/raw?date=" + date, null, null)).append('\n');
        log.append("agg: ").append(call("GET", "/data/agg?date=" + date, null, null)).append('\n');
        write(name, log.toString());
    }

    private String await(String id, String... done) throws Exception {
        String status = "";
        long deadline = System.currentTimeMillis() + 20_000;
        while (System.currentTimeMillis() < deadline) {
            status = call("GET", "/batches/" + id, null, null);
            for (String d : done) {
                if (status.contains("\"status\":\"" + d + "\"")) {
                    Thread.sleep(300); // let the run's last writes land
                    return call("GET", "/batches/" + id, null, null);
                }
            }
            Thread.sleep(100);
        }
        return "TIMEOUT " + status;
    }

    private static String esc(Path p) {
        return p.toAbsolutePath().toString().replace("\\", "\\\\");
    }

    private String upload(Path csv, String date) throws Exception {
        return multipart(csv, date, true);
    }

    private String uploadNoDate(Path csv) throws Exception {
        return multipart(csv, null, false);
    }

    private String multipart(Path csv, String date, boolean withDate) throws Exception {
        String b = "----sbs";
        ByteArrayOutputStream body = new ByteArrayOutputStream();
        if (withDate) {
            body.write(("--" + b + "\r\nContent-Disposition: form-data; name=\"businessDate\"\r\n\r\n" + date + "\r\n")
                    .getBytes(StandardCharsets.UTF_8));
        }
        body.write(("--" + b + "\r\nContent-Disposition: form-data; name=\"file\"; filename=\"" + csv.getFileName()
                + "\"\r\nContent-Type: text/csv\r\n\r\n").getBytes(StandardCharsets.UTF_8));
        body.write(Files.readAllBytes(csv));
        body.write(("\r\n--" + b + "--\r\n").getBytes(StandardCharsets.UTF_8));
        return send("POST", "/batches/upload", "multipart/form-data; boundary=" + b, body.toByteArray(), null);
    }

    private String call(String method, String path, String type, String body) throws Exception {
        return send(method, path, type, body == null ? null : body.getBytes(StandardCharsets.UTF_8), null);
    }

    private String callAccept(String method, String path, String accept) throws Exception {
        return send(method, path, null, null, accept);
    }

    private String send(String method, String path, String type, byte[] body, String accept) throws Exception {
        HttpURLConnection c = (HttpURLConnection) new URL("http://localhost:" + port + path).openConnection();
        c.setInstanceFollowRedirects(false);
        c.setRequestMethod(method);
        if (accept != null) {
            c.setRequestProperty("Accept", accept);
        }
        if (type != null) {
            c.setRequestProperty("Content-Type", type);
        }
        if (body != null) {
            c.setDoOutput(true);
            try (OutputStream o = c.getOutputStream()) {
                o.write(body);
            }
        }
        int code = c.getResponseCode();
        InputStream in = code >= 400 ? c.getErrorStream() : c.getInputStream();
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        byte[] buf = new byte[4096];
        for (int n; in != null && (n = in.read(buf)) > 0; ) {
            o.write(buf, 0, n);
        }
        String text = new String(o.toByteArray(), StandardCharsets.UTF_8);
        return code + " type=" + c.getContentType() + " location=" + c.getHeaderField("Location")
                + " allow=" + c.getHeaderField("Allow") + " body=" + text;
    }

    private void write(String name, String text) throws Exception {
        // Mask run ids: they depend on the engine's id blocks, not on behaviour.
        Matcher m = Pattern.compile("\"processInstanceId\":\"([^\"]+)\"|/batches/(\\d+)").matcher(text);
        StringBuffer sb = new StringBuffer();
        while (m.find()) {
            m.appendReplacement(sb, Matcher.quoteReplacement(m.group().replaceAll("\\d+", "<id>")));
        }
        m.appendTail(sb);
        String masked = sb.toString().replaceAll("instance \\d+", "instance <id>")
                .replaceAll("(sales-batch-uploads[/\\\\])\\d+-\\d+\\.csv", "$1<file>.csv")
                .replaceAll("port=\\d+|localhost:\\d+", "localhost:<port>");
        Files.write(out.resolve(name + ".txt"), masked.getBytes(StandardCharsets.UTF_8));
    }
}
