# === STAGE 1: Prepare MapStore WAR and Configs ===
FROM tomcat:9-jdk11 AS mother

# Copy the officially built mapstore.war (from ./target)
COPY product/target/mapstore.war /mapstore/

# Copy your custom Docker scripts
COPY ./docker/* /mapstore/docker/

WORKDIR /mapstore


# === STAGE 2: Final Runtime Image ===
FROM tomcat:9-jdk11

# Build arguments
ARG UID=1001
ARG GID=1001
ARG UNAME=tomcat

ENV CATALINA_BASE="$CATALINA_HOME"
ENV MAPSTORE_WEBAPP_DST="${CATALINA_BASE}/webapps"

# JVM memory
ARG INITIAL_MEMORY="512m"
ARG MAXIMUM_MEMORY="512m"
ENV JAVA_OPTS="${JAVA_OPTS} -Xms${INITIAL_MEMORY} -Xmx${MAXIMUM_MEMORY}"

# Data directory
ARG DATA_DIR="${CATALINA_BASE}/datadir"
ENV GEOSTORE_OVR_OPT=""
ENV JAVA_OPTS="${JAVA_OPTS} ${GEOSTORE_OVR_OPT} -Ddatadir.location=${DATA_DIR}"

ENV TERM xterm

# Copy WAR and docker scripts
COPY --from=mother "/mapstore/mapstore.war" "${MAPSTORE_WEBAPP_DST}/mapstore.war"
COPY --from=mother "/mapstore/docker" "${CATALINA_BASE}/docker/"

# Copy custom Tomcat config
COPY binary/tomcat/conf/server.xml "${CATALINA_BASE}/conf/"
RUN sed -i 's/8082/8080/g' "${CATALINA_BASE}/conf/server.xml"

# Create data dir
RUN mkdir -p "${DATA_DIR}"

# Install PostgreSQL client
RUN apt-get update \
    && apt-get install --yes postgresql-client \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Copy wait script
RUN cp "${CATALINA_BASE}/docker/wait-for-postgres.sh" /usr/bin/wait-for-postgres \
    && chmod +x /usr/bin/wait-for-postgres

# Create non-root user
RUN groupadd -g "$GID" "$UNAME" \
    && useradd -m -u "$UID" -g "$GID" --system "$UNAME"

# Set ownership
RUN chown -R "$UID:$GID" "${CATALINA_BASE}" "${DATA_DIR}"

# Switch user
USER "$UNAME"
WORKDIR "${CATALINA_BASE}"

EXPOSE 8080
VOLUME ["${DATA_DIR}"]

CMD ["catalina.sh", "run"]