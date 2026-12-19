# Stage 1: Compile the Tailwind stylesheet from the templates
FROM node:22-alpine AS css
WORKDIR /src
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY tailwind.config.js ./
COPY src/main/css ./src/main/css
COPY src/main/resources/templates ./src/main/resources/templates
COPY src/main/resources/static/js ./src/main/resources/static/js
RUN npm run build:css

# Stage 2: Compile the résumé from cv/DuyPham_CV.tex. Ubuntu's TeX Live packages are
# multi-arch, so this runs on the arm64 runner and on the Pi alike. A LaTeX error fails
# the image build, so a broken CV never replaces the one that is live.
FROM ubuntu:24.04 AS cv
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        latexmk texlive-latex-base texlive-latex-recommended texlive-latex-extra texlive-fonts-recommended \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /cv
COPY cv/ ./
RUN latexmk -pdf -interaction=nonstopmode -halt-on-error DuyPham_CV.tex

# Just the PDF, so CI can export it as a preview with `docker build --target cv-pdf --output ...`.
FROM scratch AS cv-pdf
COPY --from=cv /cv/DuyPham_CV.pdf /

# Stage 3: Build Application and Cache
FROM gradle:8-jdk22 AS build
WORKDIR /home/gradle/src

# Copy only dependency files first to leverage Docker cache
COPY build.gradle.* gradle.properties* ./
RUN gradle build --no-daemon > /dev/null 2>&1 || true

# Copy full source and build the JAR
COPY --chown=gradle:gradle . .
COPY --from=css --chown=gradle:gradle /src/src/main/resources/static/css/site.css src/main/resources/static/css/site.css
RUN gradle buildFatJar --no-daemon

# Stage 4: Create the Runtime Image
FROM amazoncorretto:22 AS runtime
EXPOSE 2502

# No secrets are baked in. The SSL keystore is generated at container start from
# KEYSTORE_PASSWORD / KEY_PASSWORD in the environment; see docker-entrypoint.sh.
RUN mkdir -p /app/storage/cv
COPY --from=build /home/gradle/src/build/libs/helios-portfolio.jar /app/ktor-app.jar
COPY --from=cv /cv/DuyPham_CV.pdf /app/resume/DuyPham_CV.pdf
# /resume serves this file. storage/cv stays mounted for stats.json and portfolio-config.json.
ENV RESUME_FILE=/app/resume/DuyPham_CV.pdf
COPY docker-entrypoint.sh /app/docker-entrypoint.sh
RUN chmod +x /app/docker-entrypoint.sh

WORKDIR /app
ENTRYPOINT ["/app/docker-entrypoint.sh"]
