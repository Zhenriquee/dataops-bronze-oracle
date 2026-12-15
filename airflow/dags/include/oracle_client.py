"""Inicialização modular e idempotente do driver python-oracledb (thin ou thick)."""

from __future__ import annotations

import logging
import os

import oracledb

logger = logging.getLogger(__name__)
_INITIALIZED = False


def configure_oracle_driver() -> str:
    """Configura o python-oracledb em modo thick ou thin no máximo uma vez por processo."""
    global _INITIALIZED

    mode = os.getenv("ORACLE_DRIVER_MODE", "thick").strip().lower()
    if mode not in ("thick", "thin"):
        raise ValueError(f"ORACLE_DRIVER_MODE inválido: '{mode}'. Valores aceitos: 'thick' ou 'thin'.")

    if mode == "thin":
        if not _INITIALIZED:
            logger.info("Driver Oracle configurado em modo thin (is_thin_mode=%s).", oracledb.is_thin_mode())
            _INITIALIZED = True
        return "thin"

    if not oracledb.is_thin_mode():
        if not _INITIALIZED:
            logger.info("Driver Oracle já ativo em modo thick (Instant Client %s).", oracledb.clientversion())
            _INITIALIZED = True
        return "thick"

    lib_dir = os.getenv("ORACLE_CLIENT_LIB_DIR", "").strip() or None
    try:
        if lib_dir:
            oracledb.init_oracle_client(lib_dir=lib_dir)
        else:
            oracledb.init_oracle_client()
    except Exception as exc:
        raise RuntimeError(
            f"Falha ao inicializar Oracle Instant Client em modo thick (lib_dir={lib_dir or 'ldconfig'}): {exc}"
        ) from exc

    _INITIALIZED = True
    logger.info("Driver Oracle inicializado em modo thick (Instant Client %s).", oracledb.clientversion())
    return "thick"
