package com.poc.eligibilityservice;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.*;
@RestController
@ConditionalOnProperty(name="app.demo-exception-enabled", havingValue="true")
public class DemoExceptionController {
 @GetMapping("/api/eligibility/demo/exception")
 public String simulate() { throw new IllegalStateException("POC_DEMO_EXCEPTION"); }
}
