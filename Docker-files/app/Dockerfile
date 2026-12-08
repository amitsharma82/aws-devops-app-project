# Stage 1: pull the code and build the WAR
FROM maven:3.9.11-eclipse-temurin-21-noble AS build
RUN apt-get update && apt-get install -y git && rm -rf /var/lib/apt/lists/*
WORKDIR /app
RUN git clone -b local --depth 1 https://github.com/amitsharma82/aws-devops-app-project.git .
RUN mvn clean package -DskipTests

# Stage 2: run the WAR on Tomcat
FROM tomcat:10-jdk21
RUN rm -rf /usr/local/tomcat/webapps/*
COPY --from=build /app/target/*.war /usr/local/tomcat/webapps/ROOT.war
EXPOSE 8080
CMD ["catalina.sh", "run"]