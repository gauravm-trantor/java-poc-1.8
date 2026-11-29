# Base image pinned by its multi-platform digest, read 2026-11-29 (card SBJ17-17). The Java 17 flip re-pins it.
FROM eclipse-temurin:8-jre-jammy@sha256:06b3cb77202baa40a5765d5459ef585f77031b3434ecf454d99f6c5790b35275
RUN apt-get update && apt-get install -y --no-install-recommends curl procps && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://archive.apache.org/dist/spark/spark-2.4.8/spark-2.4.8-bin-hadoop2.7.tgz | tar -xz -C /opt \
 && mv /opt/spark-2.4.8-bin-hadoop2.7 /opt/spark
ENV SPARK_HOME=/opt/spark PATH=/opt/spark/bin:$PATH
# hbase-site.xml in Spark's conf dir (on the driver classpath) and in /conf (for the workflow app)
COPY hbase-site.xml /opt/spark/conf/hbase-site.xml
COPY hbase-site.xml /conf/hbase-site.xml
WORKDIR /work
