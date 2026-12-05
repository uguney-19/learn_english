#!/usr/bin/env bash
# schema.sql'i boş bir veritabanına kurar ve RLS testlerini çalıştırır.
# Kullanım: PGHOST=... PGPORT=... PGUSER=postgres database/test/run.sh
# (Gerçek Supabase projesine karşı ÇALIŞTIRMAYIN: test veritabanını silip açar.)
set -uo pipefail
cd "$(dirname "$0")/.."

db=${TEST_DB:-learn_english_test}
psql -X -v ON_ERROR_STOP=1 -q -d postgres \
  -c "drop database if exists $db" -c "create database $db" 2>/dev/null || exit 1
psql -X -v ON_ERROR_STOP=1 -q -d "$db" -f test/supabase_stub.sql || exit 1
psql -X -v ON_ERROR_STOP=1 -q -d "$db" -f schema.sql || exit 1

out=$(psql -X -v ON_ERROR_STOP=1 -d "$db" -f test/rls_test.sql 2>&1)
status=$?
echo "$out" | sed -n 's/^.*NOTICE:  //p'
echo "$out" | grep -E 'ERROR' || true
echo "$out" | tail -3
[ $status -eq 0 ] && ! echo "$out" | grep -q 'NOTICE:  FAIL'
