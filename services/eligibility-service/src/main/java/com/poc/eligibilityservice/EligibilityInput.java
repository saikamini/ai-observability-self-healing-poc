package com.poc.eligibilityservice;
public class EligibilityInput {
    // Contract: missing or blank member IDs are ineligible.
    public boolean isValid(String memberId) {
        return memberId != null && !memberId.trim().isEmpty();
    }
}