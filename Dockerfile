# syntax=docker/dockerfile:1

# ---- Stage 1: build del WAR con Maven (JDK 21, come da pom.xml) ----
FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /build

# Prima le dipendenze (layer cache-friendly), poi i sorgenti
COPY pom.xml .
RUN mvn -q -B dependency:go-offline

COPY src ./src
RUN mvn -q -B clean package -DskipTests

# ---- Stage 2: runtime Tomcat 9 (javax.servlet 4.0.1 del pom.xml) ----
FROM tomcat:9.0-jdk21

# Rimuove le app di default di Tomcat e pubblica il WAR come ROOT
RUN rm -rf /usr/local/tomcat/webapps/*
COPY --from=build /build/target/TSW11.war /usr/local/tomcat/webapps/ROOT.war

# Least privilege: Tomcat gira come utente dedicato, non come root
RUN groupadd -r tomcatapp \
 && useradd -r -g tomcatapp -d /usr/local/tomcat -s /usr/sbin/nologin tomcatapp \
 && chown -R tomcatapp:tomcatapp /usr/local/tomcat
USER tomcatapp

# Nessuna credenziale nell'immagine: arrivano a runtime da CATALINA_OPTS
# (-Ddb.user, -Ddb.password, -Ddb.host lette dal context.xml)
EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
  CMD curl -fsS http://localhost:8080/ || exit 1

CMD ["catalina.sh", "run"]
