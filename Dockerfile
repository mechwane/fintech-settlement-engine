# Stage 1: Build
FROM eclipse-temurin:21-jdk AS build
WORKDIR /app

# Install Maven wrapper is already present
COPY mvnw ./
COPY .mvn .mvn
COPY pom.xml .
COPY src ./src

RUN chmod +x ./mvnw && ./mvnw -DskipTests package -q

# Stage 2: Runtime
FROM eclipse-temurin:21-jre
WORKDIR /app

# Copy the built jar from build stage
COPY --from=build /app/target/settlement-service-0.0.1-SNAPSHOT.jar app.jar

# Respect PORT env var with default 8080, set -Xmx for small containers
ENV PORT=8080
EXPOSE ${PORT}

# Run with reduced heap for 512MB free-tier containers
ENTRYPOINT ["java", "-Xmx256m", "-jar", "app.jar"]