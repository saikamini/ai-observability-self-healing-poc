package com.poc.eligibilityservice.selfhealing;

import java.io.PrintWriter;
import java.io.StringWriter;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.Optional;

public record IncidentCapture(String fingerprint, String exceptionType, String message,
        String className, String methodName, int lineNumber, String stackTrace, String correlationId) {
    public static Optional<IncidentCapture> from(Throwable error, String correlationId) {
        Throwable root = error;
        for (int i = 0; i < 64 && root.getCause() != null && root.getCause() != root; i++) root = root.getCause();
        for (StackTraceElement frame : root.getStackTrace()) {
            if (!frame.getClassName().startsWith("com.poc.eligibilityservice.")) continue;
            String type = root.getClass().getName();
            String key = String.join("\n", type, frame.getClassName(), frame.getMethodName(), Integer.toString(frame.getLineNumber()));
            StringWriter trace = new StringWriter();
            error.printStackTrace(new PrintWriter(trace));
            try {
                String fingerprint = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(key.getBytes(StandardCharsets.UTF_8)));
                return Optional.of(new IncidentCapture(fingerprint, type, root.getMessage(), frame.getClassName(), frame.getMethodName(), frame.getLineNumber(), trace.toString(), correlationId));
            } catch (java.security.NoSuchAlgorithmException e) { throw new IllegalStateException(e); }
        }
        return Optional.empty();
    }
}
