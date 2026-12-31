#!/usr/bin/env bash
# Tries pods that the rule in roles/k3s/files/project-accounts.yaml must allow or refuse.
# --dry-run=server asks Kubernetes for its answer without starting anything.
set -euo pipefail
kubectl() { sudo k3s kubectl "$@"; }

kubectl create namespace project-a
kubectl annotate namespace project-a carlcastillo.dev/accounts=3003
kubectl create namespace no-list

# A pod that follows every rule. Each try below changes one thing.
good='{"apiVersion": "v1", "kind": "Pod", "metadata": {"name": "try", "namespace": "project-a"}, "spec": {
  "securityContext": {"runAsUser": 3003},
  "containers": [{"name": "main", "image": "none", "securityContext": {"allowPrivilegeEscalation": false},
    "volumeMounts": [{"name": "postgres", "mountPath": "/run/postgresql", "readOnly": true}]}],
  "volumes": [{"name": "postgres", "hostPath": {"path": "/run/postgresql"}}]}}'

ask() { # a change to the pod
  jq "$1" <<< "$good" | kubectl create --dry-run=server --filename - 2>&1
}
refused() { # what it tries, the expected reason, the change
  local answer
  if answer=$(ask "$3"); then
    echo "NOT REFUSED: $1" >&2
    exit 1
  fi
  if ! grep --quiet --fixed-strings "$2" <<< "$answer"; then
    echo "REFUSED FOR ANOTHER REASON: $1: $answer" >&2
    exit 1
  fi
  echo "refused: $1"
}

# k3s needs a moment to apply the rule.
for _ in $(seq 1 60); do
  if ! ask '.spec.securityContext.runAsUser = 1' > /dev/null; then break; fi
  sleep 1
done

# If Kubernetes finds a mistake in the rule itself, it says so here.
mistakes=$(kubectl get validatingadmissionpolicy project-accounts --output jsonpath='{.status.typeChecking.expressionWarnings}')
if [ -n "$mistakes" ]; then
  echo "the rule has a mistake: $mistakes" >&2
  exit 1
fi

ask '.' # must be allowed, or the refusals below mean nothing
number='runAsUser must be one of'
refused "another project's number" "$number" '.spec.securityContext.runAsUser = 3001'
refused "no number" "$number" 'del(.spec.securityContext)'
refused "root, set on the container" "$number" '.spec.containers[0].securityContext.runAsUser = 0'
refused "another number in a start-up container" "$number" \
  '.spec.initContainers = [.spec.containers[0] | .name = "first" | .securityContext.runAsUser = 3001]'
refused "a namespace without a list" "$number" '.metadata.namespace = "no-list"'
refused "gaining rights later" 'allowPrivilegeEscalation' 'del(.spec.containers[0].securityContext)'
refused "extra rights" 'no extra rights' '.spec.containers[0].securityContext.capabilities.add = ["SETUID"]'
refused "the server's processes" "the server's own" '.spec.hostPID = true'
refused "the server's network" "the server's own" '.spec.hostNetwork = true'
refused "a port around the firewall" 'hostPort' '.spec.containers[0].ports = [{"containerPort": 80, "hostPort": 8080}]'
refused "another folder of the server" 'the only folder' '.spec.volumes[0].hostPath.path = "/etc"'
refused "writing in Postgres's folder" 'readOnly' 'del(.spec.containers[0].volumeMounts[0].readOnly)'
