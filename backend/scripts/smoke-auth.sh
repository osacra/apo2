#!/usr/bin/env bash
set -euo pipefail

: "${APO2_BASE_URL:?Defina APO2_BASE_URL para a aplicação APO2 já implantada}"
: "${PGHOST:?Defina PGHOST para o PostgreSQL de teste}"
: "${PGDATABASE:?Defina PGDATABASE para uma base terminada em _test}"
: "${PGUSER:?Defina PGUSER para o PostgreSQL de teste}"
if [[ "${APO2_ALLOW_DB_TESTS:-}" != "yes" || "$PGDATABASE" != *_test ]]; then
  echo "Proteção: defina APO2_ALLOW_DB_TESTS=yes e use PGDATABASE terminando em _test" >&2
  exit 2
fi
for command in curl psql python3; do
  command -v "$command" >/dev/null 2>&1 || { echo "$command não encontrado" >&2; exit 2; }
done

BASE_URL="${APO2_BASE_URL%/}"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/apo2-auth-smoke.XXXXXX")"
TEST_EMAIL="smoke-inactive-$(python3 - <<'PY'
import secrets
print(secrets.token_hex(8))
PY
)@apo2.local"
TEST_PASSWORD="Inactive@APO2-2026!"
TEST_HASH="$(python3 - <<'PY'
import base64, hashlib, secrets
salt = secrets.token_bytes(16)
digest = hashlib.pbkdf2_hmac("sha256", b"Inactive@APO2-2026!", salt, 210_000, dklen=32)
encode = lambda value: base64.urlsafe_b64encode(value).decode("ascii").rstrip("=")
print(f"pbkdf2-sha256$210000${encode(salt)}${encode(digest)}")
PY
)"

