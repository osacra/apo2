#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKEND_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(cd "$BACKEND_DIR/.." && pwd)"

: "${ZTF_FRAMEWORK_HOME:?Defina ZTF_FRAMEWORK_HOME para o framework extraído}"
: "${TOMCAT_HOME:?Defina TOMCAT_HOME para o Tomcat 9 (API javax.servlet)}"
: "${PGHOST:?Defina PGHOST para o servidor PostgreSQL isolado}"
: "${PGPORT:?Defina PGPORT para a porta PostgreSQL isolada}"
: "${PGDATABASE:?Defina PGDATABASE para o banco PostgreSQL de teste}"
: "${PGUSER:?Defina PGUSER para o usuário do banco de teste}"

FRAMEWORK_SRC="$ZTF_FRAMEWORK_HOME/src/main/java"
FRAMEWORK_LIB="$ZTF_FRAMEWORK_HOME/src/main/webapp/WEB-INF/lib"
SERVLET_API="$TOMCAT_HOME/lib/servlet-api.jar"
TEST_SRC="$BACKEND_DIR/src/test/java/apo2/PostgresSmokeTest.java"
CONFIG_EXAMPLE="$BACKEND_DIR/src/main/webapp/WEB-INF/etc/config.example.json"

for required in "$FRAMEWORK_SRC" "$FRAMEWORK_LIB" "$SERVLET_API" "$TEST_SRC" "$CONFIG_EXAMPLE"; do
    if [[ ! -e "$required" ]]; then
        echo "Dependência não encontrada: $required" >&2
        exit 1
    fi
done

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/apo2-pg-test.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/classes"

CLASSPATH="$FRAMEWORK_LIB/*:$SERVLET_API"
find "$FRAMEWORK_SRC" -name '*.java' -print0 \
    | xargs -0 javac --release 21 -encoding UTF-8 -cp "$CLASSPATH" -d "$TMP_DIR/classes"
javac --release 21 -encoding UTF-8 \
    -cp "$TMP_DIR/classes:$CLASSPATH" \
    -d "$TMP_DIR/classes" "$TEST_SRC"

java -cp "$TMP_DIR/classes:$CLASSPATH" apo2.PostgresSmokeTest "$CONFIG_EXAMPLE"
