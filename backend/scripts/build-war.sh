#!/usr/bin/env bash
set -euo pipefail

BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_ROOT="$(cd "$BACKEND_DIR/.." && pwd)"
FRONTEND_DIR="$REPO_ROOT/frontend"
WEB_SOURCE="$BACKEND_DIR/src/main/webapp"

: "${ZTF_FRAMEWORK_HOME:?Defina ZTF_FRAMEWORK_HOME para a pasta extraída do ZIP ZTF_J2EE}"
if [[ ! -d "$ZTF_FRAMEWORK_HOME/src/main/java" || ! -d "$ZTF_FRAMEWORK_HOME/src/main/webapp/WEB-INF/lib" ]]; then
  echo "ZTF_FRAMEWORK_HOME não aponta para a raiz do ProjetoExemplo" >&2
  exit 2
fi
if [[ ! -f "$FRONTEND_DIR/package.json" || ! -f "$FRONTEND_DIR/package-lock.json" ]]; then
  echo "Fontes de referência React/Vite ou package-lock.json não encontrados em $FRONTEND_DIR" >&2
  exit 2
fi
if ! command -v npm >/dev/null 2>&1; then
  echo "npm não encontrado; instale Node.js e npm para validar a referência React" >&2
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
FRONTEND_DIST="$BUILD_DIR/frontend"
WEBAPP_DIR="$BUILD_DIR/webapp"
CLASSES_DIR="$WEBAPP_DIR/WEB-INF/classes"
WAR_FILE="$BUILD_DIR/apo2.war"
FRAMEWORK_JAVA_DIR="$ZTF_FRAMEWORK_HOME/src/main/java"
FRAMEWORK_LIB_DIR="$ZTF_FRAMEWORK_HOME/src/main/webapp/WEB-INF/lib"
GSON_JAR="$(find "$FRAMEWORK_LIB_DIR" -maxdepth 1 -type f -name 'gson-*.jar' -print -quit)"
POSTGRESQL_JAR="$(find "$FRAMEWORK_LIB_DIR" -maxdepth 1 -type f -name 'postgresql-*.jar' -print -quit)"
CONFIG_SOURCE="${APO2_CONFIG_FILE:-$WEB_SOURCE/WEB-INF/etc/config.example.json}"
if [[ -z "$GSON_JAR" || -z "$POSTGRESQL_JAR" ]]; then
  echo "JARs Gson e PostgreSQL necessários não encontrados em $FRAMEWORK_LIB_DIR" >&2
  exit 2
fi

if [[ ! -d "$WEB_SOURCE/WEB-INF/views" || ! -f "$WEB_SOURCE/WEB-INF/etc/routes.json" ]]; then
  echo "Views protegidas ou routes.json não encontrados em $WEB_SOURCE" >&2
  exit 2
fi
if [[ ! -f "$CONFIG_SOURCE" ]]; then
  echo "Arquivo de configuração não encontrado: $CONFIG_SOURCE" >&2
  exit 2
fi
for asset in \
  "$FRONTEND_DIR/node_modules/bootstrap/dist/css/bootstrap.min.css" \
  "$FRONTEND_DIR/node_modules/bootstrap/dist/js/bootstrap.bundle.min.js" \
  "$FRONTEND_DIR/node_modules/jquery/dist/jquery.min.js"; do
  if [[ ! -f "$asset" ]]; then
    echo "Dependência de interface não encontrada: $asset (execute npm ci)" >&2
    exit 2
  fi
done

mkdir -p "$BUILD_DIR"
rm -rf "$WEBAPP_DIR" "$WAR_FILE" "$FRONTEND_DIST"

# Compila React como referência preservada; a interface implantada é JSP/jQuery.
(
  cd "$FRONTEND_DIR"
  npm ci --no-audit --no-fund
  npm run build
)
if [[ ! -s "$BACKEND_DIR/build/frontend/index.html" ]]; then
  echo "Build React de referência não produziu index.html" >&2
  exit 1
fi

mkdir -p "$CLASSES_DIR" "$WEBAPP_DIR/WEB-INF/lib" "$WEBAPP_DIR/WEB-INF/etc" \
  "$WEBAPP_DIR/assets/vendor"
cp -a "$WEB_SOURCE/." "$WEBAPP_DIR/"
cp "$GSON_JAR" "$POSTGRESQL_JAR" "$WEBAPP_DIR/WEB-INF/lib/"
cp "$CONFIG_SOURCE" "$WEBAPP_DIR/WEB-INF/etc/config.json"
cp "$FRONTEND_DIR/node_modules/bootstrap/dist/css/bootstrap.min.css" "$WEBAPP_DIR/assets/vendor/bootstrap.min.css"
cp "$FRONTEND_DIR/node_modules/bootstrap/dist/js/bootstrap.bundle.min.js" "$WEBAPP_DIR/assets/vendor/bootstrap.bundle.min.js"
cp "$FRONTEND_DIR/node_modules/jquery/dist/jquery.min.js" "$WEBAPP_DIR/assets/vendor/jquery.min.js"

# Compile apenas a base do framework e as classes próprias do APO2; não inclui
# controllers, dados nem rotas demonstrativas do ZTF.
{
  find "$FRAMEWORK_JAVA_DIR" "$BACKEND_DIR/src/main/java" \
    -type f -name '*.java' ! -path '*/tests/*' \
    ! -path "$FRAMEWORK_JAVA_DIR/controllers/*" \
    ! -path "$FRAMEWORK_JAVA_DIR/mail/Mail.java" -print0
  printf '%s\0' "$FRAMEWORK_JAVA_DIR/controllers/Controller.java"
} | xargs -0 javac --release 21 -encoding UTF-8 \
      -cp "$GSON_JAR:$POSTGRESQL_JAR:$SERVLET_API_JAR" \
      -d "$CLASSES_DIR"

jar --create --file "$WAR_FILE" -C "$WEBAPP_DIR" .
printf 'WAR gerado: %s\n' "$WAR_FILE"
printf 'Classes compiladas: %s\n' "$(find "$CLASSES_DIR" -name '*.class' | wc -l)"
printf 'Servlet API: %s\n' "$SERVLET_API_JAR"
printf 'JSPs protegidas: %s\n' "$(find "$WEBAPP_DIR/WEB-INF/views" -name '*.jsp' | wc -l)"
printf 'React de referência: %s\n' "$BACKEND_DIR/build/frontend"
