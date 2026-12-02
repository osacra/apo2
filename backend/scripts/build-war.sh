#!/usr/bin/env bash
set -euo pipefail

BACKEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_ROOT="$(cd "$BACKEND_DIR/.." && pwd)"
FRONTEND_DIR="$REPO_ROOT/frontend"

: "${ZTF_FRAMEWORK_HOME:?Defina ZTF_FRAMEWORK_HOME para a pasta extraída do ZIP ZTF_J2EE}"
if [[ ! -d "$ZTF_FRAMEWORK_HOME/src/main/java" || ! -d "$ZTF_FRAMEWORK_HOME/src/main/webapp/WEB-INF/lib" ]]; then
  echo "ZTF_FRAMEWORK_HOME não aponta para a raiz do ProjetoExemplo" >&2
  exit 2
fi
if [[ ! -f "$FRONTEND_DIR/package.json" || ! -f "$FRONTEND_DIR/package-lock.json" ]]; then
  echo "Projeto React/Vite ou package-lock.json não encontrado em $FRONTEND_DIR" >&2
  exit 2
fi
if ! command -v npm >/dev/null 2>&1; then
  echo "npm não encontrado; instale Node.js e npm para compilar o frontend" >&2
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

# Instala exatamente as dependências do lockfile e gera assets relativos ao contexto WAR.
(
  cd "$FRONTEND_DIR"
  npm ci --no-audit --no-fund
  npm run build
)
if [[ ! -s "$FRONTEND_DIST/index.html" ]]; then
  echo "Build do React não produziu index.html em $FRONTEND_DIST" >&2
  exit 1
fi

mkdir -p "$CLASSES_DIR" "$WEBAPP_DIR/WEB-INF/etc" "$WEBAPP_DIR/WEB-INF/lib"

# Copia somente as bibliotecas Java necessárias do ZIP; não copia suas JSPs,
# configuração de demonstração, SQL seed nem rotas inseguras.
cp -a "$ZTF_FRAMEWORK_HOME/src/main/webapp/WEB-INF/lib/." "$WEBAPP_DIR/WEB-INF/lib/"
cp "$BACKEND_DIR/src/main/webapp/WEB-INF/etc/routes.json" "$WEBAPP_DIR/WEB-INF/etc/routes.json"
cp "$CONFIG_SOURCE" "$WEBAPP_DIR/WEB-INF/etc/config.json"
# O Tomcat serve index.html e assets como recursos estáticos no contexto /apo2.
cp -a "$FRONTEND_DIST/." "$WEBAPP_DIR/"

# O ZIP inclui controllers servlet do app de demonstração; compilá-los ativa
# mapeamentos como a rota raiz do DashboardController. Inclui-se só a base.
{
  find "$FRAMEWORK_JAVA_DIR" "$BACKEND_DIR/src/main/java" \
    -type f -name '*.java' ! -path '*/tests/*' \
    ! -path "$FRAMEWORK_JAVA_DIR/controllers/*" -print0
  printf '%s\0' "$FRAMEWORK_JAVA_DIR/controllers/Controller.java"
} | xargs -0 javac --release 21 -encoding UTF-8 \
      -cp "$ZTF_FRAMEWORK_HOME/src/main/webapp/WEB-INF/lib/*:$SERVLET_API_JAR" \
      -d "$CLASSES_DIR"

jar --create --file "$WAR_FILE" -C "$WEBAPP_DIR" .
printf 'WAR gerado: %s\n' "$WAR_FILE"
printf 'Classes compiladas: %s\n' "$(find "$CLASSES_DIR" -name '*.class' | wc -l)"
printf 'Servlet API: %s\n' "$SERVLET_API_JAR"
printf 'Frontend incluído: %s\n' "$FRONTEND_DIST"
