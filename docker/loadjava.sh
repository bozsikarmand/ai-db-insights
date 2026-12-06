#!/usr/bin/env bash
# Runs INSIDE the database container (./run.sh pipes it to bash): downloads
# the pinned password4j/slf4j jars from Maven Central, checks their SHA-256
# and loads them plus db/lib/java/lib_crypto.java into CENTRAL with loadjava.
# slf4j 1.7.36 instead of 2.x: loadjava stores the classes of the modular
# slf4j 2.x jars under module-prefixed names (org.slf4j///...), so
# password4j cannot resolve org/slf4j/Logger. password4j only uses the
# Logger/LoggerFactory API, which 1.7 provides.
set -euo pipefail
. /home/oracle/.bashrc 2>/dev/null || true
: "${CENTRAL_PASSWORD:?}"
dir=/tmp/lib-jars; mkdir -p "${dir}"; cd "${dir}"
while read -r sha url; do
  f=${url##*/}
  [[ -f "${f}" ]] || curl -fsSL --retry 3 -o "${f}" "${url}"
  echo "${sha}  ${f}" | sha256sum -c --quiet - || { echo "checksum mismatch: ${f}" >&2; exit 1; }
done <<'JARS'
d1406a158533b65bda7c20cebf7bf2a9a0626f8931fd1dc3d39243af5849edf5 https://repo1.maven.org/maven2/com/password4j/password4j/1.8.4/password4j-1.8.4.jar
d3ef575e3e4979678dc01bf1dcce51021493b4d11fb7f1be8ad982877c16a1c0 https://repo1.maven.org/maven2/org/slf4j/slf4j-api/1.7.36/slf4j-api-1.7.36.jar
c214958b07816cb4412b30c7bdbd4308ffdc6ba2a83767b8f3a9229cbd9274d6 https://repo1.maven.org/maven2/org/slf4j/slf4j-nop/1.7.36/slf4j-nop-1.7.36.jar
JARS
conn="CENTRAL/${CENTRAL_PASSWORD}@//localhost:1521/FREEPDB1"
for f in slf4j-api-1.7.36.jar slf4j-nop-1.7.36.jar password4j-1.8.4.jar /lib-java/lib_crypto.java; do
  echo "loadjava ${f##*/}"
  loadjava -thin -resolve -user "${conn}" "${f}" 2>&1 | grep -vE '^\s*$' | tail -3 || true
done
