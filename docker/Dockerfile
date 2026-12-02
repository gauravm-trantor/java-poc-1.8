# Base image pinned by its multi-platform digest, read 2026-12-02 (card SBJ17-17). The Java 17 flip re-pins it.
FROM eclipse-temurin:8-jre-jammy@sha256:06a8d63a1eadcea9d40af631e1a1ae98a89610d1c077f768f80a39fd37a9db12
RUN apt-get update && apt-get install -y --no-install-recommends curl procps && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://archive.apache.org/dist/spark/spark-2.4.8/spark-2.4.8-bin-hadoop2.7.tgz | tar -xz -C /opt \
 && mv /opt/spark-2.4.8-bin-hadoop2.7 /opt/spark
ENV SPARK_HOME=/opt/spark PATH=/opt/spark/bin:$PATH
# hbase-site.xml in Spark's conf dir (on the driver classpath) and in /conf (for the workflow app)
COPY hbase-site.xml /opt/spark/conf/hbase-site.xml
COPY hbase-site.xml /conf/hbase-site.xml
WORKDIR /work
