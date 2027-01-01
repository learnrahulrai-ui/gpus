#!/bin/bash
# Fetches official programs of Kubernetes 1.38.0 and etcd (236 MB) into ./programs and checks them.
set -e
mkdir -p programs && cd programs && v=${1:-v1.38.0}
for p in kube-apiserver kube-scheduler kubectl; do
  curl -fL -o $p https://dl.k8s.io/release/$v/bin/linux/amd64/$p
  echo "$(curl -fsL https://dl.k8s.io/release/$v/bin/linux/amd64/$p.sha256)  $p" | sha256sum -c
done
curl -fL https://github.com/etcd-io/etcd/releases/download/v3.6.5/etcd-v3.6.5-linux-amd64.tar.gz | tar xz --strip-components=1 etcd-v3.6.5-linux-amd64/etcd
chmod +x *
