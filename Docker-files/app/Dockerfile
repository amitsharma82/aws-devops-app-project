# Build context: the repository root, e.g.
#   docker build -f Docker-files/app/Dockerfile -t vprofile-app .

# Stage 1: build the WAR from the local source
FROM maven:3.9.11-eclipse-temurin-25-noble AS build
WORKDIR /app
# Download dependencies first so they are cached until pom.xml changes
COPY pom.xml .
RUN --mount=type=cache,target=/root/.m2 mvn -B -q dependency:go-offline
COPY src ./src
RUN --mount=type=cache,target=/root/.m2 mvn -B clean package

# Stage 2: run the WAR on Tomcat (JRE only, no build tools)
FROM tomcat:10.1-jre25
RUN rm -rf /usr/local/tomcat/webapps/* \
 && useradd --system --uid 10001 --home-dir /usr/local/tomcat tomcat \
 && mkdir -p /usr/local/tomcat/tmpFiles \
 && mkdir -p /usr/local/tomcat/conf/Catalina \
 && chown -R tomcat:tomcat /usr/local/tomcat/conf/Catalina /usr/local/tomcat/webapps /usr/local/tomcat/work \
      /usr/local/tomcat/temp /usr/local/tomcat/logs /usr/local/tomcat/tmpFiles
COPY --from=build --chown=tomcat:tomcat /app/target/*.war /usr/local/tomcat/webapps/ROOT.war
USER tomcat
# Uploaded profile pictures are written here
VOLUME /usr/local/tomcat/tmpFiles
EXPOSE 8080
CMD ["catalina.sh", "run"]