cleanup() {
  psql -X -v ON_ERROR_STOP=1 -c "DELETE FROM usuarios WHERE email = '$TEST_EMAIL'" >/dev/null 2>&1 || true
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

fail() { echo "$*" >&2; exit 1; }
assert_http() {
  local actual="$1" expected="$2" label="$3" body="${4:-}"
  if [[ "$actual" != "$expected" ]]; then
    [[ -z "$body" ]] || cat "$body" >&2
    fail "$label: esperado HTTP $expected, recebido $actual"
  fi
}
assert_json() {
  local body="$1" expected_status="$2" label="$3"
  python3 - "$body" "$expected_status" "$label" <<'PY'
import json, pathlib, sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert isinstance(payload, dict), (sys.argv[3], payload)
assert set(payload) == {"status", "message", "data"}, (sys.argv[3], payload)
assert payload["status"] == sys.argv[2], (sys.argv[3], payload)
assert isinstance(payload["message"], str) and payload["message"], (sys.argv[3], payload)
print(f"{sys.argv[3]}_json=passed")
PY
}
cookie_id() {
  python3 - "$1" <<'PY'
import pathlib, sys
values = []
for line in pathlib.Path(sys.argv[1]).read_text(encoding="utf-8").splitlines():
    if line.startswith("#HttpOnly_"):
        line = line[len("#HttpOnly_"):]
    elif not line or line.startswith("#"):
        continue
    columns = line.split("\t")
    if len(columns) >= 7 and columns[5] == "JSESSIONID":
        values.append(columns[6])
print(values[-1] if values else "")
PY
}
post_login() {
  local input="$1" output="$2" jar="$3" code
  if [[ -f "$jar" ]]; then
    code="$(curl -sS -o "$output" -w '%{http_code}' -b "$jar" -c "$jar" \
      -H 'Content-Type: application/json' -X POST --data-binary "@$input" "$BASE_URL/api/auth/login")"
  else
    code="$(curl -sS -o "$output" -w '%{http_code}' -c "$jar" \
      -H 'Content-Type: application/json' -X POST --data-binary "@$input" "$BASE_URL/api/auth/login")"
  fi
  printf '%s' "$code"
}

# O usuário inativo é real no banco para exercitar a mesma consulta JDBC do login.
psql -X -v ON_ERROR_STOP=1 -c \
  "INSERT INTO usuarios (nome, email, senha_hash, perfil, ativo) VALUES ('Conta inativa de smoke', '$TEST_EMAIL', '$TEST_HASH', 'USUARIO', FALSE)"

printf '%s\n' '{"email":"nao-e-email","senha":"x"}' >"$TMP_DIR/malformed-login.json"
INVALID_CODE="$(curl -sS -o "$TMP_DIR/malformed-login.json.out" -w '%{http_code}' \
  -H 'Content-Type: application/json' -X POST --data-binary "@$TMP_DIR/malformed-login.json" \
  "$BASE_URL/api/auth/login")"
assert_http "$INVALID_CODE" 400 "payload de login inválido" "$TMP_DIR/malformed-login.json.out"
assert_json "$TMP_DIR/malformed-login.json.out" error malformed_login

ANON_ME_CODE="$(curl -sS -o "$TMP_DIR/anonymous-me.json" -w '%{http_code}' "$BASE_URL/api/auth/me")"
assert_http "$ANON_ME_CODE" 401 "GET /api/auth/me anônimo" "$TMP_DIR/anonymous-me.json"
assert_json "$TMP_DIR/anonymous-me.json" error anonymous_me

cat >"$TMP_DIR/admin-login.json" <<'JSON'
{"email":"admin@apo2.local","senha":"Adm1n@APO2-2026"}
JSON
cat >"$TMP_DIR/user-login.json" <<'JSON'
{"email":"usuario@apo2.local","senha":"User@APO2-2026!"}
JSON
ADMIN_JAR="$TMP_DIR/admin.cookies"
ADMIN_LOGIN_CODE="$(post_login "$TMP_DIR/admin-login.json" "$TMP_DIR/admin-login.json.out" "$ADMIN_JAR")"
assert_http "$ADMIN_LOGIN_CODE" 200 "login Admin" "$TMP_DIR/admin-login.json.out"
assert_json "$TMP_DIR/admin-login.json.out" success admin_login
SESSION_BEFORE="$(cookie_id "$ADMIN_JAR")"
[[ -n "$SESSION_BEFORE" ]] || fail "Login Admin não retornou JSESSIONID"
cp "$ADMIN_JAR" "$TMP_DIR/old-session.cookies"

ADMIN_ME_CODE="$(curl -sS -o "$TMP_DIR/admin-me.json" -w '%{http_code}' -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/api/auth/me")"
assert_http "$ADMIN_ME_CODE" 200 "GET /api/auth/me autenticado" "$TMP_DIR/admin-me.json"
assert_json "$TMP_DIR/admin-me.json" success admin_me
python3 - "$TMP_DIR/admin-me.json" <<'PY'
import json, pathlib, sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert payload["data"]["perfil"] == "ADMIN", payload
PY
ADMIN_UI_CODE="$(curl -sS -o "$TMP_DIR/admin-page.html" -w '%{http_code}' -b "$ADMIN_JAR" "$BASE_URL/admin")"
assert_http "$ADMIN_UI_CODE" 200 "área Admin com perfil Admin" "$TMP_DIR/admin-page.html"
grep -F 'id="adminApp"' "$TMP_DIR/admin-page.html" >/dev/null || fail "Painel Admin não foi renderizado"

# Um segundo login deve substituir a sessão anterior, sem reutilizar seu identificador.
USER_LOGIN_CODE="$(post_login "$TMP_DIR/user-login.json" "$TMP_DIR/user-login.json.out" "$ADMIN_JAR")"
assert_http "$USER_LOGIN_CODE" 200 "novo login Usuário" "$TMP_DIR/user-login.json.out"
assert_json "$TMP_DIR/user-login.json.out" success user_login
SESSION_AFTER="$(cookie_id "$ADMIN_JAR")"
[[ -n "$SESSION_AFTER" && "$SESSION_BEFORE" != "$SESSION_AFTER" ]] \
  || fail "JSESSIONID não foi rotacionado após novo login"
