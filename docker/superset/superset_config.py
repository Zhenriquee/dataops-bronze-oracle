"""Configuração oficial do Apache Superset no ambiente DataOps (Oracle thick + Postgres)."""

from __future__ import annotations

import logging
import os
import sys

logger = logging.getLogger(__name__)

# Inicializa python-oracledb em modo thick (Instant Client 19c) e registra alias
# cx_Oracle exigido pelo SQLAlchemy 1.4 do Superset 4.1.1
try:
    import oracledb

    oracledb.version = "8.3.0"
    sys.modules["cx_Oracle"] = oracledb

    if os.getenv("ORACLE_DRIVER_MODE", "thick").strip().lower() == "thick" and oracledb.is_thin_mode():
        lib_dir = os.getenv("ORACLE_CLIENT_LIB_DIR", "/opt/oracle/instantclient_19").strip() or None
        oracledb.init_oracle_client(lib_dir=lib_dir)
        logger.info("Superset: python-oracledb inicializado em modo thick (%s).", oracledb.clientversion())
except Exception as exc:  # pragma: no cover
    logger.warning("Superset: não foi possível inicializar driver Oracle: %s", exc)

SECRET_KEY = os.environ["SUPERSET_SECRET_KEY"]

_db_user = os.environ["SUPERSET_DB_USER"]
_db_pass = os.environ["SUPERSET_DB_PASSWORD"]
_db_name = os.environ["SUPERSET_DB_NAME"]
SQLALCHEMY_DATABASE_URI = f"postgresql+psycopg2://{_db_user}:{_db_pass}@superset-db:5432/{_db_name}"

# Idioma padrão em Português (Brasil)
BABEL_DEFAULT_LOCALE = "pt_BR"
LANGUAGES = {
    "pt_BR": {"flag": "br", "name": "Português (Brasil)"},
    "en": {"flag": "us", "name": "English"},
}

# Limites seguros para exploração analítica
ROW_LIMIT = 50000
SQL_MAX_ROW = 100000
SQLLAB_TIMEOUT = 300
SUPERSET_WEBSERVER_TIMEOUT = 300

# Compatível com acesso HTTP local e em rede interna do servidor
TALISMAN_ENABLED = False
WTF_CSRF_ENABLED = True
ENABLE_PROXY_FIX = True
