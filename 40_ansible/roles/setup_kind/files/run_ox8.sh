helmfile template > /tmp/rendered.yaml
ytt -f /tmp/rendered.yaml -f patch.yaml > /tmp/final.yaml
kubectl apply -n ox8 -f /tmp/final.yaml
