# Books Java API (Spring Boot 2.3.1, compiled for Java 8, run on Java 11)
# Java 11 is officially supported by Spring Boot 2.3 and still receives
# security updates. Spring Boot 2.3 does not officially support Java 17.

# ---------- Stage 1: build the jar with Maven ----------
# Uses the official Maven image instead of ./mvnw, because the repo is
# missing the .mvn/wrapper files that mvnw needs.
# Tag maven:3.9-eclipse-temurin-11 (Maven 3.9.16), pinned by digest.
FROM maven@sha256:7bb84a451705605a47d24eb844d4d9ab03e33e131a507db76aafe25db3907f64 AS build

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
# Tag eclipse-temurin:11-jre-alpine (OpenJDK 11.0.33.1), pinned by digest.
FROM eclipse-temurin@sha256:d289d89758025c4b32e9e4da9ab7d1446a487f0f186a4c1088a0473841641771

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
HEALTHCHECK --interval=15s --timeout=3s --start-period=60s --retries=3 \
  CMD wget -q -O /dev/null "http://127.0.0.1:${SERVER_PORT}/health/ready" || exit 1

# Exec form, so java runs as PID 1 and receives SIGTERM on docker stop.
# MaxRAMPercentage sizes the heap from the container's memory limit.
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=75.0", "-jar", "/app/app.jar"]
