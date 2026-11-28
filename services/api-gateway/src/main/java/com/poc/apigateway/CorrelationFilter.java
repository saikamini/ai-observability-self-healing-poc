package com.poc.apigateway;
import java.util.UUID;
import org.springframework.cloud.gateway.filter.GlobalFilter;
import org.springframework.cloud.gateway.filter.GatewayFilterChain;
import org.springframework.core.Ordered;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;
import org.slf4j.LoggerFactory;
@Component
public class CorrelationFilter implements GlobalFilter, Ordered {
 public int getOrder() { return -100; }
 public Mono<Void> filter(ServerWebExchange exchange, GatewayFilterChain chain) {
  String id = UUID.randomUUID().toString();
  exchange.getResponse().getHeaders().set("X-Correlation-ID", id);
  var request = exchange.getRequest().mutate().headers(h -> h.set("X-Correlation-ID", id)).build();
  return chain.filter(exchange.mutate().request(request).build()).doFinally(signal ->
   LoggerFactory.getLogger(getClass()).atInfo().addKeyValue("correlationId", id).log("Gateway request completed"));
 }
}