OLD_ME_CODE="$(curl -sS -o "$TMP_DIR/old-session-me.json" -w '%{http_code}' -b "$TMP_DIR/old-session.cookies" "$BASE_URL/api/auth/me")"
assert_http "$OLD_ME_CODE" 401 "sessão anterior invalidada" "$TMP_DIR/old-session-me.json"
assert_json "$TMP_DIR/old-session-me.json" error old_session_invalidated
USER_ME_CODE="$(curl -sS -o "$TMP_DIR/user-me.json" -w '%{http_code}' -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/api/auth/me")"
assert_http "$USER_ME_CODE" 200 "perfil atualizado na nova sessão" "$TMP_DIR/user-me.json"
assert_json "$TMP_DIR/user-me.json" success user_me
python3 - "$TMP_DIR/user-me.json" <<'PY'
import json, pathlib, sys
payload = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert payload["data"]["perfil"] == "USUARIO", payload
PY
USER_ADMIN_UI_CODE="$(curl -sS -o "$TMP_DIR/user-admin-page.json" -w '%{http_code}' -b "$ADMIN_JAR" "$BASE_URL/admin")"
assert_http "$USER_ADMIN_UI_CODE" 403 "área Admin com perfil Usuário" "$TMP_DIR/user-admin-page.json"
printf '%s\n' '{"nome":"Operação não permitida","cpf":"12345678901"}' >"$TMP_DIR/forbidden-driver.json"
USER_CREATE_CODE="$(curl -sS -o "$TMP_DIR/user-create-driver.json" -w '%{http_code}' -b "$ADMIN_JAR" \
  -H 'Content-Type: application/json' -X POST --data-binary "@$TMP_DIR/forbidden-driver.json" \
  "$BASE_URL/api/motoristas")"
assert_http "$USER_CREATE_CODE" 403 "POST administrativo com perfil Usuário" "$TMP_DIR/user-create-driver.json"
assert_json "$TMP_DIR/user-create-driver.json" error user_admin_operation

cat >"$TMP_DIR/inactive-login.json" <<JSON
{"email":"$TEST_EMAIL","senha":"$TEST_PASSWORD"}
JSON
INACTIVE_CODE="$(curl -sS -o "$TMP_DIR/inactive-login.json.out" -w '%{http_code}' \
  -H 'Content-Type: application/json' -X POST --data-binary "@$TMP_DIR/inactive-login.json" \
  "$BASE_URL/api/auth/login")"
assert_http "$INACTIVE_CODE" 401 "login de usuário inativo" "$TMP_DIR/inactive-login.json.out"
assert_json "$TMP_DIR/inactive-login.json.out" error inactive_login

printf '%s\n' '{}' >"$TMP_DIR/logout.json"
LOGOUT_CODE="$(curl -sS -o "$TMP_DIR/logout.json.out" -w '%{http_code}' -b "$ADMIN_JAR" -c "$ADMIN_JAR" \
  -H 'Content-Type: application/json' -X POST --data-binary "@$TMP_DIR/logout.json" "$BASE_URL/api/auth/logout")"
assert_http "$LOGOUT_CODE" 200 "logout autenticado" "$TMP_DIR/logout.json.out"
assert_json "$TMP_DIR/logout.json.out" success logout
POST_LOGOUT_ME_CODE="$(curl -sS -o "$TMP_DIR/post-logout-me.json" -w '%{http_code}' -b "$ADMIN_JAR" "$BASE_URL/api/auth/me")"
assert_http "$POST_LOGOUT_ME_CODE" 401 "sessão encerrada" "$TMP_DIR/post-logout-me.json"
assert_json "$TMP_DIR/post-logout-me.json" error post_logout_me

printf 'Smoke de autenticação aprovado: 400, 401, /me, conta inativa, rotação de JSESSIONID e logout.\n'
