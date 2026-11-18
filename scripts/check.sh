#!/bin/bash
set -eu

cd "$(dirname "$0")/.."

PR_NAME="test_$$"
export HOST_PORT=18080

trap 'echo "ошибка в команде: $BASH_COMMAND" >&2' ERR
trap 'docker compose -p "$PR_NAME" down -v' EXIT

echo "сборка и запуск"
docker compose -p "$PR_NAME" up -d --build
for i in {1..67}; do
    curl -f --max-time 2 http://127.0.0.1:18080/readyz && break
    sleep 1
done
curl -f --max-time 2 http://127.0.0.1:18080/readyz

echo "проверка начального счётчика"
curl --max-time 3 http://127.0.0.1:18080/ | grep '"count": 0'

echo "три увеличения"
curl --max-time 3 -X POST http://127.0.0.1:18080/increment | grep '"count": 1'
curl --max-time 3 -X POST http://127.0.0.1:18080/increment | grep '"count": 2'
curl --max-time 3 -X POST http://127.0.0.1:18080/increment | grep '"count": 3'

echo "пересоздание приложения"
docker compose -p "$PR_NAME" up -d --force-recreate --no-deps app
for i in {1..67}; do
    curl -f --max-time 2 http://127.0.0.1:18080/readyz && break
    sleep 1
done
curl --max-time 3 http://127.0.0.1:18080/ | grep '"count": 3'

echo "остановка redis"
docker compose -p "$PR_NAME" stop redis
curl -i --max-time 3 http://127.0.0.1:18080/healthz | grep ' 200 '
curl -i --max-time 3 http://127.0.0.1:18080/readyz | grep ' 503 '
curl -i --max-time 3 -X POST http://127.0.0.1:18080/increment | grep ' 503 '

echo "запуск redis"
docker compose -p "$PR_NAME" start redis
for i in {1..67}; do
    curl -f --max-time 2 http://127.0.0.1:18080/readyz && break
    sleep 1
done
curl --max-time 3 http://127.0.0.1:18080/ | grep '"count": 3'

curl --max-time 3 -X POST http://127.0.0.1:18080/increment | grep '"count": 4'

echo "резервная копия"
docker compose -p "$PR_NAME" stop app redis
redis_id=$(docker compose -p "$PR_NAME" ps -a -q redis)
docker cp -a "$redis_id:/data/." - > redis-backup.tar
test -s redis-backup.tar

echo "удаление тестового проекта"
docker compose -p "$PR_NAME" down -v
trap - EXIT

echo "все проверки пройдены"
