mkdir -p $HOME/tmp
helmfile template > $HOME/tmp/rendered.yaml
ytt -f $HOME/tmp/rendered.yaml -f patch.yaml > $HOME/tmp/final.yaml
kubectl apply -n '{{ kube_app }}' -f $HOME/tmp/final.yaml
