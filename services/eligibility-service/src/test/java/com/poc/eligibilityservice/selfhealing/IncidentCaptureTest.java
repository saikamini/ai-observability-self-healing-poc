package com.poc.eligibilityservice.selfhealing;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
class IncidentCaptureTest {
    private Throwable defect(String message, int line) {
        var e = new IllegalStateException(message);
        e.setStackTrace(new StackTraceElement[]{new StackTraceElement("com.poc.eligibilityservice.DemoExceptionController", "simulate", "DemoExceptionController.java", line)});
        return e;
    }
    @Test void groupsSameDefectAcrossRequests() {
        var a = IncidentCapture.from(new RuntimeException(defect("first",8)), "a").orElseThrow();
        var b = IncidentCapture.from(defect("second",8), "b").orElseThrow();
        assertEquals(a.fingerprint(), b.fingerprint());
        assertEquals("java.lang.IllegalStateException", a.exceptionType());
        assertEquals("simulate", a.methodName());
        assertEquals(8, a.lineNumber());
        assertNotEquals(a.fingerprint(), IncidentCapture.from(defect("first",9), "a").orElseThrow().fingerprint());
    }
    @Test void skipsNonApplicationFrames() {
        var e = new RuntimeException(); e.setStackTrace(new StackTraceElement[]{new StackTraceElement("external.Library", "run", "Library.java", 1)});
        assertTrue(IncidentCapture.from(e,"a").isEmpty());
    }
}
