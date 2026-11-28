FROM maven:3.9.9-eclipse-temurin-21 AS build
WORKDIR /src
COPY . .
ARG SERVICE
RUN mvn -B -pl services/${SERVICE} -am clean package && cp services/${SERVICE}/target/${SERVICE}-1.0.0-SNAPSHOT.jar /app.jar
FROM eclipse-temurin:21-jre AS standard-runtime
COPY --from=build /app.jar /app.jar
COPY --from=build /src/services/eligibility-service/src/main/java /opt/poc/source
ENTRYPOINT ["java","-jar","/app.jar"]

FROM maven:3.9.9-eclipse-temurin-21 AS healing-runtime
COPY --from=build /app.jar /app.jar
COPY --from=build /src/services/eligibility-service/src/main/java /opt/poc/source
COPY --from=build /src/pom.xml /opt/poc/project/pom.xml
COPY --from=build /src/services /opt/poc/project/services
COPY --from=build /root/.m2 /root/.m2
ENTRYPOINT ["java","-jar","/app.jar"]
