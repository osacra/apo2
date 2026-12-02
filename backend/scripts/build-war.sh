#!/usr/bin/env bash
set -euo pipefail

BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_ROOT="$(cd "$BACKEND_DIR/.." && pwd)"

: "${ZTF_FRAMEWORK_HOME:?Defina ZTF_FRAMEWORK_HOME para a pasta extraída do ZIP ZTF_J2EE}"
if [[ ! -d "$ZTF_FRAMEWORK_HOME/src/main/java" || ! -d "$ZTF_FRAMEWORK_HOME/src/main/webapp/WEB-INF/lib" ]]; then
  echo "ZTF_FRAMEWORK_HOME não aponta para a raiz do ProjetoExemplo" >&2
  exit 2
fi

SERVLET_API_JAR="${SERVLET_API_JAR:-${TOMCAT_HOME:-}/lib/servlet-api.jar}"
if [[ ! -f "$SERVLET_API_JAR" && -f /usr/share/java/servlet-api.jar ]]; then
  SERVLET_API_JAR=/usr/share/java/servlet-api.jar
fi
if [[ ! -f "$SERVLET_API_JAR" ]]; then
  echo "Servlet API não encontrada; defina SERVLET_API_JAR ou TOMCAT_HOME" >&2
  exit 2
fi

BUILD_DIR="$BACKEND_DIR/build"
WEBAPP_DIR="$BUILD_DIR/webapp"
CLASSES_DIR="$WEBAPP_DIR/WEB-INF/classes"
WAR_FILE="$BUILD_DIR/apo2.war"
CONFIG_SOURCE="${APO2_CONFIG_FILE:-$BACKEND_DIR/src/main/webapp/WEB-INF/etc/config.example.json}"

if [[ ! -f "$CONFIG_SOURCE" ]]; then
  echo "Arquivo de configuração não encontrado: $CONFIG_SOURCE" >&2
  exit 2
fi
if [[ -e "$BUILD_DIR" && ! -d "$BUILD_DIR" ]]; then
  echo "Caminho de build existe e não é diretório: $BUILD_DIR" >&2
  exit 2
fi

mkdir -p "$BUILD_DIR"
rm -rf "$WEBAPP_DIR" "$WAR_FILE"
mkdir -p "$CLASSES_DIR" "$WEBAPP_DIR/WEB-INF/etc" "$WEBAPP_DIR/WEB-INF/lib"

# Copia somente as bibliotecas Java necessárias do ZIP; não copia suas JSPs,
# configuração de demonstração, SQL seed nem rotas inseguras.
cp -a "$ZTF_FRAMEWORK_HOME/src/main/webapp/WEB-INF/lib/." "$WEBAPP_DIR/WEB-INF/lib/"
cp "$BACKEND_DIR/src/main/webapp/WEB-INF/etc/routes.json" "$WEBAPP_DIR/WEB-INF/etc/routes.json"
cp "$CONFIG_SOURCE" "$WEBAPP_DIR/WEB-INF/etc/config.json"

find "$ZTF_FRAMEWORK_HOME/src/main/java" "$BACKEND_DIR/src/main/java" \
  -type f -name '*.java' ! -path '*/tests/*' -print0 \
  | xargs -0 javac --release 21 -encoding UTF-8 \
      -cp "$ZTF_FRAMEWORK_HOME/src/main/webapp/WEB-INF/lib/*:$SERVLET_API_JAR" \
      -d "$CLASSES_DIR"

jar --create --file "$WAR_FILE" -C "$WEBAPP_DIR" .
printf 'WAR gerado: %s\n' "$WAR_FILE"
printf 'Classes compiladas: %s\n' "$(find "$CLASSES_DIR" -name '*.class' | wc -l)"
printf 'Servlet API: %s\n' "$SERVLET_API_JAR"
