package com.poc.downstreamservice;
import java.util.Map;
import org.springframework.web.bind.annotation.*;
@RestController public class VerificationController {
 @GetMapping("/internal/verify/{id}") public Map<String,Object> verify(@PathVariable String id){return Map.of("memberId",id,"verified",true);}
}
