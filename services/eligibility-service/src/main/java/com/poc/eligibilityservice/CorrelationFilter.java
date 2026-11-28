package com.poc.eligibilityservice;
import java.io.IOException;
import com.poc.eligibilityservice.selfhealing.IncidentService;
import java.util.UUID;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.MDC;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;
@Component
public class CorrelationFilter extends OncePerRequestFilter {
 private final IncidentService incidents;
 public CorrelationFilter(IncidentService incidents) { this.incidents = incidents; }
 protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain) throws ServletException, IOException {
  String id = req.getHeader("X-Correlation-ID");
  if (id == null || !id.matches("[a-fA-F0-9-]{36}")) id = UUID.randomUUID().toString();
  MDC.put("correlationId", id);
  res.setHeader("X-Correlation-ID", id);
  try { chain.doFilter(req,res); }
  catch (ServletException | RuntimeException e) { LoggerFactory.getLogger(getClass()).error("Unhandled application exception", e); incidents.capture(e, id); throw e; }
  finally { LoggerFactory.getLogger(getClass()).atInfo().addKeyValue("httpStatus", res.getStatus()).log("Application request completed"); MDC.remove("correlationId"); }
 }
}
