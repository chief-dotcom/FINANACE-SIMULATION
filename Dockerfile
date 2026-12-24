FROM python:3.12-slim
RUN useradd --create-home --uid 10001 briogent && mkdir /data && chown briogent /data
WORKDIR /srv
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app app
COPY static static
USER briogent
ENV BRIOGENT_DB=/data/briogent.db BRIOGENT_ENV=production
EXPOSE 8000
# One worker on purpose: the sign-in rate limiter lives in memory.
# Render sets $PORT; --forwarded-allow-ips lets the app see the visitor's real address behind Render's proxy.
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000} --proxy-headers --forwarded-allow-ips='*' --workers 1"]
