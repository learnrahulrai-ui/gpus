#!/bin/bash
# Starts a real Kubernetes control plane (official programs) without machines: nodes and GPUs are only entries in its database.
# usage: cluster.sh PROGRAMS-FOLDER COMMAND...      e.g. cluster.sh ./bin ./show.sh
set -u
B=$(realpath "$1"); shift
W=$(mktemp -d); E=$((20000 + RANDOM % 10000)); A=$((E + 2)); H=$((E + 3))
"$B/etcd" --data-dir "$W/db" --listen-client-urls http://127.0.0.1:$E --advertise-client-urls http://127.0.0.1:$E --listen-peer-urls http://127.0.0.1:$((E+1)) --log-level error > "$W/etcd.log" 2>&1 & P1=$!
openssl genrsa -out "$W/sa.key" 2048 2> /dev/null
echo "tok,admin,admin,system:masters" > "$W/tok.csv"
"$B/kube-apiserver" --etcd-servers=http://127.0.0.1:$E --cert-dir="$W/certs" --secure-port=$A --bind-address=127.0.0.1 --service-cluster-ip-range=10.0.0.0/24 \
  --service-account-issuer=https://x --service-account-key-file="$W/sa.key" --service-account-signing-key-file="$W/sa.key" --token-auth-file="$W/tok.csv" \
  --authorization-mode=RBAC --disable-admission-plugins=ServiceAccount,TaintNodesByCondition > "$W/api.log" 2>&1 & P2=$!
cat > "$W/kc" <<X
apiVersion: v1
kind: Config
clusters: [{name: c, cluster: {server: "https://127.0.0.1:$A", insecure-skip-tls-verify: true}}]
users: [{name: u, user: {token: tok}}]
contexts: [{name: x, context: {cluster: c, user: u}}]
current-context: x
X
export KUBECONFIG="$W/kc" PATH="$B:$PATH" SCHEDLOG="$W/sched.log"
stop() { kill -9 ${P3:-} $P2 $P1 2> /dev/null; wait $P2 $P1 ${P3:-} 2> /dev/null; }
trap stop EXIT
for i in $(seq 150); do kubectl get --raw /readyz > /dev/null 2>&1 && break; sleep 0.3; done
kubectl get --raw /readyz > /dev/null 2>&1 || { echo "API server did not start"; tail -5 "$W/api.log"; exit 1; }
"$B/${SCHEDULER:-kube-scheduler}" --kubeconfig="$W/kc" --leader-elect=false --secure-port=$H --bind-address=127.0.0.1 --v=1 > "$SCHEDLOG" 2>&1 & P3=$!
"$@"
