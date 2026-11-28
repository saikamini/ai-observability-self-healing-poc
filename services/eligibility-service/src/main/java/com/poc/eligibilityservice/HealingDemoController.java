package com.poc.eligibilityservice;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.*;
@RestController
@ConditionalOnProperty(name="app.healing.enabled", havingValue="true")
public class HealingDemoController {
    @GetMapping("/api/eligibility/demo/input")
    public boolean check(@RequestParam(required=false) String memberId) {
        return new EligibilityInput().isValid(memberId);
    }
}
