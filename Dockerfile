FROM apache/airflow:2.10.4-python3.11

USER root

RUN sed -i 's|http://|https://|g' /etc/apt/sources.list.d/debian.sources \
    && apt-get update \
    && apt-get install -y --no-install-recommends git curl unzip libaio1 \
    && mkdir -p /opt/oracle \
    && curl -fsSL -o /tmp/instantclient.zip "https://download.oracle.com/otn_software/linux/instantclient/1925000/instantclient-basiclite-linux.x64-19.25.0.0.0dbru.zip" \
    && unzip -q /tmp/instantclient.zip -d /opt/oracle \
    && mv /opt/oracle/instantclient_19_* /opt/oracle/instantclient_19 \
    && rm -f /tmp/instantclient.zip \
    && echo "/opt/oracle/instantclient_19" > /etc/ld.so.conf.d/oracle-instantclient.conf \
    && ldconfig \
    && chmod -R a+rX /opt/oracle/instantclient_19 \
    && rm -rf /var/lib/apt/lists/*

USER airflow

COPY --chown=airflow:root requirements.txt /tmp/requirements.txt

RUN pip install --no-cache-dir -r /tmp/requirements.txt \
    && rm -f /tmp/requirements.txt
