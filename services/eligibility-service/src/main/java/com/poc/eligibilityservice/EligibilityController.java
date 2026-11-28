package com.poc.eligibilityservice;
import java.util.Map;
import java.util.List;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.client.RestClient;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
@RestController
@RequestMapping("/api/eligibility")
public class EligibilityController {
 private final JdbcTemplate jdbc;
 private final RestClient downstream;
 public EligibilityController(JdbcTemplate jdbc, @Value("${app.downstream-url}") String url) {
  this.jdbc=jdbc;
  var factory=new SimpleClientHttpRequestFactory(); factory.setConnectTimeout(2000); factory.setReadTimeout(3000);
  this.downstream=RestClient.builder().baseUrl(url).requestFactory(factory).build();
 }
 @GetMapping public List<Map<String,Object>> list(){return jdbc.queryForList("select member_id, eligible from eligibility order by member_id");}
 @GetMapping("/{id}") public Map<String,Object> get(@PathVariable String id){
  var rows=jdbc.queryForList("select member_id, eligible from eligibility where member_id=?",id);
  if(rows.isEmpty()) throw new ResponseStatusException(HttpStatus.NOT_FOUND,"Member not found");
  return rows.getFirst();
 }
 @GetMapping("/{id}/verify") public Map<String,Object> verify(@PathVariable String id){return Map.of("eligibility",get(id),"dependency",downstream.get().uri("/internal/verify/{id}",id).header("X-Correlation-ID", org.slf4j.MDC.get("correlationId") == null ? java.util.UUID.randomUUID().toString() : org.slf4j.MDC.get("correlationId")).retrieve().body(Map.class));}
}
