package com.poc.eligibilityservice;
import static org.junit.jupiter.api.Assertions.assertFalse;
import org.junit.jupiter.api.Test;

public class GeneratedEligibilityInputTest {
    @Test
    public void missingMemberId() {
        EligibilityInput eligibilityInput = new EligibilityInput();
        assertFalse(eligibilityInput.isValid(null));
    }
}
