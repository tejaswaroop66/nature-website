# Terra Infinita — Deploy Guide

## Project Structure
```
nature-explorer/
├── index.html          ← Full website (20 destinations, modal, gallery, 360° view)
├── nginx.conf          ← Production nginx config with health + metrics endpoints
├── Dockerfile          ← Multi-stage Docker build (node builder + nginx:alpine)
├── k8s-manifests.yaml  ← Complete K8s stack (Deployment, HPA, Ingress, PDB, Quota)
└── README.md           ← This file
```

---

## 1. Build & Push Docker Image

```bash
# Set your registry (Docker Hub, ECR, GCR, etc.)
export REGISTRY=your-dockerhub-username
export IMAGE=$REGISTRY/terra-infinita
export TAG=1.0.0

# Build the image
docker build -t $IMAGE:$TAG .

# Test locally
docker run -p 8080:80 $IMAGE:$TAG
# Open http://localhost:8080

# Push to registry
docker push $IMAGE:$TAG
```

---

## 2. Deploy to Kubernetes

```bash
# Update image reference in manifests
sed -i "s|your-registry/terra-infinita:1.0.0|$IMAGE:$TAG|g" k8s-manifests.yaml

# Apply all resources at once
kubectl apply -f k8s-manifests.yaml

# Watch rollout
kubectl rollout status deployment/terra-infinita -n terra-infinita
```

---

## 3. Verify Deployment

```bash
# List all resources
kubectl get all -n terra-infinita

# Check pods are running
kubectl get pods -n terra-infinita -o wide

# Check HPA status
kubectl get hpa -n terra-infinita

# Describe deployment
kubectl describe deployment terra-infinita -n terra-infinita
```

---

## 4. Load Testing (generates logs + triggers HPA)

### Option A — kubectl run with wrk
```bash
# Run wrk inside the cluster
kubectl run wrk --image=williamyeh/wrk -n terra-infinita -it --rm -- \
  wrk -t12 -c400 -d60s http://terra-infinita-svc/

# Watch HPA scale in real-time (keep in separate terminal)
watch kubectl get hpa -n terra-infinita
```

### Option B — hey from outside cluster (port-forward first)
```bash
# Port-forward service
kubectl port-forward svc/terra-infinita-svc 8080:80 -n terra-infinita &

# Install hey: go install github.com/rakyll/hey@latest
hey -n 50000 -c 200 http://localhost:8080/
```

### Option C — k6 load test
```bash
cat <<EOF > load-test.js
import http from 'k6/http';
import { sleep } from 'k6';
export const options = {
  stages: [
    { duration: '30s', target: 50 },
    { duration: '1m',  target: 200 },
    { duration: '30s', target: 500 },
    { duration: '1m',  target: 200 },
    { duration: '30s', target: 0 },
  ],
};
export default function () {
  http.get('http://terra-infinita-svc/');
  sleep(1);
}
EOF

kubectl run k6 --image=grafana/k6 -n terra-infinita -it --rm \
  --overrides='{"spec":{"containers":[{"name":"k6","image":"grafana/k6","command":["k6","run","-"],"stdin":true,"tty":true}]}}' \
  < load-test.js
```

---

## 5. Watch Logs

```bash
# Stream logs from all pods simultaneously
kubectl logs -l app=terra-infinita -n terra-infinita -f --prefix

# JSON logs (nginx emits JSON format — pipe to jq)
kubectl logs -l app=terra-infinita -n terra-infinita -f | jq .

# Logs from a specific pod
kubectl get pods -n terra-infinita
kubectl logs terra-infinita-<pod-id> -n terra-infinita -f

# Watch HPA scaling events
kubectl get events -n terra-infinita --sort-by='.lastTimestamp' -w

# nginx-exporter sidecar metrics
kubectl logs -l app=terra-infinita -n terra-infinita -c nginx-exporter -f
```

---

## 6. Scale Manually (for testing)

```bash
# Scale up to 10 replicas manually
kubectl scale deployment terra-infinita --replicas=10 -n terra-infinita

# Watch pods come up
kubectl get pods -n terra-infinita -w

# Scale back down
kubectl scale deployment terra-infinita --replicas=3 -n terra-infinita
```

---

## 7. Rollout & Rollback

```bash
# Update to new image version
kubectl set image deployment/terra-infinita nginx=$IMAGE:1.1.0 -n terra-infinita

# Watch rollout
kubectl rollout status deployment/terra-infinita -n terra-infinita

# Rollback if something breaks
kubectl rollout undo deployment/terra-infinita -n terra-infinita

# View rollout history
kubectl rollout history deployment/terra-infinita -n terra-infinita
```

---

## 8. Metrics (if Prometheus is installed)

```bash
# Port-forward to nginx-exporter sidecar
kubectl port-forward deployment/terra-infinita 9113:9113 -n terra-infinita &
curl http://localhost:9113/metrics | grep nginx

# Key metrics to watch:
#   nginx_connections_active
#   nginx_http_requests_total
#   nginx_connections_reading
#   nginx_connections_waiting
```

---

## Architecture

```
Internet
    │
    ▼
[ Ingress Controller ] ── TLS termination
    │
    ▼
[ Service: terra-infinita-svc :80 ]
    │         (ClusterIP, load-balanced)
    ├── Pod 1: nginx + exporter sidecar
    ├── Pod 2: nginx + exporter sidecar
    └── Pod 3+: (auto-scaled by HPA 3–20 replicas)

HPA watches CPU/Memory → scales Deployment
PDB ensures min 2 pods always available
ResourceQuota caps namespace usage
```

---

## What's Inside the Site

- **20 world destinations** — Leh-Ladakh, Mt. Everest, Sikkim, Alps, Andes, Amazon,
  Sahara, Atacama, Norwegian Fjords, Congo Basin, K2, Patagonia, Dolomites,
  Sundarbans, Namib, Black Forest, Fiordland NZ, Siberian Taiga, Skeleton Coast
- **Interactive filter tabs** by type: Mountains, Forests, Deserts, Coastlines
- **Click-through modal** for each destination with:
  - Hero image with parallax zoom
  - Facts panel (elevation, country, area, best season)
  - 360° immersive view placeholder (wire in Google Street View / Marzipano)
  - Featured video section (2 per location)
  - 5-image photo gallery
- **World map** with animated location pins
- **Fully responsive** — mobile + desktop
=======
# nature-website
 8e527c7becb68da4aff702ef8c47ef7120913a90
