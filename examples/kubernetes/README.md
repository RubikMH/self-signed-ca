# Kubernetes Integration Examples

This directory contains examples for integrating self-signed certificates with Kubernetes.

## Table of Contents

1. [Creating TLS Secrets](#creating-tls-secrets)
2. [Trusting CA Certificate](#trusting-ca-certificate)
3. [GitLab Example](#gitlab-example)
4. [Harbor Registry Example](#harbor-registry-example)
5. [ArgoCD Example](#argocd-example)
6. [Ingress Controller Example](#ingress-controller-example)

## Creating TLS Secrets

### Basic TLS Secret

```bash
# Generate certificate first
cd /path/to/self-signed-ca
./scripts/sign-certificate.sh example.com

# Create Kubernetes TLS secret
kubectl create secret tls example-tls \
  --cert=my-ca/certs/example.com-cert.pem \
  --key=my-ca/private/example.com-key.pem \
  -n your-namespace
```

### TLS Secret YAML

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: example-tls
  namespace: your-namespace
type: kubernetes.io/tls
data:
  tls.crt: <base64-encoded-certificate>
  tls.key: <base64-encoded-private-key>
```

To create from files:

```bash
kubectl create secret tls example-tls \
  --cert=my-ca/certs/example.com-cert.pem \
  --key=my-ca/private/example.com-key.pem \
  --dry-run=client -o yaml > example-tls-secret.yaml

kubectl apply -f example-tls-secret.yaml
```

## Trusting CA Certificate

### ConfigMap for CA Certificate

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: ca-certificates
  namespace: kube-system
data:
  ca.crt: |
    -----BEGIN CERTIFICATE-----
    MIIFXzCCA0egAwIBAgIUQj... (your CA certificate)
    -----END CERTIFICATE-----
```

Create from file:

```bash
kubectl create configmap ca-certificates \
  --from-file=ca.crt=my-ca/certs/ca-cert.pem \
  -n kube-system
```

### Mount CA in Pod

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: app-with-custom-ca
spec:
  containers:
  - name: app
    image: your-app:latest
    volumeMounts:
    - name: ca-certificates
      mountPath: /etc/ssl/certs/custom-ca.crt
      subPath: ca.crt
      readOnly: true
  volumes:
  - name: ca-certificates
    configMap:
      name: ca-certificates
```

## GitLab Example

### Generate GitLab Certificates

```bash
./scripts/sign-certificate.sh gitlab.rubikmh.io \
  "DNS:gitlab.rubikmh.io,DNS:registry.gitlab.rubikmh.io,DNS:minio.gitlab.rubikmh.io"
```

### GitLab TLS Secret

```bash
kubectl create secret tls gitlab-tls \
  --cert=my-ca/certs/gitlab.rubikmh.io-cert.pem \
  --key=my-ca/private/gitlab.rubikmh.io-key.pem \
  -n gitlab
```

### GitLab Ingress

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: gitlab
  namespace: gitlab
  annotations:
    cert-manager.io/cluster-issuer: "selfsigned"
    nginx.ingress.kubernetes.io/ssl-redirect: "true"
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - gitlab.rubikmh.io
    secretName: gitlab-tls
  rules:
  - host: gitlab.rubikmh.io
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: gitlab-webservice
            port:
              number: 8080
```

## Harbor Registry Example

### Generate Harbor Certificates

```bash
./scripts/sign-certificate.sh harbor.rubikmh.io \
  "DNS:harbor.rubikmh.io,DNS:notary.harbor.rubikmh.io"
```

### Harbor TLS Secret

```bash
kubectl create secret tls harbor-tls \
  --cert=my-ca/certs/harbor.rubikmh.io-cert.pem \
  --key=my-ca/private/harbor.rubikmh.io-key.pem \
  -n harbor
```

### Configure Docker to Trust CA

```bash
# Create directory for registry
sudo mkdir -p /etc/docker/certs.d/harbor.rubikmh.io

# Copy CA certificate
sudo cp my-ca/certs/ca-cert.pem /etc/docker/certs.d/harbor.rubikmh.io/ca.crt

# Restart Docker
sudo systemctl restart docker

# Test
docker login harbor.rubikmh.io
```

### Harbor Values (Helm)

```yaml
expose:
  type: ingress
  tls:
    enabled: true
    certSource: secret
    secret:
      secretName: harbor-tls
  ingress:
    hosts:
      core: harbor.rubikmh.io
    annotations:
      nginx.ingress.kubernetes.io/ssl-redirect: "true"
      nginx.ingress.kubernetes.io/proxy-body-size: "0"
```

## ArgoCD Example

### Generate ArgoCD Certificates

```bash
./scripts/sign-certificate.sh argocd.rubikmh.io
```

### ArgoCD TLS Secret

```bash
kubectl create secret tls argocd-server-tls \
  --cert=my-ca/certs/argocd.rubikmh.io-cert.pem \
  --key=my-ca/private/argocd.rubikmh.io-key.pem \
  -n argocd
```

### ArgoCD Ingress

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: argocd-server
  namespace: argocd
  annotations:
    nginx.ingress.kubernetes.io/ssl-passthrough: "true"
    nginx.ingress.kubernetes.io/backend-protocol: "HTTPS"
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - argocd.rubikmh.io
    secretName: argocd-server-tls
  rules:
  - host: argocd.rubikmh.io
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: argocd-server
            port:
              number: 443
```

## Ingress Controller Example

### Nginx Ingress with Default Certificate

```bash
# Generate wildcard certificate
./scripts/sign-certificate.sh rubikmh.io \
  "DNS:*.rubikmh.io,DNS:rubikmh.io"

# Create secret in ingress namespace
kubectl create secret tls default-tls \
  --cert=my-ca/certs/rubikmh.io-cert.pem \
  --key=my-ca/private/rubikmh.io-key.pem \
  -n ingress-nginx

# Update Ingress Controller
kubectl patch deployment ingress-nginx-controller \
  -n ingress-nginx \
  --type='json' \
  -p='[{"op": "add", "path": "/spec/template/spec/containers/0/args/-", "value": "--default-ssl-certificate=ingress-nginx/default-tls"}]'
```

## Trust CA in Different Applications

### Jenkins

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: jenkins
spec:
  template:
    spec:
      initContainers:
      - name: import-ca
        image: jenkins/jenkins:lts
        command:
        - sh
        - -c
        - |
          cp /tmp/ca/ca.crt /usr/local/share/ca-certificates/
          update-ca-certificates
          keytool -import -trustcacerts -alias custom-ca \
            -file /tmp/ca/ca.crt \
            -keystore $JAVA_HOME/lib/security/cacerts \
            -storepass changeit -noprompt
        volumeMounts:
        - name: ca-cert
          mountPath: /tmp/ca
      containers:
      - name: jenkins
        image: jenkins/jenkins:lts
        volumeMounts:
        - name: ca-certs
          mountPath: /etc/ssl/certs
      volumes:
      - name: ca-cert
        configMap:
          name: ca-certificates
      - name: ca-certs
        emptyDir: {}
```

### MinIO

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: minio-tls
  namespace: minio
type: kubernetes.io/tls
data:
  tls.crt: <base64-cert>
  tls.key: <base64-key>
  ca.crt: <base64-ca>
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: minio
spec:
  template:
    spec:
      containers:
      - name: minio
        volumeMounts:
        - name: tls-certs
          mountPath: /root/.minio/certs
      volumes:
      - name: tls-certs
        secret:
          secretName: minio-tls
          items:
          - key: tls.crt
            path: public.crt
          - key: tls.key
            path: private.key
          - key: ca.crt
            path: CAs/ca.crt
```

## Troubleshooting

### Verify Secret Contents

```bash
# View secret
kubectl get secret example-tls -n your-namespace -o yaml

# Decode and verify certificate
kubectl get secret example-tls -n your-namespace -o jsonpath='{.data.tls\.crt}' | \
  base64 -d | \
  openssl x509 -noout -text
```

### Test TLS Connection

```bash
# From inside cluster
kubectl run -it --rm debug --image=alpine --restart=Never -- sh
apk add openssl
openssl s_client -connect your-service.namespace.svc.cluster.local:443 -CAfile /path/to/ca.crt
```

### Common Issues

1. **Certificate not trusted**: Ensure CA certificate is properly mounted
2. **Wrong secret type**: Use `type: kubernetes.io/tls`
3. **Certificate/Key mismatch**: Verify files match
4. **SAN mismatch**: Ensure certificate includes all required domains

For more examples, check the `examples/` directory in the repository.
