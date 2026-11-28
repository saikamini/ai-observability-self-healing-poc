package com.poc.eligibilityservice.selfhealing;
import java.util.List;
import java.util.Map;
import org.springframework.web.bind.annotation.*;
@RestController
@RequestMapping("/api/eligibility/self-healing/incidents")
public class IncidentController {
    private final IncidentService service;
    public IncidentController(IncidentService service) { this.service = service; }
    @GetMapping public List<Map<String,Object>> incidents() { return service.incidents(); }
}
