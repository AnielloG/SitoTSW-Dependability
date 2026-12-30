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

# I segnaposto ${...} del context.xml vengono letti anche dalle variabili d'ambiente,
# così le credenziali non passano come argomenti JVM (che Tomcat stampa nei log)
RUN echo "org.apache.tomcat.util.digester.PROPERTY_SOURCE=org.apache.tomcat.util.digester.EnvironmentPropertySource" \
      >> /usr/local/tomcat/conf/catalina.properties

# Least privilege: Tomcat gira come utente dedicato, non come root
RUN groupadd -r tomcatapp \
 && useradd -r -g tomcatapp -d /usr/local/tomcat -s /usr/sbin/nologin tomcatapp \
 && chown -R tomcatapp:tomcatapp /usr/local/tomcat
USER tomcatapp

# Nessuna credenziale nell'immagine: arrivano a runtime dalle variabili
# d'ambiente DB_HOST, DB_USER, DB_PASSWORD (lette dal context.xml)
EXPOSE 8080

# /health risponde 200 solo se l'app e il database funzionano, altrimenti 503
HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
  CMD curl -fsS http://localhost:8080/health || exit 1

CMD ["catalina.sh", "run"]
