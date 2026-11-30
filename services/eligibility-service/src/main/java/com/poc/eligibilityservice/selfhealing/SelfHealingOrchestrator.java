package com.poc.eligibilityservice.selfhealing;

import java.nio.file.*;
import java.util.concurrent.TimeUnit;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name="app.publication.enabled", havingValue="true")
public class SelfHealingOrchestrator {
    private final JdbcTemplate jdbc;
    public SelfHealingOrchestrator(JdbcTemplate jdbc) { this.jdbc=jdbc; }
    @Scheduled(fixedDelay=10000, initialDelay=10000)
    public void publishNext() {
        var rows=jdbc.queryForList("SELECT incident_id, fix_workspace FROM embedded_healing_incidents WHERE fix_status='FIX_GENERATED' AND class_name='com.poc.eligibilityservice.EligibilityInput' ORDER BY incident_id LIMIT 1");
        if(rows.isEmpty()) return;
        var row=rows.getFirst(); long id=((Number)row.get("incident_id")).longValue();
        if(jdbc.update("UPDATE embedded_healing_incidents SET fix_status='FIX_VALIDATING',fix_error=NULL WHERE incident_id=? AND fix_status='FIX_GENERATED'",id)!=1)return;
        String stage="VALIDATION";
        try {
            String work=(String)row.get("fix_workspace");
            String sha=run(id,work,"validate","");
            if(!sha.matches("[0-9a-f]{40}:[0-9a-f]{64}"))throw new IllegalStateException("Invalid base revision");
            jdbc.update("UPDATE embedded_healing_incidents SET fix_status='FIX_VALIDATED' WHERE incident_id=?",id);
            stage="PUBLICATION";
            String url=run(id,work,"publish",sha);
            if(!url.matches("https://github\\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/pull/[0-9]+"))throw new IllegalStateException("Invalid PR URL");
            jdbc.update("UPDATE embedded_healing_incidents SET fix_status='PR_CREATED',pr_url=?,fix_error=NULL WHERE incident_id=?",url,id);
        } catch(Exception e) {
            jdbc.update("UPDATE embedded_healing_incidents SET fix_status=?,fix_error=? WHERE incident_id=?",stage.equals("VALIDATION")?"FIX_FAILED":"PR_FAILED",stage+" failed; inspect service logs",id);
            org.slf4j.LoggerFactory.getLogger(getClass()).warn("Incident {} {} failed: {}",id,stage,e.getClass().getSimpleName());
        }
    }
    private String run(long id,String work,String mode,String sha) throws Exception {
        Path output=Files.createTempFile("healing-result-",".txt");
        Process p=null;
        try {
            p=new ProcessBuilder("bash","/opt/poc/scripts/embedded-publish.sh",Long.toString(id),work,mode,sha)
                .redirectOutput(output.toFile()).redirectError(ProcessBuilder.Redirect.INHERIT).start();
            if(!p.waitFor(15,TimeUnit.MINUTES))throw new IllegalStateException("Execution timeout");
            if(p.exitValue()!=0)throw new IllegalStateException("Execution failed");
            return Files.readString(output).strip();
        } finally {
            if(p!=null && p.isAlive()) {p.descendants().forEach(ProcessHandle::destroyForcibly);p.destroyForcibly();}
            Files.deleteIfExists(output);
        }
    }
}
