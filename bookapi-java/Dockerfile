# Books Java API (Spring Boot 4.2, built and run on Java 25 LTS)

# ---------- Stage 1: build the jar with Maven ----------
# Uses the official Maven image, so the build doesn't download Maven through
# ./mvnw. Keep its Maven version in step with .mvn/wrapper/maven-wrapper.properties.
# Tag maven:3.9-eclipse-temurin-25 (Maven 3.9.16), pinned by digest.
FROM maven@sha256:93b8a14ea2f412782e4e842651273b4d903e35cc496284f178fbbe2d67d00976 AS build

WORKDIR /build

# Download dependencies first so this layer is cached until pom.xml changes.
COPY pom.xml .
RUN mvn -B -q dependency:go-offline

# Build the jar. Tests run here against in-memory H2, so a failing test
# stops the image from being built.
COPY src ./src
RUN mvn -B package \
 && cp target/book-work-*.jar /build/app.jar

# ---------- Stage 2: run on a small Java runtime ----------
# Tag eclipse-temurin:25-jre-alpine, pinned by digest.
FROM eclipse-temurin@sha256:69c2a26e9894016e274c880fa542956d005b3755f84db765145185e87405bd89

ENV SERVER_PORT=9000

# Apply Alpine security fixes released since the base image was published
# (openssl, musl, busybox, zlib, sqlite), then add a dedicated non-root user.
RUN apk upgrade --no-cache \
 && addgroup -S app && adduser -S -G app app

WORKDIR /app

# Only the built jar is copied over. Maven, the JDK and the source code
# stay in the build stage. The jar stays owned by root, so the app
# cannot modify it.
COPY --from=build /build/app.jar app.jar

USER app

EXPOSE 9000

# /health/ready returns 200 only when MySQL is reachable. Spring Boot and
# Flyway take a while to start, hence the longer start period.
# Shell form on purpose: it expands ${SERVER_PORT}, and "|| exit 1" turns any
# wget error into the exit code 1 Docker expects for unhealthy (2 is reserved).
# hadolint ignore=DL3025
HEALTHCHECK --interval=15s --timeout=3s --start-period=60s --retries=3 \
  CMD wget -q -O /dev/null "http://127.0.0.1:${SERVER_PORT}/health/ready" || exit 1

# Exec form, so java runs as PID 1 and receives SIGTERM on docker stop.
# MaxRAMPercentage sizes the heap from the container's memory limit.
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=75.0", "-jar", "/app/app.jar"]
