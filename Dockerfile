FROM python:3.13-slim-bookworm

WORKDIR /app

COPY app/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app/app.py .

USER 10001:10001

EXPOSE 8000
CMD ["python", "-u", "app.py"]
