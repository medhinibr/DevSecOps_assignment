FROM python:3.13-slim AS builder

ENV PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1


WORKDIR /build
RUN python -m venv /opt/venv

ENV PATH="/opt/venv/bin:${PATH}"

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt \
    && pip install --no-cache-dir --upgrade \
    "setuptools==84.1.0" \
    "urllib3==2.8.0" \
    "msgpack==1.2.3"

FROM python:3.13-slim AS runtime

RUN apt-get update \
    && apt-get upgrade -y \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN python -m pip install --no-cache-dir --upgrade \
    "setuptools==84.1.0" \
    "urllib3==2.8.0" \
    "msgpack==1.2.3"

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:${PATH}"

RUN groupadd --system --gid 10001 app \
    && useradd --system --uid 10001 --gid app --no-create-home \
    --shell /usr/sbin/nologin app

WORKDIR /app

COPY --from=builder /opt/venv /opt/venv
RUN python -m pip install --no-cache-dir --upgrade --force-reinstall \
    "setuptools==84.1.0" \
    "urllib3==2.8.0" \
    "msgpack==1.2.3" \
    && /opt/venv/bin/python -m pip install --no-cache-dir --upgrade --force-reinstall \
    "setuptools==84.1.0" \
    "urllib3==2.8.0" \
    "msgpack==1.2.3" \
    && /usr/local/bin/python -c "import setuptools, urllib3, msgpack; print(setuptools.__version__, urllib3.__version__, msgpack.__version__)" \
    && /opt/venv/bin/python -c "import setuptools, urllib3, msgpack; print(setuptools.__version__, urllib3.__version__, msgpack.__version__)"

COPY --chown=app:app app.py ./

USER 10001:10001

EXPOSE 5000

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
CMD [ "python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:5000/health',timeout=2)" ]

CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "2", "--access-logfile", "-", "app:app"]
