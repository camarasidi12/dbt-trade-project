FROM apache/iceberg-rest-fixture:latest

USER root
ADD https://jdbc.postgresql.org/download/postgresql-42.7.3.jar /opt/iceberg/lib/postgresql-42.7.3.jar
RUN chmod 644 /opt/iceberg/lib/postgresql-42.7.3.jar
USER iceberg

# The base image runs `java -jar iceberg-rest-adapter.jar`, which does not include external JDBC
# drivers on the classpath. Run the RESTCatalogServer with an explicit classpath so the
# PostgreSQL JDBC driver under /opt/iceberg/lib is picked up.
ENTRYPOINT ["java","-cp","/usr/lib/iceberg-rest/iceberg-rest-adapter.jar:/opt/iceberg/lib/*","org.apache.iceberg.rest.RESTCatalogServer"]
